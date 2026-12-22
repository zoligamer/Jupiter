import 'dart:async';
import 'dart:convert';
import 'package:jupiter/API/api_coms.dart';
import '../local_file_actions.dart';

class ICSCalendar {
  static Future<void> initialize() async {
    ICSStreamConverter.calendarEntries.clear();
    await IcsImportHelper.streamIcsFileContent((stream) async {
      await icsStream(stream);
    });
  }

  static Future<void> icsStream(Stream<List<int>> stream, {bool? firstLine}) async {
    final converter = ICSStreamConverter();
    final completer = Completer<void>();
    stream.transform(utf8.decoder).transform(const LineSplitter()).listen(
      firstLine == true ? converter.takeLineFirstEvent : converter.takeLine,
      cancelOnError: false,
      onError: (_) {
        if (!completer.isCompleted) completer.complete();
      },
      onDone: () {
        if (!completer.isCompleted) completer.complete();
      },
    );
    await completer.future;
  }

  static int _cachedFirstMs = 0;
  static Future<int> getFirstEventStartMs() async {
    if (_cachedFirstMs != 0) {
      return _cachedFirstMs;
    }
    ICSStreamConverter.calendarEntries.clear();
    await IcsImportHelper.streamIcsFileContent((stream) async {
      await icsStream(stream, firstLine: true);
    });
    if (ICSStreamConverter.calendarEntries.isNotEmpty) {
      _cachedFirstMs = ICSStreamConverter.calendarEntries.first.startEpoch;
    } else {
      _cachedFirstMs = DateTime.now().millisecondsSinceEpoch;
    }
    ICSStreamConverter.calendarEntries.clear();
    return _cachedFirstMs;
  }

  static List<CalendarEntry> getCalendarInterval(int startMs, int endMs) {
    final List<CalendarEntry> list = [];
    for (final item in ICSStreamConverter.calendarEntries) {
      if (item.startEpoch < startMs || item.startEpoch > endMs) {
        continue;
      }
      list.add(item);
    }
    list.sort((a, b) => a.startEpoch.compareTo(b.startEpoch));
    return list;
  }
}

class ICSStreamConverter {
  static List<CalendarEntry> calendarEntries = [];

  final List<String> _buffer = ['', '', '', ''];
  bool _isReading = false;

  static const String startKeyword = 'BEGIN:VEVENT';
  static final RegExp startTimeRegex = RegExp(r'^DTSTART[^:]*:(.*)');
  static final RegExp endTimeRegex = RegExp(r'^DTEND[^:]*:(.*)');
  static final RegExp locationRegex = RegExp(r'^LOCATION[^:]*:(.*)');
  static final RegExp summaryRegex = RegExp(r'^SUMMARY[^:]*:(.*)');
  static const String endKeyword = 'END:VEVENT';

  DateTime? _parseIcsDate(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return null;
    final basic = DateTime.tryParse(clean);
    if (basic != null) return basic.toLocal();
    // Handle YYYYMMDD compact all-day events
    if (RegExp(r'^\d{8}$').hasMatch(clean)) {
      final y = int.tryParse(clean.substring(0, 4));
      final m = int.tryParse(clean.substring(4, 6));
      final d = int.tryParse(clean.substring(6, 8));
      if (y != null && m != null && d != null) {
        return DateTime(y, m, d, 8, 0);
      }
    }
    return null;
  }

  void takeLine(String line) {
    if (line.contains(startKeyword)) {
      _isReading = true;
      _buffer.fillRange(0, 4, '');
      return;
    } else if (line.contains(endKeyword)) {
      _isReading = false;
      final startDt = _parseIcsDate(_buffer[0]);
      final endDt = _parseIcsDate(_buffer[1]) ?? startDt?.add(const Duration(minutes: 90));
      if (startDt != null && endDt != null) {
        final rawLoc = _buffer[2].replaceAll(r'\,', ',').replaceAll(r'\n', ' ').trim();
        final rawSum = _buffer[3].replaceAll(r'\,', ',').replaceAll(r'\n', ' ').trim();
        final titleMatch = RegExp(r'^[^\(]+').firstMatch(rawSum)?.group(0)?.trim();
        final cleanTitle = (titleMatch != null && titleMatch.isNotEmpty) ? titleMatch : (rawSum.isNotEmpty ? rawSum : 'Esemény');
        calendarEntries.add(CalendarEntry(
          startDt.millisecondsSinceEpoch.toString(),
          endDt.millisecondsSinceEpoch.toString(),
          rawLoc.isNotEmpty ? rawLoc : 'Nincs terem',
          cleanTitle,
          false,
        ));
      }
      _buffer.fillRange(0, 4, '');
      return;
    } else if (!_isReading) {
      return;
    }

    final sMatch = startTimeRegex.firstMatch(line);
    if (sMatch != null) {
      _buffer[0] = sMatch.group(1) ?? '';
      return;
    }
    final eMatch = endTimeRegex.firstMatch(line);
    if (eMatch != null) {
      _buffer[1] = eMatch.group(1) ?? '';
      return;
    }
    final lMatch = locationRegex.firstMatch(line);
    if (lMatch != null) {
      _buffer[2] = lMatch.group(1) ?? '';
      return;
    }
    final sumMatch = summaryRegex.firstMatch(line);
    if (sumMatch != null) {
      _buffer[3] = sumMatch.group(1) ?? '';
    }
  }

  void takeLineFirstEvent(String line) {
    if (calendarEntries.isNotEmpty) {
      return;
    }
    takeLine(line);
  }
}
