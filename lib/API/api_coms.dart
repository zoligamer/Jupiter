import 'dart:async';
import 'dart:convert' as conv;
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:jupiter/API/ics_calendar.dart';
import 'package:jupiter/Misc/clickable_text_span.dart';
import 'package:jupiter/colors.dart';
import 'package:jupiter/language.dart';
import 'package:flutter/foundation.dart';
import 'dart:developer' as developer;
import '../storage.dart' as storage;
import '../storage.dart';

class _DebugLogger {
  const _DebugLogger();
  void log(String message, {DateTime? time, int? sequenceNumber, int level = 0, String name = '', Object? error, StackTrace? stackTrace, Zone? zone}) {
    if (kDebugMode) {
      developer.log(message, time: time, sequenceNumber: sequenceNumber, level: level, name: name, error: error, stackTrace: stackTrace, zone: zone);
    }
  }
}
const debug = _DebugLogger();
  
  class URLs{
    static const String INSTITUTIONS_URL = "https://mobilecloudservice.cloudapp.net/MobileServiceLib/MobileCloudService.svc/GetAllNeptunMobileUrls";
    static const String TRAININGS_URL = "/api/GetTrainings";
    static const String CALENDAR_URL = "/api/GetCalendarData";
    static const String PERIODTERMS_URL = "/api/GetPeriodTerms";
    static const String PERIODS_URL = "/api/GetPeriods";
    static const String GETCASHIN_URL = "/api/GetCashinData";
    static const String CURRICULUMS_URL = "/api/GetCurriculums";
    static const String MARKBOOK_URL = "/api/GetMarkbookData";
    static const String MESSAGES_URL = "/api/GetMessages";
    static const String MESSAGE_SET_READ = "/api/SetReadedMessage";
    static const String PETITIONS_COUNT_URL = "/api/RequestForm/GetNumberOfRequestForms";
    static const String PETITIONS_TEMPLATES_URL = "/api/RequestForm/GetStudentRequestFormTemplates";
    static const String PETITIONS_SUBMITTED_URL = "/api/RequestForm/GetSubmittedRequestForms";
    static const String PETITIONS_TEMPLATE_DETAILS_URL = "/api/RequestForm/GetStudentRequestFormTemplateDetails";
    static const String PETITIONS_GET_FORM_URL = "/api/RequestFormCore/GetStudentRequestForm";
    static const String PETITIONS_SAVE_PAGE_URL = "/api/RequestFormCore/SavePageAndStepNext";
    static const String PETITIONS_CURRENT_PAGE_URL = "/api/RequestFormCore/GetCurrentPage";
    static const String PETITIONS_GENERATE_PDF_URL = "/api/RequestFormCore/GenerateRequestFormPdf";
    static const String PETITIONS_SUBMIT_URL = "/api/RequestFormCore/Submit";
    static const String PETITIONS_STARTED_TEMPLATES_URL = "/api/RequestForm/GetStartedRequestFormTemplates";
    static const String PETITIONS_STARTED_DETAILS_URL = "/api/RequestForm/GetStartedRequestFormTemplateDetails";
    static const String PETITIONS_INVALIDATE_URL = "/api/RequestFormCore/Invalidate";
    static const String PERSONAL_DATA_GENERAL_URL = "/api/PersonalData/GetGeneralUserData";
    static const String PERSONAL_DATA_DOCUMENTS_URL = "/api/PersonalData/GetStudentPersonalDocuments";
    static const String PERSONAL_DATA_CARD_DETAILS_URL = "/api/PersonalData/GetStudentCardDetails";
    static const String PERSONAL_DATA_CONTACTS_URL = "/api/PersonalData/GetStudentPersonalDataContacts";
    static const String PERSONAL_DATA_BANK_ACCOUNT_URL = "/api/BankAccount/GetDefaultBankAccountNumber";
    static const String PERSONAL_DATA_GDPR_URL = "/api/PersonalData/GetStudentGdprStatements";
    static const String USER_PROFILE_AVATAR_URL = "/api/General/GetUserAvatar";
    static const String USER_PROFILE_SETTINGS_URL = "/api/UserProfile/GetUserProfileSettings";
    static const String USER_PROFILE_SAVE_SETTINGS_URL = "/api/UserProfile/SaveUserProfileSettings";
    static const String USER_PROFILE_FALLBACK_COLORS_URL = "/api/UserProfile/GetDefaultFallbackProfilePictureColorCodes";
    static const String USER_PROFILE_DEFAULT_AVATARS_URL = "/api/UserProfile/GetDefaultAvatars";
    static const String USER_PROFILE_IS_PASSWORD_MOD_ALLOWED_URL = "/api/UserProfile/IsPasswordModificationAllowed";
    static const String DOCUMENT_STORAGE_DASHBOARD_URL = "/api/DocumentContainer/GetDashboardData";
    static const String DOCUMENT_STORAGE_FOR_STUDENT_URL = "/api/DocumentContainer/GetDocumentsUploadedForStudent";
    static const String DOCUMENT_STORAGE_BY_STUDENT_URL = "/api/DocumentContainer/GetDocumentsUploadedByStudent";
    static const String DOCUMENT_STORAGE_TR_URL = "/api/DocumentContainer/GetTrDocuments";
    static const String DOCUMENT_STORAGE_DOWNLOAD_URL = "/api/DocumentContainer/DownloadDocumentationOrZip";
    static const String DASHBOARD_TASKS_COUNT_URL = "/api/Dashboard/GetNumberOfTasksByType";
    static const String DASHBOARD_TASKS_URL = "/api/Dashboard/GetTasks";
    static const String QUESTIONNAIRES_URL = "/api/Questionnaires/GetQuestionnaires";
    static const String QUESTIONNAIRES_FINISHED_URL = "/api/Questionnaires/GetFinishedQuestionnaires";
    static const String QUESTIONNAIRES_UNIPOLL_URL = "/api/Questionnaires/GetUnipollURLWithTokenForFill";
    static const String OFFERED_GRADES_LIST_URL = "/api/OfferedGrades/GetOfferedGrades";
    static const String OFFERED_GRADE_DETAILS_URL = "/api/OfferedGrades/GetOfferedGradeDetails";
    static const String OFFERED_GRADE_ACTION_URL = "/api/OfferedGrades/AcceptOrRejectOfferedGrade";
    static const String SUBJECT_DETAILS_URL = "/api/SubjectCourse/GetSubjectDetails";
    static const String SUBJECT_RESULTS_LIST_URL = "/api/SubjectCourse/GetSubjectResultsList";
    static const String PACK_URL_PREFIX = 'https://raw.githubusercontent.com/zoligamer/Jupiter/';
    /// Packs feed the UI directly, so only this repository is trusted.
    static bool isTrustedPackUrl(String url) => url.startsWith(PACK_URL_PREFIX);
  }
  
  class _APIRequest{
    static const Duration _defaultHttpTimeout = Duration(seconds: 18);
    static const Duration _authHttpTimeout = Duration(seconds: 15);
    static Completer<void>? _refreshCompleter;

    // POST-REQUEST for old API and modern login
    static Future<String> postRequest(Uri url, String requestBody,{String? bearerToken}) async{
      HttpOverrides.global = NeptunCerts.getCerts();

      final client = http.Client();
      final request = http.Request('POST', url);

      request.headers['Content-Type'] = 'application/json';
      if (bearerToken != null && bearerToken.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $bearerToken';
      }
      request.body = requestBody;

      try {
        final streamedResponse = await client.send(request).timeout(_defaultHttpTimeout);
        final response = await streamedResponse.stream.bytesToString().timeout(_defaultHttpTimeout);
        final String responseString = response.trim();
        if (responseString.startsWith('<!DOCTYPE html') || responseString.startsWith('<html')) {
          return '{"ErrorMessage": "Hibás URL vagy a Neptun szervere weboldalt küldött válaszként"}';
        }
        return response;
      } catch (error) {
        return conv.jsonEncode({"ErrorMessage": "Hálózati hiba vagy időtúllépés történt a kérés során."});
      } finally {
        client.close();
      }
    }

    static Future<http.Response> postRequestRaw(Uri url, String requestBody,{String? bearerToken, String? cookie}) async {
      HttpOverrides.global = NeptunCerts.getCerts();

      final client = http.Client();
      final request = http.Request('POST', url);

      request.headers['Content-Type'] = 'application/json';
      if (bearerToken != null && bearerToken.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $bearerToken';
      }
      if (cookie != null && cookie.isNotEmpty) {
        request.headers['Cookie'] = cookie;
      }
      request.body = requestBody;

      try {
        final streamedResponse = await client.send(request).timeout(_authHttpTimeout);
        final response = await http.Response.fromStream(streamedResponse).timeout(_authHttpTimeout);
        return response;
      } finally {
        client.close();
      }
    }

    static String? _extractSessionIdFromJwt(String jwt) {
      try {
        final parts = jwt.split('.');
        if (parts.length >= 2) {
          String normalized = parts[1];
          while (normalized.length % 4 != 0) {
            normalized += '=';
          }
          final decoded = conv.utf8.decode(conv.base64Url.decode(normalized));
          final map = conv.jsonDecode(decoded);
          if (map is Map && map['SessionId'] != null) {
            return map['SessionId'].toString();
          }
        }
      } catch (_) {}
      return null;
    }

    static final Map<String, String> _cookieJar = {};

    static void _initCookieJar() {
      final sticky = storage.DataCache.getStickyServerId();
      if (sticky != null && sticky.isNotEmpty) {
        _cookieJar['SERVERID'] = sticky;
      }
    }

    static void _extractAndSaveCookiesAndTokens(http.Response response, String username, int sessionGen) {
      if (!APISession.isCurrent(sessionGen)) return;
      final setCookie = response.headers['set-cookie'];
      if (setCookie == null || setCookie.isEmpty) return;

      // Extract device cookie: devicecookie-<BASE64_NEPTUN_CODE>=<VALUE>
      final deviceCookieRegExp = RegExp(r'devicecookie-[a-zA-Z0-9+/=]+=([^;,\s]+)');
      final deviceCookieMatch = deviceCookieRegExp.firstMatch(setCookie);
      if (deviceCookieMatch != null) {
        final cookieValue = deviceCookieMatch.group(1);
        if (cookieValue != null && cookieValue.isNotEmpty) {
          storage.DataCache.setDeviceCookie(username, cookieValue);
          final b64 = conv.base64.encode(conv.utf8.encode(username.toUpperCase()));
          _cookieJar['devicecookie-$b64'] = cookieValue;
        }
      }

      // Preserve all cookies (e.g. SERVERID, session cookies, etc.) into the persistent CookieJar
      final cookieHeaderRegex = RegExp(r'([a-zA-Z0-9_\-\.]+)=([^;,\s]+)');
      for (final match in cookieHeaderRegex.allMatches(setCookie)) {
        final key = match.group(1);
        final val = match.group(2);
        if (key != null && val != null) {
          final lk = key.toLowerCase();
          if (lk != 'expires' && lk != 'path' && lk != 'domain' && lk != 'samesite' && lk != 'max-age' && lk != 'secure' && lk != 'httponly') {
            _cookieJar[key] = val;
            if (key.toUpperCase() == 'SERVERID') {
              storage.DataCache.setStickyServerId(val);
            }
          }
        }
      }

      // Extract refresh token: <GUID_OR_NAME>=<JWT_REFRESH_TOKEN>
      final refreshTokenRegExp = RegExp(r'([0-9a-fA-F-]{36}|[a-zA-Z0-9_\-\.]+)=(eyJ[a-zA-Z0-9\-_\.]+)');
      final refreshTokenMatch = refreshTokenRegExp.firstMatch(setCookie);
      if (refreshTokenMatch != null) {
        final cookieName = refreshTokenMatch.group(1);
        final tokenValue = refreshTokenMatch.group(2);
        if (tokenValue != null && tokenValue.isNotEmpty) {
          storage.DataCache.setRefreshToken(tokenValue);
          if (cookieName != null && cookieName.isNotEmpty && !cookieName.startsWith('devicecookie')) {
            storage.DataCache.setSessionCookieName(cookieName);
            _cookieJar[cookieName] = tokenValue;
          }
        }
      }
    }

    static String _buildCookieHeader(String? username) {
      _initCookieJar();
      if (username != null && username.isNotEmpty) {
        final savedCookieVal = storage.DataCache.getDeviceCookieSync();
        if (savedCookieVal != null && savedCookieVal.isNotEmpty) {
          final b64 = conv.base64.encode(conv.utf8.encode(username.toUpperCase()));
          _cookieJar['devicecookie-$b64'] = savedCookieVal;
        }
      }
      final refreshToken = storage.DataCache.getRefreshToken();
      final sessionCookieName = storage.DataCache.getSessionCookieName() ?? (refreshToken != null ? _extractSessionIdFromJwt(refreshToken) : null);
      if (sessionCookieName != null && sessionCookieName.isNotEmpty && refreshToken != null && refreshToken.isNotEmpty) {
        _cookieJar[sessionCookieName] = refreshToken;
      }
      if (_cookieJar.isEmpty) return '';
      return _cookieJar.entries.map((e) => '${e.key}=${e.value}').join('; ');
    }

    static bool _isRefreshingToken = false;
    static int _reloginFailures = 0;

    /// Token refresh, then a password re-login (stops after 3 failures in a row).
    /// Serialized: concurrent callers wait for the running attempt.
    static Future<void> reauthenticate() async {
      final existingCompleter = _refreshCompleter;
      if (_isRefreshingToken && existingCompleter != null) {
        debug.log("Egy másik fül már frissít, várakozás (max 20 mp)...");
        try {
          await existingCompleter.future.timeout(const Duration(seconds: 20));
        } catch (_) {
          debug.log("Token frissítésre várakozás időtúllépés miatt megszakadt.");
        }
        return;
      }
      final completer = Completer<void>();
      _refreshCompleter = completer;
      _isRefreshingToken = true; // Bezárjuk a lakatot
      final sessionGen = APISession.generation;
      try {
        debug.log("Token lejárt! Automatikus újra-bejelentkezés indítása...");
        bool refreshSuccess = false;
        if (storage.DataCache.getIsModernApi()) {
          refreshSuccess = await tryTokenRefresh().timeout(const Duration(seconds: 18), onTimeout: () => false);
        }
        if (!refreshSuccess && _reloginFailures < 3 && APISession.isCurrent(sessionGen)) {
          final username = storage.DataCache.getUsername();
          final password = storage.DataCache.getPassword();
          final baseUrl = storage.DataCache.getInstituteUrl();
          if (username != null && password != null && baseUrl != null) {
            final result = await InstitutesRequest.validateLoginCredentialsUrl(baseUrl, username, password)
                .timeout(const Duration(seconds: 18), onTimeout: () => -1);
            if (result == 0) {
              debug.log("Érvénytelen jelszó vagy hitelesítési hiba a háttérben! Jelszó törlése és relog leállítása...");
              await storage.DataCache.setPassword(null);
              await storage.DataCache.setHasLogin(0);
              APISession.logout();
              _reloginFailures = 0;
              return;
            } else if (result == 1) {
              _reloginFailures = 0;
            } else if (result == 2) {
              // 2FA required — stop automatic background retries until user logs in interactively
              _reloginFailures = 3;
            } else {
              _reloginFailures++;
            }
          }
        }
      } finally {
        _isRefreshingToken = false; // Kinyitjuk a lakatot
        if (!completer.isCompleted) {
          completer.complete();
        }
        if (identical(_refreshCompleter, completer)) {
          _refreshCompleter = null;
        }
      }
    }

    static Future<bool> tryTokenRefresh() async {
      final sessionGen = APISession.generation;
      try {
        final refreshToken = storage.DataCache.getRefreshToken();
        if (refreshToken == null || refreshToken.isEmpty) {
          return false;
        }

        final baseUrl = storage.DataCache.getInstituteUrl();
        if (baseUrl == null || baseUrl.isEmpty) {
          return false;
        }

        final refreshUrl = Uri.parse("$baseUrl/api/Account/GetNewTokens");
        final accessToken = storage.DataCache.getAccessToken() ?? '';
        final username = storage.DataCache.getUsername();

        final cookieHeader = _buildCookieHeader(username);

        final response = await postRequestRaw(
          refreshUrl,
          "{}",
          bearerToken: accessToken.isNotEmpty ? accessToken : refreshToken,
          cookie: cookieHeader.isNotEmpty ? cookieHeader : null,
        );

        if (response.statusCode == 200) {
          final bodyJson = conv.jsonDecode(response.body);
          final String? newAccessToken = bodyJson["accessToken"] ?? bodyJson["data"]?["accessToken"];
          if (newAccessToken != null && newAccessToken.isNotEmpty && APISession.isCurrent(sessionGen)) {
            await storage.DataCache.setAccessToken(newAccessToken);
            if (username != null && username.isNotEmpty) {
              _extractAndSaveCookiesAndTokens(response, username, sessionGen);
            }
            return true;
          }
        }
      } catch (e) {
        debug.log("Error during token refresh: $e");
      }
      return false;
    }

    static Future<String> getSafeAccessToken() async {
      String token = storage.DataCache.getAccessToken() ?? '';
      if (token.isEmpty && storage.DataCache.getIsModernApi()) {
        final success = await tryTokenRefresh();
        if (success) {
          token = storage.DataCache.getAccessToken() ?? '';
        }
      }
      return token;
    }

    static Future<String> getRequest(Uri url, {required String bearerToken, bool isRetry = false, int transientRetry = 0}) async {
      final sessionGen = APISession.generation;
      HttpOverrides.global = NeptunCerts.getCerts();
      _initCookieJar();
      if (bearerToken.isEmpty && storage.DataCache.getIsModernApi()) {
        bearerToken = await getSafeAccessToken();
      }
      final client = http.Client();
      final request = http.Request('GET', url);
      if (bearerToken.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $bearerToken';
      }
      request.headers['Content-Type'] = 'application/json';
      request.headers['Accept'] = 'application/json, text/plain, */*';
      final username = storage.DataCache.getUsername();
      final cookieHeader = _buildCookieHeader(username);
      if (cookieHeader.isNotEmpty) {
        request.headers['Cookie'] = cookieHeader;
      }

      try {
        final streamedResponse = await client.send(request).timeout(_defaultHttpTimeout);
        final response = await http.Response.fromStream(streamedResponse).timeout(_defaultHttpTimeout);
        if (username != null && username.isNotEmpty) {
          _extractAndSaveCookiesAndTokens(response, username, sessionGen);
        }

        // Ha a token lejárt:
        if ((response.statusCode == 401 || response.body.contains('"statusCode": 401') || response.body.contains('Authorization has been denied')) && !isRetry) {
          await reauthenticate();
          if (!APISession.isCurrent(sessionGen)) return response.body;
          final newToken = storage.DataCache.getAccessToken();
          if (newToken == null || newToken.isEmpty) return response.body;
          return await getRequest(url, bearerToken: newToken, isRetry: true, transientRetry: transientRetry);
        }

        // Átmeneti 5xx szerverhiba esetén 1 gyors újrapróbálkozás
        if (response.statusCode >= 500 && response.statusCode <= 504 && transientRetry < 1) {
          await Future.delayed(const Duration(milliseconds: 500));
          if (!APISession.isCurrent(sessionGen)) return response.body;
          return await getRequest(url, bearerToken: bearerToken, isRetry: isRetry, transientRetry: transientRetry + 1);
        }

        final trimmed = response.body.trim();
        if (trimmed.startsWith('<!DOCTYPE html') || trimmed.startsWith('<html')) {
          return conv.jsonEncode({"ErrorMessage": "A Neptun szerver HTTP ${response.statusCode} hibalappal válaszolt."});
        }

        return response.body;
      } catch (e) {
        if ((e is TimeoutException || e is SocketException) && transientRetry < 1 && APISession.isCurrent(sessionGen)) {
          await Future.delayed(const Duration(milliseconds: 450));
          return await getRequest(url, bearerToken: bearerToken, isRetry: isRetry, transientRetry: transientRetry + 1);
        }
        return conv.jsonEncode({"ErrorMessage": e.toString()});
      } finally {
        client.close();
      }
    }

    /// Lapozható Modern Neptun végpontok teljes (limit nélküli) beolvasása.
    static Future<({List<Map<String, dynamic>> items, bool succeeded})> fetchAllPagedData(
      String baseUrlWithQuery, {
      required String bearerToken,
      String pageParamPrefix = 'sortAndPage',
      int pageSize = 50,
      String Function(Map<String, dynamic>)? itemKeyBuilder,
    }) async {
      final collected = <Map<String, dynamic>>[];
      final seenKeys = <String>{};
      bool anySuccess = false;
      int firstRow = 0;

      while (true) {
        final sep = baseUrlWithQuery.contains('?') ? '&' : '?';
        final lastRow = firstRow + pageSize;
        final pagedUrl = '$baseUrlWithQuery$sep$pageParamPrefix.firstRow=$firstRow&$pageParamPrefix.lastRow=$lastRow';
        try {
          final rawRes = await getRequest(Uri.parse(pagedUrl), bearerToken: bearerToken);
          final decoded = conv.jsonDecode(rawRes);
          if (decoded is! Map || !decoded.containsKey('data') || decoded['data'] is! List) {
            break;
          }
          anySuccess = true;
          final pageList = (decoded['data'] as List).whereType<Map>().toList();
          int newlyAdded = 0;

          for (final rawItem in pageList) {
            final item = Map<String, dynamic>.from(rawItem);
            String dedupeKey = '';
            if (itemKeyBuilder != null) {
              dedupeKey = itemKeyBuilder(item);
            } else {
              dedupeKey = (item['id'] ??
                      item['subjectId'] ??
                      item['indexLineId'] ??
                      item['courseId'] ??
                      item['subjectCode'] ??
                      item['code'] ??
                      '')
                  .toString()
                  .trim();
            }
            if (dedupeKey.isNotEmpty) {
              if (seenKeys.add(dedupeKey)) {
                collected.add(item);
                newlyAdded++;
              }
            } else {
              collected.add(item);
              newlyAdded++;
            }
          }

          // Neptun (firstRow..lastRow) inclusive tartománynál pageSize + 1 elemet küld ha van következő oldal.
          if (pageList.length <= pageSize || newlyAdded == 0) {
            break;
          }
          firstRow += pageSize;
        } catch (e) {
          debug.log('fetchAllPagedData error at firstRow=$firstRow: $e');
          break;
        }
      }

      return (items: collected, succeeded: anySuccess);
    }

    static Future<String> postRequestWithRetry(Uri url, String requestBody, {bool isRetry = false}) async {
      final sessionGen = APISession.generation;
      HttpOverrides.global = NeptunCerts.getCerts();
      final client = http.Client();
      final request = http.Request('POST', url);
      String bearerToken = storage.DataCache.getAccessToken() ?? '';
      if (bearerToken.isEmpty && storage.DataCache.getIsModernApi()) {
        bearerToken = await getSafeAccessToken();
      }
      if (bearerToken.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $bearerToken';
      }
      request.headers['Content-Type'] = 'application/json';
      request.headers['Accept'] = 'application/json, text/plain, */*';
      final username = storage.DataCache.getUsername();
      final cookieHeader = _buildCookieHeader(username);
      if (cookieHeader.isNotEmpty) {
        request.headers['Cookie'] = cookieHeader;
      }
      request.body = requestBody;

      try {
        final streamedResponse = await client.send(request).timeout(_defaultHttpTimeout);
        final response = await http.Response.fromStream(streamedResponse).timeout(_defaultHttpTimeout);
        if (username != null && username.isNotEmpty) {
          _extractAndSaveCookiesAndTokens(response, username, sessionGen);
        }

        if ((response.statusCode == 401 || response.body.contains('"statusCode": 401') || response.body.contains('Authorization has been denied')) && !isRetry) {
          await reauthenticate();
          if (!APISession.isCurrent(sessionGen)) return response.body;
          return await postRequestWithRetry(url, requestBody, isRetry: true);
        }

        return response.body;
      } catch (e) {
        return conv.jsonEncode({"ErrorMessage": e.toString()});
      } finally {
        client.close();
      }
    }

    static Future<http.Response> postRequestRawWithRetry(Uri url, String requestBody, {bool isRetry = false}) async {
      final sessionGen = APISession.generation;
      HttpOverrides.global = NeptunCerts.getCerts();
      final client = http.Client();
      final request = http.Request('POST', url);
      String bearerToken = storage.DataCache.getAccessToken() ?? '';
      if (bearerToken.isEmpty && storage.DataCache.getIsModernApi()) {
        bearerToken = await getSafeAccessToken();
      }
      if (bearerToken.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $bearerToken';
      }
      request.headers['Content-Type'] = 'application/json';
      request.headers['Accept'] = 'application/json, text/plain, */*';
      final username = storage.DataCache.getUsername();
      final cookieHeader = _buildCookieHeader(username);
      if (cookieHeader.isNotEmpty) {
        request.headers['Cookie'] = cookieHeader;
      }
      request.body = requestBody;

      try {
        final streamedResponse = await client.send(request).timeout(_defaultHttpTimeout);
        final response = await http.Response.fromStream(streamedResponse).timeout(_defaultHttpTimeout);
        if (username != null && username.isNotEmpty) {
          _extractAndSaveCookiesAndTokens(response, username, sessionGen);
        }

        if ((response.statusCode == 401 || response.body.contains('"statusCode": 401') || response.body.contains('Authorization has been denied')) && !isRetry) {
          await reauthenticate();
          if (!APISession.isCurrent(sessionGen)) return response;
          return await postRequestRawWithRetry(url, requestBody, isRetry: true);
        }

        return response;
      } finally {
        client.close();
      }
    }

    static String getGenericPostData(String username, String password){
      return conv.jsonEncode({"UserLogin": username, "Password": password});
    }
  }

  class TermsRequest{
    static List<Term> sortTerms(List<Term> termList) {
      termList.sort((a, b) {
        final reg = RegExp(r'(\d{4})/(?:\d{2}|\d{4})/(\d)');
        final matchA = reg.firstMatch(a.termName);
        final matchB = reg.firstMatch(b.termName);
        if (matchA != null && matchB != null) {
          int yearA = int.tryParse(matchA.group(1) ?? '0') ?? 0;
          int semA = int.tryParse(matchA.group(2) ?? '0') ?? 0;
          int yearB = int.tryParse(matchB.group(1) ?? '0') ?? 0;
          int semB = int.tryParse(matchB.group(2) ?? '0') ?? 0;
          if (yearA != yearB) return yearA.compareTo(yearB);
          return semA.compareTo(semB);
        }
        return a.termName.compareTo(b.termName);
      });
      return termList;
    }

    static Future<List<Term>> getTerms({bool forceRefresh = false}) async {
      if (storage.DataCache.getIsDemoAccount() ?? false) {
        return [Term('70876', 'DEMO Félév (2025/26/1)'), Term('70877', 'DEMO Félév (2025/26/2)')];
      }
      if (!forceRefresh) {
        final cachedRaw = storage.DataCache.getCachedTermsRaw();
        if (cachedRaw.isNotEmpty) {
          try {
            final list = cachedRaw.map((s) => Term.deserialize(s)).toList();
            if (list.isNotEmpty) {
              return sortTerms(list);
            }
          } catch (_) {}
        }
      }

      List<Term> terms = [];
      if (storage.DataCache.getIsModernApi()) {
        try {
          final token = storage.DataCache.getAccessToken();
          String baseUrl = storage.DataCache.getInstituteUrl() ?? '';
          
          // 1. Elsődlegesen: TakenSubjects/Terms (ez tartalmazza a valós felvett tantárgyi féléveket)
          try {
            final termsUrl = Uri.parse("$baseUrl/api/TakenSubjects/Terms");
            final termsResponse = await _APIRequest.getRequest(termsUrl, bearerToken: token ?? "");
            final termsDecoded = conv.json.decode(termsResponse);
            if (termsDecoded['data'] != null && termsDecoded['data'] is List) {
              for (var item in termsDecoded['data']) {
                final val = item['value']?.toString() ?? '';
                final text = item['text']?.toString() ?? item['termName']?.toString() ?? val;
                if (val.isNotEmpty && !text.toLowerCase().contains('0. félév')) {
                  terms.add(Term(val, text));
                }
              }
            }
          } catch (_) {}

          // 2. Ha üres, RegisteredCourses/GetTerms
          if (terms.isEmpty) {
            try {
              final rTermsUrl = Uri.parse("$baseUrl/api/RegisteredCourses/GetTerms");
              final rTermsResponse = await _APIRequest.getRequest(rTermsUrl, bearerToken: token ?? "");
              final rTermsDecoded = conv.json.decode(rTermsResponse);
              if (rTermsDecoded['data'] != null && rTermsDecoded['data'] is List) {
                for (var item in rTermsDecoded['data']) {
                  final val = item['value']?.toString() ?? '';
                  final text = item['text']?.toString() ?? item['termName']?.toString() ?? val;
                  if (val.isNotEmpty && !text.toLowerCase().contains('0. félév')) {
                    terms.add(Term(val, text));
                  }
                }
              }
            } catch (_) {}
          }

          // 3. Ha még mindig üres, Periods/GetTerms
          if (terms.isEmpty) {
            try {
              final pTermsUrl = Uri.parse("$baseUrl/api/Periods/GetTerms");
              final pTermsResponse = await _APIRequest.getRequest(pTermsUrl, bearerToken: token ?? "");
              final pTermsDecoded = conv.json.decode(pTermsResponse);
              if (pTermsDecoded['data'] != null && pTermsDecoded['data'] is List) {
                for (var item in pTermsDecoded['data']) {
                  final val = item['value']?.toString() ?? '';
                  final text = item['text']?.toString() ?? item['termName']?.toString() ?? val;
                  if (val.isNotEmpty && !text.toLowerCase().contains('0. félév')) {
                    terms.add(Term(val, text));
                  }
                }
              }
            } catch (_) {}
          }
        } catch (e) {
          debug.log("Hiba a modern félévek lekérésekor: $e");
        }
      } else {
        try {
          final username = storage.DataCache.getUsername();
          final password = storage.DataCache.getPassword();
          final url = Uri.parse(storage.DataCache.getInstituteUrl()! + URLs.PERIODTERMS_URL);
          final request = await _APIRequest.postRequest(url, _APIRequest.getGenericPostData(username!, password!));

          final decoded = conv.json.decode(request);
          if (decoded['PeriodTermsList'] != null && decoded['PeriodTermsList'] is List) {
            List<dynamic> termList = decoded['PeriodTermsList'];
            for (var term in termList){
              final map = term as Map<String, dynamic>;
              terms.add(Term(map['Id'], map['TermName'] ?? ''));
            }
          }
        } catch (e) {
          debug.log("Hiba a régi félévek lekérésekor: $e");
        }
      }

      if (terms.isNotEmpty) {
        terms = sortTerms(terms);
        await storage.DataCache.setCachedTermsRaw(terms.map((t) => t.serialize()).toList());
        final currentSelected = storage.DataCache.getSelectedTermId();
        final currentSelectedName = storage.DataCache.getSelectedTermName();

        Term? matchedTerm;
        if (currentSelected != null && terms.any((t) => t.id == currentSelected)) {
          matchedTerm = terms.firstWhere((t) => t.id == currentSelected);
        } else if (currentSelectedName != null && terms.any((t) => t.termName == currentSelectedName)) {
          matchedTerm = terms.firstWhere((t) => t.termName == currentSelectedName);
        } else {
          matchedTerm = terms.last;
        }

        await storage.DataCache.setSelectedTermId(matchedTerm.id);
        await storage.DataCache.setSelectedTermName(matchedTerm.termName);
      }
      return terms;
    }
  }
  
  class InstitutesRequest{
    static List<dynamic>? _inMemoryInstitutes;

    static Future<List<dynamic>?> fetchInstitudesJSON() async {
      // 1. Memóriából azonnal (0 ms)
      if (_inMemoryInstitutes != null && _inMemoryInstitutes!.isNotEmpty) {
        unawaited(_fetchFromGitHubAndCache());
        return _inMemoryInstitutes;
      }

      // 2. Mentett SharedPreferences cache-ből azonnal (0 ms)
      try {
        final cached = await storage.getString('CACHED_INSTITUTES_JSON');
        if (cached != null && cached.isNotEmpty) {
          final Map<String, dynamic> jsonMap = conv.json.decode(cached);
          _inMemoryInstitutes = jsonMap["Institutes"];
          unawaited(_fetchFromGitHubAndCache());
          return _inMemoryInstitutes;
        }
      } catch (_) {}

      // 3. Beépített assets/universityNameUrlPairs.json fájlból azonnal (offline fallback, azonnali indulás!)
      try {
        final assetString = await rootBundle.loadString('assets/universityNameUrlPairs.json');
        final Map<String, dynamic> jsonMap = conv.json.decode(assetString);
        _inMemoryInstitutes = jsonMap["Institutes"];
        unawaited(_fetchFromGitHubAndCache());
        return _inMemoryInstitutes;
      } catch (_) {}

      // 4. Végső fallback: GitHub letöltés 4 másodperces timeouttal
      return await _fetchFromGitHubAndCache();
    }

    static Future<List<dynamic>?> _fetchFromGitHubAndCache() async {
      try {
        final url = Uri.parse('https://raw.githubusercontent.com/zoligamer/Jupiter/refs/heads/main/universityNameUrlPairs.json');
        final response = await http.get(url).timeout(const Duration(seconds: 4));
        if (response.statusCode == 200) {
          final Map<String, dynamic> jsonMap = conv.json.decode(response.body);
          final institutes = jsonMap["Institutes"];
          if (institutes is List && institutes.isNotEmpty) {
            bool allValid = institutes.every((item) {
              if (item is! Map) return false;
              final name = item['Name']?.toString().trim() ?? '';
              final url = item['Url']?.toString().trim() ?? '';
              return name.isNotEmpty && url.isNotEmpty;
            });
            if (allValid) {
              _inMemoryInstitutes = institutes;
              await storage.saveString('CACHED_INSTITUTES_JSON', response.body);
              return institutes;
            }
          }
        }
      } catch (_) {}
      return _inMemoryInstitutes;
    }

    static Future<List<dynamic>?> getRawJsonWithNameUrlPairs() async {
      return await fetchInstitudesJSON();
    }
  
    static List<Institute> getDataFromInstitudesJSON(List<dynamic> jsonMap){
      var newList = <Institute>[].toList();
      for (var item in jsonMap){
        if (item is! Map<String, dynamic>) continue;
        String name = (item['Name'] ?? '').toString().trim();
        String rawUrl = (item['Url'] ?? "NULL").toString().trim();
        if (rawUrl != "NULL" && name != "DEMO" && name.isNotEmpty) {
          String normalizedUrl = normalizeLoginUrl(rawUrl);
          final uri = Uri.tryParse(normalizedUrl);
          if (uri != null && uri.scheme == 'https' && uri.hasAuthority && uri.host.isNotEmpty) {
            newList.add(Institute(name, normalizedUrl));
          }
        }
      }
      return newList;
    }
    static Future<int> validateLoginCredentials(Institute institute, String username, String password) async{
      return validateLoginCredentialsUrl(institute.URL, username, password);
    }
    //
// --- 2FA
    /// Forces https and strips a trailing slash.
    static String normalizeLoginUrl(String rawUrl) {
      String url = rawUrl.trim();
      if (!url.toLowerCase().startsWith('http://') && !url.toLowerCase().startsWith('https://')) {
        url = 'https://$url';
      } else if (url.toLowerCase().startsWith('http://')) {
        url = 'https://${url.substring(7)}';
      }
      if (url.endsWith('/')) url = url.substring(0, url.length - 1);
      return url;
    }

    static Future<int> validateLoginCredentialsUrl(String rawUrl, String username, String password) async {
      if(username.trim().toUpperCase() == 'DEMO' && password.trim().toUpperCase() == 'DEMO'){
        await storage.DataCache.setIsDemoAccount(1);
        return 1;
      }

      APISession.clear();
      final sessionGen = APISession.generation;
      String url = normalizeLoginUrl(rawUrl);
      bool containsAspx = url.toLowerCase().contains('.aspx');

      String baseUrl = url.replaceAll(RegExp(r'/login(\.aspx)?$', caseSensitive: false), '');
      baseUrl = baseUrl.replaceAll(RegExp(r'/MobileService\.svc$', caseSensitive: false), '');

      // Path normalization for specific institutions is handled by the modern API detection below.

      if (containsAspx) {
        // Try old login first, but fallback to modern login if old login fails (e.g. universities like Semmelweis that use .aspx URLs but require modern API / 2FA)
        bool oldSuccess = await _tryOldLogin(baseUrl, username, password);
        if (oldSuccess) {
          return 1;
        }
        if (!APISession.isCurrent(sessionGen)) return 0;
        return await _tryModernLogin(baseUrl, username, password);
      } else {
        // Try modern login first, but fallback to old login if modern login fails
        int modernResult = await _tryModernLogin(baseUrl, username, password);
        if (modernResult != 0) {
          return modernResult;
        }
        if (!APISession.isCurrent(sessionGen)) return 0;
        bool oldSuccess = await _tryOldLogin(baseUrl, username, password);
        return oldSuccess ? 1 : 0;
      }
    }

    static Future<int> _tryModernLogin(String baseUrl, String username, String password) async {
      final sessionGen = APISession.generation;
      final modernApiUrl = Uri.parse("$baseUrl/api/Account/Authenticate");
      final body = conv.jsonEncode({
        "userName": username, "password": password,
        "captcha": "", "captchaIdentifier": "", "token": "", "LCID": 1038
      });

      // 1. Try with saved device cookie if exists
      final savedCookieVal = await storage.DataCache.getDeviceCookie(username);
      if (savedCookieVal != null && savedCookieVal.isNotEmpty) {
        try {
          final b64 = conv.base64.encode(conv.utf8.encode(username.toUpperCase()));
          final cookieHeader = 'devicecookie-$b64=$savedCookieVal';
          final responseRaw = await _APIRequest.postRequestRaw(modernApiUrl, body, cookie: cookieHeader);
          if (!APISession.isCurrent(sessionGen)) return 0;

          if (responseRaw.statusCode == 200 || responseRaw.statusCode == 202) {
            final response = conv.jsonDecode(responseRaw.body);
            _APIRequest._extractAndSaveCookiesAndTokens(responseRaw, username, sessionGen);

            final is2fa = response["data"] != null && (response["data"]["isTwoFactorRequired"] == true || response["data"]["requiresTwoFactor"] == true);
            if (is2fa) {
              await storage.DataCache.setInstituteUrl(baseUrl);
              return 2; // 2FA required
            }

            if (response["data"] != null && response["data"]["accessToken"] != null) {
              await storage.DataCache.setAccessToken(response["data"]["accessToken"]);
              await storage.DataCache.setIsModernApi(true);
              await storage.DataCache.setInstituteUrl(baseUrl);
              return 1; // Success
            }
          }
        } catch (_) { }
        // If cookie-based login failed or was rejected, clear the stale cookie and fallback to clean login
        await storage.DataCache.setDeviceCookie(username, null);
      }

      // 2. Clean login attempt without cookies (first-time login or cookie invalidation)
      if (!APISession.isCurrent(sessionGen)) return 0;
      try {
        final responseRaw = await _APIRequest.postRequestRaw(modernApiUrl, body);
        if (!APISession.isCurrent(sessionGen)) return 0;
        final response = conv.jsonDecode(responseRaw.body);

        _APIRequest._extractAndSaveCookiesAndTokens(responseRaw, username, sessionGen);

        final is2fa = response["data"] != null && (response["data"]["isTwoFactorRequired"] == true || response["data"]["requiresTwoFactor"] == true);
        if (is2fa) {
          await storage.DataCache.setInstituteUrl(baseUrl);
          return 2; // 2FA required
        }

        if (response["data"] != null && response["data"]["accessToken"] != null) {
          await storage.DataCache.setAccessToken(response["data"]["accessToken"]);
          await storage.DataCache.setIsModernApi(true);
          await storage.DataCache.setInstituteUrl(baseUrl);
          return 1; // Success
        }
      } catch (e) { }

      return 0; // Failure
    }


    static Future<bool> submitTwoFactorCode(String username, String password, String code) async {
      final sessionGen = APISession.generation;
      try {
        String baseUrl = storage.DataCache.getInstituteUrl() ?? '';

        final url = Uri.parse("$baseUrl/api/Account/Authenticate");
        final body = conv.jsonEncode({
          "userName": username,
          "password": password,
          "captcha":"",
          "captchaIdentifier":"",
          "token": code,
          "LCID":1038
        });

        // Load device cookie and sticky session cookies if they exist
        final cookieHeader = _APIRequest._buildCookieHeader(username);
        final responseRaw = await _APIRequest.postRequestRaw(url, body, cookie: cookieHeader.isNotEmpty ? cookieHeader : null);
        if (!APISession.isCurrent(sessionGen)) return false;
        final response = conv.jsonDecode(responseRaw.body);

        // Extract and save cookies/tokens
        _APIRequest._extractAndSaveCookiesAndTokens(responseRaw, username, sessionGen);

        if (response["data"] != null && response["data"]["accessToken"] != null) {
          await storage.DataCache.setAccessToken(response["data"]["accessToken"]);
          await storage.DataCache.setIsModernApi(true);
          await storage.DataCache.setInstituteUrl(baseUrl);
          return true;
        }
      } catch (e) { }
      return false;
    }
    static Future<bool> _tryOldLogin(String baseUrl, String username, String password) async {
      final sessionGen = APISession.generation;
      try {
        final oldApiUrl = Uri.parse("$baseUrl/MobileService.svc${URLs.TRAININGS_URL}");
        final request = await _APIRequest.postRequest(
            oldApiUrl,
            _APIRequest.getGenericPostData(username, password)
        );
        if (!APISession.isCurrent(sessionGen)) return false;

        if (request.trim().startsWith('{')) {
          final decodedResponse = conv.json.decode(request);
          if (decodedResponse["ErrorMessage"] == null) {
            await storage.DataCache.setIsModernApi(false);
            await storage.DataCache.setInstituteUrl("$baseUrl/MobileService.svc");
            return true;
          }
        }
      } catch (e) { }
      return false;
    }

    static Future<StudentTrainingInfo?> getStudentGeneralTrainingData() async {
      final isModern = storage.DataCache.getIsModernApi();
      final baseUrl = storage.DataCache.getInstituteUrl() ?? '';
      if (baseUrl.isEmpty) return null;

      if (isModern) {
        try {
          final token = storage.DataCache.getAccessToken() ?? '';
          if (token.isEmpty) return null;

          // 1. Elsődleges: GetGeneralTrainingData a Burp log alapján
          final candidates = <String>[
            "$baseUrl/api/RegistrySheet/GetGeneralTrainingData",
          ];
          if (!baseUrl.contains('/ujhallgato')) {
            final baseRoot = baseUrl.replaceAll(RegExp(r'/hallgato.*$', caseSensitive: false), '');
            candidates.add("$baseRoot/ujhallgato/api/RegistrySheet/GetGeneralTrainingData");
          }

          for (final uriStr in candidates) {
            try {
              final raw = await _APIRequest.getRequest(Uri.parse(uriStr), bearerToken: token);
              if (raw.isNotEmpty && !raw.contains('ErrorMessage') && raw.contains('"data"')) {
                final decoded = conv.json.decode(raw);
                final data = decoded['data'];
                if (data is Map<String, dynamic>) {
                  final desc = (data['description'] ?? '').toString();
                  final code = (data['trainingCode'] ?? '').toString();
                  final name = (data['trainingName'] ?? '').toString();
                  final id = (data['trainingId'] ?? '').toString();
                  if (desc.isNotEmpty || code.isNotEmpty || name.isNotEmpty) {
                    return StudentTrainingInfo(
                      description: desc,
                      trainingCode: code,
                      trainingName: name,
                      trainingId: id,
                    );
                  }
                }
              }
            } catch (_) {}
          }

          // 2. Másodlagos: GetCurrentProfessions a Burp log alapján
          try {
            final profUrl = Uri.parse("$baseUrl/api/RegistrySheet/GetCurrentProfessions");
            final profRaw = await _APIRequest.getRequest(profUrl, bearerToken: token);
            if (profRaw.isNotEmpty && !profRaw.contains('ErrorMessage')) {
              final profDecoded = conv.json.decode(profRaw);
              if (profDecoded['data'] is List && (profDecoded['data'] as List).isNotEmpty) {
                final item = (profDecoded['data'] as List).first as Map<String, dynamic>;
                return StudentTrainingInfo(
                  description: (item['description'] ?? item['studyName'] ?? '').toString(),
                  trainingCode: (item['studyCode'] ?? item['studyShortName'] ?? '').toString(),
                  trainingName: (item['studyName'] ?? '').toString(),
                  trainingId: (item['studyId'] ?? '').toString(),
                );
              }
            }
          } catch (_) {}

          // 3. Harmadlagos: MyTrainings
          try {
            final mtUrl = Uri.parse("$baseUrl/api/ContextUserProfile/MyTrainings");
            final mtRaw = await _APIRequest.getRequest(mtUrl, bearerToken: token);
            if (mtRaw.isNotEmpty && !mtRaw.contains('ErrorMessage')) {
              final mtDecoded = conv.json.decode(mtRaw);
              if (mtDecoded['data'] is List && (mtDecoded['data'] as List).isNotEmpty) {
                final item = (mtDecoded['data'] as List).first as Map<String, dynamic>;
                return StudentTrainingInfo(
                  description: (item['trainingFaculty'] ?? item['facultyName'] ?? item['description'] ?? '').toString(),
                  trainingCode: (item['trainingCode'] ?? '').toString(),
                  trainingName: (item['trainingName'] ?? '').toString(),
                  trainingId: (item['studentTrainingId'] ?? '').toString(),
                );
              }
            }
          } catch (_) {}
        } catch (_) {}
      } else {
        // Hagyományos (régi) Neptun API
        try {
          final username = storage.DataCache.getUsername();
          final password = storage.DataCache.getPassword();
          if (username != null && password != null) {
            final oldApiUrl = Uri.parse(baseUrl + (baseUrl.endsWith("/MobileService.svc") ? "" : "/MobileService.svc") + URLs.TRAININGS_URL);
            final request = await _APIRequest.postRequest(
                oldApiUrl,
                _APIRequest.getGenericPostData(username, password)
            );
            if (request.trim().startsWith('{')) {
              final decodedResponse = conv.json.decode(request);
              if (decodedResponse["Trainings"] is List && (decodedResponse["Trainings"] as List).isNotEmpty) {
                final item = (decodedResponse["Trainings"] as List).first as Map<String, dynamic>;
                return StudentTrainingInfo(
                  description: (item['Faculty'] ?? item['FacultyName'] ?? item['Description'] ?? '').toString(),
                  trainingCode: (item['TrainingCode'] ?? item['Code'] ?? '').toString(),
                  trainingName: (item['TrainingName'] ?? item['Name'] ?? '').toString(),
                  trainingId: (item['Id'] ?? '').toString(),
                );
              }
            }
          }
        } catch (_) {}
      }
      return null;
    }

    static Future<int?> getFirstStudyweek({String? termId}) async{
      final periods = await PeriodsRequest.getPeriods(termId: termId);
      if(storage.DataCache.getIsDemoAccount()!){
        return DateTime(2024, 9, 1).millisecondsSinceEpoch;
      }
      final now = DateTime.now().millisecondsSinceEpoch;
      if(periods == null || periods.isEmpty){
        return null;
      }
  
      PeriodEntry? period;
      int neededExtraWeeks = 0;
      for (var item in periods){
        final name = item.name.toLowerCase();
        if(name.contains('végleges tárgyjelentkezés') || name.contains('szorgalmi időszak') || name.contains('oktatási időszak')){
          if(item.startEpoch <= now || period == null || (item.startEpoch <= now && item.startEpoch > period.startEpoch)){
            period = item;
            neededExtraWeeks = 0;
          }
        }
      }
      if(period == null){
        for (var item in periods){
          final name = item.name.toLowerCase();
          if(name.contains('bejelentkezési időszak') || name.contains('regisztrációs időszak')){
            if(item.startEpoch <= now || period == null || (item.startEpoch <= now && item.startEpoch > period.startEpoch)){
              period = item;
              neededExtraWeeks = 1;
            }
          }
        }
        period ??= periods.first;
      }
  
      final date = DateTime.fromMillisecondsSinceEpoch(period.startEpoch);
      int difference = date.weekday - DateTime.monday;
      final roundedDate = DateTime(date.year, date.month, date.day).subtract(Duration(days: difference)).add(Duration(days: 7 * neededExtraWeeks));

      return roundedDate.millisecondsSinceEpoch;
    }
  }

class CalendarRequest {
  static List<String>? _cachedTrainingIds;

  static Future<List<String>> getStudentTrainingIds({bool forceRefresh = false}) async {
    final sessionGen = APISession.generation;
    if (forceRefresh) {
      _cachedTrainingIds = null;
    }
    if (_cachedTrainingIds != null && _cachedTrainingIds!.isNotEmpty) return _cachedTrainingIds!;
    if (!(storage.DataCache.getIsModernApi())) return [];

    final storedId = storage.DataCache.getStudentTrainingId();
    if (!forceRefresh && storedId != null && storedId.isNotEmpty) {
      _cachedTrainingIds = [storedId];
      return _cachedTrainingIds!;
    }

    try {
      final token = storage.DataCache.getAccessToken();
      if (token == null || token.isEmpty) return [];
      String baseUrl = storage.DataCache.getInstituteUrl() ?? '';

      // Tier 1: /api/Calendar/GetStudentTrainings
      try {
        final url = Uri.parse("$baseUrl/api/Calendar/GetStudentTrainings");
        final responseRaw = await _APIRequest.getRequest(url, bearerToken: token);
        final decoded = conv.json.decode(responseRaw);

        List<String> ids = [];
        if (decoded['data'] != null && decoded['data'] is List) {
          for (var training in decoded['data']) {
            final tid = training['studentTrainingId']?.toString();
            if (tid != null && tid.isNotEmpty && !ids.contains(tid)) {
              if (training['actualStudentTraining'] == true) {
                ids.insert(0, tid);
              } else {
                ids.add(tid);
              }
            }
          }
        }
        if (ids.isNotEmpty) {
          if (!APISession.isCurrent(sessionGen)) return [];
          _cachedTrainingIds = ids;
          await storage.DataCache.setStudentTrainingId(ids.first);
          return ids;
        }
      } catch (e) {
        debug.log("Hiba a GetStudentTrainings lekérésekor: $e");
      }

      // Tier 2: /api/UserInfo
      try {
        final uInfoUrl = Uri.parse("$baseUrl/api/UserInfo");
        final uInfoRaw = await _APIRequest.getRequest(uInfoUrl, bearerToken: token);
        final uInfoDecoded = conv.json.decode(uInfoRaw);
        if (uInfoDecoded['data'] != null) {
          final tid = uInfoDecoded['data']['studentTrainingId']?.toString();
          if (tid != null && tid.isNotEmpty) {
            if (!APISession.isCurrent(sessionGen)) return [];
            _cachedTrainingIds = [tid];
            await storage.DataCache.setStudentTrainingId(tid);
            return [tid];
          }
        }
      } catch (e) {
        debug.log("Hiba a UserInfo lekérésekor: $e");
      }

      // Tier 3: /api/ContextUserProfile/MyTrainings
      try {
        final myTrainingsUrl = Uri.parse("$baseUrl/api/ContextUserProfile/MyTrainings");
        final myTrainingsRaw = await _APIRequest.getRequest(myTrainingsUrl, bearerToken: token);
        final myTrainingsDecoded = conv.json.decode(myTrainingsRaw);
        List<String> ids = [];
        if (myTrainingsDecoded['data'] != null && myTrainingsDecoded['data'] is List) {
          for (var training in myTrainingsDecoded['data']) {
            final tid = training['studentTrainingId']?.toString();
            if (tid != null && tid.isNotEmpty && !ids.contains(tid)) {
              ids.add(tid);
            }
          }
        }
        if (ids.isNotEmpty) {
          if (!APISession.isCurrent(sessionGen)) return [];
          _cachedTrainingIds = ids;
          await storage.DataCache.setStudentTrainingId(ids.first);
          return ids;
        }
      } catch (e) {
        debug.log("Hiba a MyTrainings lekérésekor: $e");
      }

    } catch (e) {
      debug.log("Hiba a student trainings lekérésekor: $e");
    }

    if (storedId != null && storedId.isNotEmpty) {
      return [storedId];
    }
    return [];
  }

  static Future<String?> getStudentTrainingId({bool forceRefresh = false}) async {
    final ids = await getStudentTrainingIds(forceRefresh: forceRefresh);
    return ids.isNotEmpty ? ids.first : null;
  }

  static List<CalendarEntry> getCalendarEntriesFromJSON(String jsonString) {
    if (jsonString == '{}' || jsonString.isEmpty) return [];
    try {
      final decoded = conv.json.decode(jsonString);
      List<CalendarEntry> list = [];
      if (storage.DataCache.getIsModernApi()) {
        if (decoded is Map && decoded['calendarData'] != null && decoded['calendarData'] is List) {
          for (var item in decoded['calendarData']) {
            if (item is! Map) continue;
            int startMs = item['start_ms'] is int ? item['start_ms'] : int.tryParse(item['start_ms']?.toString() ?? '0') ?? 0;
            int endMs = item['end_ms'] is int ? item['end_ms'] : int.tryParse(item['end_ms']?.toString() ?? '0') ?? 0;
            int eventType = item['type'] is int ? item['type'] : int.tryParse(item['type']?.toString() ?? '0') ?? 0;

            list.add(CalendarEntry.fromModern(
              startEpoch: startMs,
              endEpoch: endMs,
              location: item['location']?.toString() ?? "Nincs megadva",
              title: item['title']?.toString() ?? "Nincs cím",
              eventType: eventType,
              subjectCode: item['subjectCode']?.toString() ?? '-',
              courseType: item['courseType']?.toString(),
              teacher: item['teacher']?.toString() ?? 'Nincs megadva',
              classInstanceId: item['classInstanceId']?.toString(),
              taskId: item['taskId']?.toString(),
            ));
          }
        }
        return list;
      }

      if (decoded['calendarData'] != null && decoded['calendarData'] is List) {
        for (var item in decoded['calendarData']) {
          String rawStart = item['start']?.toString().replaceAll(RegExp(r'[^0-9]'), '') ?? '';
          String rawEnd = item['end']?.toString().replaceAll(RegExp(r'[^0-9]'), '') ?? '';

          list.add(CalendarEntry(
            rawStart.isEmpty ? '0' : rawStart,
            rawEnd.isEmpty ? '0' : rawEnd,
            item['location'] ?? "Nincs megadva",
            item['title'] ?? "Nincs cím",
            item['type'] == 1,
          ));
        }
      }
      return list;
    } catch (e) {
      debug.log("Hiba a naptár JSON feldolgozásakor: $e");
      return [];
    }
  }

  static Future<String> makeCalendarRequest(String calendarJson) async {
    if (storage.DataCache.getIsDemoAccount()! || storage.DataCache.getHasICSFile()!) {
      return '{}';
    }

    if (storage.DataCache.getIsModernApi()) {
      try {
        final oldPayload = conv.json.decode(calendarJson);
        final startDateRaw = (oldPayload['startDate'] ?? oldPayload['StartDate']).toString();

        final numRegex = RegExp(r'\d+');
        final startEpoch = int.parse(numRegex.firstMatch(startDateRaw)!.group(0)!);

        final startDate = DateTime.fromMillisecondsSinceEpoch(startEpoch);
        final sunday = startDate.add(const Duration(days: 6));

        final startIso = "${startDate.year.toString().padLeft(4, '0')}-${startDate.month.toString().padLeft(2, '0')}-${startDate.day.toString().padLeft(2, '0')}T00:00:00.000";
        final endIso = "${sunday.year.toString().padLeft(4, '0')}-${sunday.month.toString().padLeft(2, '0')}-${sunday.day.toString().padLeft(2, '0')}T23:59:59.999";

        String baseUrl = storage.DataCache.getInstituteUrl() ?? '';
        String responseRaw = "";
        bool needsReAuth = false;

        bool dispClasses = storage.DataCache.getDisplayClasses() ?? true;
        bool dispExams = storage.DataCache.getDisplayExams() ?? true;
        bool dispPeriods = storage.DataCache.getDisplayPeriods() ?? true;

        List<String> trainingIds = await getStudentTrainingIds(forceRefresh: false);
        final token = storage.DataCache.getAccessToken();

        if (token != null && token.isNotEmpty) {
          final baseUri = Uri.parse(baseUrl);
          final cleanBasePath = baseUri.path.endsWith('/') ? baseUri.path.substring(0, baseUri.path.length - 1) : baseUri.path;
          final calendarPath = '$cleanBasePath/api/Calendar/GetCalendarEvents'.replaceAll('//', '/');

          Map<String, String> queryParams = {
            'startDate': startIso,
            'endDate': endIso,
            'isClassesVisible': dispClasses.toString(),
            'isExamsVisible': dispExams.toString(),
            'isFinalExamsVisible': 'true',
            'isOnlineMeetingsVisible': 'true',
            'isOtherEventsVisible': 'true',
            'isPeriodsVisible': dispPeriods.toString(),
            'isTasksVisible': 'true',
          };
          for (int i = 0; i < trainingIds.length; i++) {
            queryParams['studentTrainingIds[$i]'] = trainingIds[i];
          }

          final url = baseUri.replace(path: calendarPath, queryParameters: queryParams);
          debug.log("Naptár kérés küldése: $url");

          responseRaw = await _APIRequest.getRequest(url, bearerToken: token);

          if (responseRaw.contains('"statusCode":410') || 
              responseRaw.contains('Authorization has been denied') || 
              responseRaw.contains('"statusCode": 401') || 
              responseRaw.contains('"statusCode":401') ||
              responseRaw.contains('A megadott kérelem nem engedélyezett') ||
              responseRaw.contains('Unauthorized')) {
            needsReAuth = true;
          }
        } else {
          needsReAuth = true;
        }

        if (needsReAuth) {
          debug.log("Naptár: Lejárt token/ID érzékelve. Újra-azonosítás indul...");
          await _APIRequest.reauthenticate();

          final newTrainingIds = await getStudentTrainingIds(forceRefresh: true);
          final newToken = storage.DataCache.getAccessToken();

          if (newToken != null && newToken.isNotEmpty) {
            final baseUri = Uri.parse(baseUrl);
            final cleanBasePath = baseUri.path.endsWith('/') ? baseUri.path.substring(0, baseUri.path.length - 1) : baseUri.path;
            final calendarPath = '$cleanBasePath/api/Calendar/GetCalendarEvents'.replaceAll('//', '/');

            Map<String, String> queryParams = {
              'startDate': startIso,
              'endDate': endIso,
              'isClassesVisible': dispClasses.toString(),
              'isExamsVisible': dispExams.toString(),
              'isFinalExamsVisible': 'true',
              'isOnlineMeetingsVisible': 'true',
              'isOtherEventsVisible': 'true',
              'isPeriodsVisible': dispPeriods.toString(),
              'isTasksVisible': 'true',
            };
            for (int i = 0; i < newTrainingIds.length; i++) {
              queryParams['studentTrainingIds[$i]'] = newTrainingIds[i];
            }

            final retryUrl = baseUri.replace(path: calendarPath, queryParameters: queryParams);
            responseRaw = await _APIRequest.getRequest(retryUrl, bearerToken: newToken);
          }
        }

        // Fallback ha studentTrainingIds-szel 400-at vagy üreset adna vissza
        if ((responseRaw.contains('400') || responseRaw.isEmpty || responseRaw == '{"data":[]}' || responseRaw == '{"data":null}') && token != null) {
          final baseUri = Uri.parse(baseUrl);
          final cleanBasePath = baseUri.path.endsWith('/') ? baseUri.path.substring(0, baseUri.path.length - 1) : baseUri.path;
          final calendarPath = '$cleanBasePath/api/Calendar/GetCalendarEvents'.replaceAll('//', '/');

          Map<String, String> fallbackParams = {
            'startDate': startIso,
            'endDate': endIso,
            'isClassesVisible': dispClasses.toString(),
            'isExamsVisible': dispExams.toString(),
            'isFinalExamsVisible': 'true',
            'isOnlineMeetingsVisible': 'true',
            'isOtherEventsVisible': 'true',
            'isPeriodsVisible': dispPeriods.toString(),
            'isTasksVisible': 'true',
          };
          final fallbackUrl = baseUri.replace(path: calendarPath, queryParameters: fallbackParams);
          final fbRaw = await _APIRequest.getRequest(fallbackUrl, bearerToken: token);
          if (fbRaw.isNotEmpty && !fbRaw.contains('400') && !fbRaw.contains('Error')) {
            responseRaw = fbRaw;
          }
        }

        final newApiData = conv.json.decode(responseRaw);
        List<Map<String, dynamic>> mappedList = [];
        final Set<String> seenEventKeys = {};

        if (newApiData is Map && newApiData['data'] != null) {
          var dataPart = newApiData['data'];
          Iterable items = dataPart is List ? dataPart : [dataPart];

          for (var event in items) {
            if (event is! Map) continue;
            final typeId = event['eventTypeId'] ?? 0;
            if (typeId == 6) {
              continue; // Szemeszter időszak banner kihagyása a heti nézetben
            }

            final startStr = event['startDate']?.toString();
            final endStr = event['endDate']?.toString();
            if (startStr == null || endStr == null) continue;

            final eventStartEpoch = DateTime.tryParse(startStr)?.millisecondsSinceEpoch ?? 0;
            final eventEndEpoch = DateTime.tryParse(endStr)?.millisecondsSinceEpoch ?? 0;

            final title = event['name'] ?? event['subjectName'] ?? event['title'] ?? 'Ismeretlen';
            final classInstanceId = event['classInstanceId']?.toString() ?? '';
            final taskId = event['id']?.toString() ?? event['taskId']?.toString() ?? event['midTermTaskId']?.toString() ?? '';

            final dedupeKey = "${classInstanceId}_${taskId}_${eventStartEpoch}_${eventEndEpoch}_$title";
            if (!seenEventKeys.add(dedupeKey)) {
              continue; // Duplikált esemény kihagyása
            }

            final subjectCode = event['courseCode'] ?? event['subjectCode'] ?? '-';
            final courseType = event['courseTypeName'] ?? event['courseType'] ?? event['typeName'] ?? event['type'] ?? '';

            mappedList.add({
              'start_ms': eventStartEpoch,
              'end_ms': eventEndEpoch,
              'location': event['rooms'] ?? event['room'] ?? event['location'] ?? 'Nincs megadva',
              'title': title,
              'type': typeId,
              'subjectCode': subjectCode,
              'courseType': courseType.toString(),
              'teacher': event['courseTutor'] ?? event['teacher'] ?? 'Nincs megadva',
              'classInstanceId': classInstanceId,
              'taskId': taskId,
            });
          }
        }
        return conv.jsonEncode({"calendarData": mappedList});

      } catch (e) {
        debug.log("Naptár lekérési hiba: $e");
        return '{"calendarData": []}';
      }
    } else {
      final url = Uri.parse(storage.DataCache.getInstituteUrl()! + URLs.CALENDAR_URL);
      final request = await _APIRequest.postRequest(url, calendarJson);
      return request;
    }
  }


  static Future<Map<String, String>> getCourseDetails(String classInstanceId) async {
    if (storage.DataCache.getIsModernApi() != true) {
      return {"room": "Nem támogatott (Régi API)", "teacher": "Nem támogatott", "type": "", "code": ""};
    }

    final cached = await storage.DataCache.getCachedCourseDetails(classInstanceId);

    if (!(storage.DataCache.getHasNetwork())) {
      if (cached != null) {
        return {
          "room": cached['room'] ?? "Nincs terem",
          "teacher": cached['teacher'] ?? "Nincs tanár",
          "type": cached['type'] ?? "",
          "code": cached['code'] ?? "",
        };
      }
      return {"room": "Nincs internet", "teacher": "Offline mód", "type": "", "code": ""};
    }

    try {
      final token = storage.DataCache.getAccessToken();
      String baseUrl = storage.DataCache.getInstituteUrl() ?? '';

      final url = Uri.parse("$baseUrl/api/Calendar/GetCourseDetails?classInstanceId=$classInstanceId&webexMeetingId=null");
      final responseRaw = await _APIRequest.getRequest(url, bearerToken: token ?? "");
      final decoded = conv.json.decode(responseRaw);

      if (decoded['data'] != null) {
        final d = decoded['data'];
        final r = d['room']?.toString() ?? d['rooms']?.toString() ?? "Nincs terem";
        final t = d['courseTutor']?.toString() ?? d['tutor']?.toString() ?? d['teacher']?.toString() ?? "Nincs tanár";
        final type = d['courseTypeName']?.toString() ?? d['courseType']?.toString() ?? d['typeName']?.toString() ?? d['type']?.toString() ?? "";
        final code = d['subjectCode']?.toString() ?? d['courseCode']?.toString() ?? "";

        final details = {"room": r, "teacher": t, "type": type, "code": code};
        await storage.DataCache.setCachedCourseDetails(classInstanceId, details);

        return details;
      }
    } catch (e) {
      debug.log("Hiba az óra részleteinek lekérésekor: $e");
    }

    if (cached != null) {
      return {
        "room": cached['room'] ?? "Nincs terem",
        "teacher": cached['teacher'] ?? "Nincs tanár",
        "type": cached['type'] ?? "",
        "code": cached['code'] ?? "",
      };
    }

    return {"room": "Hiba a betöltésnél", "teacher": "Hiba a betöltésnél", "type": "", "code": ""};
  }


  //missing details definition. pulls class location and uh... idk just fills the class
  static Future<void> fillMissingDetails(List<CalendarEntry> entries, Function onUpdate) async {
    bool allowAutoNet = storage.DataCache.isAutoNetworkAllowed();
    String? token;
    String baseUrl = '';

    if (allowAutoNet) {
      token = storage.DataCache.getAccessToken();
      baseUrl = storage.DataCache.getInstituteUrl() ?? '';
    }

    bool didUpdateUI = false;
    for (var entry in entries.toList()) {
      if (entry.taskId != null && entry.taskId!.startsWith('custom_')) {
        continue;
      }
      if (entry.isTask && entry.taskId != null && entry.taskId!.isNotEmpty) {
        final cachedTask = await storage.DataCache.getCachedCourseDetails('task_${entry.taskId}');
        final cachedSubject = cachedTask?['room'] ?? await storage.getString('task_sub_${entry.taskId}');

        if (cachedSubject != null && cachedSubject.isNotEmpty) {
          if (entry.location != cachedSubject) {
            entry.location = cachedSubject;
            didUpdateUI = true;
          }
          continue;
        }

        if (allowAutoNet && token != null) {
          try {
            final url = Uri.parse("$baseUrl/api/Tasks/GetTaskDetail?midtermTaskId=${entry.taskId}");
            final responseRaw = await _APIRequest.getRequest(url, bearerToken: token);
            final decoded = conv.json.decode(responseRaw);

            if (decoded['data'] != null) {
              final subject = (decoded['data']['subjectName'] ?? "Ismeretlen tárgy").toString();
              final type = (decoded['data']['midtermTaskType'] ?? "Feladat").toString();
              final result = (decoded['data']['midtermResult'] ?? "Nincs eredmény").toString();

              entry.location = subject;
              didUpdateUI = true;

              await storage.DataCache.setCachedCourseDetails('task_${entry.taskId}', {
                'room': subject,
                'teacher': '',
                'type': type,
                'code': result,
              });

              onUpdate();
            }
          } catch (_) {}
          await Future.delayed(const Duration(milliseconds: 75));
        }
        continue;
      }
      if (entry.classInstanceId == null || entry.classInstanceId!.isEmpty) continue;

      final cached = await storage.DataCache.getCachedCourseDetails(entry.classInstanceId!);
      final cachedRoom = cached?['room'];
      final cachedTeacher = cached?['teacher'];

      if (cachedRoom != null && cachedRoom.isNotEmpty && cachedRoom != "Nincs terem") {
        if (entry.location != cachedRoom || entry.teacher != cachedTeacher) {
          entry.location = cachedRoom;
          entry.teacher = cachedTeacher ?? "Nincs tanár";
          didUpdateUI = true;
        }
        continue;
      }

      if (allowAutoNet && token != null) {
        try {
          final url = Uri.parse("$baseUrl/api/Calendar/GetCourseDetails?classInstanceId=${entry.classInstanceId}&webexMeetingId=null");
          final responseRaw = await _APIRequest.getRequest(url, bearerToken: token);
          final decoded = conv.json.decode(responseRaw);

          if (decoded['data'] != null) {
            final r = decoded['data']['room'];
            final finalRoom = (r == null || r.toString().trim().isEmpty) ? "Nincs terem" : r.toString();
            final t = decoded['data']['courseTutor']?.toString() ?? "Nincs tanár";
            final tp = decoded['data']['courseTypeName']?.toString() ?? '';
            final cd = decoded['data']['subjectCode']?.toString() ?? '';

            entry.location = finalRoom;
            entry.teacher = t;
            didUpdateUI = true;

            await storage.DataCache.setCachedCourseDetails(entry.classInstanceId!, {
              'room': finalRoom,
              'teacher': t,
              'type': tp,
              'code': cd,
            });

            onUpdate();
          }
        } catch (_) {}

        await Future.delayed(const Duration(milliseconds: 300));
      }
    }

    if (didUpdateUI) {
      onUpdate();
    }
  }

    static String getCalendarOneWeekJSON(String username, String password, int weekOffset, {String? termId}){
      if(storage.DataCache.getIsDemoAccount()!){
        return '';
      }
      final DateTime now = DateTime.now();
      final mondayThisWeek = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
      final int deltaWeeks = weekOffset - 1;

      final targetMonday = mondayThisWeek.add(Duration(days: deltaWeeks * 7));
      final targetSunday = targetMonday.add(const Duration(days: 6, hours: 23, minutes: 59, seconds: 59, milliseconds: 999));

      final epochStart = targetMonday.millisecondsSinceEpoch;
      final epochEnd = targetSunday.millisecondsSinceEpoch;

      final activeTermId = termId ?? storage.DataCache.getSelectedTermId();
      final termInt = int.tryParse(activeTermId ?? '0') ?? 0;

      return conv.jsonEncode({
        "UserLogin": username,
        "Password": password,
        "Time": true,
        "Exam": true,
        "startDate": "/Date($epochStart)/",
        "endDate": "/Date($epochEnd)/",
        "TotalRowCount": -1,
        "filter": {"TermID": termInt}
      });
    }
  }

class MarkbookRequest{
  /// Executes async work across [items] with at most [maxConcurrency] in-flight calls.
  static Future<List<R>> _mapWithConcurrency<T, R>(
    List<T> items,
    int maxConcurrency,
    Future<R> Function(T item) task,
  ) async {
    if (items.isEmpty) return <R>[];
    final results = List<R?>.filled(items.length, null);
    int nextIndex = 0;

    Future<void> worker() async {
      while (true) {
        final current = nextIndex;
        if (current >= items.length) return;
        nextIndex++;
        results[current] = await task(items[current]);
      }
    }

    final workerCount = min(maxConcurrency, items.length);
    await Future.wait(List.generate(workerCount, (_) => worker()));
    return results.cast<R>();
  }

  /// Parses a modern Neptun `GetSubjectDetails` response payload (`data`) into a [Subject] update.
  /// Verified against `EXAM-SIGNUP/correct-grades-display.txt`.
  @visibleForTesting
  static Subject applySubjectDetailsJson(Subject base, Map<String, dynamic> data) {
    bool isCompleted = base.completed || data['isCompleted'] == true;
    int grade = base.grade;
    int failState = base.failState;
    int credit = (data['credit'] as num?)?.toInt() ?? base.credit;
    String? resultName = base.resultName;
    String? statusText = base.statusText;
    String? requirementType = (data['requirementType']?.toString().trim().isNotEmpty == true)
        ? data['requirementType'].toString().trim()
        : base.requirementType;
    bool? hasPassed = base.hasPassed;

    final subjectStatus = data['subjectStatus'];
    if (subjectStatus is Map) {
      if (subjectStatus['isCompleted'] == true) {
        isCompleted = true;
      }
      if (subjectStatus['isRequirementNotCompleted'] == true) {
        failState = 1;
        isCompleted = false;
      }
      final st = subjectStatus['statusText']?.toString().trim();
      if (st != null && st.isNotEmpty) {
        statusText = st;
        final stLow = st.toLowerCase();
        if (stLow.contains('nem teljes') || stLow.contains('megtagad')) {
          failState = 1;
          isCompleted = false;
        }
      }
    }

    final subjectResult = data['subjectResult'];
    if (subjectResult is Map) {
      final rawName = subjectResult['resultName']?.toString().trim();
      if (rawName != null && rawName.isNotEmpty) {
        resultName = rawName;
      }
      final rawVal = subjectResult['resultValue'];
      final int? parsedVal = (rawVal as num?)?.toInt();
      if (parsedVal != null && parsedVal >= 1 && parsedVal <= 5) {
        grade = parsedVal;
      } else if (rawName != null && rawName.isNotEmpty) {
        // Keep null resultValue (e.g. "Aláírva") as grade 0 so UI displays signed state instead of a fake 5.
        final numericFromText = _parseNumericGradeText(rawName);
        if (numericFromText > 0) {
          grade = numericFromText;
        }
      }

      if (subjectResult['passed'] is bool) {
        hasPassed = subjectResult['passed'] as bool;
        if (hasPassed == false) {
          failState = 1;
          isCompleted = false;
        }
      }
      if (grade == 1) {
        failState = 1;
        isCompleted = false;
      }
    }

    return Subject(
      isCompleted,
      credit,
      base.name,
      base.id,
      grade,
      failState,
      subjectId: base.subjectId ?? data['subjectId']?.toString(),
      termId: base.termId ?? data['termId']?.toString(),
      subjectCode: base.subjectCode ?? data['subjectCode']?.toString(),
      resultName: resultName,
      statusText: statusText,
      requirementType: requirementType,
      hasPassed: hasPassed,
    );
  }

  /// Fetches real subject details (`subjectResult`, `subjectStatus`) from the verified
  /// `GET /api/SubjectCourse/GetSubjectDetails?subjectId=...&termId=...` endpoint.
  static Future<Map<String, dynamic>?> getSubjectDetailsRaw({
    required String subjectId,
    required String termId,
    String? bearerToken,
  }) async {
    if (!storage.DataCache.getIsModernApi() || subjectId.isEmpty || termId.isEmpty) {
      return null;
    }
    try {
      final token = (bearerToken != null && bearerToken.isNotEmpty)
          ? bearerToken
          : await _APIRequest.getSafeAccessToken();
      final baseUrl = storage.DataCache.getInstituteUrl() ?? '';
      final url = Uri.parse(
        '$baseUrl${URLs.SUBJECT_DETAILS_URL}?subjectId=${Uri.encodeQueryComponent(subjectId)}&termId=${Uri.encodeQueryComponent(termId)}',
      );
      final responseRaw = await _APIRequest.getRequest(url, bearerToken: token);
      final decoded = conv.json.decode(responseRaw);
      if (decoded is Map && decoded['ErrorMessage'] == null && decoded['data'] is Map) {
        return Map<String, dynamic>.from(decoded['data'] as Map);
      }
    } catch (e) {
      debug.log('Hiba a tárgy részletek lekérésekor ($subjectId): $e');
    }
    return null;
  }

  /// Fetches the full grade/signature history from the verified
  /// `GET /api/SubjectCourse/GetSubjectResultsList?request.subjectId=...` endpoint.
  static Future<List<Map<String, dynamic>>?> getSubjectResultsList(String subjectId) async {
    if (!storage.DataCache.getIsModernApi() || subjectId.isEmpty) return null;
    try {
      final token = await _APIRequest.getSafeAccessToken();
      final baseUrl = storage.DataCache.getInstituteUrl() ?? '';
      final url = Uri.parse(
        '$baseUrl${URLs.SUBJECT_RESULTS_LIST_URL}?request.subjectId=${Uri.encodeQueryComponent(subjectId)}',
      );
      final responseRaw = await _APIRequest.getRequest(url, bearerToken: token);
      final decoded = conv.json.decode(responseRaw);
      if (decoded is Map && decoded['ErrorMessage'] == null && decoded['data'] is List) {
        return (decoded['data'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (e) {
      debug.log('Hiba a tárgy eredmények lekérésekor ($subjectId): $e');
    }
    return null;
  }

  static Future<List<Subject>?> getMarkbookSubjects({String? termId}) async{
    if(storage.DataCache.getIsDemoAccount()!){
      return <Subject>[
        Subject(false, 1, 'DEMO tantárgy 1', 0, 4, 0),
        Subject(true, 4, 'DEMO szellemjegy', 1, 0, 0),
      ];
    }
    else if(storage.DataCache.getHasICSFile() ?? false){ return []; }

    final activeTermId = termId ?? storage.DataCache.getSelectedTermId();
    final bool hasExplicitTerm = activeTermId != null && activeTermId.trim().isNotEmpty;

    // --- MODERN API ÁG (Közvetlen és gyors feldolgozás) ---
    if (storage.DataCache.getIsModernApi()) {
      try {
        final token = await _APIRequest.getSafeAccessToken();
        String baseUrl = storage.DataCache.getInstituteUrl() ?? '';

        // 1. Resolve term GUID
        List<Term> terms = await TermsRequest.getTerms();
        String effectiveTermGuid = '';

        if (hasExplicitTerm) {
          for (var t in terms) {
            if (t.id == activeTermId || t.termName == activeTermId || t.termName == storage.DataCache.getSelectedTermName()) {
              effectiveTermGuid = t.id;
              break;
            }
          }
          if (effectiveTermGuid.isEmpty && activeTermId.contains('-') && activeTermId.length > 20) {
            effectiveTermGuid = activeTermId;
          }
        }

        if (effectiveTermGuid.isEmpty && terms.isNotEmpty) {
          effectiveTermGuid = terms.first.id;
        }

        // 2. Felvett tárgyak és kurzusok lekérése
        dynamic rawData;
        bool anyApiSuccess = false;

        // A) Próbálkozás a TakenSubjects végponttal a meghatározott félévre (teljes lapozással, limit nélkül)
        if (effectiveTermGuid.isNotEmpty) {
          final subjectsUrlBase = "$baseUrl/api/TakenSubjects?request.termId=$effectiveTermGuid&sortAndPage.subjectName=asc";
          final paged = await _APIRequest.fetchAllPagedData(
            subjectsUrlBase,
            bearerToken: token,
            pageSize: 50,
            itemKeyBuilder: (m) => '${m['indexLineId'] ?? ''}|${m['subjectCode'] ?? ''}',
          );
          if (paged.succeeded) anyApiSuccess = true;
          if (paged.items.isNotEmpty) rawData = paged.items;
        }

        // B) Ha nincs explicit kiválasztott félév és az első üres volt, végigpróbáljuk a többi félévet
        if (!hasExplicitTerm && (rawData == null || (rawData is List && rawData.isEmpty))) {
          for (var t in terms) {
            if (t.id == effectiveTermGuid) continue;
            final altBase = "$baseUrl/api/TakenSubjects?request.termId=${t.id}&sortAndPage.subjectName=asc";
            final paged = await _APIRequest.fetchAllPagedData(
              altBase,
              bearerToken: token,
              pageSize: 50,
              itemKeyBuilder: (m) => '${m['indexLineId'] ?? ''}|${m['subjectCode'] ?? ''}',
            );
            if (paged.succeeded) anyApiSuccess = true;
            if (paged.items.isNotEmpty) {
              rawData = paged.items;
              effectiveTermGuid = t.id;
              break;
            }
          }
        }

        // C) Próbálkozás a RegisteredCourses végponttal (Felvett kurzusok)
        if (rawData == null || (rawData is List && rawData.isEmpty)) {
          final termParams = effectiveTermGuid.isNotEmpty ? "?request.termId=$effectiveTermGuid&sortAndPage.subjectName=asc" : "?sortAndPage.subjectName=asc";
          try {
            final regUrl = Uri.parse("$baseUrl/api/RegisteredCourses/GetRegisteredCourses$termParams");
            final regResponse = await _APIRequest.getRequest(regUrl, bearerToken: token);
            final regDecoded = conv.json.decode(regResponse);
            if (regDecoded is Map && regDecoded.containsKey('data')) {
              anyApiSuccess = true;
            }
            if (regDecoded is Map && regDecoded['data'] is List && (regDecoded['data'] as List).isNotEmpty) {
              rawData = regDecoded['data'];
            }
          } catch (_) {}
        }

        // D) Próbálkozás az Advancement/GetStudentTakenSubjectsByTerm végponttal (Semmelweis és modern Neptun előrehaladási modul)
        if (rawData == null || (rawData is List && rawData.isEmpty)) {
          final termGuidsToTry = hasExplicitTerm
              ? <String>[if (effectiveTermGuid.isNotEmpty) effectiveTermGuid]
              : <String>[
                  if (effectiveTermGuid.isNotEmpty) effectiveTermGuid,
                  ...terms.map((t) => t.id).where((id) => id != effectiveTermGuid),
                ];
          for (final tId in termGuidsToTry) {
            try {
              final advUrl = Uri.parse("$baseUrl/api/Advancement/GetStudentTakenSubjectsByTerm?termId=$tId");
              final advRes = await _APIRequest.getRequest(advUrl, bearerToken: token);
              final advDecoded = conv.json.decode(advRes);
              if (advDecoded is Map && advDecoded.containsKey('data')) {
                anyApiSuccess = true;
              }
              if (advDecoded is Map && advDecoded['data'] is List && (advDecoded['data'] as List).isNotEmpty) {
                rawData = advDecoded['data'];
                effectiveTermGuid = tId;
                break;
              }
            } catch (_) {}
          }
        }

        // E) Próbálkozás a TakenSubjects/GetTakenSubjects végponttal
        if (rawData == null || (rawData is List && rawData.isEmpty)) {
          try {
            final termParam = effectiveTermGuid.isNotEmpty ? "?request.termId=$effectiveTermGuid" : "";
            final fbUrl = Uri.parse("$baseUrl/api/TakenSubjects/GetTakenSubjects$termParam");
            final fbRes = await _APIRequest.getRequest(fbUrl, bearerToken: token);
            final fbDecoded = conv.json.decode(fbRes);
            if (fbDecoded is Map && fbDecoded.containsKey('data')) {
              anyApiSuccess = true;
            }
            if (fbDecoded is Map && fbDecoded['data'] is List && (fbDecoded['data'] as List).isNotEmpty) {
              rawData = fbDecoded['data'];
            }
          } catch (_) {}
        }

        if (!anyApiSuccess && rawData == null) {
          return null;
        }

        Map<String, Subject> modernSubjectsMap = {};

        if (rawData != null && rawData is List) {
          for (var item in rawData) {
            if (item is! Map) continue;
            final String subjectName = (item['subjectName'] ?? item['name'] ?? item['subjectCode'] ?? 'Ismeretlen tárgy').toString();
            final String subjectCode = item['subjectCode']?.toString() ?? subjectName;
            final String? subjectId = item['subjectId']?.toString();
            final String? itemTermId = item['termId']?.toString() ?? (effectiveTermGuid.isNotEmpty ? effectiveTermGuid : null);
            final String? reqType = item['requirementType']?.toString().trim();
            final int credit = (item['subjectCredit'] as num?)?.toInt() ?? (item['credit'] as num?)?.toInt() ?? 0;

            bool isCompleted = item['completed'] == true || item['isCompleted'] == true || item['passed'] == true;
            int grade = (item['grade'] as num?)?.toInt() ?? (item['resultValue'] as num?)?.toInt() ?? 0;
            int failState = 0;
            String? resultName;
            String? statusText;

            if (item['uiDisplayState'] is Map) {
              final ui = item['uiDisplayState'] as Map;
              final int uiType = (ui['type'] as num?)?.toInt() ?? 0;
              if (uiType == 1) {
                isCompleted = true;
              }
              if (ui['reasons'] is List) {
                final reasons = (ui['reasons'] as List).map((r) => r.toString()).toList();
                if (reasons.isNotEmpty) {
                  statusText = reasons.join(', ');
                }
                for (final r in reasons) {
                  final rStr = r.toLowerCase();
                  if (rStr.contains('teljesített') || rStr.contains('aláírva')) {
                    isCompleted = true;
                  }
                  if (rStr.contains('megtagadva') || rStr.contains('nem teljesített')) {
                    failState = 1;
                    isCompleted = false;
                  }
                  final parsedG = _parseNumericGradeText(r);
                  if (parsedG > 0) {
                    grade = parsedG;
                    resultName = r;
                  }
                }
              }
            }

            // NOTE: Never fabricate a hardcoded grade (e.g. 5) when TakenSubjects omits resultValue.
            // Real grades are fetched from /api/SubjectCourse/GetSubjectDetails below.
            if (modernSubjectsMap.containsKey(subjectCode)) {
              final existing = modernSubjectsMap[subjectCode]!;
              if (isCompleted) existing.completed = true;
              if (grade > existing.grade) existing.grade = grade;
              if (credit > existing.credit) existing.credit = credit;
              if (failState > existing.failState) existing.failState = failState;
              existing.subjectId ??= (subjectId != null && subjectId.isNotEmpty) ? subjectId : null;
              existing.termId ??= (itemTermId != null && itemTermId.isNotEmpty) ? itemTermId : null;
              existing.resultName ??= resultName;
              existing.statusText ??= statusText;
              existing.requirementType ??= reqType;
            } else {
              modernSubjectsMap[subjectCode] = Subject(
                isCompleted,
                credit,
                subjectName,
                0,
                grade,
                failState,
                subjectId: (subjectId != null && subjectId.isNotEmpty) ? subjectId : null,
                termId: (itemTermId != null && itemTermId.isNotEmpty) ? itemTermId : null,
                subjectCode: subjectCode,
                resultName: resultName,
                statusText: statusText,
                requirementType: reqType,
              );
            }
          }
        }

        final subjects = modernSubjectsMap.values.toList();
        // Enrich subjects with real backend grades via GetSubjectDetails (bounded concurrency = 4)
        final enriched = await _mapWithConcurrency<Subject, Subject>(
          subjects,
          4,
          (subj) async {
            final sid = subj.subjectId;
            final tid = subj.termId;
            if (subj.grade > 0 || sid == null || sid.isEmpty || tid == null || tid.isEmpty) {
              return subj;
            }
            final details = await getSubjectDetailsRaw(
              subjectId: sid,
              termId: tid,
              bearerToken: token,
            );
            if (details == null) return subj;
            return applySubjectDetailsJson(subj, details);
          },
        );
        return enriched;
      } catch (e) {
        debug.log("Hiba a modern tárgyak lekérésekor: $e");
        return null;
      }
    }

    // --- RÉGI API ÁG (Ahol még él a /MobileService.svc) ---
    try {
      int oldTermId = int.tryParse(activeTermId ?? '0') ?? 0;
      String responseJson = await _getMarkbookJSon(oldTermId);
      List<dynamic> markbooklistRaw = [];
      final decoded = conv.json.decode(responseJson);
      if (decoded['MarkBookList'] == null) return null;
      markbooklistRaw = decoded['MarkBookList'];

      if (responseJson.isEmpty || markbooklistRaw.isEmpty) { return null; }

      List<Subject> subjects = [];
      for (var markbook in markbooklistRaw){
        final markbookMap = markbook as Map<String, dynamic>;
        subjects.add(Subject(
            markbookMap['Completed'], markbookMap['Credit'], markbookMap['SubjectName'],
            markbookMap['ID'], parseTextToGrade(markbookMap['Values']), parseTextToFailstate(markbookMap['Signer'])
        ));
      }
      return subjects;
    } catch (e) {
      debug.log("Hiba a régi tárgyak lekérésekor: $e");
      return null;
    }
  }

  static Future<String> _getMarkbookJSon([int termId = 0]) async{
    final username = storage.DataCache.getUsername();
    final password = storage.DataCache.getPassword();
    final url = Uri.parse(storage.DataCache.getInstituteUrl()! + URLs.MARKBOOK_URL);
    final json = conv.jsonEncode({
      "UserLogin": username,
      "Password": password,
      "CurrentPage": 1,
      "filter": {"TermID": termId},
      "TotalRowCount": -1
    });
    return await _APIRequest.postRequest(url, json);
  }

  static int parseTextToFailstate(String failstate){
    RegExp regex = RegExp(r'(aláírva|megtagadva)');
    final matches = regex.allMatches(failstate.toLowerCase());
    if(matches.isEmpty) return 0;
    int best = 99;
    for(var match in matches){
      final result = (match.group(1) ?? '').trim().toLowerCase();
      if(result.isEmpty) return 0;
      switch (result){
        case "megtagadva": if(best > 1) best = 1; break;
        default: if(best > 0) best = 0; break;
      }
    }
    return best;
  }

  static int _parseNumericGradeText(String gradeTxt) {
    final regex = RegExp(r'(elégtelen|elégséges|közepes|jó|jeles)');
    final matches = regex.allMatches(gradeTxt.toLowerCase());
    if (matches.isEmpty) return 0;

    int latest = 0;
    for (final match in matches) {
      final result = (match.group(1) ?? '').trim().toLowerCase();
      switch (result) {
        case 'jeles':
          latest = 5;
          break;
        case 'jó':
          latest = 4;
          break;
        case 'közepes':
          latest = 3;
          break;
        case 'elégséges':
          latest = 2;
          break;
        case 'elégtelen':
          latest = 1;
          break;
      }
    }
    return latest;
  }

  static int parseTextToGrade(String gradeTxt){
    RegExp regex = RegExp(r'(elégtelen|elégséges|közepes|jó|jeles|megfelelt)');
    final matches = regex.allMatches(gradeTxt.toLowerCase());
    if(matches.isEmpty) return 0;

    int latest = 0;
    for(var match in matches){
      final result = (match.group(1) ?? '').trim().toLowerCase();
      if(result.isEmpty) break;
      switch (result){
        case 'jeles': latest = 5; break;
        case 'jó': latest = 4; break;
        case 'közepes': latest = 3; break;
        case 'elégséges': latest = 2; break;
        case 'elégtelen': latest = 1; break;
        case 'megfelelt': latest = 5; break; // Pipa megjelenítéséhez
      }
    }
    return latest;
  }

  static Future<CreditProgressModel?> getCreditProgress() async {
    final cachedJson = storage.DataCache.getCachedCreditProgressJson();
    CreditProgressModel? cachedModel;
    if (cachedJson != null && cachedJson.isNotEmpty) {
      try {
        final decoded = conv.json.decode(cachedJson);
        cachedModel = _parseCreditProgress(decoded);
      } catch (_) {}
    }

    if (!storage.DataCache.getHasNetwork()) {
      return cachedModel;
    }

    if (storage.DataCache.getIsModernApi()) {
      try {
        final token = await _APIRequest.getSafeAccessToken();
        String baseUrl = storage.DataCache.getInstituteUrl() ?? '';
        final urlsToTry = [
          "$baseUrl/api/dashboard/creditprogress",
          "$baseUrl/api/advancement/creditprogress",
          if (!baseUrl.contains('/ujhallgato')) "$baseUrl/ujhallgato/api/dashboard/creditprogress",
        ];

        for (final urlStr in urlsToTry) {
          try {
            final url = Uri.parse(urlStr);
            final responseRaw = await _APIRequest.getRequest(url, bearerToken: token);
            final decoded = conv.json.decode(responseRaw);
            if (decoded != null && decoded['data'] != null) {
              final data = decoded['data'];
              final model = _parseCreditProgress(data);
              if (model != null) {
                await storage.DataCache.setCachedCreditProgressJson(conv.json.encode(data));
                return model;
              }
            }
          } catch (e) {
            debug.log("Hiba a creditprogress lekérésekor a(z) $urlStr végponton: $e");
          }
        }
      } catch (e) {
        debug.log("Hiba a getCreditProgress során: $e");
      }
    }
    return cachedModel;
  }

  static CreditProgressModel? parseCreditProgressRaw(String? cachedJson) {
    if (cachedJson == null || cachedJson.isEmpty) return null;
    try {
      final decoded = conv.json.decode(cachedJson);
      return _parseCreditProgress(decoded);
    } catch (_) {}
    return null;
  }

  static CreditProgressModel? _parseCreditProgress(dynamic data) {
    if (data == null || data is! Map) return null;
    final completed = (data['completedCredit'] as num?)?.toInt();
    final required = (data['requiredCredit'] as num?)?.toInt();
    if (completed == null || required == null) return null;

    return CreditProgressModel(
      completedCredit: completed,
      requiredCredit: required,
      completedRequiredSubjectCredit: (data['completedRequiredSubjectCredit'] as num?)?.toInt() ?? 0,
      completedRequiredOptionalSubjectCredit: (data['completedRequiredOptionalSubjectCredit'] as num?)?.toInt() ?? 0,
      completedOptionalSubjectCredit: (data['completedOptionalSubjectCredit'] as num?)?.toInt(),
      completedCurriculumCount: (data['completedCurriculumCount'] as num?)?.toInt() ?? 0,
      allCurriculumCount: (data['allCurriculumCount'] as num?)?.toInt() ?? 0,
      hasCompletedCourseRequirements: data['hasCompletedCourseRequirements'] == true,
    );
  }
}

class CreditProgressModel {
  final int completedCredit;
  final int requiredCredit;
  final int completedRequiredSubjectCredit;
  final int completedRequiredOptionalSubjectCredit;
  final int? completedOptionalSubjectCredit;
  final int completedCurriculumCount;
  final int allCurriculumCount;
  final bool hasCompletedCourseRequirements;

  const CreditProgressModel({
    required this.completedCredit,
    required this.requiredCredit,
    this.completedRequiredSubjectCredit = 0,
    this.completedRequiredOptionalSubjectCredit = 0,
    this.completedOptionalSubjectCredit,
    this.completedCurriculumCount = 0,
    this.allCurriculumCount = 0,
    this.hasCompletedCourseRequirements = false,
  });

  double get progressRatio => requiredCredit > 0 ? (completedCredit / requiredCredit).clamp(0.0, 1.0) : 0.0;
  double get percentage => progressRatio * 100.0;
}

class CashinRequest{
  static String _normalizeText(String s) {
    return s.toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ö', 'o')
        .replaceAll('ő', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u')
        .replaceAll('ű', 'u')
        .replaceAll(RegExp(r'\.{2,}'), '');
  }

  static bool _isIgnoredTransaction(String text) {
    final norm = _normalizeText(text);
    return norm.contains('utalas a gyujtoszamlara') ||
        norm.contains('utalas a gyujto') ||
        norm.contains('gyujtoszamla egyenleg feltoltes') ||
        norm.contains('gyujtoszamla feltoltes') ||
        (norm.contains('utalas') && norm.contains('gyujto'));
  }

  static bool _isPositiveIncome(String text) {
    final norm = _normalizeText(text);
    return norm.contains('kozeleti') ||
        norm.contains('intezmenyi szakmai') ||
        norm.contains('tudomanyos') ||
        norm.contains('rendszeres szocialis') ||
        norm.contains('rendkivuli szocialis') ||
        norm.contains('egyszeri szocialis') ||
        norm.contains('tamogatas') ||
        norm.contains('hok rendszeres oszt') ||
        norm.contains('hok.rend.szoc') ||
        norm.contains('hok') ||
        norm.contains('osztondij') ||
        norm.contains('kifizetes') ||
        norm.contains('jovairas') ||
        norm.contains('jutalom');
  }

  static Future<List<Map<String, dynamic>>> getScholarshipPayments() async {
    if (storage.DataCache.getIsModernApi()) {
      try {
        final token = await _APIRequest.getSafeAccessToken();
        String baseUrl = storage.DataCache.getInstituteUrl() ?? '';
        final url = Uri.parse("$baseUrl/api/Scholarship/GetScholarshipPayments?sortAndPage.firstRow=0&sortAndPage.lastRow=100&sortAndPage.termId=desc");
        final responseRaw = await _APIRequest.getRequest(url, bearerToken: token);
        final decoded = conv.json.decode(responseRaw);
        if (decoded['data'] != null && decoded['data'] is List) {
          return List<Map<String, dynamic>>.from(decoded['data']);
        }
      } catch (e) {
        debug.log("Hiba az ösztöndíjak lekérésekor: $e");
      }
    }
    return [];
  }

  static Future<List<CashinEntry>?> getAllCashins() async{
    if(storage.DataCache.getIsDemoAccount()!){
      final now = DateTime.now();
      return <CashinEntry>[
        CashinEntry(10000, DateTime(now.year + 1, now.month).millisecondsSinceEpoch, 'DEMO befizetés 1', "1", 'aktív'),
        CashinEntry(70, DateTime(now.year + 1, now.month).millisecondsSinceEpoch, 'DEMO befizetés 2', "2", 'teljesített'),
      ];
    }
    else if(storage.DataCache.getHasICSFile() ?? false){
      return [];
    }

    if (storage.DataCache.getIsModernApi()) {
      try {
        final token = await _APIRequest.getSafeAccessToken();
        String baseUrl = storage.DataCache.getInstituteUrl() ?? '';

        final txUrl = Uri.parse("$baseUrl/api/Transactions/GetStudentPreviousTransactions?sortAndPage.firstRow=0&sortAndPage.lastRow=100&sortAndPage.transferDate=desc");

        final results = await Future.wait([
          _APIRequest.getRequest(txUrl, bearerToken: token),
          getScholarshipPayments(),
          getCollectiveInvoiceBalance(),
        ]);

        final responseRaw = results[0] as String;
        final scholarships = results[1] as List<Map<String, dynamic>>;
        final decoded = conv.json.decode(responseRaw);

        List<CashinEntry> modernCashins = [];
        Set<String> processedTxIds = {};

        // Dinamikusan a szervertől kapott vagy helyben tárolt intézményi gyűjtőszámla számlaszám
        final String? dynamicCollectiveAcc = storage.DataCache.getAccountCollectiveBankAccount();
        final String cleanDynamicAcc = (dynamicCollectiveAcc != null)
            ? dynamicCollectiveAcc.replaceAll(RegExp(r'[^0-9]'), '')
            : '';

        if (decoded['data'] != null && decoded['data'] is List) {
          for (var item in decoded['data']) {
            final rawVal = item['transactionValue'];
            int rawAmount = ((rawVal as num?) ?? 0).toInt().abs();
            final payingType = item['transactionPayingType']?.toString() ?? '';
            final dir = item['transactionDirection']?.toString() ?? '';
            final note = item['transactionNote']?.toString() ?? '';
            final status = item['transactionStatus']?.toString() ?? '';
            final txId = item['transactionId']?.toString() ?? 'ismeretlen_id';

            final bool enableColoring = storage.DataCache.getEnablePaymentColoring();
            final combined = "$payingType $dir $note";
            final normDir = _normalizeText(dir);
            final normPayingType = _normalizeText(payingType);
            final normCombined = _normalizeText(combined);

            final String targetAcc = (item['targetAccountNumber']?.toString() ?? '')
                .replaceAll(RegExp(r'[^0-9]'), '');

            // 1. Gyűjtőszámla feltöltés / belső banki átvezetés (Semleges, nem kiadás és nem bevétel)
            // Felismeri a Neptun natív irányát, fizetési módját, szöveges kulcsszavakat,
            // és dinamikusan összeveti a szervertől kapott egyetemi gyűjtőszámla számlaszámmal is!
            final bool isAccountMatch = cleanDynamicAcc.isNotEmpty &&
                targetAcc.isNotEmpty &&
                (targetAcc == cleanDynamicAcc ||
                 (cleanDynamicAcc.length >= 16 && targetAcc.startsWith(cleanDynamicAcc.substring(0, 16))));

            final bool isTopup = normDir.contains('gyujtoszamla egyenleg feltoltes') ||
                normPayingType.contains('utalas a gyujtoszamlara') ||
                normPayingType.contains('utalas a gyujto') ||
                isAccountMatch ||
                _isIgnoredTransaction(normCombined);

            // 2. Egyetem által utalt juttatás (Ösztöndíjak, támogatások, jutalmak = Bevétel / +)
            final bool isIncome = !isTopup && (
                normDir == 'kifizetes' ||
                normPayingType.contains('osztondij') ||
                _isPositiveIncome(normCombined)
            );

            final bool ignored = enableColoring && isTopup;
            int amount = (!enableColoring || isTopup)
                ? rawAmount
                : (isIncome ? rawAmount : -rawAmount);

            final rawDate = item['transferDate']?.toString();
            final dateMs = rawDate != null ? (DateTime.tryParse(rawDate)?.millisecondsSinceEpoch ?? 0) : 0;

            String displayTitle = payingType.isNotEmpty ? payingType : 'Tranzakció';
            String? displayNote = note.isNotEmpty ? note : null;

            // Ösztöndíj esetén keressük meg a pontos, részletes nevet (ha engedélyezve van az intelligens felismerés)
            if (enableColoring && isIncome && scholarships.isNotEmpty) {
              for (var s in scholarships) {
                final sAmount = ((s['amount'] as num?) ?? 0).toInt().abs();
                if (sAmount == rawAmount) {
                  final sName = s['name']?.toString() ?? '';
                  final sType = s['titleType']?.toString() ?? '';
                  if (sName.isNotEmpty) {
                    displayTitle = sName;
                    displayNote = sType.isNotEmpty ? sType : displayNote;
                    break;
                  }
                }
              }
            }

            processedTxIds.add(txId);

            modernCashins.add(CashinEntry(
              amount,
              dateMs,
              displayTitle,
              txId,
              status,
              direction: dir.isNotEmpty ? dir : null,
              note: displayNote,
              currency: item['transactionCurrency']?.toString() ?? 'HUF',
              isIgnored: ignored,
            ));
          }
        }

        // Ha a Scholarship végponton van olyan ösztöndíj, ami még nem volt a tranzakciók között
        for (var s in scholarships) {
          final sId = s['id']?.toString() ?? '';
          if (sId.isNotEmpty && !processedTxIds.contains(sId)) {
            final sAmount = ((s['amount'] as num?) ?? 0).toInt().abs();
            final sName = s['name']?.toString() ?? 'Ösztöndíj';
            final sType = s['titleType']?.toString() ?? '';
            final rawDate = (s['bankDate'] ?? s['latestExecutionDate'])?.toString();
            final dateMs = rawDate != null ? (DateTime.tryParse(rawDate)?.millisecondsSinceEpoch ?? 0) : 0;
            final isDone = (s['uiDisplayState'] != null && s['uiDisplayState']['type'] == 1) || s['bankDate'] != null;

            modernCashins.add(CashinEntry(
              sAmount,
              dateMs,
              sName,
              sId,
              isDone ? 'teljesített' : 'aktív',
              direction: 'Ösztöndíj kifizetés',
              note: sType.isNotEmpty ? sType : null,
              currency: s['currencyName']?.toString() ?? 'HUF',
              isIgnored: false,
            ));
          }
        }

        return modernCashins;
      } catch (e) {
        debug.log("Hiba a modern tranzakciók lekérésekor: $e");
        return null;
      }
    }

    try {
      final username = storage.DataCache.getUsername();
      final password = storage.DataCache.getPassword();
      final json = conv.jsonEncode({
        "UserLogin": username,
        "Password": password,
        "TotalRowCount": -1
      });
      final url = Uri.parse(storage.DataCache.getInstituteUrl()! + URLs.GETCASHIN_URL);

      List<CashinEntry> entries = _jsonToCashinEntry(await _APIRequest.postRequest(url, json));
      return entries;
    } catch (e) {
      debug.log("Hiba a régi tranzakciók lekérésekor: $e");
      return null;
    }
  }

  static List<CashinEntry> _jsonToCashinEntry(String json){
    if(storage.DataCache.getIsDemoAccount()!){ return []; }
    List<CashinEntry> ls = [];
    try {
      final List<dynamic> cashins = conv.json.decode(json)['CashinDataRows'];
      for (var cashin in cashins) {
        int rawAmount = ((cashin['amount'] as num?) ?? 0).toInt().abs();
        final name = cashin['appellation']?.toString() ?? '';
        final bool ignored = _isIgnoredTransaction(name);
        final bool isIncome = !ignored && _isPositiveIncome(name);
        int amount = isIncome ? rawAmount : -rawAmount;

        ls.add(CashinEntry(
            amount,
            int.parse(cashin['deadline'] == null ? '0' : cashin['deadline'].toString().replaceAll('/Date(', '').replaceAll(')/', '')),
            name,
            cashin['ID'].toString(),
            cashin['status_name'],
            isIgnored: ignored,
        ));
      }
    }
    catch (_){ return []; }
    return ls;
  }

  static Future<double?> getCollectiveInvoiceBalance() async {
    if (storage.DataCache.getIsDemoAccount()!) {
      await storage.DataCache.setAccountBalance(15000.0, currency: 'HUF');
      await storage.DataCache.setAccountCollectiveBankAccount('00000000-00000000-00000000');
      return 15000.0;
    }
    if (storage.DataCache.getIsModernApi()) {
      try {
        final token = await _APIRequest.getSafeAccessToken();
        String baseUrl = storage.DataCache.getInstituteUrl() ?? '';
        final url = Uri.parse("$baseUrl/api/FinancialDataDashboard/GetCollectiveInvoices");
        final responseRaw = await _APIRequest.getRequest(url, bearerToken: token);
        final decoded = conv.json.decode(responseRaw);
        if (decoded['data'] != null && decoded['data'] is List && (decoded['data'] as List).isNotEmpty) {
          final first = decoded['data'][0];
          final balance = (first['collectiveInvoiceBalance'] as num?)?.toDouble() ?? 0.0;
          final currency = first['collectiveInvoiceCurrency']?.toString() ?? 'HUF';
          final bankAccount = first['collectiveInvoiceBankAccount']?.toString();
          await storage.DataCache.setAccountBalance(balance, currency: currency);
          if (bankAccount != null && bankAccount.isNotEmpty) {
            await storage.DataCache.setAccountCollectiveBankAccount(bankAccount);
          }
          return balance;
        }
      } catch (e) {
        debug.log("Hiba a gyűjtőszámla egyenleg lekérésekor: $e");
      }
    }
    return storage.DataCache.getAccountBalance();
  }
}

class PeriodsRequest{

  static Future<List<PeriodEntry>?> getPeriods({String? termId}) async{
    if(storage.DataCache.getIsDemoAccount()!){
      final now = DateTime.now();
      return <PeriodEntry>[
        PeriodEntry('lejárt időszak', DateTime(now.year - 1, now.month, now.day - 2).millisecondsSinceEpoch, DateTime(now.year - 1, now.month, now.day + 1).millisecondsSinceEpoch, 1),
        PeriodEntry('bejelentkezési időszak', DateTime(now.year, now.month, now.day - 2).millisecondsSinceEpoch, DateTime(now.year, now.month, now.day +7).millisecondsSinceEpoch, 1),
      ];
    }
    else if(storage.DataCache.getHasICSFile() ?? false){
      return [PeriodEntry('végleges tárgyjelentkezés', await ICSCalendar.getFirstEventStartMs(), await ICSCalendar.getFirstEventStartMs() + Duration(days: 365).inMilliseconds, 1)];
    }

    final activeTermId = termId ?? storage.DataCache.getSelectedTermId();

    // --- MODERN API ÁG ---
    if (storage.DataCache.getIsModernApi()) {
      try {
        final token = storage.DataCache.getAccessToken();
        String baseUrl = storage.DataCache.getInstituteUrl() ?? '';

        List<Term> terms = await TermsRequest.getTerms();
        String effectiveTermGuid = '';

        if (activeTermId != null && activeTermId.isNotEmpty) {
          for (var t in terms) {
            if (t.id == activeTermId || t.termName == activeTermId || t.termName == storage.DataCache.getSelectedTermName()) {
              effectiveTermGuid = t.id;
              break;
            }
          }
          if (effectiveTermGuid.isEmpty && activeTermId.contains('-') && activeTermId.length > 20) {
            effectiveTermGuid = activeTermId;
          }
        }

        if (effectiveTermGuid.isEmpty && terms.isNotEmpty) {
          effectiveTermGuid = terms.last.id;
        }

        if (effectiveTermGuid.isEmpty) return null;

        // 3. Időszakok lekérése az adott félévhez
        String periodsUrlStr = "$baseUrl/api/Periods/GetPeriods?sortAndPage.firstRow=0&sortAndPage.lastRow=50&sortAndPage.fromDate=asc";
        if (effectiveTermGuid.isNotEmpty) {
          periodsUrlStr = "$baseUrl/api/Periods/GetPeriods?request.termId=$effectiveTermGuid&sortAndPage.firstRow=0&sortAndPage.lastRow=50&sortAndPage.fromDate=asc";
        }
        final periodsUrl = Uri.parse(periodsUrlStr);
        final periodsResponse = await _APIRequest.getRequest(periodsUrl, bearerToken: token ?? "");
        var periodsDecoded = conv.json.decode(periodsResponse);

        if ((periodsDecoded['data'] == null || (periodsDecoded['data'] is List && (periodsDecoded['data'] as List).isEmpty)) && effectiveTermGuid.isNotEmpty) {
          final fallbackUrl = Uri.parse("$baseUrl/api/Periods/GetPeriods?sortAndPage.firstRow=0&sortAndPage.lastRow=50&sortAndPage.fromDate=asc");
          final fallbackRes = await _APIRequest.getRequest(fallbackUrl, bearerToken: token ?? "");
          final fbDecoded = conv.json.decode(fallbackRes);
          if (fbDecoded['data'] != null && fbDecoded['data'] is List && (fbDecoded['data'] as List).isNotEmpty) {
            periodsDecoded = fbDecoded;
          }
        }

        if (periodsDecoded is! Map || !periodsDecoded.containsKey('data') || periodsDecoded['data'] is! List) {
          return null;
        }

        List<PeriodEntry> modernPeriods = [];
        for (var item in periodsDecoded['data']) {
          final fromStr = item['fromDate']?.toString();
          final toStr = item['toDate']?.toString();
          if (fromStr == null || toStr == null) continue;

          final fromEpoch = DateTime.tryParse(fromStr)?.millisecondsSinceEpoch ?? 0;
          final toEpoch = DateTime.tryParse(toStr)?.millisecondsSinceEpoch ?? 0;

          final pName = item['periodName']?.toString() ?? item['periodType']?.toString() ?? 'Ismeretlen időszak';

          modernPeriods.add(PeriodEntry(
              pName,
              fromEpoch,
              toEpoch,
              1 // partOfSemester fake adat (nem használja igazán a UI)
          ));
        }
        return modernPeriods;

      } catch (e) {
        debug.log("Hiba a modern időszakok lekérésekor: $e");
        return null;
      }
    }

    // --- RÉGI API ÁG ---
    try {
      List<Term> terms = [];
      if (activeTermId != null && activeTermId.isNotEmpty) {
        terms = [Term(activeTermId, storage.DataCache.getSelectedTermName() ?? '')];
      } else {
        terms = await TermsRequest.getTerms();
      }
      if (terms.isEmpty) return null;

      List<PeriodEntry> periods = <PeriodEntry>[];
      int cntperiod = terms.length;
      for (var term in terms) {
        final jsonresult = await _getPeriodJSon(term.intId);
        final decoded = conv.json.decode(jsonresult);
        if (decoded['PeriodList'] != null) {
          final result = decoded['PeriodList'] as List<dynamic>;
          for (var period in result) {
            final currPeriod = period as Map<String, dynamic>;
            periods.add(PeriodEntry(currPeriod['PeriodTypeName'], int.parse(currPeriod['FromDate'].toString().replaceAll('/Date(', '').replaceAll(')/', '')), int.parse(currPeriod['ToDate'].toString().replaceAll('/Date(', '').replaceAll(')/', '')), cntperiod));
          }
        }
        cntperiod--;
      }
      return periods;
    } catch (e) {
      debug.log("Hiba a régi időszakok lekérésekor: $e");
      return null;
    }
  }

  static Future<String> _getPeriodJSon(int termID) async{
    final username = storage.DataCache.getUsername();
    final password = storage.DataCache.getPassword();
    final url = Uri.parse(storage.DataCache.getInstituteUrl()! + URLs.PERIODS_URL);
    final json = conv.jsonEncode({
      "UserLogin": username,
      "Password": password,
      "PeriodTermID": termID,
      "TotalRowCount": -1
    });
    return await _APIRequest.postRequest(url, json);
  }
}

class MailRequest{
  static final Set<String> _markingReadInFlight = <String>{};

  static Future<int> getUnreadMessageCount() async {
    if (storage.DataCache.getIsDemoAccount()!) {
      await storage.DataCache.setUnreadMailCount(1);
      return 1;
    }
    if (storage.DataCache.getIsModernApi()) {
      try {
        final token = await _APIRequest.getSafeAccessToken();
        String baseUrl = storage.DataCache.getInstituteUrl() ?? '';
        final url = Uri.parse("$baseUrl/api/Message/GetUnreadedMessagesCount");
        final responseRaw = await _APIRequest.getRequest(url, bearerToken: token);
        final decoded = conv.json.decode(responseRaw);
        if (decoded is Map && decoded['data'] is Map && decoded['data']['count'] != null) {
          int count = (decoded['data']['count'] as num).toInt();
          await storage.DataCache.setUnreadMailCount(count);
          return count;
        }
      } catch (e) {
        debug.log("Hiba az olvasatlan üzenetek számának lekérésekor: $e");
      }
    }
    return storage.DataCache.getUnreadMailCount();
  }

  static Future<List<int>> getUnreadMessagesAndAllMessages()async{
    try{
      if (storage.DataCache.getIsModernApi()) {
        final unread = await getUnreadMessageCount();
        return [unread, 0, 0];
      }
      List<int> list = [];
      final json = await _getMailJson(0);
      var result = conv.json.decode(json)['NewMessagesNumber'];
      list.add(result);
      result = conv.json.decode(json)['TotalRowCount'];
      list.add(result);
      return list;
    }
    catch(_){
      return [0, 0, 0];
    }
  }

  static Future<List<MailEntry>?> getMails(int page) async{
    if(storage.DataCache.getIsDemoAccount()!){
      final now = DateTime.now();
      return <MailEntry>[
        MailEntry('Tárgy', 'Szöveg', 'DEMO feladó', now.subtract(const Duration(hours: 1)).millisecondsSinceEpoch, false, "0"),
        MailEntry('DEMO', 'Demo Demo Demo', 'DEMO feladó', now.subtract(const Duration(hours: 2)).millisecondsSinceEpoch, false, "1"),
      ];
    }
    else if(storage.DataCache.getHasICSFile() ?? false){
      return [];
    }

    if (storage.DataCache.getIsModernApi()) {
      try {
        final token = await _APIRequest.getSafeAccessToken();
        String baseUrl = storage.DataCache.getInstituteUrl() ?? '';

        int actualPage = page > 0 ? page - 1 : 0;
        int firstRow = actualPage * 20;
        int lastRow = firstRow + 20;

        final url = Uri.parse("$baseUrl/api/Message/GetReceivedMessages?firstRow=$firstRow&lastRow=$lastRow&filterType=0");
        final responseRaw = await _APIRequest.getRequest(url, bearerToken: token);
        final decoded = conv.json.decode(responseRaw);

        if (decoded is! Map || decoded['ErrorMessage'] != null || decoded['data'] == null || decoded['data']['receivedMessages'] is! List) {
          return null;
        }
        List<MailEntry> modernMails = [];
        for (var item in (decoded['data']['receivedMessages'] as List)) {
          if (item is! Map) continue;
          final rawId = item['messageId']?.toString().trim() ?? '';
          if (rawId.isEmpty) continue;
          final rawDate = item['lastPostDate']?.toString();
          final parsedDateMs = rawDate != null ? (DateTime.tryParse(rawDate)?.millisecondsSinceEpoch ?? 0) : 0;
          final unreadCount = (item['unreadedPostCount'] as num?)?.toInt() ?? 0;
          final detail = item['detail']?.toString().trim();
          modernMails.add(MailEntry(
            (item['subject']?.toString().trim().isNotEmpty == true)
                ? item['subject'].toString()
                : "Nincs tárgy",
            (detail != null && detail.isNotEmpty)
                ? detail
                : "A szöveg letöltéséhez kattints ide...",
            (item['senderName']?.toString().trim().isNotEmpty == true)
                ? item['senderName'].toString()
                : (item['isSystemMessage'] == true ? "Rendszerüzenet" : "Ismeretlen"),
            parsedDateMs,
            unreadCount == 0,
            rawId,
          ));
        }
        return modernMails;
      } catch (e) {
        debug.log("Hiba a modern üzenetek lekérésekor: $e");
        return null;
      }
    }

    try {
      final request = await _getMailJson(page);
      List<MailEntry> mails = getMailEntrysJson(request);
      return mails;
    } catch (e) {
      debug.log("Hiba a régi üzenetek lekérésekor: $e");
      return null;
    }
  }

  static Future<String> _getMailJson(int page)async{
    final username = storage.DataCache.getUsername();
    final password = storage.DataCache.getPassword();
    final url = Uri.parse(storage.DataCache.getInstituteUrl()! + URLs.MESSAGES_URL);
    final json = conv.jsonEncode({
      "UserLogin": username,
      "Password": password,
      "CurrentPage": page,
      "TotalRowCount": -1,
      "MessageID": 0,
      "MessageSortEnum": 0
    });
    return await _APIRequest.postRequest(url, json);
  }

  static List<MailEntry> getMailEntrysJson(String json){
    List<MailEntry> mails = [];
    final decoded = conv.json.decode(json);
    if (decoded['MessagesList'] == null) return [];
    final result = decoded['MessagesList'] as List<dynamic>;

    for(var item in result){
      mails.add(MailEntry(item['Subject'], removeBloatFromMail(item['Detail']), item['Name'], int.parse(item['SendDate'].toString().replaceAll('/Date(', '').replaceAll(')/', '')), !item['IsNew'], item['PersonMessageId'].toString()));
    }
    return mails;
  }

  static String removeBloatFromMail(String raw){
    var sanitised = raw.trim();
    sanitised = sanitised.replaceAll(RegExp(r'\.\w+\{[^}]*\}'), '');
    return sanitised.trim();
  }

  static Future<bool> setMailRead(String id, {String? postId, List<String>? knownUnreadPostIds}) async {
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) return false;
    if (storage.DataCache.getIsDemoAccount() ?? false) {
      await storage.DataCache.markMailIdReadInCache(trimmedId);
      await storage.DataCache.ensureMailIdsClaimed([trimmedId]);
      return true;
    }
    if (!storage.DataCache.getIsModernApi()) {
      return false;
    }
    if (_markingReadInFlight.contains(trimmedId)) {
      return true;
    }
    _markingReadInFlight.add(trimmedId);
    try {
      final token = await _APIRequest.getSafeAccessToken();
      String baseUrl = storage.DataCache.getInstituteUrl() ?? '';
      final targetPostIds = <String>[];
      if (postId != null && postId.trim().isNotEmpty) {
        targetPostIds.add(postId.trim());
      }
      if (knownUnreadPostIds != null) {
        for (final pid in knownUnreadPostIds) {
          final clean = pid.trim();
          if (clean.isNotEmpty && !targetPostIds.contains(clean)) {
            targetPostIds.add(clean);
          }
        }
      }

      if (targetPostIds.isEmpty) {
        // Verified endpoint from Burp log (message-makeitread.txt): GET /api/Messages/{id}/Posts
        final postsUrl = Uri.parse("$baseUrl/api/Messages/$trimmedId/Posts");
        final postsRaw = await _APIRequest.getRequest(postsUrl, bearerToken: token);
        final postsDecoded = conv.json.decode(postsRaw);
        if (postsDecoded is! Map || postsDecoded['ErrorMessage'] != null) {
          return false;
        }
        final postsData = postsDecoded['data'];
        if (postsData is Map && postsData['posts'] is List) {
          final postsList = postsData['posts'] as List<dynamic>;
          for (final p in postsList) {
            if (p is! Map) continue;
            final pid = p['postId']?.toString().trim();
            if (pid != null && pid.isNotEmpty && p['isRead'] != true) {
              if (!targetPostIds.contains(pid)) {
                targetPostIds.add(pid);
              }
            }
          }
          // All posts in this thread are already read on the server.
          if (targetPostIds.isEmpty && postsList.isNotEmpty) {
            final serverUnread = await getUnreadMessageCount();
            await storage.DataCache.markMailIdReadInCache(trimmedId, serverUnreadCount: serverUnread);
            await storage.DataCache.ensureMailIdsClaimed([trimmedId]);
            return true;
          }
        }
      }

      if (targetPostIds.isNotEmpty) {
        // Verified endpoint from Burp log (message-makeitread.txt): POST /api/Messages/{id}/Posts/Processed -> 204
        final processedUrl = Uri.parse("$baseUrl/api/Messages/$trimmedId/Posts/Processed");
        final body = conv.jsonEncode({"postIds": targetPostIds});
        final response = await _APIRequest.postRequestRawWithRetry(processedUrl, body);
        if (response.statusCode >= 200 && response.statusCode < 300) {
          final serverUnread = await getUnreadMessageCount();
          await storage.DataCache.markMailIdReadInCache(trimmedId, serverUnreadCount: serverUnread);
          await storage.DataCache.ensureMailIdsClaimed([trimmedId]);
          return true;
        }
        debug.log("setMailRead HTTP ${response.statusCode} for $trimmedId");
      }
      return false;
    } catch (e) {
      debug.log("Hiba az üzenet olvasottá tétele során: $e");
      return false;
    } finally {
      _markingReadInFlight.remove(trimmedId);
    }
  }

  static Future<void> bypassRequiredToReadMessages() async {
    if (!storage.DataCache.getIsModernApi()) return;
    try {
      final token = storage.DataCache.getAccessToken();
      if (token == null || token.isEmpty) return;
      final baseUrl = PetitionsRequest.getModernApiBase();
      final url = Uri.parse('$baseUrl/api/Message/SkipRequiredToReadMessages');
      await _APIRequest.postRequestRaw(
        url,
        '{}',
        bearerToken: token,
      );
    } catch (_) {}
  }

  static String _decodeHtmlBody(String rawHtml) {
    if (rawHtml.isEmpty) return '';
    String text = rawHtml
        .replaceAll(RegExp(r'<style[^>]*>[\s\S]*?</style>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<script[^>]*>[\s\S]*?</script>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<li[^>]*>', caseSensitive: false), '• ')
        .replaceAll(RegExp(r'</(p|div|li|tr|h[1-6])>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]*>'), '');
    const namedEntities = <String, String>{
      '&nbsp;': ' ',
      '&amp;': '&',
      '&lt;': '<',
      '&gt;': '>',
      '&quot;': '"',
      '&apos;': "'",
      '&#39;': "'",
      '&ndash;': '–',
      '&mdash;': '—',
      '&bull;': '•',
      '&aacute;': 'á',
      '&Aacute;': 'Á',
      '&eacute;': 'é',
      '&Eacute;': 'É',
      '&iacute;': 'í',
      '&Iacute;': 'Í',
      '&oacute;': 'ó',
      '&Oacute;': 'Ó',
      '&ouml;': 'ö',
      '&Ouml;': 'Ö',
      '&uacute;': 'ú',
      '&Uacute;': 'Ú',
      '&uuml;': 'ü',
      '&Uuml;': 'Ü',
      '&rsquo;': '’',
      '&lsquo;': '‘',
      '&rdquo;': '”',
      '&ldquo;': '“',
    };
    namedEntities.forEach((entity, char) {
      text = text.replaceAll(entity, char);
    });
    text = text.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
      final code = int.tryParse(m.group(1) ?? '');
      return (code != null && code > 0) ? String.fromCharCode(code) : '';
    });
    text = text.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
      final code = int.tryParse(m.group(1) ?? '', radix: 16);
      return (code != null && code > 0) ? String.fromCharCode(code) : '';
    });
    return text.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
  }

  static Future<String> getMailContent(String messageId, String oldDetails) async {
    final trimmedId = messageId.trim();
    if (storage.DataCache.getIsDemoAccount() ?? false) {
      return oldDetails;
    }

    final cachedBody = storage.DataCache.getCachedMailBody(trimmedId);
    if (!storage.DataCache.getHasNetwork()) {
      if (cachedBody != null && cachedBody.isNotEmpty) {
        return cachedBody;
      }
      if (oldDetails.isNotEmpty && !oldDetails.startsWith("A szöveg letöltéséhez")) {
        return oldDetails;
      }
      return "Offline módban az üzenet törzse csak a korábban már megnyitott leveleknél érhető el.";
    }

    if (storage.DataCache.getIsModernApi()) {
      try {
        final token = await _APIRequest.getSafeAccessToken();
        String baseUrl = storage.DataCache.getInstituteUrl() ?? '';
        // Verified endpoint from Burp log (message-makeitread.txt): GET /api/Messages/{messageId}/Posts
        final url = Uri.parse("$baseUrl/api/Messages/$trimmedId/Posts");

        String responseRaw = await _APIRequest.getRequest(url, bearerToken: token);

        if (responseRaw.contains("Hiba történt") ||
            responseRaw.contains('"statusCode":500') ||
            responseRaw.contains('"ErrorMessage"')) {
          await Future.delayed(const Duration(milliseconds: 350));
          final freshToken = await _APIRequest.getSafeAccessToken();
          responseRaw = await _APIRequest.getRequest(url, bearerToken: freshToken);
        }

        final decoded = conv.json.decode(responseRaw);
        if (decoded is Map && decoded['ErrorMessage'] != null) {
          if (cachedBody != null && cachedBody.isNotEmpty) return cachedBody;
          throw Exception(decoded['ErrorMessage'].toString());
        }

        if (decoded is Map &&
            decoded['data'] is Map &&
            decoded['data']['posts'] is List &&
            (decoded['data']['posts'] as List).isNotEmpty) {
          final postsList = decoded['data']['posts'] as List<dynamic>;

          // Collect all unread postIds in thread and acknowledge via verified setMailRead helper
          final unreadIds = <String>[];
          final formattedPosts = <String>[];
          for (var p in postsList) {
            if (p is! Map) continue;
            final pid = p['postId']?.toString().trim();
            if (pid != null && pid.isNotEmpty && p['isRead'] != true) {
              unreadIds.add(pid);
            }
            final rawHtml = (p['htmlText'] ?? p['text'] ?? p['body'] ?? p['content'] ?? '').toString();
            String decodedText = _decodeHtmlBody(rawHtml);
            if (decodedText.isEmpty) {
              final plain = (p['plainTextPreview'] ?? '').toString().trim();
              if (plain.isNotEmpty) {
                decodedText = plain;
              }
            }
            if (decodedText.isNotEmpty) {
              if (postsList.length > 1) {
                final author = (p['senderName'] ?? p['authorName'] ?? '').toString().trim();
                formattedPosts.add(author.isNotEmpty ? "[$author]\n$decodedText" : decodedText);
              } else {
                formattedPosts.add(decodedText);
              }
            }
          }
          if (unreadIds.isNotEmpty) {
            unawaited(setMailRead(trimmedId, knownUnreadPostIds: unreadIds));
          } else {
            await storage.DataCache.markMailIdReadInCache(trimmedId);
            await storage.DataCache.ensureMailIdsClaimed([trimmedId]);
          }
          final cleanText = formattedPosts.join('\n\n────────────────\n\n').trim();
          if (cleanText.isNotEmpty) {
            await storage.DataCache.setCachedMailBody(trimmedId, cleanText);
            return cleanText;
          }
          return cachedBody ?? "Az üzenet tartalma üres vagy nem tölthető be.";
        } else {
          if (cachedBody != null && cachedBody.isNotEmpty) return cachedBody;
          throw Exception("Az üzenet tartalma jelenleg nem tölthető be a szerverről.");
        }
      } catch (e) {
        if (cachedBody != null && cachedBody.isNotEmpty) {
          return cachedBody;
        }
        rethrow;
      }
    }
    return oldDetails;
  }
}
  
  class Term{
    String id;
    String termName;

    Term(dynamic id, this.termName) : id = id.toString();

    int get intId => int.tryParse(id) ?? 0;

    Map<String, dynamic> toMap() => {'id': id, 'termName': termName};
    factory Term.fromMap(Map<String, dynamic> map) => Term(map['id']?.toString() ?? '', map['termName']?.toString() ?? '');

    String serialize() => conv.jsonEncode(toMap());
    factory Term.deserialize(String str) => Term.fromMap(conv.jsonDecode(str));
  }
  
  class Subject{
    bool completed;
    int credit;
    int id;
    String name;
    int grade = 0;
    int failState = 0;
    String? subjectId;
    String? termId;
    String? subjectCode;
    String? resultName;
    String? statusText;
    String? requirementType;
    bool? hasPassed;

    Subject(
      this.completed,
      this.credit,
      this.name,
      this.id,
      this.grade,
      this.failState, {
      this.subjectId,
      this.termId,
      this.subjectCode,
      this.resultName,
      this.statusText,
      this.requirementType,
      this.hasPassed,
    });

    @override
    String toString() {
      return '$completed\n$credit\n$id\n$name\n$grade\n$failState'
          '\n${subjectId ?? ''}\n${termId ?? ''}\n${subjectCode ?? ''}'
          '\n${resultName ?? ''}\n${statusText ?? ''}\n${requirementType ?? ''}'
          '\n${hasPassed == null ? '' : hasPassed.toString()}';
    }

    Subject fillWithExisting(String existing){
      var data = existing.split('\n');
      if(data.length < 6){
        completed = false;
        credit = 0;
        id = 0;
        name = 'ERROR';
        grade = 0;
        failState = 1;
        return this;
      }
      completed = data[0].toLowerCase() == 'true';
      credit = int.tryParse(data[1]) ?? 0;
      id = int.tryParse(data[2]) ?? 0;
      name = data[3];
      grade = int.tryParse(data[4]) ?? 0;
      failState = int.tryParse(data[5]) ?? 0;
      if (data.length >= 13) {
        subjectId = data[6].isNotEmpty ? data[6] : null;
        termId = data[7].isNotEmpty ? data[7] : null;
        subjectCode = data[8].isNotEmpty ? data[8] : null;
        resultName = data[9].isNotEmpty ? data[9] : null;
        statusText = data[10].isNotEmpty ? data[10] : null;
        requirementType = data[11].isNotEmpty ? data[11] : null;
        hasPassed = data[12].isEmpty ? null : data[12].toLowerCase() == 'true';
      }
      return this;
    }
  }
  
  class Institute{
    late final String Name;
    late final String URL;
  
    Institute(String name, String url){
      Name = name;
      URL = url;
    }
  
    Uri getUrl() => Uri.parse(URL);
  }

  class StudentTrainingInfo {
    final String description;
    final String trainingCode;
    final String trainingName;
    final String trainingId;

    const StudentTrainingInfo({
      this.description = '',
      this.trainingCode = '',
      this.trainingName = '',
      this.trainingId = '',
    });

    @override
    String toString() => 'StudentTrainingInfo(desc: "$description", code: "$trainingCode", name: "$trainingName", id: "$trainingId")';
  }

class CalendarEntry {
  late int startEpoch;
  late int endEpoch;
  late String location;
  late String title;

  late int eventType;

  late String subjectCode;
  late String teacher;
  late String? courseType;
  late String? classInstanceId;
  late String? taskId;

  bool get isExam => eventType == 1;
  bool get isTask => eventType > 1;

  CalendarEntry(String start, String end, String loc, String rawTitle, bool oldIsExam) {
    startEpoch = int.parse(start);
    startEpoch = DateTime.fromMillisecondsSinceEpoch(startEpoch)
        .subtract(Duration(hours: (Generic.isDaylightSavings(DateTime.fromMillisecondsSinceEpoch(startEpoch)) ? 2 : 1)))
        .millisecondsSinceEpoch;

    endEpoch = int.parse(end);
    endEpoch = DateTime.fromMillisecondsSinceEpoch(endEpoch)
        .subtract(Duration(hours: (Generic.isDaylightSavings(DateTime.fromMillisecondsSinceEpoch(endEpoch)) ? 2 : 1)))
        .millisecondsSinceEpoch;

    location = loc;
    classInstanceId = null;
    eventType = oldIsExam ? 1 : 0;

    final regex = RegExp(r'\]([^(]+)\(');
    final match = regex.firstMatch(rawTitle);
    if (match != null) {
      title = match.group(1)!.replaceAll(']', '').replaceAll('(', '').replaceAll('\u0009', '').trim();
    } else {
      title = rawTitle;
    }

    final regex2 = RegExp(r'\(([^)]+)\)');
    final matches = regex2.allMatches(rawTitle).map((m) => m.group(1)!.trim()).toList();
    if (matches.isNotEmpty) {
      subjectCode = matches[0];
    } else {
      subjectCode = "-";
    }

    if (matches.length > 2) {
      courseType = matches[1];
      teacher = matches[2];
    } else if (matches.length > 1) {
      teacher = matches[1];
      courseType = null;
    } else {
      teacher = "-";
      courseType = null;
    }
  }

  // MODERN API
  CalendarEntry.fromModern({
    required this.startEpoch,
    required this.endEpoch,
    required this.location,
    required this.title,
    required this.eventType,
    required this.subjectCode,
    required this.teacher,
    this.courseType,
    this.classInstanceId,
    this.taskId,
  });

  @override
  String toString() {
    return '$startEpoch\n$endEpoch\n$location\n$title\n$eventType\n$teacher\n$subjectCode\n${classInstanceId ?? ""}\n${taskId ?? ""}\n${courseType ?? ""}';
  }

  CalendarEntry fillWithExisting(String existing) {
    var data = existing.split('\n');
    if (data.isEmpty || data.length < 7) return this;

    startEpoch = int.parse(data[0]);
    endEpoch = int.parse(data[1]);
    location = data[2];
    title = data[3];

    if (data[4] == 'true') {
      eventType = 1;
    } else if (data[4] == 'false') eventType = 0;
    else eventType = int.parse(data[4]);

    teacher = data[5];
    subjectCode = data[6];

    if (data.length >= 8 && data[7].trim().isNotEmpty) {
      classInstanceId = data[7].trim();
    } else { classInstanceId = null; }

    if (data.length >= 9 && data[8].trim().isNotEmpty) {
      taskId = data[8].trim();
    } else { taskId = null; }

    if (data.length >= 10 && data[9].trim().isNotEmpty) {
      courseType = data[9].trim();
    } else { courseType = null; }

    return this;
  }
}

class CashinEntry{
  late String ID;
  late int ammount;
  late int dueDateMs;
  late String comment;
  late bool completed = false;
  String? direction;
  String? note;
  String? currency;
  bool isIgnored = false;

  CashinEntry(this.ammount, this.dueDateMs, this.comment, this.ID, String completedStatus, {this.direction, this.note, this.currency, this.isIgnored = false}){
    final norm = completedStatus.toLowerCase();
    final isCancelled = norm.contains('erveny') || norm.contains('érvény') || norm.contains('sikertelen');
    if(!isCancelled && (
        norm.contains('teljes') ||
        norm.contains('kifizetett') ||
        norm.contains('penzugyileg igazolt') ||
        norm.contains('pénzügyileg igazolt') ||
        norm.contains('torolt') ||
        norm.contains('törölt'))){
      completed = true;
    }
  }

  @override
  String toString() {
    return '$ammount\n$dueDateMs\n$comment\n$completed\n$ID\n${direction ?? ''}\n${note ?? ''}\n${currency ?? ''}\n$isIgnored';
  }

  CashinEntry fillWithExisting(String existing){
    var data = existing.split('\n');
    if(data.isEmpty || data.length < 5){
      return this;
    }
    ammount = int.tryParse(data[0]) ?? 0;
    dueDateMs = int.tryParse(data[1]) ?? 0;
    comment = data[2];
    completed = bool.tryParse(data[3]) ?? false;
    ID = data[4];
    if (data.length > 5) direction = data[5].isNotEmpty ? data[5] : null;
    if (data.length > 6) note = data[6].isNotEmpty ? data[6] : null;
    if (data.length > 7) currency = data[7].isNotEmpty ? data[7] : null;
    if (data.length > 8) isIgnored = bool.tryParse(data[8]) ?? false;
    return this;
  }
}


  
  enum PeriodType{
    timetableRegistration,
    gradingTime,
    loginTime,
    pregivenGradingAccepting,
    timetableFinalization,
    coursesRegistration,
    nerdTime,
    examTime,
    signinTime,
    none
  }
  
  class PeriodEntry{
    late String name;
    late int startEpoch;
    late int endEpoch;
    late bool isActive;
    late int partofSemester;
    late PeriodType type;
  
    PeriodEntry(this.name, int startEpoch, int endEpoch, this.partofSemester){
      final startEp = DateTime.fromMillisecondsSinceEpoch(startEpoch);
      final correctedStartEpoch = DateTime(startEp.year, startEp.month, startEp.day);
      this.startEpoch = correctedStartEpoch.millisecondsSinceEpoch;
  
      final endEp = DateTime.fromMillisecondsSinceEpoch(endEpoch).add(const Duration(days: 1)); // last day counts too
      var correctedEndEpoch = DateTime(endEp.year, endEp.month, endEp.day);
      final isOverflowedByOneDay = endEp.add(Duration(minutes: 1)).hour == 1;
      if(isOverflowedByOneDay){
        correctedEndEpoch = correctedEndEpoch.subtract(Duration(days: 1));
      }
      this.endEpoch = correctedEndEpoch.millisecondsSinceEpoch;
  
  
      fillIsActiveStatus();
    }
  
    @override
    String toString() {
      return '$name\n$startEpoch\n$endEpoch\n$partofSemester';
    }
  
    String getValue(){
      return '$startEpoch-$endEpoch';
    }
  
    PeriodEntry fillWithExisting(String existing){
      var data = existing.split('\n');
      if(data.isEmpty || data.length < 4){
        return this;
      }
      name = data[0];
      startEpoch = int.tryParse(data[1]) ?? 0;
      endEpoch = int.parse(data[2]);
      partofSemester = int.parse(data[3]);
      fillIsActiveStatus();
      return this;
    }
  
    void fillIsActiveStatus() {
      final now = DateTime.now().millisecondsSinceEpoch;
      isActive = (startEpoch <= now && now <= endEpoch);

      final lower = name.toLowerCase().trim();
      if (lower.contains('előzetes tárgyjelentkezés') || lower.contains('tárgyfelvétel')) {
        type = PeriodType.timetableRegistration;
      } else if (lower.contains('jegybeírás') || lower.contains('értékelés')) {
        type = PeriodType.gradingTime;
      } else if (lower.contains('bejelentkezés') || lower.contains('regisztráció')) {
        type = PeriodType.loginTime;
      } else if (lower.contains('megajánlott jegy')) {
        type = PeriodType.pregivenGradingAccepting;
      } else if (lower.contains('végleges tárgyjelentkezés')) {
        type = PeriodType.timetableFinalization;
      } else if (lower.contains('kurzusjelentkezés') || lower.contains('kurzusfelvétel')) {
        type = PeriodType.coursesRegistration;
      } else if (lower.contains('szorgalmi')) {
        type = PeriodType.nerdTime;
      } else if (lower.contains('vizsga')) {
        type = PeriodType.examTime;
      } else if (lower.contains('beiratkozás')) {
        type = PeriodType.signinTime;
      } else {
        type = PeriodType.none;
      }
    }
  }

  class MailEntry{
    String subject;
    String detail;
    String senderName;
    int sendDateMs;
    bool isRead;
    String ID;

    MailEntry(this.subject, this.detail, this.senderName, this.sendDateMs, this.isRead, this.ID);

    @override
    String toString() {
      return '$subject\u0000$detail\u0000$senderName\u0000$sendDateMs\u0000$isRead\u0000$ID';
    }

    MailEntry fillWithExisting(String existing){
      var data = existing.split('\u0000');
      if(data.isEmpty || data.length < 6){
        return this;
      }
      subject = data[0];
      detail = data[1];
      senderName = data[2];
      sendDateMs = int.tryParse(data[3]) ?? 0;
      isRead = data[4].toLowerCase() == 'true';
      ID = data[5];
      return this;
    }
  }
  
  class Generic {
    static Future<String> getSafeAccessToken() => _APIRequest.getSafeAccessToken();
    static Future<bool> tryTokenRefresh() => _APIRequest.tryTokenRefresh();

    static String reactionForAvg(double avg) {
      if (avg >= 5.0) {
        return "💀";
      }
      else if (avg >= 4.25) {
        return "🤓";
      }
      else if (avg >= 3.75) {
        return "😌";
      }
      else if (avg >= 2.75) {
        return "😐";
      }
      else if (avg >= 2) {
        return "😬";
      }
      else if (avg > 0) {
        return "🤡";
      }
      else {
        return '🤗';
      }
    }

    static String monthToText(int month) {
      switch (month) {
        case 1:
          return AppStrings.getLanguagePack().api_monthJan_Universal;
        case 2:
          return AppStrings.getLanguagePack().api_monthFeb_Universal;
        case 3:
          return AppStrings.getLanguagePack().api_monthMar_Universal;
        case 4:
          return AppStrings.getLanguagePack().api_monthApr_Universal;
        case 5:
          return AppStrings.getLanguagePack().api_monthMay_Universal;
        case 6:
          return AppStrings.getLanguagePack().api_monthJun_Universal;
        case 7:
          return AppStrings.getLanguagePack().api_monthJul_Universal;
        case 8:
          return AppStrings.getLanguagePack().api_monthAug_Universal;
        case 9:
          return AppStrings.getLanguagePack().api_monthSep_Universal;
        case 10:
          return AppStrings.getLanguagePack().api_monthOkt_Universal;
        case 11:
          return AppStrings.getLanguagePack().api_monthNov_Universal;
        case 12:
          return AppStrings.getLanguagePack().api_monthDec_Universal;
      }
      return "NULL";
    }

    static String dayToText(int day){
      switch(day){
        case 1:
          return AppStrings.getLanguagePack().api_dayMon_Universal;
        case 2:
          return AppStrings.getLanguagePack().api_dayTue_Universal;
        case 3:
          return AppStrings.getLanguagePack().api_dayWed_Universal;
        case 4:
          return AppStrings.getLanguagePack().api_dayThu_Universal;
        case 5:
          return AppStrings.getLanguagePack().api_dayFri_Universal;
        case 6:
          return AppStrings.getLanguagePack().api_daySat_Universal;
        case 7:
          return AppStrings.getLanguagePack().api_daySun_Universal;
        default:
          return '';
      }
    }

    static String capitalizePeriodText(String periodName) {
      final chars = periodName
          .toLowerCase()
          .trim()
          .characters
          .toList();
      String str = '';
      int idx = 0;
      bool setNexttoCapitalize = false;
      for (var item in chars) {
        if (idx == 0 || setNexttoCapitalize) {
          str += item.toUpperCase();
          idx++;
          setNexttoCapitalize = false;
          continue;
        }
        if (item == ' ') {
          setNexttoCapitalize = true;
        }
        str += item;
        idx++;
      }
      return str;
    }

    static String randomLoadingComment(bool familyFriendlyMode) {
      if (!familyFriendlyMode) {
        final gen = Random().nextInt(100) % 7;
        switch (gen) {
          case 0:
            return AppStrings.getLanguagePack().api_loadingScreenHintFriendly1_Universal;
          case 1:
            return AppStrings.getLanguagePack().api_loadingScreenHintFriendly2_Universal;
          case 2:
            return AppStrings.getLanguagePack().api_loadingScreenHintFriendly3_Universal;
          case 3:
            return AppStrings.getLanguagePack().api_loadingScreenHintFriendly4_Universal;
          case 4:
            return AppStrings.getLanguagePack().api_loadingScreenHintFriendly5_Universal;
          case 5:
            return AppStrings.getLanguagePack().api_loadingScreenHintFriendly6_Universal;
          case 6:
            return AppStrings.getLanguagePack().api_loadingScreenHintFriendly7_Universal;
          default:
            return 'Neptun 2';
        }
      }
      final gen = Random().nextInt(100) % 7;
      switch (gen) {
        case 0:
          return AppStrings.getLanguagePack().api_loadingScreenHint1_Universal;
        case 1:
          return AppStrings.getLanguagePack().api_loadingScreenHint2_Universal;
        case 2:
          return AppStrings.getLanguagePack().api_loadingScreenHint3_Universal;
        case 3:
          return AppStrings.getLanguagePack().api_loadingScreenHint4_Universal;
        case 4:
          return AppStrings.getLanguagePack().api_loadingScreenHint5_Universal;
        case 5:
          return AppStrings.getLanguagePack().api_loadingScreenHint6_Universal;
        case 6:
          return AppStrings.getLanguagePack().api_loadingScreenHint7_Universal;
        default:
          return 'Neptun 2';
      }
    }
    static String randomLoadingCommentMini(bool familyFriendlyMode) {
      if (!familyFriendlyMode) {
        final gen = Random().nextInt(100) % 4;
        switch (gen) {
          case 0:
            return AppStrings.getLanguagePack().api_loadingScreenHintFriendlyMini1_Universal;
          case 1:
            return AppStrings.getLanguagePack().api_loadingScreenHintFriendlyMini2_Universal;
          case 2:
            return AppStrings.getLanguagePack().api_loadingScreenHintFriendlyMini3_Universal;
          case 3:
            return AppStrings.getLanguagePack().api_loadingScreenHintFriendlyMini4_Universal;
          default:
            return 'Neptun 2';
        }
      }
      final gen = Random().nextInt(100) % 3;
      switch (gen) {
        case 0:
          return AppStrings.getLanguagePack().api_loadingScreenHintMini1_Universal;
        case 1:
          return AppStrings.getLanguagePack().api_loadingScreenHintMini2_Universal;
        case 2:
          return AppStrings.getLanguagePack().api_loadingScreenHintMini3_Universal;
        default:
          return 'Neptun 2';
      }
    }

    static List<InlineSpan> textToInlineSpan(String text) {
      List<InlineSpan> spans = [];

      final htmlLink = RegExp(r'<a[^>]*>(.*?)</a>|https?://\S+|mailto:\S+');

      // Split the text at anchor tags using the regex pattern
      List<String> matches = htmlLink.allMatches(text)
          .map((m) => m.group(0)!)
          .toList();
      List<String> parts = text.split(htmlLink);

      for (int i = 0; i < parts.length; i++) {
        spans.add(TextSpan(text: parts[i]));
        if (i < matches.length) {
          if (matches[i].startsWith('<a')) {
            final htmlLink2 = RegExp(r'>(.*?)</a>');
            final match = htmlLink2.firstMatch(matches[i]);
            if (match == null) {
              continue;
            }
            String newText = match.group(1)!;

            final htmlLink3 = RegExp(r'''href=["'](.*?)["']''', caseSensitive: false);
            final hrefMatch = htmlLink3.firstMatch(matches[i]);
            if (hrefMatch == null) {
              spans.add(TextSpan(text: newText));
              continue;
            }
            final url = hrefMatch.group(1)!.trim();

            // Phishing / Link-target mismatch detection:
            // Ha a látható szöveg egy URL-nek látszik, de a tényleges célcím más domainre mutat,
            // jelezzük a valódi célállomást a megtévesztés ellen.
            String displayText = newText;
            final textUri = Uri.tryParse(newText.trim());
            final targetUri = Uri.tryParse(url);
            if (textUri != null && (textUri.scheme == 'http' || textUri.scheme == 'https') && textUri.hasAuthority &&
                targetUri != null && (targetUri.scheme == 'http' || targetUri.scheme == 'https') && targetUri.hasAuthority) {
              if (textUri.host.toLowerCase() != targetUri.host.toLowerCase()) {
                displayText = "$newText [➔ ${targetUri.host}]";
              }
            }

            spans.add(ClickableTextSpan.getNewClickableSpan(
                ClickableTextSpan.getNewOpenLinkCallback(url), displayText,
                ClickableTextSpan.getStockStyle()));
          }
          else {
            // Handle URLs
            String url = matches[i];
            spans.add(ClickableTextSpan.getNewClickableSpan(
                ClickableTextSpan.getNewOpenLinkCallback(url), url,
                ClickableTextSpan.getStockStyle()));
          }
        }
      }

      return spans;
    }

    static void setupDaylightSavingsTime(){
      final now = DateTime.now();
      var probableSunday = DateTime(now.year, 3, 31, 0, 0, 0);
      if(probableSunday.weekday == 7){
        daylightSavingsTimeFrom = probableSunday;
      }
      else{
        daylightSavingsTimeFrom = probableSunday.subtract(Duration(days: probableSunday.weekday));
        if(daylightSavingsTimeFrom.hour != 0){
          daylightSavingsTimeFrom = DateTime(daylightSavingsTimeFrom.year, daylightSavingsTimeFrom.month, daylightSavingsTimeFrom.day + 1);
        }
      }

      probableSunday = DateTime(now.year, 10, 31, 0, 0, 0);
      if(probableSunday.weekday == 7){
        daylightSavingsTimeTo = probableSunday;
      }
      else{
        daylightSavingsTimeTo = probableSunday.subtract(Duration(days: probableSunday.weekday));
      }
    }

    static DateTime daylightSavingsTimeFrom = DateTime(DateTime.now().year, 3, 31, 0, 0, 0);
    static DateTime daylightSavingsTimeTo = DateTime(DateTime.now().year, 10, 27, 0, 0, 0);

    static bool isDaylightSavings(DateTime time){
      return (daylightSavingsTimeFrom.microsecondsSinceEpoch < time.microsecondsSinceEpoch && time.microsecondsSinceEpoch < daylightSavingsTimeTo.microsecondsSinceEpoch);
    }
  }

  class Language{
    static Future<bool> checkSupportedUserLanguage()async{
      final deviceLang = Platform.localeName.split('_')[0].toLowerCase();
      // check language
      final allLang = await Language.getAllLanguages();
      return Language.getHasLanguageById(allLang, deviceLang);
    }

    static bool getHasLanguageById(List<LangPackMap>? languages, String neededId){
      if(languages == null){
        return false;
      }
      for(var item in languages){
        if(item.langId == neededId){
          return true;
        }
      }
      return false;
    }

    static Future<LanguagePack?> getLanguagePackById(List<LangPackMap>? languages, String neededID)async{
      if(languages == null){
        return null;
      }
      String? langUrl;
      for(var item in languages){
        if(item.langId == neededID){
          langUrl = item.langURL;
          break;
        }
      }
      if(langUrl == null){
        return null;
      }

      if (!URLs.isTrustedPackUrl(langUrl)) {
        return null;
      }
      final url = Uri.parse(langUrl);
      final response = await http.get(url);
      if (response.statusCode != 200) {
        return null;
      }
      return LanguagePack.fromJson(neededID, response.body, (){}); // auto registers itself, as its downloaded, no need for the callback, def not invalid as it has just been downloaded
    }

    static List<LangPackMap>? _langMapCache;
    static List<LangPackMap> getAllLanguagesWithNative(){
      final nativeList = <LangPackMap>[
        LangPackMap(langName: 'Magyar', langId: 'hu', langURL: '', langFlag: '🇭🇺'),
        LangPackMap(langName: 'English', langId: 'en', langURL: '', langFlag: '🇺🇸/🇬🇧')];

      if(!DataCache.getHasNetwork()){
        return nativeList;
      }
      return nativeList + (_langMapCache == null ? <LangPackMap>[].toList() : _langMapCache!);
    }

    static Future<List<LangPackMap>?> getAllLanguages()async{
      if(_langMapCache != null){
        return _langMapCache;
      }
      try {
        final url = Uri.parse('https://raw.githubusercontent.com/zoligamer/Jupiter/refs/heads/main/Languages/supportedLanguages.json');
        final response = await http.get(url).timeout(const Duration(seconds: 5));

        if (response.statusCode != 200) {
          return null;
        }

        Map<String, dynamic> jsonMap = conv.json.decode(response.body);
        final allLangItems = jsonMap['languagesMap'] as List<dynamic>;
        final List<LangPackMap> langPacksRoot = [];
        for (var item in allLangItems){
          if (item is Map<String, dynamic>) {
            final packUrl = item['langURL']?.toString() ?? '';
            if (packUrl.isEmpty || URLs.isTrustedPackUrl(packUrl)) {
              langPacksRoot.add(LangPackMap.fromMap(item));
            }
          }
        }
        _langMapCache = langPacksRoot;
        return langPacksRoot;
      } catch (e) {
        return null;
      }
    }
  }

  class LangPackMap{
    final String langName;
    final String langFlag;
    final String langId;
    final String langURL;

    const LangPackMap({required this.langName, required this.langId, required this.langURL, required this.langFlag});

    static LangPackMap fromMap(Map<String, dynamic> json){
      return LangPackMap(langName: json['langName'], langId: json['langId'], langURL: json['langURL'], langFlag: json['langFlag']);
    }
  }

  class Coloring{
    static List<ThemePackMap>? _themeMapCache;

    static List<ThemePackMap>? getAllThemesCache(){
      return _themeMapCache;
    }

    static Future<List<ThemePackMap>?> getAllThemes()async{
      if(_themeMapCache != null){
        return _themeMapCache;
      }
      try {
        final url = Uri.parse('https://raw.githubusercontent.com/zoligamer/Jupiter/refs/heads/main/Themes/supportedThemes.json');
        final response = await http.get(url).timeout(const Duration(seconds: 5));

        if (response.statusCode != 200) {
          return null;
        }

        Map<String, dynamic> jsonMap = conv.json.decode(response.body);
        final allThemeItems = jsonMap['themesMap'] as List<dynamic>;
        final List<ThemePackMap> themePacksRoot = [];
        for (var item in allThemeItems){
          if (item is Map<String, dynamic>) {
            final packUrl = item['themeUrl']?.toString() ?? '';
            if (packUrl.isEmpty || URLs.isTrustedPackUrl(packUrl)) {
              themePacksRoot.add(ThemePackMap.fromMap(item));
            }
          }
        }
        _themeMapCache = themePacksRoot;
        return themePacksRoot;
      } catch (e) {
        return null;
      }
    }

    static Future<AppPalette?> getThemePackById(List<ThemePackMap>? themes, String neededID)async{
      if(themes == null){
        return null;
      }
      String? themeUrl;
      for(var item in themes){
        if(item.themeName == neededID){
          themeUrl = item.themeUrl;
          break;
        }
      }
      if(themeUrl == null){
        return null;
      }

      if (!URLs.isTrustedPackUrl(themeUrl)) {
        return null;
      }
      final url = Uri.parse(themeUrl);
      final response = await http.get(url);
      if (response.statusCode != 200) {
        return null;
      }
      return AppPalette.fromJson(response.body, (){}); // auto registers itself, as its downloaded, no need for the callback, def not invalid as it has just been downloaded
    }
  }

  class ThemePackMap{
    final String themeName;
    final String themeUrl;
    final Color themepackAccent;

    const ThemePackMap({required this.themeName, required this.themeUrl, required this.themepackAccent});

    static ThemePackMap fromMap(Map<String, dynamic> json){
      return ThemePackMap(themeName: json['themeName'], themeUrl: json['themeURL'], themepackAccent: Color(json['themeAccent']));
    }
  }

  class PetitionCounts {
    final int availableCount;
    final int startedCount;
    final int sentBackToCorrectionCount;
    final int submittedCount;

    const PetitionCounts({
      required this.availableCount,
      required this.startedCount,
      required this.sentBackToCorrectionCount,
      required this.submittedCount,
    });

    factory PetitionCounts.fromJson(Map<String, dynamic> json) {
      return PetitionCounts(
        availableCount: json['availableCount'] ?? 0,
        startedCount: json['startedCount'] ?? 0,
        sentBackToCorrectionCount: json['sentBackToCorrectionCount'] ?? 0,
        submittedCount: json['submittedCount'] ?? 0,
      );
    }

    Map<String, dynamic> toJson() => {
      'availableCount': availableCount,
      'startedCount': startedCount,
      'sentBackToCorrectionCount': sentBackToCorrectionCount,
      'submittedCount': submittedCount,
    };
  }

  class PetitionTemplate {
    final String requestFormTemplateId;
    final String templateName;
    final String? validFrom;
    final String? validTo;
    final String? feeInformation;

    const PetitionTemplate({
      required this.requestFormTemplateId,
      required this.templateName,
      this.validFrom,
      this.validTo,
      this.feeInformation,
    });

    static String parseFeeInformation(dynamic fee) {
      if (fee == null) return '';
      if (fee is Map) {
        final feeVal = fee['feeValue'] ?? fee['fee'] ?? fee['amount'];
        final feeCurr = fee['feeCurrency'] ?? fee['currency'] ?? 'Ft';
        if (feeVal != null) {
          final numVal = double.tryParse(feeVal.toString()) ?? 0;
          if (numVal <= 0) return 'Ingyenes';
          final formatted = numVal == numVal.toInt() ? numVal.toInt().toString() : numVal.toStringAsFixed(0);
          final spaceFormatted = formatted.replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]} ');
          return 'Díj: $spaceFormatted ${feeCurr == 'HUF' ? 'Ft' : feeCurr}';
        }
      }
      final str = fee.toString().trim();
      if (str.isEmpty || str == 'null') return '';
      if (str.startsWith('{') && str.contains('feeValue')) {
        try {
          final feeMatch = RegExp(r'feeValue:\s*([0-9\.]+)').firstMatch(str) ?? RegExp(r'"feeValue":\s*([0-9\.]+)').firstMatch(str);
          final currMatch = RegExp(r'feeCurrency:\s*([A-Za-z]+)').firstMatch(str) ?? RegExp(r'"feeCurrency":\s*"([^"]+)"').firstMatch(str);
          if (feeMatch != null) {
            final numVal = double.tryParse(feeMatch.group(1) ?? '0') ?? 0;
            if (numVal <= 0) return 'Ingyenes';
            final curr = currMatch?.group(1) ?? 'Ft';
            final formatted = numVal == numVal.toInt() ? numVal.toInt().toString() : numVal.toStringAsFixed(0);
            final spaceFormatted = formatted.replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]} ');
            return 'Díj: $spaceFormatted ${curr == 'HUF' ? 'Ft' : curr}';
          }
        } catch (_) {}
      }
      return str;
    }

    factory PetitionTemplate.fromJson(Map<String, dynamic> json) {
      return PetitionTemplate(
        requestFormTemplateId: json['requestFormTemplateId']?.toString() ?? '',
        templateName: json['templateName']?.toString() ?? '',
        validFrom: json['validFrom']?.toString(),
        validTo: json['validTo']?.toString(),
        feeInformation: parseFeeInformation(json['feeInformation']),
      );
    }

    Map<String, dynamic> toJson() {
      return {
        'requestFormTemplateId': requestFormTemplateId,
        'templateName': templateName,
        'validFrom': validFrom,
        'validTo': validTo,
        'feeInformation': feeInformation,
      };
    }
  }

  class StartedPetition {
    final String requestFormTemplateId;
    final String templateName;
    final String? lastModified;
    final String? validFrom;
    final String? validTo;
    final String? feeInformation;
    final String? requestFormId;

    const StartedPetition({
      required this.requestFormTemplateId,
      required this.templateName,
      this.lastModified,
      this.validFrom,
      this.validTo,
      this.feeInformation,
      this.requestFormId,
    });

    factory StartedPetition.fromJson(Map<String, dynamic> json) {
      return StartedPetition(
        requestFormTemplateId: json['requestFormTemplateId']?.toString() ?? '',
        templateName: json['templateName']?.toString() ?? '',
        lastModified: json['lastModified']?.toString(),
        validFrom: json['validFrom']?.toString(),
        validTo: json['validTo']?.toString(),
        feeInformation: PetitionTemplate.parseFeeInformation(json['feeInformation']),
        requestFormId: json['requestFormId']?.toString(),
      );
    }

    Map<String, dynamic> toJson() {
      return {
        'requestFormTemplateId': requestFormTemplateId,
        'templateName': templateName,
        'lastModified': lastModified,
        'validFrom': validFrom,
        'validTo': validTo,
        'feeInformation': feeInformation,
        'requestFormId': requestFormId,
      };
    }
  }

  class SubmittedPetition {
    final String requestFormId;
    final String templateName;
    final String? submissionDate;
    final String requestFormIdentifier;
    final bool sentBackToCorrection;
    final String statusText;
    final int statusType;

    const SubmittedPetition({
      required this.requestFormId,
      required this.templateName,
      this.submissionDate,
      required this.requestFormIdentifier,
      this.sentBackToCorrection = false,
      this.statusText = '',
      this.statusType = 0,
    });

    factory SubmittedPetition.fromJson(Map<String, dynamic> json) {
      String status = '';
      int type = 0;
      if (json['uiDisplayState'] != null && json['uiDisplayState'] is Map) {
        final ui = json['uiDisplayState'];
        type = ui['type'] ?? 0;
        if (ui['reasons'] != null && ui['reasons'] is List && (ui['reasons'] as List).isNotEmpty) {
          status = (ui['reasons'] as List).join(', ');
        }
      }
      if (status.isEmpty) {
        status = json['statusText']?.toString() ?? '';
      }

      return SubmittedPetition(
        requestFormId: json['requestFormId']?.toString() ?? '',
        templateName: json['templateName']?.toString() ?? '',
        submissionDate: json['submissionDate']?.toString(),
        requestFormIdentifier: json['requestFormIdentifier']?.toString() ?? '',
        sentBackToCorrection: json['sentBackToCorrection'] == true,
        statusText: status,
        statusType: type,
      );
    }

    Map<String, dynamic> toJson() {
      return {
        'requestFormId': requestFormId,
        'templateName': templateName,
        'submissionDate': submissionDate,
        'requestFormIdentifier': requestFormIdentifier,
        'sentBackToCorrection': sentBackToCorrection,
        'statusText': statusText,
        'statusType': statusType,
      };
    }
  }

  class PetitionsRequest {
    static String getModernApiBase() {
      String raw = storage.DataCache.getInstituteUrl() ?? '';
      raw = raw.replaceAll(RegExp(r'/login(\.aspx)?$', caseSensitive: false), '');
      raw = raw.replaceAll(RegExp(r'/MobileService\.svc.*$', caseSensitive: false), '');
      if (raw.endsWith('/')) raw = raw.substring(0, raw.length - 1);

      // Ha már szerepel benne a /hallgato vagy /ujhallgato (pl. Semmelweis: /hallgato, Óbuda: /ujhallgato), megtartjuk
      if (raw.toLowerCase().contains('/hallgato') || raw.toLowerCase().contains('/ujhallgato')) {
        return raw;
      }
      return '$raw/ujhallgato';
    }

    static PetitionCounts? getCachedPetitionCounts() {
      final raw = storage.DataCache.getCachedPetitionCountsRaw();
      if (raw == null || raw.isEmpty) return null;
      try {
        final dec = conv.jsonDecode(raw);
        if (dec is Map<String, dynamic>) {
          return PetitionCounts.fromJson(dec);
        }
      } catch (_) {}
      return null;
    }

    static Future<PetitionCounts?> getPetitionCounts() async {
      try {
        final baseUrl = getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.PETITIONS_COUNT_URL}');
        final responseBody = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(responseBody);
        if (decoded['data'] != null) {
          final counts = PetitionCounts.fromJson(decoded['data']);
          await storage.DataCache.setCachedPetitionCountsRaw(conv.jsonEncode(counts.toJson()));
          return counts;
        }
      } catch (e) {
        debug.log('Error fetching petition counts: $e');
      }
      return null;
    }

    static Future<List<PetitionTemplate>?> getAvailableTemplates({int firstRow = 0, int lastRow = 100}) async {
      try {
        final baseUrl = getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.PETITIONS_TEMPLATES_URL}?sortAndPage.firstRow=$firstRow&sortAndPage.lastRow=$lastRow&sortAndPage.templateName=asc');
        final responseBody = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(responseBody);
        if (decoded['data'] != null && decoded['data'] is List) {
          final list = (decoded['data'] as List).map((item) => PetitionTemplate.fromJson(item)).toList();
          return list;
        }
      } catch (e) {
        debug.log('Error fetching petition templates: $e');
      }
      return null;
    }

    static Future<List<SubmittedPetition>?> getSubmittedPetitions({int firstRow = 0, int lastRow = 100}) async {
      try {
        final baseUrl = getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.PETITIONS_SUBMITTED_URL}?sortAndPage.firstRow=$firstRow&sortAndPage.lastRow=$lastRow&sortAndPage.submissionDate=desc');
        final responseBody = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(responseBody);
        if (decoded['data'] != null && decoded['data'] is List) {
          final list = (decoded['data'] as List).map((item) => SubmittedPetition.fromJson(item)).toList();
          return list;
        }
      } catch (e) {
        debug.log('Error fetching submitted petitions: $e');
      }
      return null;
    }

    static Future<Map<String, dynamic>?> getStudentRequestForm(String templateId) async {
      try {
        final baseUrl = getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.PETITIONS_GET_FORM_URL}?requestFormTemplateId=$templateId');
        final responseBody = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(responseBody);
        if (decoded['data'] != null) {
          return decoded['data'] as Map<String, dynamic>;
        }
      } catch (e) {
        debug.log('Error fetching student request form: $e');
      }
      return null;
    }

    static Future<bool> savePageAndStepNext(List<Map<String, String>> formData) async {
      try {
        final baseUrl = getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.PETITIONS_SAVE_PAGE_URL}');
        final body = conv.jsonEncode({'formData': formData});
        final responseBody = await _APIRequest.postRequestWithRetry(url, body);
        final decoded = conv.jsonDecode(responseBody);
        return decoded['ErrorMessage'] == null;
      } catch (e) {
        debug.log('Error saving petition page: $e');
      }
      return false;
    }

    static Future<Map<String, dynamic>?> getCurrentPage() async {
      try {
        final baseUrl = getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.PETITIONS_CURRENT_PAGE_URL}');
        final responseBody = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(responseBody);
        if (decoded['data'] != null) {
          return decoded['data'] as Map<String, dynamic>;
        }
      } catch (e) {
        debug.log('Error fetching current page: $e');
      }
      return null;
    }

    static Future<String?> submitPetition() async {
      try {
        final baseUrl = getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.PETITIONS_SUBMIT_URL}');
        final responseBody = await _APIRequest.postRequestWithRetry(url, '{}');
        final decoded = conv.jsonDecode(responseBody);
        if (decoded['notification'] != null && decoded['notification'] is List && (decoded['notification'] as List).isNotEmpty) {
          return decoded['notification'][0]['description']?.toString();
        }
        return 'OK';
      } catch (e) {
        debug.log('Error submitting petition: $e');
      }
      return null;
    }

    static Future<List<StartedPetition>?> getStartedPetitions({int firstRow = 0, int lastRow = 50}) async {
      try {
        final baseUrl = getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.PETITIONS_STARTED_TEMPLATES_URL}?sortAndPage.firstRow=$firstRow&sortAndPage.lastRow=$lastRow&sortAndPage.templateName=asc');
        final responseBody = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(responseBody);
        if (decoded['data'] != null && decoded['data'] is List) {
          final list = (decoded['data'] as List).map((item) => StartedPetition.fromJson(item)).toList();
          return list;
        }
      } catch (e) {
        debug.log('Error fetching started petitions: $e');
      }
      return null;
    }

    static Future<Map<String, dynamic>?> getStartedRequestFormTemplateDetails(String templateId) async {
      try {
        final baseUrl = getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.PETITIONS_STARTED_DETAILS_URL}?requestFormTemplateId=$templateId');
        final responseBody = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(responseBody);
        if (decoded['data'] != null && decoded['data'] is Map) {
          return decoded['data'] as Map<String, dynamic>;
        }
      } catch (e) {
        debug.log('Error fetching started template details: $e');
      }
      return null;
    }

    static Future<bool> invalidateRequestForm(String requestFormId) async {
      try {
        final baseUrl = getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.PETITIONS_INVALIDATE_URL}');
        final body = conv.jsonEncode({'requestFormId': requestFormId});
        final responseBody = await _APIRequest.postRequestWithRetry(url, body);
        final decoded = conv.jsonDecode(responseBody);
        return decoded['ErrorMessage'] == null;
      } catch (e) {
        debug.log('Error invalidating request form: $e');
      }
      return false;
    }

    static Future<bool> resetStartedPetition(String templateId, {String? requestFormId}) async {
      try {
        String? formId = requestFormId;
        if (formId == null || formId.isEmpty) {
          final details = await getStartedRequestFormTemplateDetails(templateId);
          formId = details?['requestFormId']?.toString();
        }
        if (formId != null && formId.isNotEmpty) {
          return await invalidateRequestForm(formId);
        }
      } catch (e) {
        debug.log('Error in resetStartedPetition: $e');
      }
      return false;
    }
  }

  // ==========================================
  // SZEMÉLYES ADATOK, PROFIL & DOKUMENTUMTÁR
  // ==========================================

  class GeneralUserData {
    final String title;
    final String firstName;
    final String lastName;
    final String bornName;
    final String bornDate;
    final String bornCountry;
    final String bornPlace;
    final String motherName;
    final String citizenship;
    final String sex;
    final String loginName;
    final String maritalStatus;
    final String educationalIdentifier;
    final String taxIdentifier;
    final String tajNumber;
    final int numberOfChildren;

    GeneralUserData({
      required this.title,
      required this.firstName,
      required this.lastName,
      required this.bornName,
      required this.bornDate,
      required this.bornCountry,
      required this.bornPlace,
      required this.motherName,
      required this.citizenship,
      required this.sex,
      required this.loginName,
      required this.maritalStatus,
      required this.educationalIdentifier,
      required this.taxIdentifier,
      required this.tajNumber,
      required this.numberOfChildren,
    });

    factory GeneralUserData.fromJson(Map<String, dynamic> json) {
      String cit = '';
      if (json['userCitizenship'] != null && json['userCitizenship'] is List && (json['userCitizenship'] as List).isNotEmpty) {
        cit = json['userCitizenship'][0]['citizenship']?.toString() ?? '';
      }
      return GeneralUserData(
        title: json['title']?.toString() ?? '',
        firstName: json['firstName']?.toString() ?? '',
        lastName: json['lastName']?.toString() ?? '',
        bornName: json['bornName']?.toString() ?? '${json['bornLastName'] ?? ''} ${json['bornFirstName'] ?? ''}'.trim(),
        bornDate: json['bornDate']?.toString() ?? '',
        bornCountry: json['bornCountry']?.toString() ?? '',
        bornPlace: json['bornPlace']?.toString() ?? '',
        motherName: json['motherName']?.toString() ?? '${json['motherLastName'] ?? ''} ${json['motherFirstName'] ?? ''}'.trim(),
        citizenship: cit.isNotEmpty ? cit : (json['bornCountry']?.toString() ?? 'Magyarország'),
        sex: json['sex']?.toString() ?? '',
        loginName: json['loginName']?.toString() ?? '',
        maritalStatus: json['maritalStatus']?.toString() ?? '',
        educationalIdentifier: json['educationalIdentifier']?.toString() ?? '',
        taxIdentifier: json['taxIdentifier']?.toString() ?? '',
        tajNumber: json['tajNumber']?.toString() ?? '',
        numberOfChildren: json['numberOfChildren'] is int ? json['numberOfChildren'] : 0,
      );
    }

    String get fullName => '$lastName $firstName'.trim();

    Map<String, dynamic> toJson() => {
      'title': title,
      'firstName': firstName,
      'lastName': lastName,
      'bornName': bornName,
      'bornDate': bornDate,
      'bornCountry': bornCountry,
      'bornPlace': bornPlace,
      'motherName': motherName,
      'citizenship': citizenship,
      'sex': sex,
      'loginName': loginName,
      'maritalStatus': maritalStatus,
      'educationalIdentifier': educationalIdentifier,
      'taxIdentifier': taxIdentifier,
      'tajNumber': tajNumber,
      'numberOfChildren': numberOfChildren,
    };
  }

  class StudentPersonalDocument {
    final String id;
    final String identifier;
    final String typeString;

    StudentPersonalDocument({required this.id, required this.identifier, required this.typeString});

    factory StudentPersonalDocument.fromJson(Map<String, dynamic> json) {
      return StudentPersonalDocument(
        id: json['id']?.toString() ?? '',
        identifier: json['identifier']?.toString() ?? '',
        typeString: json['typeString']?.toString() ?? '',
      );
    }

    Map<String, dynamic> toJson() => {
      'id': id,
      'identifier': identifier,
      'typeString': typeString,
    };
  }

  class StudentCardSticker {
    final String id;
    final String serialNumber;
    final String releaseDate;
    final String termString;
    final String statusString;

    StudentCardSticker({
      required this.id,
      required this.serialNumber,
      required this.releaseDate,
      required this.termString,
      required this.statusString,
    });

    factory StudentCardSticker.fromJson(Map<String, dynamic> json) {
      return StudentCardSticker(
        id: json['id']?.toString() ?? '',
        serialNumber: json['serialNumber']?.toString() ?? '',
        releaseDate: json['releaseDate']?.toString() ?? '',
        termString: json['termString']?.toString() ?? '',
        statusString: json['statusString']?.toString() ?? '',
      );
    }

    Map<String, dynamic> toJson() => {
      'id': id,
      'serialNumber': serialNumber,
      'releaseDate': releaseDate,
      'termString': termString,
      'statusString': statusString,
    };
  }

  class StudentCardDetails {
    final String id;
    final String serial;
    final String releaseDate;
    final String validityEnd;
    final String facultyString;
    final String statusString;
    final String primaryInstituteName;
    final List<StudentCardSticker> stickers;

    StudentCardDetails({
      required this.id,
      required this.serial,
      required this.releaseDate,
      required this.validityEnd,
      required this.facultyString,
      required this.statusString,
      required this.primaryInstituteName,
      required this.stickers,
    });

    factory StudentCardDetails.fromJson(Map<String, dynamic> json) {
      List<StudentCardSticker> stickerList = [];
      if (json['stickerInformation'] != null && json['stickerInformation'] is List) {
        stickerList = (json['stickerInformation'] as List)
            .map((s) => StudentCardSticker.fromJson(s))
            .toList();
      }
      return StudentCardDetails(
        id: json['id']?.toString() ?? '',
        serial: json['serial']?.toString() ?? '',
        releaseDate: json['releaseDate']?.toString() ?? '',
        validityEnd: json['validityEnd']?.toString() ?? '',
        facultyString: json['facultyString']?.toString() ?? '',
        statusString: json['statusString']?.toString() ?? '',
        primaryInstituteName: json['primaryInstituteName']?.toString() ?? '',
        stickers: stickerList,
      );
    }

    Map<String, dynamic> toJson() => {
      'id': id,
      'serial': serial,
      'releaseDate': releaseDate,
      'validityEnd': validityEnd,
      'facultyString': facultyString,
      'statusString': statusString,
      'primaryInstituteName': primaryInstituteName,
      'stickers': stickers.map((s) => s.toJson()).toList(),
    };
  }

  class StudentPhoneNumber {
    final String id;
    final String typeName;
    final String number;
    final bool isDefault;

    StudentPhoneNumber({required this.id, required this.typeName, required this.number, required this.isDefault});

    factory StudentPhoneNumber.fromJson(Map<String, dynamic> json) {
      return StudentPhoneNumber(
        id: json['phonenumberId']?.toString() ?? '',
        typeName: json['phonenumberTypeName']?.toString() ?? 'Mobil',
        number: json['phonenumber']?.toString() ?? '',
        isDefault: json['isDefault'] == true,
      );
    }

    Map<String, dynamic> toJson() => {
      'id': id,
      'typeName': typeName,
      'number': number,
      'isDefault': isDefault,
    };
  }

  class StudentAddress {
    final String id;
    final String typeName;
    final String postcode;
    final String city;
    final String street;

    StudentAddress({required this.id, required this.typeName, required this.postcode, required this.city, required this.street});

    factory StudentAddress.fromJson(Map<String, dynamic> json) {
      return StudentAddress(
        id: json['addressId']?.toString() ?? '',
        typeName: json['addressTypeName']?.toString() ?? 'Lakcím',
        postcode: json['postcode']?.toString() ?? '',
        city: json['city']?.toString() ?? '',
        street: json['street']?.toString() ?? '',
      );
    }

    String get fullAddress => '$postcode $city, $street'.trim();

    Map<String, dynamic> toJson() => {
      'id': id,
      'typeName': typeName,
      'postcode': postcode,
      'city': city,
      'street': street,
    };
  }

  class StudentEmail {
    final String id;
    final String typeName;
    final String email;
    final bool isDefault;

    StudentEmail({required this.id, required this.typeName, required this.email, required this.isDefault});

    factory StudentEmail.fromJson(Map<String, dynamic> json) {
      return StudentEmail(
        id: json['emailId']?.toString() ?? '',
        typeName: json['emailTypeName']?.toString() ?? 'Email',
        email: json['email']?.toString() ?? '',
        isDefault: json['isDefault'] == true,
      );
    }

    Map<String, dynamic> toJson() => {
      'id': id,
      'typeName': typeName,
      'email': email,
      'isDefault': isDefault,
    };
  }

  class StudentContacts {
    final List<StudentPhoneNumber> phones;
    final List<StudentAddress> addresses;
    final List<StudentEmail> emails;

    StudentContacts({required this.phones, required this.addresses, required this.emails});

    factory StudentContacts.fromJson(Map<String, dynamic> json) {
      final phoneList = (json['phonenumberList'] as List? ?? []).map((p) => StudentPhoneNumber.fromJson(p)).toList();
      final addressList = (json['addressList'] as List? ?? []).map((a) => StudentAddress.fromJson(a)).toList();
      final emailList = (json['emailList'] as List? ?? []).map((e) => StudentEmail.fromJson(e)).toList();
      return StudentContacts(phones: phoneList, addresses: addressList, emails: emailList);
    }

    Map<String, dynamic> toJson() => {
      'phonenumberList': phones.map((p) => p.toJson()).toList(),
      'addressList': addresses.map((a) => a.toJson()).toList(),
      'emailList': emails.map((e) => e.toJson()).toList(),
    };
  }

  class DefaultBankAccount {
    final String accountNumber;
    final String bankName;
    final String currency;
    final bool isDefault;

    DefaultBankAccount({
      required this.accountNumber,
      required this.bankName,
      required this.currency,
      required this.isDefault,
    });

    factory DefaultBankAccount.fromJson(Map<String, dynamic> json) {
      return DefaultBankAccount(
        accountNumber: json['accountNumber']?.toString() ?? json['bankAccountNumber']?.toString() ?? '',
        bankName: json['bankName']?.toString() ?? '',
        currency: json['currency']?.toString() ?? 'HUF',
        isDefault: json['isDefault'] == true,
      );
    }

    Map<String, dynamic> toJson() => {
      'accountNumber': accountNumber,
      'bankName': bankName,
      'currency': currency,
      'isDefault': isDefault,
    };
  }

  class UserProfileSettings {
    final bool isLoginNameVisible;
    final bool isNicknameVisible;
    final String loginName;
    final String nickname;
    final String photoLastChangedAt;

    UserProfileSettings({
      required this.isLoginNameVisible,
      required this.isNicknameVisible,
      required this.loginName,
      required this.nickname,
      required this.photoLastChangedAt,
    });

    factory UserProfileSettings.fromJson(Map<String, dynamic> json) {
      return UserProfileSettings(
        isLoginNameVisible: json['isLoginNameVisible'] == true,
        isNicknameVisible: json['isNicknameVisible'] == true,
        loginName: json['loginName']?.toString() ?? '',
        nickname: json['nickname']?.toString() ?? '',
        photoLastChangedAt: json['photoLastChangedAt']?.toString() ?? '',
      );
    }

    Map<String, dynamic> toJson() => {
      'isLoginNameVisible': isLoginNameVisible,
      'isNicknameVisible': isNicknameVisible,
      'loginName': loginName,
      'nickname': nickname,
      'photoLastChangedAt': photoLastChangedAt,
    };
  }

  class DocumentStorageDashboard {
    final int trDocumentsCount;
    final int documentsUploadedForStudentCount;
    final int documentsUploadedByStudentCount;
    final int trDocumentsThatShouldBeESignedCount;

    DocumentStorageDashboard({
      required this.trDocumentsCount,
      required this.documentsUploadedForStudentCount,
      required this.documentsUploadedByStudentCount,
      required this.trDocumentsThatShouldBeESignedCount,
    });

    factory DocumentStorageDashboard.fromJson(Map<String, dynamic> json) {
      return DocumentStorageDashboard(
        trDocumentsCount: json['trDocumentsCount'] is int ? json['trDocumentsCount'] : 0,
        documentsUploadedForStudentCount: json['documentsUploadedForStudentCount'] is int ? json['documentsUploadedForStudentCount'] : 0,
        documentsUploadedByStudentCount: json['documentsUploadedByStudentCount'] is int ? json['documentsUploadedByStudentCount'] : 0,
        trDocumentsThatShouldBeESignedCount: json['trDocumentsThatShouldBeESignedCount'] is int ? json['trDocumentsThatShouldBeESignedCount'] : 0,
      );
    }

    Map<String, dynamic> toJson() => {
      'trDocumentsCount': trDocumentsCount,
      'documentsUploadedForStudentCount': documentsUploadedForStudentCount,
      'documentsUploadedByStudentCount': documentsUploadedByStudentCount,
      'trDocumentsThatShouldBeESignedCount': trDocumentsThatShouldBeESignedCount,
    };
  }

  class StorageDocumentItem {
    final String id;
    final String name;
    final String type;
    final String uploadDate;
    final String? registrationNumber;
    final String? connectionType;
    final bool isDeletable;
    final String? certificationStatus;

    StorageDocumentItem({
      required this.id,
      required this.name,
      required this.type,
      required this.uploadDate,
      this.registrationNumber,
      this.connectionType,
      this.isDeletable = false,
      this.certificationStatus,
    });

    factory StorageDocumentItem.fromJson(Map<String, dynamic> json) {
      return StorageDocumentItem(
        id: json['id']?.toString() ?? json['documentationId']?.toString() ?? '',
        name: json['name']?.toString() ?? json['documentationName']?.toString() ?? '',
        type: json['type']?.toString() ?? json['documentationType']?.toString() ?? '',
        uploadDate: json['uploadDate']?.toString() ?? json['documentationUploadDate']?.toString() ?? '',
        registrationNumber: json['registrationNumber']?.toString(),
        connectionType: json['connectionType']?.toString(),
        isDeletable: json['isDeletable'] == true,
        certificationStatus: json['certificationStatusString']?.toString() ?? json['userCertificationStatusDescription']?.toString(),
      );
    }

    Map<String, dynamic> toJson() => {
      'id': id,
      'name': name,
      'type': type,
      'uploadDate': uploadDate,
      'registrationNumber': registrationNumber,
      'connectionType': connectionType,
      'isDeletable': isDeletable,
      'certificationStatus': certificationStatus,
    };
  }

  class PersonalDataRequest {
    static Future<GeneralUserData?> getGeneralUserData() async {
      try {
        final baseUrl = PetitionsRequest.getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.PERSONAL_DATA_GENERAL_URL}');
        final response = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(response);
        if (decoded['data'] != null && decoded['data'] is Map<String, dynamic>) {
          await storage.DataCache.setCachedPersonalDataRaw(response);
          return GeneralUserData.fromJson(decoded['data']);
        }
      } catch (e) {
        debug.log('Error fetching GeneralUserData: $e');
      }
      return null;
    }

    static Future<List<StudentPersonalDocument>> getStudentPersonalDocuments() async {
      try {
        final baseUrl = PetitionsRequest.getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.PERSONAL_DATA_DOCUMENTS_URL}');
        final response = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(response);
        if (decoded['data'] != null && decoded['data']['studentPersonalDocuments'] != null) {
          await storage.DataCache.setCachedPersonalDocumentsRaw(response);
          return (decoded['data']['studentPersonalDocuments'] as List)
              .map((d) => StudentPersonalDocument.fromJson(d))
              .toList();
        }
      } catch (e) {
        debug.log('Error fetching PersonalDocuments: $e');
      }
      return [];
    }

    static Future<StudentCardDetails?> getStudentCardDetails(String cardId) async {
      try {
        final baseUrl = PetitionsRequest.getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.PERSONAL_DATA_CARD_DETAILS_URL}?id=$cardId');
        final response = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(response);
        if (decoded['data'] != null && decoded['data'] is Map<String, dynamic>) {
          await storage.DataCache.setCachedStudentCardRaw(response);
          return StudentCardDetails.fromJson(decoded['data']);
        }
      } catch (e) {
        debug.log('Error fetching StudentCardDetails: $e');
      }
      return null;
    }

    static Future<StudentContacts?> getStudentPersonalDataContacts() async {
      try {
        final baseUrl = PetitionsRequest.getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.PERSONAL_DATA_CONTACTS_URL}');
        final response = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(response);
        if (decoded['data'] != null && decoded['data'] is Map<String, dynamic>) {
          await storage.DataCache.setCachedPersonalContactsRaw(response);
          return StudentContacts.fromJson(decoded['data']);
        }
      } catch (e) {
        debug.log('Error fetching StudentContacts: $e');
      }
      return null;
    }

    static Future<DefaultBankAccount?> getDefaultBankAccount() async {
      try {
        final baseUrl = PetitionsRequest.getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.PERSONAL_DATA_BANK_ACCOUNT_URL}');
        final response = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(response);
        if (decoded['data'] != null && decoded['data'] is Map<String, dynamic>) {
          await storage.DataCache.setCachedBankAccountRaw(response);
          return DefaultBankAccount.fromJson(decoded['data']);
        }
      } catch (e) {
        debug.log('Error fetching DefaultBankAccount: $e');
      }
      return null;
    }
  }

  class UserProfileRequest {
    static Future<String?> getUserAvatar({bool forceRefresh = false}) async {
      if (!forceRefresh) {
        final cached = storage.DataCache.getCachedUserAvatarBase64();
        if (cached != null && cached.isNotEmpty) {
          return cached;
        }
      }
      try {
        final baseUrl = PetitionsRequest.getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.USER_PROFILE_AVATAR_URL}?imageSizeType=Normal');
        final response = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(response);
        if (decoded['data'] != null && decoded['data']['image'] != null) {
          final imgBase64 = decoded['data']['image'].toString();
          await storage.DataCache.setCachedUserAvatarBase64(imgBase64);
          return imgBase64;
        }
      } catch (e) {
        debug.log('Error fetching UserAvatar: $e');
      }
      return null;
    }

    static Future<UserProfileSettings?> getUserProfileSettings() async {
      try {
        final baseUrl = PetitionsRequest.getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.USER_PROFILE_SETTINGS_URL}');
        final response = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(response);
        if (decoded['data'] != null && decoded['data'] is Map<String, dynamic>) {
          await storage.DataCache.setCachedProfileSettingsRaw(response);
          return UserProfileSettings.fromJson(decoded['data']);
        }
      } catch (e) {
        debug.log('Error fetching UserProfileSettings: $e');
      }
      return null;
    }

    static Future<List<String>> getFallbackColorCodes() async {
      try {
        final baseUrl = PetitionsRequest.getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.USER_PROFILE_FALLBACK_COLORS_URL}');
        final response = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(response);
        if (decoded['data'] != null && decoded['data'] is List) {
          return (decoded['data'] as List).map((c) => c.toString()).toList();
        }
      } catch (e) {
        debug.log('Error fetching FallbackColorCodes: $e');
      }
      return ['A62C2C', 'F2994A', '00DEA4', '0943D9', 'BDD910', 'FF2113', 'B605BA'];
    }

    static Future<bool> isPasswordModificationAllowed() async {
      try {
        final baseUrl = PetitionsRequest.getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.USER_PROFILE_IS_PASSWORD_MOD_ALLOWED_URL}');
        final response = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(response);
        if (decoded['data'] != null) {
          return decoded['data'] == true;
        }
      } catch (e) {
        debug.log('Error fetching isPasswordModificationAllowed: $e');
      }
      return true;
    }

    static Future<bool> saveUserProfileSettings({
      required String loginName,
      required String nickname,
      int avatarType = 0,
      String? base64EncodedProfilePicture,
    }) async {
      try {
        final baseUrl = PetitionsRequest.getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.USER_PROFILE_SAVE_SETTINGS_URL}');
        final body = conv.jsonEncode({
          'loginName': loginName,
          'nickname': nickname,
          'avatarType': avatarType,
          'base64EncodedProfilePicture': base64EncodedProfilePicture ?? '',
        });
        final response = await _APIRequest.postRequestWithRetry(url, body);
        final decoded = conv.jsonDecode(response);
        return decoded['errorMessage'] == null && decoded['ErrorMessage'] == null;
      } catch (e) {
        debug.log('Error saving UserProfileSettings: $e');
      }
      return false;
    }
  }

  class DocumentStorageRequest {
    static Future<DocumentStorageDashboard?> getDashboardData() async {
      try {
        final baseUrl = PetitionsRequest.getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.DOCUMENT_STORAGE_DASHBOARD_URL}');
        final response = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(response);
        if (decoded['data'] != null && decoded['data'] is Map<String, dynamic>) {
          await storage.DataCache.setCachedStorageDashboardRaw(response);
          return DocumentStorageDashboard.fromJson(decoded['data']);
        }
      } catch (e) {
        debug.log('Error fetching DocumentStorageDashboard: $e');
      }
      return null;
    }

    static Future<List<StorageDocumentItem>?> getDocumentsUploadedForStudent({int firstRow = 0, int lastRow = 50}) async {
      try {
        final baseUrl = PetitionsRequest.getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.DOCUMENT_STORAGE_FOR_STUDENT_URL}?sortAndPage.firstRow=$firstRow&sortAndPage.lastRow=$lastRow');
        final response = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(response);
        if (decoded['data'] != null && decoded['data'] is List) {
          final list = (decoded['data'] as List).map((d) => StorageDocumentItem.fromJson(d)).toList();
          await storage.DataCache.setCachedStorageForStudentDocsRaw(
              list.map((item) => conv.jsonEncode(item.toJson())).toList());
          return list;
        }
      } catch (e) {
        debug.log('Error fetching DocumentsUploadedForStudent: $e');
      }
      return null;
    }

    static Future<List<StorageDocumentItem>?> getDocumentsUploadedByStudent({int firstRow = 0, int lastRow = 50}) async {
      try {
        final baseUrl = PetitionsRequest.getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.DOCUMENT_STORAGE_BY_STUDENT_URL}?sortAndPage.firstRow=$firstRow&sortAndPage.lastRow=$lastRow&sortAndPage.documentationName=asc');
        final response = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(response);
        if (decoded['data'] != null && decoded['data'] is List) {
          final list = (decoded['data'] as List).map((d) => StorageDocumentItem.fromJson(d)).toList();
          await storage.DataCache.setCachedStorageByStudentDocsRaw(
              list.map((item) => conv.jsonEncode(item.toJson())).toList());
          return list;
        }
      } catch (e) {
        debug.log('Error fetching DocumentsUploadedByStudent: $e');
      }
      return null;
    }

    static Future<List<StorageDocumentItem>?> getTrDocuments({int firstRow = 0, int lastRow = 50}) async {
      try {
        final baseUrl = PetitionsRequest.getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.DOCUMENT_STORAGE_TR_URL}?request.isOnlyCertificated=false&request.mustBeCertified=false&request.isOnlyLegalRemediableFilter=false&sortAndPage.firstRow=$firstRow&sortAndPage.lastRow=$lastRow&sortAndPage.documentationName=asc');
        final response = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(response);
        if (decoded['data'] != null && decoded['data'] is List) {
          final list = (decoded['data'] as List).map((d) => StorageDocumentItem.fromJson(d)).toList();
          await storage.DataCache.setCachedStorageTrDocsRaw(
              list.map((item) => conv.jsonEncode(item.toJson())).toList());
          return list;
        }
      } catch (e) {
        debug.log('Error fetching TrDocuments: $e');
      }
      return null;
    }

    static Future<Uint8List?> downloadDocumentPdf(String docId) async {
      try {
        final baseUrl = PetitionsRequest.getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.DOCUMENT_STORAGE_DOWNLOAD_URL}');
        final body = conv.jsonEncode({
          'documentationIds': [docId]
        });
        final response = await _APIRequest.postRequestRawWithRetry(url, body);
        if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
          return response.bodyBytes;
        }
      } catch (e) {
        debug.log('Error downloading document PDF: $e');
      }
      return null;
    }
  }

  class TaskItem {
    final String unipollReportId;
    final String suggestedMarkId;
    final String subjectId;
    final String subjectCode;
    final String subjectMark;
    final String name;
    final String deadLine;
    final String taskType;
    final String created;
    final String? statusReason;

    TaskItem({
      required this.unipollReportId,
      this.suggestedMarkId = '',
      required this.subjectId,
      this.subjectCode = '',
      this.subjectMark = '',
      required this.name,
      required this.deadLine,
      required this.taskType,
      required this.created,
      this.statusReason,
    });

    bool get isSuggestedMark => taskType.toLowerCase() == 'suggestedmark' || suggestedMarkId.isNotEmpty;

    factory TaskItem.fromJson(Map<String, dynamic> json) {
      String? reason = json['statusReason']?.toString();
      if (reason == null && json['uiDisplayState'] != null && json['uiDisplayState']['reasons'] is List) {
        final reasons = json['uiDisplayState']['reasons'] as List;
        if (reasons.isNotEmpty) {
          reason = reasons.first.toString();
        }
      }
      final type = json['taskType']?.toString() ?? 'Questionnaire';
      final subjName = json['subjectName']?.toString() ?? '';
      final subjMark = json['subjectMark']?.toString() ?? '';
      final rawName = json['name']?.toString() ?? '';
      final computedName = rawName.isNotEmpty
          ? rawName
          : (subjMark.isNotEmpty ? '$subjName ($subjMark)' : subjName);
      return TaskItem(
        unipollReportId: json['unipollReportId']?.toString() ?? '',
        suggestedMarkId: json['suggestedMarkId']?.toString() ?? '',
        subjectId: json['subjectId']?.toString() ?? '',
        subjectCode: json['subjectCode']?.toString() ?? '',
        subjectMark: subjMark,
        name: computedName,
        deadLine: json['deadLine']?.toString() ?? '',
        taskType: type,
        created: json['created']?.toString() ?? '',
        statusReason: reason,
      );
    }

    Map<String, dynamic> toJson() => {
      'unipollReportId': unipollReportId,
      'suggestedMarkId': suggestedMarkId,
      'subjectId': subjectId,
      'subjectCode': subjectCode,
      'subjectMark': subjectMark,
      'name': name,
      'deadLine': deadLine,
      'taskType': taskType,
      'created': created,
      'statusReason': statusReason,
    };

    DateTime? get deadlineDate => DateTime.tryParse(deadLine);

    int get remainingDays {
      final d = deadlineDate;
      if (d == null) return 0;
      return (d.difference(DateTime.now()).inHours / 24).ceil();
    }
  }

  class QuestionnaireItem {
    final String unipollReportId;
    final String title;
    final String subjectName;
    final String subjectCode;
    final String courseCode;
    final String toDate;
    final String termId;
    final String termName;
    final String subjectId;
    final String unipollSurveyId;
    final String? statusReason;
    final bool isFinished;

    QuestionnaireItem({
      required this.unipollReportId,
      required this.title,
      required this.subjectName,
      required this.subjectCode,
      required this.courseCode,
      required this.toDate,
      required this.termId,
      required this.termName,
      required this.subjectId,
      required this.unipollSurveyId,
      this.statusReason,
      this.isFinished = false,
    });

    factory QuestionnaireItem.fromJson(Map<String, dynamic> json, {bool isFinished = false}) {
      String? reason = json['statusReason']?.toString();
      if (reason == null && json['uiDisplayState'] != null && json['uiDisplayState']['reasons'] is List) {
        final reasons = json['uiDisplayState']['reasons'] as List;
        if (reasons.isNotEmpty) {
          reason = reasons.first.toString();
        }
      }
      final finished = (json['isFinished'] is bool) ? (json['isFinished'] as bool) : isFinished;
      return QuestionnaireItem(
        unipollReportId: json['unipollReportId'] ?? '',
        title: json['title'] ?? '',
        subjectName: json['subjectName'] ?? '',
        subjectCode: json['subjectCode'] ?? '',
        courseCode: json['courseCode'] ?? '',
        toDate: json['toDate'] ?? '',
        termId: json['termId'] ?? '',
        termName: json['termName'] ?? '',
        subjectId: json['subjectId'] ?? '',
        unipollSurveyId: json['unipollSurveyId'] ?? '',
        statusReason: reason ?? (finished ? "Kitöltve" : "Nincs kitöltve"),
        isFinished: finished,
      );
    }

    Map<String, dynamic> toJson() => {
      'unipollReportId': unipollReportId,
      'title': title,
      'subjectName': subjectName,
      'subjectCode': subjectCode,
      'courseCode': courseCode,
      'toDate': toDate,
      'termId': termId,
      'termName': termName,
      'subjectId': subjectId,
      'unipollSurveyId': unipollSurveyId,
      'statusReason': statusReason,
      'isFinished': isFinished,
    };

    DateTime? get deadlineDate => DateTime.tryParse(toDate);

    int get remainingDays {
      final d = deadlineDate;
      if (d == null) return 0;
      return (d.difference(DateTime.now()).inHours / 24).ceil();
    }
  }

  class TaskCounts {
    final int numberOfQuestionnaires;
    final int numberOfPayments;
    final int numberOfSuggestedMark;
    final int numberOfImpositionStatement;
    final int numberOfUnregisteredSubjects;

    TaskCounts({
      this.numberOfQuestionnaires = 0,
      this.numberOfPayments = 0,
      this.numberOfSuggestedMark = 0,
      this.numberOfImpositionStatement = 0,
      this.numberOfUnregisteredSubjects = 0,
    });

    int get totalTasks => numberOfQuestionnaires + numberOfPayments + numberOfSuggestedMark;

    factory TaskCounts.fromJson(Map<String, dynamic> json) {
      return TaskCounts(
        numberOfQuestionnaires: json['numberOfQuestionnaires'] ?? 0,
        numberOfPayments: json['numberOfPayments'] ?? 0,
        numberOfSuggestedMark: json['numberOfSuggestedMark'] ?? 0,
        numberOfImpositionStatement: json['numberOfImpositionStatement'] ?? 0,
        numberOfUnregisteredSubjects: json['numberOfUnregisteredSubjects'] ?? 0,
      );
    }

    Map<String, dynamic> toJson() => {
      'numberOfQuestionnaires': numberOfQuestionnaires,
      'numberOfPayments': numberOfPayments,
      'numberOfSuggestedMark': numberOfSuggestedMark,
      'numberOfImpositionStatement': numberOfImpositionStatement,
      'numberOfUnregisteredSubjects': numberOfUnregisteredSubjects,
    };
  }

  class TasksRequest {
    static TaskCounts? getCachedTaskCounts() {
      final raw = storage.DataCache.getCachedTaskCountsRaw();
      if (raw == null || raw.isEmpty) return null;
      try {
        final dec = conv.jsonDecode(raw);
        if (dec is Map<String, dynamic>) {
          return TaskCounts.fromJson(dec);
        }
      } catch (_) {}
      return null;
    }

    static List<TaskItem> getCachedTasks() {
      final raw = storage.DataCache.getCachedDashboardTasksRaw();
      if (raw == null || raw.isEmpty) return [];
      try {
        final dec = conv.jsonDecode(raw);
        if (dec is List) {
          return dec.whereType<Map>().map((e) => TaskItem.fromJson(Map<String, dynamic>.from(e))).toList();
        }
      } catch (_) {}
      return [];
    }

    static List<QuestionnaireItem> getCachedQuestionnaires() {
      final raw = storage.DataCache.getCachedActiveQuestionnairesRaw();
      if (raw == null || raw.isEmpty) return [];
      try {
        final dec = conv.jsonDecode(raw);
        if (dec is List) {
          return dec.whereType<Map>().map((e) => QuestionnaireItem.fromJson(Map<String, dynamic>.from(e), isFinished: false)).toList();
        }
      } catch (_) {}
      return [];
    }

    static List<QuestionnaireItem> getCachedFinishedQuestionnaires() {
      final raw = storage.DataCache.getCachedFinishedQuestionnairesRaw();
      if (raw == null || raw.isEmpty) return [];
      try {
        final dec = conv.jsonDecode(raw);
        if (dec is List) {
          return dec.whereType<Map>().map((e) => QuestionnaireItem.fromJson(Map<String, dynamic>.from(e), isFinished: true)).toList();
        }
      } catch (_) {}
      return [];
    }

    static Future<TaskCounts?> getTaskCounts() async {
      try {
        final baseUrl = PetitionsRequest.getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.DASHBOARD_TASKS_COUNT_URL}');
        final response = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(response);
        if (decoded['data'] != null && decoded['data'] is Map<String, dynamic>) {
          final counts = TaskCounts.fromJson(decoded['data']);
          await storage.DataCache.setCachedTaskCountsRaw(conv.jsonEncode(counts.toJson()));
          await storage.saveInt('CachedTasksCount', counts.numberOfQuestionnaires);
          return counts;
        }
      } catch (e) {
        debug.log('Error fetching task counts: $e');
      }
      return null;
    }

    static Future<List<TaskItem>?> getTasks() async {
      try {
        final baseUrl = PetitionsRequest.getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.DASHBOARD_TASKS_URL}');
        final response = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(response);
        if (decoded['data'] != null && decoded['data'] is List) {
          final list = (decoded['data'] as List).map((t) => TaskItem.fromJson(t)).toList();
          await storage.DataCache.setCachedDashboardTasksRaw(conv.jsonEncode(list.map((e) => e.toJson()).toList()));
          if (list.isNotEmpty) {
            await storage.saveInt('CachedTasksCount', list.length);
            await storage.saveString('CachedTasksTopTitle', list.first.name);
            final days = list.first.remainingDays;
            await storage.saveString('CachedTasksTopDeadline', days > 0 ? "Határidő: még $days nap" : "Hamarosan lejár!");
          } else {
            await storage.saveInt('CachedTasksCount', 0);
          }
          return list;
        }
      } catch (e) {
        debug.log('Error fetching tasks: $e');
      }
      return null;
    }

    static Future<List<QuestionnaireItem>?> getQuestionnaires({int firstRow = 0, int lastRow = 50}) async {
      try {
        final baseUrl = PetitionsRequest.getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.QUESTIONNAIRES_URL}?firstRow=$firstRow&lastRow=$lastRow');
        final response = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(response);
        if (decoded['data'] != null && decoded['data'] is List) {
          final list = (decoded['data'] as List).map((q) => QuestionnaireItem.fromJson(q, isFinished: false)).toList();
          await storage.DataCache.setCachedActiveQuestionnairesRaw(conv.jsonEncode(list.map((e) => e.toJson()).toList()));
          return list;
        }
      } catch (e) {
        debug.log('Error fetching questionnaires: $e');
      }
      return null;
    }

    static Future<List<QuestionnaireItem>?> getFinishedQuestionnaires({int firstRow = 0, int lastRow = 50}) async {
      try {
        final baseUrl = PetitionsRequest.getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.QUESTIONNAIRES_FINISHED_URL}?firstRow=$firstRow&lastRow=$lastRow');
        final response = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(response);
        if (decoded['data'] != null && decoded['data'] is List) {
          final list = (decoded['data'] as List).map((q) => QuestionnaireItem.fromJson(q, isFinished: true)).toList();
          await storage.DataCache.setCachedFinishedQuestionnairesRaw(conv.jsonEncode(list.map((e) => e.toJson()).toList()));
          return list;
        }
      } catch (e) {
        debug.log('Error fetching finished questionnaires: $e');
      }
      return null;
    }

    static Future<String?> getUnipollFillUrl({
      required String termId,
      required String subjectId,
      required String unipollSurveyId,
      required String unipollReportId,
    }) async {
      try {
        final baseUrl = PetitionsRequest.getModernApiBase();
        final url = Uri.parse('$baseUrl${URLs.QUESTIONNAIRES_UNIPOLL_URL}?termId=$termId&subjectId=$subjectId&unipollSurveyId=$unipollSurveyId&unipollReportId=$unipollReportId');
        final response = await _APIRequest.getRequest(url, bearerToken: storage.DataCache.getAccessToken() ?? '');
        final decoded = conv.jsonDecode(response);
        if (decoded['data'] != null && decoded['data'] is String) {
          return decoded['data'] as String;
        }
      } catch (e) {
        debug.log('Error fetching unipoll fill URL: $e');
      }
      return null;
    }
  }

  class NeptunCerts extends HttpOverrides {
    static NeptunCerts? _instance;
    static bool hasValidCertificate = true;

    static NeptunCerts getCerts(){
      if(_instance != null){
        return _instance!;
      }
      return NeptunCerts();
    }

    NeptunCerts(){
      _instance = this;
    }
    @override
    HttpClient createHttpClient(SecurityContext? context) {
      return super.createHttpClient(context)
        ..badCertificateCallback = (X509Certificate cert, String host, int port) {
          // Runs only after the platform rejected the certificate; never accept it.
          hasValidCertificate = false;
          return false;
        };
    }
  }

class SubjectRegistrationCatalogResult {
  final List<Map<String, dynamic>> rawSubjects;
  final int estimatedCurrentSemester;
  final int maxCurriculumSemester;
  final bool isLiveNeptunData;
  final String sourceLabel;
  final Map<String, dynamic> activeTermMeta;

  const SubjectRegistrationCatalogResult({
    required this.rawSubjects,
    required this.estimatedCurrentSemester,
    required this.maxCurriculumSemester,
    required this.isLiveNeptunData,
    required this.sourceLabel,
    this.activeTermMeta = const {},
  });
}

class SubjectRegistrationRequest {
  static const int _catalogSchemaVersion = 2;

  static SubjectRegistrationCatalogResult? getCachedCatalog({String? termId}) {
    final raw = storage.DataCache.getCachedRegCatalogRaw();
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = conv.jsonDecode(raw);
      if (decoded is Map) {
        if ((decoded['schemaVersion'] as num?)?.toInt() != _catalogSchemaVersion) {
          return null;
        }
        final storedTerm = decoded['termId']?.toString() ?? '';
        final wantedTerm = termId ?? storage.DataCache.getSelectedTermId() ?? '';
        if (wantedTerm.isNotEmpty && storedTerm.isNotEmpty && storedTerm != wantedTerm) {
          return null;
        }
        final list = (decoded['subjects'] is List)
            ? (decoded['subjects'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
            : <Map<String, dynamic>>[];
        if (list.isEmpty) return null;
        final meta = (decoded['activeTermMeta'] is Map)
            ? Map<String, dynamic>.from(decoded['activeTermMeta'] as Map)
            : <String, dynamic>{};
        return SubjectRegistrationCatalogResult(
          rawSubjects: list,
          estimatedCurrentSemester: (decoded['currentSemester'] as num?)?.toInt() ?? 1,
          maxCurriculumSemester: (decoded['maxSemester'] as num?)?.toInt() ?? 6,
          isLiveNeptunData: decoded['isLive'] == true,
          sourceLabel: decoded['sourceLabel']?.toString() ?? 'Gyorsítótár (Neptun)',
          activeTermMeta: meta,
        );
      }
    } catch (_) {}
    return null;
  }

  static int? _weekdayFromEpoch(int epochMs) {
    if (epochMs <= 0) return null;
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs);
    final idx = dt.weekday - 1;
    return (idx >= 0 && idx <= 4) ? idx : null;
  }

  static int? _parseDayToken(String token, {int? numericDayOfWeek}) {
    final lower = token.trim().toLowerCase();
    if (lower.isNotEmpty) {
      if (lower.startsWith('hét') || lower.startsWith('het') || lower == 'h' || lower.startsWith('mon')) return 0;
      if (lower.startsWith('ked') || lower == 'k' || lower.startsWith('tue')) return 1;
      if (lower.startsWith('sze') || lower == 'sz' || lower.startsWith('wed')) return 2;
      if (lower.startsWith('csü') || lower.startsWith('csu') || lower == 'cs' || lower.startsWith('thu')) return 3;
      if (lower.startsWith('pén') || lower.startsWith('pen') || lower == 'p' || lower.startsWith('fri')) return 4;
      if (lower.startsWith('szo') || lower.startsWith('sat')) return 5;
      if (lower.startsWith('vas') || lower == 'v' || lower.startsWith('sun')) return 6;
    }
    if (numericDayOfWeek != null && numericDayOfWeek >= 1 && numericDayOfWeek <= 7) {
      return numericDayOfWeek - 1;
    }
    return null;
  }

  static List<Map<String, dynamic>> _parseTimeTableInformation(String rawInfo) {
    final slots = <Map<String, dynamic>>[];
    if (rawInfo.trim().isEmpty) return slots;
    final parts = rawInfo.split(RegExp(r'[;,]'));
    final rx = RegExp(
      r'(?:([A-Za-zÁÉÍÓÖŐÚÜŰáéíóöőúüű]+)\s*:\s*)?(\d{1,2}):(\d{2})\s*-\s*(\d{1,2}):(\d{2})(?:\s*\(([^)]*)\))?',
    );
    for (final part in parts) {
      for (final m in rx.allMatches(part)) {
        final dayToken = m.group(1) ?? '';
        final dayIdx = _parseDayToken(dayToken) ?? -1;
        final sh = int.tryParse(m.group(2) ?? '');
        final sm = int.tryParse(m.group(3) ?? '');
        final eh = int.tryParse(m.group(4) ?? '');
        final em = int.tryParse(m.group(5) ?? '');
        final room = (m.group(6) ?? '').trim();
        if (sh != null && sm != null && eh != null && em != null) {
          slots.add({
            'day': dayIdx,
            'startH': sh,
            'startM': sm,
            'endH': eh,
            'endM': em,
            'room': room,
          });
        }
      }
    }
    return slots;
  }

  static ({int? grade, bool isCompleted, bool hasFailed, String statusLabel, List<String> reasons}) _extractStatusFromItem(
    Map<String, dynamic> item, {
    bool closedPastTerm = false,
  }) {
    bool isCompleted = item['completed'] == true ||
        item['isCompleted'] == true ||
        item['passed'] == true;
    bool hasFailed = false;
    int? grade = (item['grade'] as num?)?.toInt() ?? (item['resultValue'] as num?)?.toInt();
    String statusLabel = '';
    final reasons = <String>[];

    final curStatuses = item['curriculumStatuses'];
    if (curStatuses is Map) {
      if (curStatuses['isSuccessful'] == true) {
        isCompleted = true;
        if (statusLabel.isEmpty) statusLabel = 'Teljesített';
      }
      if (curStatuses['isStarted'] == true &&
          curStatuses['isSuccessful'] != true &&
          curStatuses['isTakenInCurrentSemester'] != true) {
        hasFailed = true;
      }
    }

    final ui = item['uiDisplayState'];
    if (ui is Map) {
      final uiType = (ui['type'] as num?)?.toInt() ?? 0;
      if (uiType == 1) isCompleted = true;
      if (ui['reasons'] is List) {
        for (final r in (ui['reasons'] as List)) {
          final rawStr = r.toString().trim();
          if (rawStr.isEmpty) continue;
          reasons.add(rawStr);
          final lower = rawStr.toLowerCase();
          if (lower.contains('teljesített') || lower.contains('aláírva') || lower.contains('megfelelt')) {
            isCompleted = true;
            if (statusLabel.isEmpty) statusLabel = rawStr;
          }
          if (lower.contains('megtagadva') || lower.contains('nem teljesített') || lower.contains('elégtelen') || lower.contains('tilt')) {
            hasFailed = true;
            statusLabel = rawStr;
          }
          final parsedG = MarkbookRequest.parseTextToGrade(rawStr);
          if (parsedG > 0) {
            grade = parsedG;
            statusLabel = rawStr;
            if (parsedG == 1) {
              hasFailed = true;
              isCompleted = false;
            } else {
              isCompleted = true;
            }
          }
        }
      }
    }

    final indexVal = item['indexLineEntryValue']?.toString().trim() ?? '';
    if (indexVal.isNotEmpty) {
      final parsedG = MarkbookRequest.parseTextToGrade(indexVal);
      if (parsedG > 0) {
        grade = parsedG;
        statusLabel = '$indexVal ($parsedG)';
        if (parsedG == 1) {
          hasFailed = true;
          isCompleted = false;
        } else {
          isCompleted = true;
        }
      } else {
        if (statusLabel.isEmpty) statusLabel = indexVal;
        if (indexVal.toLowerCase().contains('megtagadva') || indexVal.toLowerCase().contains('nem felelt')) {
          hasFailed = true;
        } else if (indexVal.toLowerCase().contains('aláírva') || indexVal.toLowerCase().contains('teljesített')) {
          isCompleted = true;
        }
      }
    }

    final timesTaken = (item['numberOfTimesTakingSubject'] as num?)?.toInt() ?? 1;
    if (timesTaken > 1 && !isCompleted) {
      hasFailed = true;
    }
    if (closedPastTerm && !isCompleted) {
      hasFailed = true;
    }

    return (
      grade: grade,
      isCompleted: isCompleted,
      hasFailed: hasFailed,
      statusLabel: statusLabel,
      reasons: reasons,
    );
  }

  static bool _isSubjectRequiredFromTypeStr(String rawType) {
    final lower = rawType.toLowerCase();
    if (lower.contains('szabadon')) return false;
    if (lower.contains('kötelezően választható') || lower.contains('kotelezően valaszthato')) {
      return false; // Választható blokkból nem mind kötelező önmagában elmaradásként
    }
    if (lower.contains('választható')) return false;
    return true;
  }

  static String _normalizeSubjectTypeLabel(String rawType) {
    final lower = rawType.toLowerCase();
    if (lower.contains('szabadon')) return 'Szabadon választható';
    if (lower.contains('kötelezően vál')) return 'Kötelezően választható';
    if (rawType.trim().isNotEmpty) return rawType.trim();
    return 'Kötelező törzsanyag';
  }

  static Map<String, dynamic> _parseCourseDetailMap(
    Map<String, dynamic> rc, {
    required String subjectKey,
    bool forceSigned = false,
  }) {
    final courseId = (rc['id'] ?? rc['courseId'] ?? '').toString().trim();
    final cCode = (rc['code'] ?? rc['courseCode'] ?? '').toString().trim();
    final cType = (rc['type'] ?? rc['courseTypeName'] ?? rc['courseType'] ?? 'Kurzus').toString().trim();
    final tutor = (rc['tutorName'] ?? rc['courseTutor'] ?? rc['teacher'] ?? 'Neptun oktató').toString().trim();
    final lang = (rc['language'] ?? rc['faculty'] ?? 'Magyar').toString().trim();
    final isSigned = forceSigned || rc['isSigned'] == true;
    final isWaiting = rc['isOnWaitingList'] == true;
    final isFull = rc['isFull'] == true;
    final limit = rc['maxLimit'] ?? rc['limit'];
    final regCnt = rc['registeredStudentsCount'] ?? rc['studentCount'];
    String slotsStr;
    if (regCnt != null && limit != null) {
      slotsStr = '$regCnt/$limit';
    } else if (isSigned && limit != null) {
      slotsStr = 'Felvéve (max $limit)';
    } else if (isSigned) {
      slotsStr = 'Felvéve';
    } else if (isFull) {
      slotsStr = 'Betelt';
    } else {
      slotsStr = 'Elérhető';
    }

    final parsedSlots = <Map<String, dynamic>>[];
    if (rc['classInstanceInfos'] is List && (rc['classInstanceInfos'] as List).isNotEmpty) {
      for (final info in (rc['classInstanceInfos'] as List)) {
        if (info is! Map) continue;
        final dayIdx = _parseDayToken(
              info['dayOfWeekText']?.toString() ?? '',
              numericDayOfWeek: (info['dayOfWeek'] as num?)?.toInt(),
            ) ??
            -1;
        final stParts = (info['startTime']?.toString() ?? '').split(':');
        final enParts = (info['endTime']?.toString() ?? '').split(':');
        final sH = stParts.isNotEmpty ? int.tryParse(stParts[0]) : null;
        final sM = stParts.length > 1 ? int.tryParse(stParts[1]) : null;
        final eH = enParts.isNotEmpty ? int.tryParse(enParts[0]) : null;
        final eM = enParts.length > 1 ? int.tryParse(enParts[1]) : null;
        final rm = (info['rooms'] ?? info['room'] ?? rc['room'] ?? '').toString().trim();
        if (sH != null && sM != null && eH != null && eM != null) {
          parsedSlots.add({
            'day': dayIdx,
            'startH': sH,
            'startM': sM,
            'endH': eH,
            'endM': eM,
            'room': rm,
          });
        }
      }
    }

    if (parsedSlots.isEmpty && rc['timeTableInformation'] != null) {
      parsedSlots.addAll(_parseTimeTableInformation(rc['timeTableInformation'].toString()));
    }

    final firstSlot = parsedSlots.isNotEmpty ? parsedSlots.first : null;
    final extraSlots = parsedSlots.length > 1 ? parsedSlots.sublist(1) : const <Map<String, dynamic>>[];
    final fallbackRoom = (rc['room']?.toString().trim().isNotEmpty == true)
        ? rc['room'].toString().trim()
        : (rc['teachingMethod']?.toString().trim().isNotEmpty == true &&
                rc['teachingMethod']?.toString() != 'Nincs megadva'
            ? rc['teachingMethod'].toString().trim()
            : 'Időpont nélküli');

    final compGroup = rc['comparationTypeId']?.toString().trim() ?? '';
    final normalizedGroup = compGroup.isNotEmpty ? compGroup : 'g_${cType.toLowerCase()}';
    final effectiveId = courseId.isNotEmpty
        ? courseId
        : 'live_${subjectKey}_${cCode.isNotEmpty ? cCode : cType}';

    return {
      'id': effectiveId,
      'code': cCode.isNotEmpty ? cCode : cType,
      'type': cType.isNotEmpty ? cType : 'Kurzus',
      'day': firstSlot != null ? firstSlot['day'] : -1,
      'startH': firstSlot?['startH'],
      'startM': firstSlot?['startM'],
      'endH': firstSlot?['endH'],
      'endM': firstSlot?['endM'],
      'room': (firstSlot != null && (firstSlot['room']?.toString().isNotEmpty == true))
          ? firstSlot['room']
          : fallbackRoom,
      'tutor': tutor.isNotEmpty ? tutor : 'Oktató',
      'slots': slotsStr,
      'isMandatory': !cType.toLowerCase().contains('vizsgakurzus'),
      'isAlternate': !isSigned,
      'groupKey': normalizedGroup,
      'language': lang.isNotEmpty ? lang : 'Magyar',
      'isSigned': isSigned,
      'isOnWaitingList': isWaiting,
      'requirementNote': rc['signinRequirementText']?.toString() ?? rc['note']?.toString(),
      'extraSlots': extraSlots,
    };
  }

  /// Egy konkrét tantárgy összes választható kurzusának és idősávjának betöltése (on-demand kattintásra).
  static Future<List<Map<String, dynamic>>?> fetchSubjectCoursesRaw({
    required String subjectCode,
    required String neptunSubjectId,
    required String termGuid,
    String curriculumTemplateId = '',
    String curriculumTemplateLineId = '',
  }) async {
    if (storage.DataCache.getIsDemoAccount() ?? false) return null;
    if (storage.DataCache.getHasICSFile() ?? false) return null;
    if (!storage.DataCache.getIsModernApi()) return null;
    if (neptunSubjectId.isEmpty) return null;

    try {
      var token = await Generic.getSafeAccessToken();
      if (token.isEmpty) token = storage.DataCache.getAccessToken() ?? '';
      final baseUrl = storage.DataCache.getInstituteUrl() ?? '';
      if (token.isEmpty || baseUrl.isEmpty) return null;

      final qp = <String, String>{
        'subjectId': neptunSubjectId,
        if (termGuid.isNotEmpty) 'termId': termGuid,
        if (curriculumTemplateId.isNotEmpty) 'curriculumTemplateId': curriculumTemplateId,
        if (curriculumTemplateLineId.isNotEmpty) 'curriculumTemplateLineId': curriculumTemplateLineId,
      };
      final uri = Uri.parse('$baseUrl/api/SubjectApplication/GetSubjectsCourses').replace(queryParameters: qp);
      final res = await _APIRequest.getRequest(uri, bearerToken: token);
      final decoded = conv.jsonDecode(res);
      if (decoded is Map && decoded['data'] is List) {
        final subjectKey = subjectCode.trim().toUpperCase();
        final list = <Map<String, dynamic>>[];
        for (final raw in (decoded['data'] as List)) {
          if (raw is! Map) continue;
          list.add(_parseCourseDetailMap(
            Map<String, dynamic>.from(raw),
            subjectKey: subjectKey,
          ));
        }
        return list;
      }
    } catch (e) {
      debug.log('fetchSubjectCoursesRaw error: $e');
    }
    return null;
  }

  /// Frissíti egy tantárgy kurzusait a helyi titkosított katalógus cache-ben is.
  static Future<void> persistSubjectCoursesToCache(String subjectKeyOrId, List<Map<String, dynamic>> courses) async {
    final raw = storage.DataCache.getCachedRegCatalogRaw();
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = conv.jsonDecode(raw);
      if (decoded is Map && decoded['subjects'] is List) {
        final subjects = List<dynamic>.from(decoded['subjects'] as List);
        bool updated = false;
        for (int i = 0; i < subjects.length; i++) {
          if (subjects[i] is! Map) continue;
          final map = Map<String, dynamic>.from(subjects[i] as Map);
          if (map['id'] == subjectKeyOrId ||
              map['code']?.toString().toUpperCase() == subjectKeyOrId.toUpperCase()) {
            final signedCodes = <String>{};
            if (map['courses'] is List) {
              for (final existingC in (map['courses'] as List)) {
                if (existingC is Map && existingC['isSigned'] == true) {
                  signedCodes.add((existingC['code'] ?? '').toString().toUpperCase());
                }
              }
            }
            final mergedCourses = courses.map((c) {
              final codeUpper = (c['code'] ?? '').toString().toUpperCase();
              if (signedCodes.contains(codeUpper)) {
                return {...c, 'isSigned': true, 'isAlternate': false};
              }
              return c;
            }).toList();
            map['courses'] = mergedCourses;
            map['coursesLoaded'] = true;
            subjects[i] = map;
            updated = true;
            break;
          }
        }
        if (updated) {
          decoded['subjects'] = subjects;
          await storage.DataCache.setCachedRegCatalogRaw(conv.jsonEncode(decoded));
        }
      }
    } catch (_) {}
  }

  static Future<SubjectRegistrationCatalogResult?> fetchPlannerCatalog({
    String? termId,
    bool manual = false,
  }) async {
    if (storage.DataCache.getIsDemoAccount() ?? false) return null;
    if (storage.DataCache.getHasICSFile() ?? false) return null;

    final activeTermId = termId ?? storage.DataCache.getSelectedTermId() ?? '';
    await storage.DataCache.checkAndRefreshNetwork();
    final hasNet = storage.DataCache.getHasNetwork();
    final cached = getCachedCatalog(termId: activeTermId);
    if (!hasNet) return cached;

    if (!storage.DataCache.getIsModernApi()) {
      // Régi API fallback: legalább a valódi felvett tantárgyakat + órarendet betöltjük demo adatok nélkül
      try {
        final legacySubjects = await MarkbookRequest.getMarkbookSubjects(termId: activeTermId);
        if (legacySubjects != null && legacySubjects.isNotEmpty) {
          final rawList = legacySubjects.map((s) {
            final isFail = !s.completed && (s.grade == 1 || s.failState == 1);
            return <String, dynamic>{
              'id': 'legacy_${s.id}_${s.name.hashCode}',
              'code': s.id > 0 ? '${s.id}' : s.name.substring(0, min(8, s.name.length)).toUpperCase(),
              'name': s.name,
              'credits': s.credit,
              'semester': 1,
              'requirementType': 'Neptun tárgy',
              'subjectType': 'Kötelező törzsanyag',
              'isRequired': true,
              'isRegistered': true,
              'isCompleted': s.completed,
              'hasFailedBefore': isFail,
              'grade': s.grade > 0 ? s.grade : null,
              'statusLabel': s.completed
                  ? 'Teljesített${s.grade > 0 ? ' (${s.grade})' : ''}'
                  : (isFail ? 'Sikertelen' : 'Felvéve'),
              'courses': <Map<String, dynamic>>[],
              'coursesLoaded': false,
              'isExplicitSemester': false,
            };
          }).toList();
          final regCr = legacySubjects.fold<int>(0, (sum, s) => sum + s.credit);
          final compCr = legacySubjects.where((s) => s.completed).fold<int>(0, (sum, s) => sum + s.credit);
          final meta = {
            'termGuid': activeTermId,
            'termName': storage.DataCache.getSelectedTermName() ?? '',
            'termDataStatus': 'Aktív',
            'registeredSubjectCount': rawList.length,
            'registeredCreditSum': regCr,
            'completedTermCredits': compCr,
            'syncTimeMs': DateTime.now().millisecondsSinceEpoch,
          };
          const label = 'Neptun adatok (Régi API)';
          await storage.DataCache.setCachedRegCatalogRaw(conv.jsonEncode({
            'schemaVersion': _catalogSchemaVersion,
            'termId': activeTermId,
            'currentSemester': 1,
            'maxSemester': 6,
            'isLive': true,
            'sourceLabel': label,
            'activeTermMeta': meta,
            'cacheTimeMs': DateTime.now().millisecondsSinceEpoch,
            'subjects': rawList,
          }));
          return SubjectRegistrationCatalogResult(
            rawSubjects: rawList,
            estimatedCurrentSemester: 1,
            maxCurriculumSemester: 6,
            isLiveNeptunData: true,
            sourceLabel: label,
            activeTermMeta: meta,
          );
        }
      } catch (_) {}
      return cached;
    }

    try {
      var token = await Generic.getSafeAccessToken();
      if (token.isEmpty) {
        token = storage.DataCache.getAccessToken() ?? '';
      }
      final baseUrl = storage.DataCache.getInstituteUrl() ?? '';
      if (token.isEmpty || baseUrl.isEmpty) return cached;

      // 1. Párhuzamos metaadat lekérések (félévek, státusz, kreditek, mintatanterv sablonok, friss jegyek)
      Future<dynamic> fetchJson(String path) async {
        try {
          final raw = await _APIRequest.getRequest(Uri.parse('$baseUrl$path'), bearerToken: token);
          return conv.jsonDecode(raw);
        } catch (_) {
          return null;
        }
      }

      final metaResults = await Future.wait([
        TermsRequest.getTerms(),
        fetchJson('/api/TakenSubjects/Terms'),
        fetchJson('/api/SubjectApplication/Terms'),
        fetchJson('/api/dashboard/actualterm'),
        MarkbookRequest.getCreditProgress(),
        fetchJson('/api/Advancement/GetStudentCurriculumTemplates'),
        fetchJson('/api/Dashboard/GetListOfTopItemsFromIndexLineEntry'),
      ]);

      final List<Term> terms = metaResults[0] as List<Term>;
      final takenTermsJson = metaResults[1];
      final appTermsJson = metaResults[2];
      final actualTermJson = metaResults[3];
      final creditProgress = metaResults[4] as CreditProgressModel?;
      final templatesJson = metaResults[5];
      final indexTopJson = metaResults[6];

      final actualData = (actualTermJson is Map && actualTermJson['data'] is Map)
          ? Map<String, dynamic>.from(actualTermJson['data'] as Map)
          : <String, dynamic>{};

      String activeTermName = storage.DataCache.getSelectedTermName() ??
          actualData['term']?.toString() ??
          '';
      String effectiveTermGuid = '';

      if (activeTermId.isNotEmpty) {
        for (final t in terms) {
          if (t.id == activeTermId || t.termName == activeTermId || t.termName == activeTermName) {
            effectiveTermGuid = t.id;
            activeTermName = t.termName;
            break;
          }
        }
        if (effectiveTermGuid.isEmpty && activeTermGuidLooksLikeUuid(activeTermId)) {
          effectiveTermGuid = activeTermId;
        }
      }
      if (effectiveTermGuid.isEmpty && terms.isNotEmpty) {
        // Előnyben részesítjük az actualterm nevét vagy az utolsó félévet
        final actTermText = actualData['term']?.toString() ?? '';
        final matched = terms.where((t) => actTermText.isNotEmpty && t.termName == actTermText);
        final pick = matched.isNotEmpty ? matched.first : terms.last;
        effectiveTermGuid = pick.id;
        activeTermName = pick.termName;
      }

      // Numerikus termId és kredit adatok kinyerése a TakenSubjects/Terms & SubjectApplication/Terms végpontokból
      final List<Map<String, dynamic>> takenTermsList = (takenTermsJson is Map && takenTermsJson['data'] is List)
          ? (takenTermsJson['data'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[];

      int? apiTermCreditSum;
      int apiTermCompletedCredit = 0;
      bool apiTermIsClosed = false;
      for (final tt in takenTermsList) {
        final val = tt['value']?.toString() ?? '';
        final txt = tt['text']?.toString() ?? '';
        if (val == effectiveTermGuid || (activeTermName.isNotEmpty && txt == activeTermName)) {
          if (effectiveTermGuid.isEmpty) effectiveTermGuid = val;
          if (activeTermName.isEmpty) activeTermName = txt;
          apiTermCreditSum = (tt['creditSum'] as num?)?.toInt();
          apiTermCompletedCredit = (tt['completedCredit'] as num?)?.toInt() ?? 0;
          apiTermIsClosed = tt['isClosed'] == true;
          break;
        }
      }

      int? numericTermId;
      final List<Map<String, dynamic>> appTermsList = (appTermsJson is Map && appTermsJson['data'] is List)
          ? (appTermsJson['data'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[];
      for (final at in appTermsList) {
        final txt = at['text']?.toString() ?? '';
        if ((activeTermName.isNotEmpty && txt == activeTermName) || (activeTermName.isEmpty && at['isActualTerm'] == true)) {
          numericTermId = (at['value'] as num?)?.toInt() ?? int.tryParse(at['value']?.toString() ?? '');
          apiTermCreditSum ??= (at['creditSum'] as num?)?.toInt();
          if (activeTermName.isEmpty) activeTermName = txt;
          break;
        }
      }
      if (numericTermId == null && (actualData['term']?.toString() == activeTermName || activeTermName.isEmpty)) {
        numericTermId = (actualData['termId'] as num?)?.toInt();
      }

      // Sablon ID-k összegyűjtése mintatantervhez
      final templateIds = <String>{};
      int? templateMaxTerm;
      if (templatesJson is Map && templatesJson['data'] is List) {
        for (final tm in (templatesJson['data'] as List)) {
          if (tm is! Map) continue;
          final tid = tm['curriculumTemplateId']?.toString() ?? '';
          if (tid.isNotEmpty) templateIds.add(tid);
          final td = tm['termData'];
          if (td is Map) {
            final maxT = (td['maxTermNumber'] as num?)?.toInt();
            if (maxT != null && (templateMaxTerm == null || maxT > templateMaxTerm)) {
              templateMaxTerm = maxT;
            }
          }
        }
      }
      if (templateIds.isEmpty && numericTermId != null) {
        final curListJson = await fetchJson('/api/SubjectApplication/Curriculum?subjectType=1&termId=$numericTermId');
        if (curListJson is Map && curListJson['data'] is List) {
          for (final item in (curListJson['data'] as List)) {
            if (item is Map && item['value'] != null) {
              templateIds.add(item['value'].toString());
            }
          }
        }
      }

      // 2. Előző cache-ből részletes már letöltött kurzusok átmentése (ha korábban kinyitotta a user)
      final Map<String, List<Map<String, dynamic>>> prevDetailedCourses = {};
      if (cached != null) {
        for (final s in cached.rawSubjects) {
          if (s['coursesLoaded'] == true && s['courses'] is List && (s['courses'] as List).isNotEmpty) {
            final k = (s['code'] ?? s['name'] ?? '').toString().trim().toUpperCase();
            if (k.isNotEmpty) {
              prevDetailedCourses[k] = (s['courses'] as List)
                  .whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList();
            }
          }
        }
      }

      // 3. Helyi naptár cache órák (fallback idősávhoz ha nincs timeTableInformation)
      final Map<String, List<Map<String, dynamic>>> timetableBySubject = {};
      try {
        for (final wOffset in const [1, 0, 2]) {
          final weekCache = storage.DataCache.getWeekCalendarCache(wOffset, termId: activeTermId);
          if (weekCache != null && weekCache['entries'] is List) {
            for (final rawEntry in (weekCache['entries'] as List)) {
              if (rawEntry == null) continue;
              final entry = CalendarEntry('0', '0', 'NULL', 'NULL', false).fillWithExisting(rawEntry.toString());
              if (entry.isExam || entry.isTask) continue;
              final day = _weekdayFromEpoch(entry.startEpoch);
              if (day == null) continue;
              final st = DateTime.fromMillisecondsSinceEpoch(entry.startEpoch);
              final en = DateTime.fromMillisecondsSinceEpoch(entry.endEpoch);
              final key = (entry.subjectCode.isNotEmpty && entry.subjectCode != '-')
                  ? entry.subjectCode.toUpperCase()
                  : entry.title.toUpperCase();
              final cId = 'cal_${key}_${entry.classInstanceId ?? '${day}_${st.hour}_${st.minute}'}';
              final list = timetableBySubject.putIfAbsent(key, () => []);
              if (!list.any((x) => x['day'] == day && x['startH'] == st.hour && x['startM'] == st.minute)) {
                list.add({
                  'id': cId,
                  'code': entry.subjectCode.isNotEmpty ? entry.subjectCode : 'KURZUS',
                  'type': (entry.courseType != null && entry.courseType!.isNotEmpty) ? entry.courseType! : 'Óra',
                  'day': day,
                  'startH': st.hour,
                  'startM': st.minute,
                  'endH': en.hour,
                  'endM': en.minute,
                  'room': entry.location.isNotEmpty ? entry.location : 'Nincs terem',
                  'tutor': entry.teacher.isNotEmpty ? entry.teacher : 'Neptun oktató',
                  'slots': 'Felvéve',
                  'isMandatory': true,
                  'isAlternate': false,
                  'groupKey': 'g_${(entry.courseType ?? 'ora').toLowerCase()}',
                  'isSigned': true,
                });
              }
            }
          }
        }
      } catch (_) {}

      final Map<String, Map<String, dynamic>> mergedSubjects = {};

      Map<String, dynamic> ensureSubject({
        required String code,
        required String name,
      }) {
        final key = (code.isNotEmpty ? code : name).trim().toUpperCase();
        return mergedSubjects.putIfAbsent(key, () => <String, dynamic>{
          'id': 'live_sub_$key',
          'code': code.isNotEmpty ? code : key,
          'name': name.isNotEmpty ? name : code,
          'credits': 0,
          'semester': 1,
          'requirementType': 'Évközi jegy',
          'subjectType': 'Kötelező törzsanyag',
          'isRequired': true,
          'isRegistered': false,
          'isCompleted': false,
          'hasFailedBefore': false,
          'prerequisites': <String>[],
          'arePrerequisitesMet': true,
          'courses': <Map<String, dynamic>>[],
          'neptunSubjectId': '',
          'neptunTermId': effectiveTermGuid,
          'curriculumTemplateId': '',
          'curriculumTemplateLineId': '',
          'curriculumTemplateName': '',
          'isInProgress': false,
          'isWaiting': false,
          'timesTaken': 1,
          'grade': null,
          'statusLabel': '',
          'statusReasons': <String>[],
          'coursesLoaded': false,
          'isExplicitSemester': false,
        });
      }

      void mergeCoursesInto(Map<String, dynamic> target, List<Map<String, dynamic>> incoming) {
        final existing = List<Map<String, dynamic>>.from(target['courses'] as List);
        for (final c in incoming) {
          final cId = c['id']?.toString() ?? '';
          final cCode = (c['code'] ?? '').toString().trim().toUpperCase();
          final idx = existing.indexWhere((e) =>
              (cId.isNotEmpty && e['id'] == cId) ||
              (cCode.isNotEmpty && (e['code'] ?? '').toString().trim().toUpperCase() == cCode));
          if (idx >= 0) {
            final prev = existing[idx];
            final hasTimeNew = (c['day'] as int? ?? -1) >= 0;
            final hasTimePrev = (prev['day'] as int? ?? -1) >= 0;
            final merged = Map<String, dynamic>.from(hasTimeNew || !hasTimePrev ? c : prev);
            merged['isSigned'] = prev['isSigned'] == true || c['isSigned'] == true;
            if (merged['isSigned'] == true) merged['isAlternate'] = false;
            existing[idx] = merged;
          } else {
            existing.add(c);
          }
        }
        target['courses'] = existing;
      }

      // 4. Aktív félévi adatok párhuzamos lekérése (LIMIT NÉLKÜL, teljes lapozással!)
      Future<List<Map<String, dynamic>>> fetchRegisteredCourses() async {
        if (effectiveTermGuid.isEmpty) return [];
        final url = Uri.parse(
          '$baseUrl/api/RegisteredCourses/GetRegisteredCourses?request.termId=$effectiveTermGuid&sortAndPage.subjectName=asc',
        );
        try {
          final res = await _APIRequest.getRequest(url, bearerToken: token);
          final dec = conv.jsonDecode(res);
          if (dec is Map && dec['data'] is List) {
            return (dec['data'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
          }
        } catch (_) {}
        return [];
      }

      Future<List<Map<String, dynamic>>> fetchActiveTakenSubjects() async {
        if (effectiveTermGuid.isEmpty) return [];
        final paged = await _APIRequest.fetchAllPagedData(
          '$baseUrl/api/TakenSubjects?request.termId=$effectiveTermGuid&sortAndPage.subjectName=asc',
          bearerToken: token,
          pageSize: 50,
          itemKeyBuilder: (m) => '${m['indexLineId'] ?? ''}|${m['subjectCode'] ?? ''}',
        );
        if (paged.items.isNotEmpty) return paged.items;
        // Fallback Advancement végpontra
        final fb = await fetchJson('/api/Advancement/GetStudentTakenSubjectsByTerm?termId=$effectiveTermGuid');
        if (fb is Map && fb['data'] is List) {
          return (fb['data'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        }
        return [];
      }

      Future<List<Map<String, dynamic>>> fetchSchedulableAll({required bool completedOnly}) async {
        final termParam = numericTermId != null ? '&request.termId=$numericTermId' : '';
        final url =
            '$baseUrl/api/SubjectApplication/SchedulableSubjects?request.hasCompletedSubjects=$completedOnly&request.subjectType=1$termParam&request.hasRegisteredSubjects=true&request.hasScheduledSubjects=false&sortAndPage.credit=desc';
        final paged = await _APIRequest.fetchAllPagedData(
          url,
          bearerToken: token,
          pageSize: 50,
          itemKeyBuilder: (m) => '${m['id'] ?? ''}|${m['code'] ?? ''}|${m['curriculumTemplateLineId'] ?? ''}',
        );
        return paged.items;
      }

      Future<List<Map<String, dynamic>>> fetchAllAdvancements() async {
        final allData = <Map<String, dynamic>>[];
        for (final tmplId in templateIds) {
          final j = await fetchJson(
            '/api/Curriculum/GetStudentHierarchicalAdvancements?request.curriculumTemplateId=$tmplId&sortModel.name=asc',
          );
          if (j is Map && j['data'] is Map) {
            allData.add(Map<String, dynamic>.from(j['data'] as Map));
          }
        }
        return allData;
      }

      // Korábbi lezárt / átviteli félévek lekérése (teljesített / elbukott tárgyak felismeréséhez!)
      Future<List<({bool isZeroTerm, bool isClosed, bool termAllCompleted, String termText, List<Map<String, dynamic>> items})>> fetchPastTerms() async {
        final out = <({bool isZeroTerm, bool isClosed, bool termAllCompleted, String termText, List<Map<String, dynamic>> items})>[];
        final futures = <Future<void>>[];
        for (final tt in takenTermsList) {
          final tGuid = tt['value']?.toString() ?? '';
          final tText = tt['text']?.toString() ?? '';
          if (tGuid.isEmpty || tGuid == effectiveTermGuid) continue;
          final isZero = tText.toLowerCase().contains('0. félév');
          final isClosed = tt['isClosed'] == true;
          final cSum = (tt['creditSum'] as num?)?.toInt() ?? 0;
          final cComp = (tt['completedCredit'] as num?)?.toInt() ?? 0;
          final allDone = isZero && cSum > 0 && cComp >= cSum;
          futures.add(() async {
            final paged = await _APIRequest.fetchAllPagedData(
              '$baseUrl/api/TakenSubjects?request.termId=$tGuid&sortAndPage.subjectName=asc',
              bearerToken: token,
              pageSize: 50,
              itemKeyBuilder: (m) => '${m['indexLineId'] ?? ''}|${m['subjectCode'] ?? ''}',
            );
            if (paged.items.isNotEmpty) {
              out.add((
                isZeroTerm: isZero,
                isClosed: isClosed,
                termAllCompleted: allDone,
                termText: tText,
                items: paged.items,
              ));
            }
          }());
        }
        await Future.wait(futures);
        return out;
      }

      final dataBatches = await Future.wait([
        fetchRegisteredCourses(),
        fetchActiveTakenSubjects(),
        fetchSchedulableAll(completedOnly: false),
        fetchAllAdvancements(),
        fetchPastTerms(),
      ]);

      final regCoursesRaw = dataBatches[0] as List<Map<String, dynamic>>;
      final activeTakenRaw = dataBatches[1] as List<Map<String, dynamic>>;
      final schedulableRaw = dataBatches[2] as List<Map<String, dynamic>>;
      final advancementsRaw = dataBatches[3] as List<Map<String, dynamic>>;
      final pastTermsRaw = dataBatches[4] as List<({bool isZeroTerm, bool isClosed, bool termAllCompleted, String termText, List<Map<String, dynamic>> items})>;

      // Ha nincs GetStudentHierarchicalAdvancements (pl. Óbudain ez más modul), töltsük le a SchedulableSubjects teljesített tárgyait is
      List<Map<String, dynamic>> schedulableCompletedRaw = const [];
      if (advancementsRaw.isEmpty) {
        schedulableCompletedRaw = await fetchSchedulableAll(completedOnly: true);
      }

      // A) Mintatanterv (GetStudentHierarchicalAdvancements) feldolgozása
      void ingestAdvancementSubjects(List<dynamic> items, {String fallbackSignupType = 'Kötelező'}) {
        for (final raw in items) {
          if (raw is! Map) continue;
          final item = Map<String, dynamic>.from(raw);
          final code = (item['code'] ?? item['subjectCode'] ?? '').toString().trim();
          final name = (item['name'] ?? item['subjectName'] ?? code).toString().trim();
          if (name.isEmpty) continue;
          final target = ensureSubject(code: code, name: name);
          final cr = (item['credit'] as num?)?.toInt() ?? 0;
          if (cr > ((target['credits'] as int?) ?? 0)) target['credits'] = cr;
          final recTerm = (item['recommendedTerm'] as num?)?.toInt();
          if (recTerm != null && recTerm > 0) {
            target['semester'] = recTerm;
            target['isExplicitSemester'] = true;
          }
          if ((item['requirement'] ?? '').toString().isNotEmpty) {
            target['requirementType'] = item['requirement'].toString();
          }
          final signup = (item['signupType'] ?? fallbackSignupType).toString();
          target['subjectType'] = _normalizeSubjectTypeLabel(signup);
          target['isRequired'] = _isSubjectRequiredFromTypeStr(signup);
          if ((item['subjectId'] ?? '').toString().isNotEmpty &&
              (target['neptunSubjectId']?.toString().isEmpty ?? true)) {
            target['neptunSubjectId'] = item['subjectId'].toString();
          }
          if ((item['curriculumTemplateLineId'] ?? '').toString().isNotEmpty &&
              (target['curriculumTemplateLineId']?.toString().isEmpty ?? true)) {
            target['curriculumTemplateLineId'] = item['curriculumTemplateLineId'].toString();
          }
          final st = _extractStatusFromItem(item);
          if (st.isCompleted) target['isCompleted'] = true;
          if (st.hasFailed) target['hasFailedBefore'] = true;
          if (item['curriculumStatuses'] is Map &&
              (item['curriculumStatuses'] as Map)['isTakenInCurrentSemester'] == true) {
            target['isRegistered'] = true;
          }
          if (st.statusLabel.isNotEmpty && (target['statusLabel']?.toString().isEmpty ?? true)) {
            target['statusLabel'] = st.statusLabel;
          }
        }
      }

      void walkAdvancementGroup(Map<String, dynamic> group) {
        final groupName = (group['name'] ?? group['signupType'] ?? 'Kötelezően választható').toString();
        for (final key in const ['subjects', 'mandatorySubjects', 'curriculumSubjects', 'items']) {
          if (group[key] is List) {
            ingestAdvancementSubjects(group[key] as List, fallbackSignupType: groupName);
          }
        }
        for (final childKey in const ['hierarchicalCurriculumSubjectGroupModels', 'childGroups', 'groups']) {
          if (group[childKey] is List) {
            for (final ch in (group[childKey] as List)) {
              if (ch is Map) walkAdvancementGroup(Map<String, dynamic>.from(ch));
            }
          }
        }
      }

      for (final adv in advancementsRaw) {
        if (adv['mandatorySubjects'] is List) {
          ingestAdvancementSubjects(adv['mandatorySubjects'] as List, fallbackSignupType: 'Kötelező');
        }
        if (adv['hierarchicalCurriculumSubjectGroupModels'] is List) {
          for (final g in (adv['hierarchicalCurriculumSubjectGroupModels'] as List)) {
            if (g is Map) walkAdvancementGroup(Map<String, dynamic>.from(g));
          }
        }
      }

      // B) Korábbi félévek eredményei (Teljesített / Bukott / Átvitt tárgyak)
      for (final past in pastTermsRaw) {
        for (final item in past.items) {
          final code = (item['subjectCode'] ?? item['code'] ?? '').toString().trim();
          final name = (item['subjectName'] ?? item['name'] ?? code).toString().trim();
          if (name.isEmpty) continue;
          final key = (code.isNotEmpty ? code : name).toUpperCase();
          final existing = mergedSubjects[key];
          final st = _extractStatusFromItem(
            item,
            closedPastTerm: !past.isZeroTerm && past.isClosed,
          );
          final bool completedHere = past.termAllCompleted || st.isCompleted;
          if (existing != null) {
            final cr = (item['subjectCredit'] as num?)?.toInt() ?? 0;
            if (cr > ((existing['credits'] as int?) ?? 0)) existing['credits'] = cr;
            if (completedHere) existing['isCompleted'] = true;
            if (!completedHere && st.hasFailed) existing['hasFailedBefore'] = true;
            if (st.grade != null && (existing['grade'] == null || (st.grade! > (existing['grade'] as int)))) {
              existing['grade'] = st.grade;
            }
            if ((existing['statusReasons'] as List).isEmpty && !completedHere && st.hasFailed) {
              existing['statusReasons'] = ['Korábban nem teljesített (${past.termText})'];
            }
          } else if (completedHere || st.hasFailed) {
            // Korábbi félévben teljesített vagy elbukott tárgy is látszódjon (Teljesített / Elmaradt)
            final target = ensureSubject(code: code, name: name);
            target['credits'] = (item['subjectCredit'] as num?)?.toInt() ?? 0;
            target['requirementType'] = item['requirementType']?.toString() ?? 'Vizsga';
            if (completedHere) {
              target['isCompleted'] = true;
              target['statusLabel'] = st.statusLabel.isNotEmpty
                  ? st.statusLabel
                  : 'Teljesített (${past.termText})';
            } else if (!past.isZeroTerm) {
              target['hasFailedBefore'] = true;
              target['statusLabel'] = st.statusLabel.isNotEmpty ? st.statusLabel : 'Korábban nem teljesített';
              target['statusReasons'] = ['Korábbi félév (${past.termText}): ${target['statusLabel']}'];
            }
          }
        }
      }

      // C) SchedulableSubjects feldolgozása (valódi szemeszterekkel, templateId-kkal!)
      void ingestSchedulableList(List<Map<String, dynamic>> list, {bool forceCompleted = false}) {
        for (final item in list) {
          final code = (item['code'] ?? item['subjectCode'] ?? '').toString().trim();
          final name = (item['title'] ?? item['subjectName'] ?? item['name'] ?? code).toString().trim();
          if (name.isEmpty) continue;
          final target = ensureSubject(code: code, name: name);

          final cr = (item['credit'] as num?)?.toInt() ?? (item['subjectCredit'] as num?)?.toInt() ?? 0;
          if (cr > ((target['credits'] as int?) ?? 0)) target['credits'] = cr;

          final sem = (item['semester'] as num?)?.toInt() ?? (item['recommendedTerm'] as num?)?.toInt();
          if (sem != null && sem > 0) {
            target['semester'] = sem;
            target['isExplicitSemester'] = true;
          }

          if ((item['requirementType'] ?? '').toString().isNotEmpty) {
            target['requirementType'] = item['requirementType'].toString();
          }

          final rawType = (item['type'] ?? item['subjectGroup'] ?? '').toString();
          if (rawType.isNotEmpty) {
            target['subjectType'] = _normalizeSubjectTypeLabel(rawType);
            target['isRequired'] = _isSubjectRequiredFromTypeStr(rawType);
          }

          if ((item['id'] ?? '').toString().isNotEmpty) target['neptunSubjectId'] = item['id'].toString();
          if ((item['termId'] ?? '').toString().isNotEmpty) target['neptunTermId'] = item['termId'].toString();
          if ((item['curriculumTemplateId'] ?? '').toString().isNotEmpty) {
            target['curriculumTemplateId'] = item['curriculumTemplateId'].toString();
          }
          if ((item['curriculumTemplateLineId'] ?? '').toString().isNotEmpty) {
            target['curriculumTemplateLineId'] = item['curriculumTemplateLineId'].toString();
          }
          if ((item['curriculumTemplateName'] ?? '').toString().isNotEmpty) {
            target['curriculumTemplateName'] = item['curriculumTemplateName'].toString();
          }

          if (item['isRegistered'] == true) target['isRegistered'] = true;
          if (item['isInProgress'] == true) target['isInProgress'] = true;
          if (item['isWaiting'] == true) target['isWaiting'] = true;

          final st = _extractStatusFromItem(item);
          if (forceCompleted || st.isCompleted) target['isCompleted'] = true;
          if (st.hasFailed && target['isCompleted'] != true) target['hasFailedBefore'] = true;
          if (st.grade != null) target['grade'] = st.grade;
          if (st.statusLabel.isNotEmpty) target['statusLabel'] = st.statusLabel;
          if (st.reasons.isNotEmpty) {
            target['statusReasons'] = {...(target['statusReasons'] as List).map((e) => e.toString()), ...st.reasons}.toList();
          }
        }
      }

      ingestSchedulableList(schedulableRaw);
      if (schedulableCompletedRaw.isNotEmpty) {
        ingestSchedulableList(schedulableCompletedRaw, forceCompleted: true);
      }

      // D) Aktív félévben felvett tárgyak (TakenSubjects - ÖSSZES tárgy, pl. mind a 12!)
      for (final item in activeTakenRaw) {
        final code = (item['subjectCode'] ?? item['code'] ?? '').toString().trim();
        final name = (item['subjectName'] ?? item['name'] ?? code).toString().trim();
        if (name.isEmpty) continue;
        final target = ensureSubject(code: code, name: name);
        target['isRegistered'] = true;

        final cr = (item['subjectCredit'] as num?)?.toInt() ?? (item['credit'] as num?)?.toInt() ?? 0;
        if (cr > ((target['credits'] as int?) ?? 0)) target['credits'] = cr;
        if ((item['requirementType'] ?? '').toString().isNotEmpty) {
          target['requirementType'] = item['requirementType'].toString();
        }
        if ((item['subjectId'] ?? '').toString().isNotEmpty &&
            (target['neptunSubjectId']?.toString().isEmpty ?? true)) {
          target['neptunSubjectId'] = item['subjectId'].toString();
        }
        if ((item['termId'] ?? '').toString().isNotEmpty) {
          target['neptunTermId'] = item['termId'].toString();
        }
        final times = (item['numberOfTimesTakingSubject'] as num?)?.toInt() ?? 1;
        target['timesTaken'] = max(times, (target['timesTaken'] as int?) ?? 1);
        final st = _extractStatusFromItem(item);
        if (st.isCompleted) target['isCompleted'] = true;
        if (st.hasFailed && target['isCompleted'] != true) target['hasFailedBefore'] = true;
        if (st.grade != null) target['grade'] = st.grade;
        if (st.statusLabel.isNotEmpty) {
          target['statusLabel'] = st.statusLabel;
        } else if ((target['statusLabel']?.toString().isEmpty ?? true)) {
          target['statusLabel'] = times > 1 ? 'Felvéve ($times. felvétel)' : 'Felvéve (Aktív)';
        }
        if (st.reasons.isNotEmpty) {
          target['statusReasons'] = {...(target['statusReasons'] as List).map((e) => e.toString()), ...st.reasons}.toList();
        }
      }

      // E) Aktív félév felvett kurzusai (RegisteredCourses/GetRegisteredCourses - pontos órarend & courseId!)
      for (final rc in regCoursesRaw) {
        final code = (rc['subjectCode'] ?? rc['code'] ?? '').toString().trim();
        final name = (rc['subjectName'] ?? rc['name'] ?? code).toString().trim();
        if (name.isEmpty) continue;
        final key = (code.isNotEmpty ? code : name).toUpperCase();
        final target = ensureSubject(code: code, name: name);
        target['isRegistered'] = true;
        if ((rc['subjectId'] ?? '').toString().isNotEmpty &&
            (target['neptunSubjectId']?.toString().isEmpty ?? true)) {
          target['neptunSubjectId'] = rc['subjectId'].toString();
        }
        final courseMap = _parseCourseDetailMap(
          rc,
          subjectKey: key,
          forceSigned: true,
        );
        mergeCoursesInto(target, [courseMap]);
        final st = _extractStatusFromItem(rc);
        if (st.isCompleted) target['isCompleted'] = true;
        if (st.hasFailed && target['isCompleted'] != true) target['hasFailedBefore'] = true;
      }

      // F) Friss jegyek & Markbook helyi cache összefésülése az aktív félévhez
      if (indexTopJson is Map && indexTopJson['data'] is List) {
        for (final row in (indexTopJson['data'] as List)) {
          if (row is! Map) continue;
          final rowTermId = row['termId']?.toString() ?? '';
          final rowTermName = row['termName']?.toString() ?? '';
          if (rowTermId != effectiveTermGuid && rowTermName != activeTermName) continue;
          final code = (row['subjectCode'] ?? '').toString().trim().toUpperCase();
          final sName = (row['subjectName'] ?? '').toString().trim().toUpperCase();
          final target = mergedSubjects[code] ?? mergedSubjects[sName];
          if (target != null) {
            final st = _extractStatusFromItem(Map<String, dynamic>.from(row));
            if (st.grade != null) target['grade'] = st.grade;
            if (st.isCompleted) target['isCompleted'] = true;
            if (st.hasFailed) target['hasFailedBefore'] = true;
            if (st.statusLabel.isNotEmpty) target['statusLabel'] = st.statusLabel;
          }
        }
      }
      try {
        final mbRaw = storage.DataCache.getCachedMarkbookRaw();
        if (mbRaw != null && mbRaw.isNotEmpty) {
          final mbDec = conv.jsonDecode(mbRaw);
          if (mbDec is Map &&
              (mbDec['termId'] == null || mbDec['termId'] == activeTermId || mbDec['termId'] == effectiveTermGuid) &&
              mbDec['entries'] is List) {
            final Map<String, Map<String, dynamic>> byUpperName = {};
            mergedSubjects.forEach((_, v) {
              byUpperName[v['name'].toString().trim().toUpperCase()] = v;
            });
            for (final entryStr in (mbDec['entries'] as List)) {
              if (entryStr == null) continue;
              final mbSubj = Subject(false, 0, 'NULL', 0, 0, 0).fillWithExisting(entryStr.toString());
              final target = byUpperName[mbSubj.name.trim().toUpperCase()];
              if (target != null) {
                if (mbSubj.completed) target['isCompleted'] = true;
                if (mbSubj.grade > 0) {
                  target['grade'] = mbSubj.grade;
                  if (mbSubj.grade == 1) {
                    target['hasFailedBefore'] = true;
                    target['statusLabel'] = 'Elégtelen (1)';
                  } else {
                    target['isCompleted'] = true;
                    target['statusLabel'] = 'Jegy: ${mbSubj.grade}';
                  }
                } else if (mbSubj.failState == 1) {
                  target['hasFailedBefore'] = true;
                  target['statusLabel'] = 'Megtagadva';
                }
              }
            }
          }
        }
      } catch (_) {}

      // G) Korábban letöltött részletes kurzusopciók + órarend fallback
      mergedSubjects.forEach((key, target) {
        final prevCourses = prevDetailedCourses[key];
        if (prevCourses != null && prevCourses.isNotEmpty) {
          mergeCoursesInto(target, prevCourses);
          target['coursesLoaded'] = true;
        }
        final upperName = target['name'].toString().toUpperCase();
        final ttFallback = timetableBySubject[key] ?? timetableBySubject[upperName];
        if (ttFallback != null && ttFallback.isNotEmpty) {
          final currentCourses = target['courses'] as List;
          final hasScheduled = currentCourses.any((c) => c is Map && ((c['day'] as int? ?? -1) >= 0));
          if (!hasScheduled) {
            mergeCoursesInto(target, ttFallback);
          }
        }
      });

      // H) Valós aktív félév sorszám becslése (registered mandatory subjects mode vs actualterm)
      int maxSem = templateMaxTerm ?? 1;
      final semVotes = <int, int>{};
      for (final target in mergedSubjects.values) {
        final s = (target['semester'] as int?) ?? 1;
        if (target['isExplicitSemester'] == true && s > maxSem) maxSem = s;
        if (target['isRegistered'] == true &&
            target['isExplicitSemester'] == true &&
            target['isRequired'] == true &&
            s > 0) {
          semVotes[s] = (semVotes[s] ?? 0) + 1;
        }
      }
      int? modeSem;
      int bestVotes = -1;
      semVotes.forEach((sem, count) {
        if (count > bestVotes || (count == bestVotes && (modeSem == null || sem > modeSem!))) {
          bestVotes = count;
          modeSem = sem;
        }
      });

      final int? resolvedModeSem = modeSem;
      final int? actualSemRaw = (actualData['semester'] as num?)?.toInt();
      int estSemester = resolvedModeSem ??
          actualSemRaw ??
          (creditProgress != null && creditProgress.requiredCredit > 0
              ? ((creditProgress.completedCredit / 30.0).floor() + 1)
              : 1);
      if (actualSemRaw != null && resolvedModeSem != null && actualSemRaw > resolvedModeSem) {
        estSemester = actualSemRaw;
      }
      if (estSemester > maxSem) maxSem = estSemester;
      estSemester = estSemester.clamp(1, max(1, maxSem));

      // Nem explicit szemeszterű felvett tárgyakhoz (pl. szabadon választható/testnevelés) rendeljük az estSemester-t
      for (final target in mergedSubjects.values) {
        if (target['isExplicitSemester'] != true) {
          target['semester'] = estSemester;
        }
      }

      if (mergedSubjects.isNotEmpty) {
        final rawList = mergedSubjects.values.toList();
        final regSubjects = rawList.where((s) => s['isRegistered'] == true).toList();
        final regCredits = regSubjects.fold<int>(0, (sum, s) => sum + ((s['credits'] as int?) ?? 0));
        final termDoneCredits = rawList
            .where((s) => s['isRegistered'] == true && s['isCompleted'] == true)
            .fold<int>(0, (sum, s) => sum + ((s['credits'] as int?) ?? 0));

        final activeMeta = <String, dynamic>{
          'termGuid': effectiveTermGuid,
          'termName': activeTermName,
          'numericTermId': numericTermId,
          'termDataStatus': actualData['termDataStatus']?.toString() ?? (apiTermIsClosed ? 'Lezárt' : 'Aktív'),
          'financialStatus': actualData['financialStatus']?.toString() ?? '',
          'registeredSubjectCount': regSubjects.length,
          'registeredCreditSum': regCredits > 0 ? regCredits : (apiTermCreditSum ?? 0),
          'completedTermCredits': max(apiTermCompletedCredit, termDoneCredits),
          'overallCompletedCredits': creditProgress?.completedCredit ?? 0,
          'overallRequiredCredits': creditProgress?.requiredCredit ?? 0,
          'isClosed': apiTermIsClosed,
          'syncTimeMs': DateTime.now().millisecondsSinceEpoch,
        };

        const label = 'Élő Neptun szinkron';
        await storage.DataCache.setCachedRegCatalogRaw(conv.jsonEncode({
          'schemaVersion': _catalogSchemaVersion,
          'termId': activeTermId,
          'currentSemester': estSemester,
          'maxSemester': maxSem,
          'isLive': true,
          'sourceLabel': label,
          'activeTermMeta': activeMeta,
          'cacheTimeMs': DateTime.now().millisecondsSinceEpoch,
          'subjects': rawList,
        }));
        return SubjectRegistrationCatalogResult(
          rawSubjects: rawList,
          estimatedCurrentSemester: estSemester,
          maxCurriculumSemester: maxSem,
          isLiveNeptunData: true,
          sourceLabel: label,
          activeTermMeta: activeMeta,
        );
      }
    } catch (e) {
      debug.log('SubjectRegistrationRequest error: $e');
    }

    return cached;
  }

  static bool activeTermGuidLooksLikeUuid(String s) => s.contains('-') && s.length > 20;
}

/// Per-user static state; cleared on logout and before a new login.
class APISession {
  static int _generation = 0;

  /// Changes on logout; work started earlier must not write session state.
  static int get generation => _generation;
  static bool isCurrent(int generation) => generation == _generation;

  static void clear() {
    _APIRequest._cookieJar.clear();
    CalendarRequest._cachedTrainingIds = null;
  }

  static void logout() {
    _generation++;
    clear();
    _APIRequest._isRefreshingToken = false;
    final c = _APIRequest._refreshCompleter;
    if (c != null && !c.isCompleted) {
      c.complete();
    }
    _APIRequest._refreshCompleter = null;
    _APIRequest._reloginFailures = 0;
  }
}

class OfferedGradeItem {
  final String id;
  final String subjectName;
  final String subjectCode;
  final String result;
  final String tutor;
  final String resultDate;
  final String term;
  final int uiDisplayStateType;
  final List<String> uiDisplayReasons;

  // Optional detail fields merged from GetOfferedGradeDetails
  final int? offeredGradeStatusEnum; // 59001 = Megajánlott, 59002 = Elfogadva, 59003+ = Elutasítva
  final String offeredGradeStatus;
  final bool alreadySignedInToAnExam;
  final int? resultValue;
  final bool? passed;
  final String typeName;
  final String? examResult;

  const OfferedGradeItem({
    required this.id,
    required this.subjectName,
    required this.subjectCode,
    required this.result,
    required this.tutor,
    required this.resultDate,
    required this.term,
    this.uiDisplayStateType = 0,
    this.uiDisplayReasons = const [],
    this.offeredGradeStatusEnum,
    this.offeredGradeStatus = '',
    this.alreadySignedInToAnExam = false,
    this.resultValue,
    this.passed,
    this.typeName = '',
    this.examResult,
  });

  bool get isPending {
    if (offeredGradeStatusEnum != null) {
      return offeredGradeStatusEnum == 59001;
    }
    final statusLow = offeredGradeStatus.toLowerCase();
    if (statusLow.contains('elfogad') || statusLow.contains('elutas')) {
      return false;
    }
    return uiDisplayStateType == 0;
  }

  bool get isAccepted {
    if (offeredGradeStatusEnum != null) return offeredGradeStatusEnum == 59002;
    return offeredGradeStatus.toLowerCase().contains('elfogad');
  }

  bool get isRejected {
    final statusLow = offeredGradeStatus.toLowerCase();
    if (statusLow.contains('elutas') || statusLow.contains('reject')) {
      return true;
    }
    // NOTE: Only 59001 ("Megajánlott") and 59002 ("Megajánlott és elfogadott") are
    // verified in Burp Suite captures (offeredgrades.txt, ujhallgato-all.txt).
    // Do not assume arbitrary unknown status enums represent rejection.
    return false;
  }

  OfferedGradeItem mergeDetails(Map<String, dynamic> details) {
    return OfferedGradeItem(
      id: id.isNotEmpty ? id : (details['id']?.toString() ?? ''),
      subjectName: (details['subjectName']?.toString().isNotEmpty == true)
          ? details['subjectName'].toString()
          : subjectName,
      subjectCode: (details['subjectCode']?.toString().isNotEmpty == true)
          ? details['subjectCode'].toString()
          : subjectCode,
      result: (details['resultName']?.toString().isNotEmpty == true)
          ? details['resultName'].toString()
          : result,
      tutor: (details['tutor']?.toString().isNotEmpty == true)
          ? details['tutor'].toString()
          : tutor,
      resultDate: (details['resultDate']?.toString().isNotEmpty == true)
          ? details['resultDate'].toString()
          : resultDate,
      term: (details['term']?.toString().isNotEmpty == true)
          ? details['term'].toString()
          : term,
      uiDisplayStateType: uiDisplayStateType,
      uiDisplayReasons: uiDisplayReasons,
      offeredGradeStatusEnum: (details['offeredGradeStatusEnum'] as num?)?.toInt() ?? offeredGradeStatusEnum,
      offeredGradeStatus: details['offeredGradeStatus']?.toString() ?? offeredGradeStatus,
      alreadySignedInToAnExam: details['alreadySignedInToAnExam'] == true,
      resultValue: (details['resultValue'] as num?)?.toInt() ?? resultValue,
      passed: details['passed'] as bool? ?? passed,
      typeName: details['typeName']?.toString() ?? typeName,
      examResult: details['examResult']?.toString() ?? examResult,
    );
  }

  factory OfferedGradeItem.fromJson(Map<String, dynamic> json) {
    final uiState = json['uiDisplayState'];
    final int uiType = uiState is Map ? ((uiState['type'] as num?)?.toInt() ?? 0) : ((json['uiDisplayStateType'] as num?)?.toInt() ?? 0);
    final List<String> reasons = uiState is Map && uiState['reasons'] is List
        ? (uiState['reasons'] as List).map((e) => e.toString()).toList()
        : (json['uiDisplayReasons'] is List
            ? (json['uiDisplayReasons'] as List).map((e) => e.toString()).toList()
            : const []);
    return OfferedGradeItem(
      id: json['id']?.toString() ?? '',
      subjectName: json['subjectName']?.toString() ?? '',
      subjectCode: json['subjectCode']?.toString() ?? '',
      result: (json['result'] ?? json['resultName'] ?? '').toString(),
      tutor: json['tutor']?.toString() ?? '',
      resultDate: json['resultDate']?.toString() ?? '',
      term: json['term']?.toString() ?? '',
      uiDisplayStateType: uiType,
      uiDisplayReasons: reasons,
      offeredGradeStatusEnum: (json['offeredGradeStatusEnum'] as num?)?.toInt(),
      offeredGradeStatus: json['offeredGradeStatus']?.toString() ?? '',
      alreadySignedInToAnExam: json['alreadySignedInToAnExam'] == true,
      resultValue: (json['resultValue'] as num?)?.toInt(),
      passed: json['passed'] as bool?,
      typeName: json['typeName']?.toString() ?? '',
      examResult: json['examResult']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'subjectName': subjectName,
        'subjectCode': subjectCode,
        'result': result,
        'tutor': tutor,
        'resultDate': resultDate,
        'term': term,
        'uiDisplayStateType': uiDisplayStateType,
        'uiDisplayReasons': uiDisplayReasons,
        'offeredGradeStatusEnum': offeredGradeStatusEnum,
        'offeredGradeStatus': offeredGradeStatus,
        'alreadySignedInToAnExam': alreadySignedInToAnExam,
        'resultValue': resultValue,
        'passed': passed,
        'typeName': typeName,
        'examResult': examResult,
      };
}

class OfferedGradesRequest {
  /// Verified Burp Suite contract (EXAM-SIGNUP/offeredgrades.txt & ujhallgato-all.txt):
  /// - POST /api/OfferedGrades/AcceptOrRejectOfferedGrade
  /// - Request (accept): {"accept": true, "indexLineEntryId": "<uuid>"}
  /// - Response (200 OK): {"data": {..., "offeredGradeStatusEnum": 59002,
  ///   "offeredGradeStatus": "Megajánlott és elfogadott", ...}, "notification": []}
  ///
  /// Refusal ("accept": false) was NOT captured during Burp Suite interception.
  /// No separate refuseGrade/rejectGrade endpoint exists in any captured log or source.
  /// Keep this flag false until a real refusal capture verifies the payload and response.
  static const bool isRejectionContractVerified = false;

  static List<OfferedGradeItem> getCachedOfferedGrades() {
    final raw = storage.DataCache.getCachedOfferedGradesRaw();
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = conv.jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => OfferedGradeItem.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<void> _saveCachedOfferedGrades(List<OfferedGradeItem> items) async {
    await storage.DataCache.setCachedOfferedGradesRaw(
      conv.jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  static Future<Map<String, dynamic>?> getOfferedGradeDetailsRaw(String indexLineEntryId) async {
    if (!storage.DataCache.getIsModernApi() || indexLineEntryId.isEmpty) return null;
    try {
      final token = await _APIRequest.getSafeAccessToken();
      final baseUrl = PetitionsRequest.getModernApiBase();
      final url = Uri.parse(
        '$baseUrl${URLs.OFFERED_GRADE_DETAILS_URL}?indexLineEntryId=${Uri.encodeQueryComponent(indexLineEntryId)}',
      );
      final responseRaw = await _APIRequest.getRequest(url, bearerToken: token);
      final decoded = conv.jsonDecode(responseRaw);
      if (decoded is Map && decoded['ErrorMessage'] == null && decoded['data'] is Map) {
        return Map<String, dynamic>.from(decoded['data'] as Map);
      }
    } catch (e) {
      debug.log('Error fetching offered grade details ($indexLineEntryId): $e');
    }
    return null;
  }

  static Future<List<OfferedGradeItem>?> getOfferedGrades({bool includeDetails = true}) async {
    if (storage.DataCache.getIsDemoAccount() ?? false) {
      return [];
    }
    if ((storage.DataCache.getHasICSFile() ?? false) || !storage.DataCache.getIsModernApi()) {
      return [];
    }
    if (!storage.DataCache.getHasNetwork()) {
      return null;
    }

    try {
      final token = await _APIRequest.getSafeAccessToken();
      final baseUrl = PetitionsRequest.getModernApiBase();
      final paged = await _APIRequest.fetchAllPagedData(
        '$baseUrl${URLs.OFFERED_GRADES_LIST_URL}',
        bearerToken: token,
        pageSize: 50,
        itemKeyBuilder: (m) => (m['id'] ?? '').toString(),
      );

      if (!paged.succeeded) {
        return null;
      }

      var items = paged.items.map((m) => OfferedGradeItem.fromJson(m)).toList();

      if (includeDetails && items.isNotEmpty) {
        items = await MarkbookRequest._mapWithConcurrency<OfferedGradeItem, OfferedGradeItem>(
          items,
          4,
          (item) async {
            if (item.id.isEmpty) return item;
            final details = await getOfferedGradeDetailsRaw(item.id);
            return details != null ? item.mergeDetails(details) : item;
          },
        );
      }

      await _saveCachedOfferedGrades(items);
      return items;
    } catch (e) {
      debug.log('Error fetching offered grades: $e');
      return null;
    }
  }

  /// Verified grade acceptance operation (`POST /api/OfferedGrades/AcceptOrRejectOfferedGrade`
  /// with `{"accept": true, "indexLineEntryId": indexLineEntryId}`).
  static Future<({OfferedGradeItem? updated, String? errorMessage})> acceptOfferedGrade(
    String indexLineEntryId,
  ) {
    return acceptOrRejectOfferedGrade(indexLineEntryId: indexLineEntryId, accept: true);
  }

  static Future<({OfferedGradeItem? updated, String? errorMessage})> acceptOrRejectOfferedGrade({
    required String indexLineEntryId,
    required bool accept,
  }) async {
    if (!accept && !isRejectionContractVerified) {
      return (
        updated: null,
        errorMessage: 'A megajánlott jegy elutasításának API-szerződése még nincs ellenőrizve (Burp-log hiányzik).',
      );
    }
    if (indexLineEntryId.trim().isEmpty) {
      return (updated: null, errorMessage: 'Hiányzó jegy azonosító (indexLineEntryId).');
    }
    if (!storage.DataCache.getIsModernApi() || !storage.DataCache.getHasNetwork()) {
      return (updated: null, errorMessage: 'Nincs hálózati kapcsolat.');
    }

    try {
      final baseUrl = PetitionsRequest.getModernApiBase();
      final url = Uri.parse('$baseUrl${URLs.OFFERED_GRADE_ACTION_URL}');
      final body = conv.jsonEncode({
        'accept': accept,
        'indexLineEntryId': indexLineEntryId.trim(),
      });
      final response = await _APIRequest.postRequestRawWithRetry(url, body);
      final rawBody = response.body.trim();

      if (response.statusCode < 200 || response.statusCode >= 300) {
        try {
          final errJson = conv.jsonDecode(rawBody);
          if (errJson is Map) {
            final msg = errJson['ErrorMessage'] ?? errJson['message'] ?? errJson['title'];
            if (msg != null && msg.toString().trim().isNotEmpty) {
              return (updated: null, errorMessage: msg.toString().trim());
            }
          }
        } catch (_) {}
        return (updated: null, errorMessage: 'Szerverhiba (HTTP ${response.statusCode}).');
      }

      if (rawBody.isEmpty || rawBody.startsWith('<!DOCTYPE html') || rawBody.startsWith('<html')) {
        return (updated: null, errorMessage: 'Érvénytelen szerverválasz a művelet során.');
      }

      final decoded = conv.jsonDecode(rawBody);

      if (decoded is Map) {
        if (decoded['ErrorMessage'] != null) {
          return (updated: null, errorMessage: decoded['ErrorMessage'].toString());
        }
        String? notifMsg;
        if (decoded['notification'] is List && (decoded['notification'] as List).isNotEmpty) {
          final firstNotif = (decoded['notification'] as List).first;
          if (firstNotif is Map) {
            notifMsg = (firstNotif['message'] ?? firstNotif['title'] ?? '').toString().trim();
          } else if (firstNotif != null) {
            notifMsg = firstNotif.toString().trim();
          }
        }

        if (decoded['data'] is Map) {
          final detailsMap = Map<String, dynamic>.from(decoded['data'] as Map);
          final updated = OfferedGradeItem.fromJson(detailsMap).mergeDetails(detailsMap);

          // Frissítsük a lokális gyorsítótárat is azonnal
          final cached = getCachedOfferedGrades();
          final nextList = <OfferedGradeItem>[];
          bool replaced = false;
          for (final item in cached) {
            if (item.id == updated.id) {
              nextList.add(updated);
              replaced = true;
            } else {
              nextList.add(item);
            }
          }
          if (!replaced) nextList.insert(0, updated);
          await _saveCachedOfferedGrades(nextList);

          // Invalidáljuk a leckekönyv cache-t, hogy az elfogadott jegy frissüljön a Tárgyak fülön is
          await storage.DataCache.setHasCachedMarkbook(0);

          // Frissítsük a teendőszám cache-t ha volt benne SuggestedMark
          unawaited(TasksRequest.getTaskCounts());

          return (updated: updated, errorMessage: null);
        }

        return (
          updated: null,
          errorMessage: (notifMsg != null && notifMsg.isNotEmpty)
              ? notifMsg
              : 'A művelet elutasításra került a szerver által.',
        );
      }
    } catch (e) {
      debug.log('Error acceptOrRejectOfferedGrade: $e');
      return (updated: null, errorMessage: e.toString());
    }
    return (updated: null, errorMessage: 'Ismeretlen szerverhiba.');
  }
}
