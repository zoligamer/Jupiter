import 'dart:convert' as conv;
import 'dart:typed_data';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

Future<void> saveString(String key, String value) async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setString(key, value);
}

Future<void> saveInt(String key, int value) async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setInt(key, value);
}

Future<void> saveStringList(String key, List<String> value) async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setStringList(key, value);
}

Future<String?> getString(String key) async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  return prefs.getString(key);
}

Future<int?> getInt(String key) async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  return prefs.getInt(key);
}

Future<void> saveDouble(String key, double value) async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  await prefs.setDouble(key, value);
}

Future<double?> getDouble(String key) async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  return prefs.getDouble(key);
}

Future<List<String>?> getStringList(String key) async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  return prefs.getStringList(key);
}

class DataCache{
  static Future<void> dataWipe() async{
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.reload();
    await clearSecureData();
    _instance._localWipe();
  }

  static Future<void> dataWipeNoKeep()async{
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await prefs.reload();
    await clearSecureData();
  }

  void _localWipe(){
    _username = '';
    _password = '';
    _instituteUrl = '';
    _accessToken = '';
    _refreshToken = '';
    _sessionCookieName = '';
    _hasLogin = false;
    _hasCachedCalendar = false;
    _hasCachedMarkbook = false;
    _hasCachedPayments = false;
    _hasCachedFirstWeekEpoch = false;
    _hasCachedPeriods = false;
    _hasCachedMail = false;
    _firstweekOfSemesterEpoch = 0;
    _isDemoAccount = false;
    _icsLocationPath = '';
    _icsIsUploaded = false;
    _selectedTermId = null;
    _selectedTermName = null;
    _cachedTermsList = [];
    _cachedPetitionTemplatesRaw = [];
    _cachedSubmittedPetitionsRaw = [];
    _cachedStartedPetitionsRaw = [];
    _cachedPetitionCountsRaw = null;
    _cachedActiveQuestionnairesRaw = null;
    _cachedFinishedQuestionnairesRaw = null;
    _cachedDashboardTasksRaw = null;
    _cachedTaskCountsRaw = null;
    _cachedOfferedGradesRaw = null;
    _cachedCustomEventsRaw = null;
    _cachedCalendarWeeksRaw = null;
    _cachedMarkbookJson = null;
    _cachedPeriodsJson = null;
    _cachedPaymentsJson = null;
    _cachedMailsJson = null;
    _cachedMailContentMapRaw = null;
    _cachedCourseDetailsMapRaw = null;
    _cachedCreditProgressJson = null;
    _cachedRegPlannerDraftsRaw = null;
    _cachedRegCatalogRaw = null;
    _accountBalance = null;
    _accountBalanceCurrency = 'HUF';
    _accountCollectiveBankAccount = null;
    _unreadMailCount = 0;
    _cachedUserAvatarBase64 = null;
    _cachedAvatarBytes = null;
    _cachedFallbackColor = null;
    _cachedPersonalDataRaw = null;
    _cachedPersonalContactsRaw = null;
    _cachedPersonalDocumentsRaw = null;
    _cachedStudentCardRaw = null;
    _cachedBankAccountRaw = null;
    _cachedProfileSettingsRaw = null;
    _cachedStorageDashboardRaw = null;
    _cachedStorageForStudentDocsRaw = [];
    _cachedStorageByStudentDocsRaw = [];
    _cachedStorageTrDocsRaw = [];
    _studentTrainingId = null;
    setNeedFamilyFriendlyComments(_persistentSetting_familyFriendlyLoadingComments! ? 1 : 0);
    setNeedExamNotifications(_persistentSetting_showExamNotifications! ? 1 : 0);
    setNeedClassNotifications(_persistentSetting_showClassNotifications! ? 1 : 0);
    setNeedPaymentsNotifications(_persistentSetting_showPaymentsNotifications! ? 1 : 0);
    setNeedPeriodsNotifications(_persistentSetting_showPeriodsNotifications! ? 1 : 0);
    setNeedOfferedGradeNotifications(_persistentSetting_showOfferedGradeNotifications! ? 1 : 0);
    setUserWeekOffset(_persistentSetting_weekOffset!);
    setUserSelectedLanguage(_persistentSetting_userSelectedLanguage!);
    setUserSelectedLanguageCode(_persistentSetting_userSelectedLanguageCode);
    setNeedsHaptics(_persistentSetting_needBetterHaptics! ? 1 : 0);
    setDataSavingMode(_persistentSetting_dataSavingMode);
    setIsInstalledFromGPlay(_permanentConfiguration_isInstalledFromGooglePlay!);
    setDownloadedSupportedLanguages(_languageJsonSupportedLangs);
    setDownloadedSupportedLanguagesData(_languageJsonBatch);
    setPreferredAppTheme(_themePreference!);
    setAllDownloadedAppThemes(_themesJsonBatch);
  }

  static final DataCache _instance = DataCache();

  late String? _username = '';
  late String? _password = '';
  late String? _instituteUrl = '';
  late String? _accessToken = ''; //new systems token query
  late String? _refreshToken = '';
  late String? _sessionCookieName = '';
  String? _selectedTermId;
  String? _selectedTermName;
  List<String> _cachedTermsList = [];
  String? _studentTrainingId;
  late bool _hasNetwork = false;
  bool _hasWifiOrEthernet = false;
  late bool? _hasLogin = false;
  late bool? _hasCachedCalendar = false;
  late bool? _hasCachedMarkbook = false;
  late bool? _hasCachedPayments = false;
  late bool? _hasCachedPeriods = false;
  late bool? _hasCachedMail = false;
  late bool? _hasCachedFirstWeekEpoch = false;
  late int? _firstweekOfSemesterEpoch = 0;
  late bool? _isDemoAccount = false;

  bool _isModernApi = false;

  static bool getIsModernApi() {
    return _instance._isModernApi;
  }

  static Future<void> setIsModernApi(bool value) async {
    _instance._isModernApi = value;
    await saveInt('IsModernApi', value ? 1 : 0);
  }

  Future<void> saveBool(String key, bool value) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  Future<bool?> getBool(String key) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getBool(key);
  }
  double _fontScale = 1.0;
  static double getFontScale() {
    return _instance._fontScale;
  }

  static Future<void> setFontScale(double scale) async {
    _instance._fontScale = scale;
    await saveDouble('FontScale', scale);
  }

  double? _accountBalance;
  String? _accountBalanceCurrency = 'HUF';
  String? _accountCollectiveBankAccount;
  int _unreadMailCount = 0;

  late bool? _persistentSetting_familyFriendlyLoadingComments = false;
  late bool? _persistentSetting_showExamNotifications = true;
  late bool? _persistentSetting_showClassNotifications = true;
  late bool? _persistentSetting_showPaymentsNotifications = true;
  late bool? _persistentSetting_showPeriodsNotifications = true;
  late bool? _persistentSetting_showMessageNotifications = true;
  late bool? _persistentSetting_showOfferedGradeNotifications = true;
  late bool? _persistentSetting_enableToOfficeToggler = true;
  late bool? _persistentSetting_showToOfficeSchedule = true;
  late bool? _persistentSetting_showPeriodsInCalendar = true;
  int _backgroundSyncIntervalMinutes = 15;
  bool _backgroundSyncWifiOnly = false;
  bool _backgroundSyncEnabled = true;
  late int? _persistentSetting_weekOffset = 0;
  late bool? _persistentSetting_needBetterHaptics = true;
  late int? _persistentSetting_userSelectedLanguage = -1;
  String? _persistentSetting_userSelectedLanguageCode;

  bool _persistentSetting_enablePaymentColoring = false;
  bool _persistentSetting_widgetBackgroundSyncEnabled = true;
  bool _persistentSetting_seasonalThemeEnabled = false;
  bool _persistentSetting_dataSavingMode = false;
  String? _persistentSetting_tutorialStatus;
  String? _cachedCreditProgressJson;
  String? _lastSeenChangelogVersion;

  late int? _permanentConfiguration_isInstalledFromGooglePlay = 0;

  late List<String> _languageJsonSupportedLangs = [];
  late List<String> _languageJsonBatch = [];

  late String? _themePreference = '';
  late List<String> _themesJsonBatch = [];
  List<String> _cachedPetitionTemplatesRaw = [];
  List<String> _cachedSubmittedPetitionsRaw = [];
  List<String> _cachedStartedPetitionsRaw = [];
  String? _cachedPetitionCountsRaw;
  String? _cachedActiveQuestionnairesRaw;
  String? _cachedFinishedQuestionnairesRaw;
  String? _cachedDashboardTasksRaw;
  String? _cachedTaskCountsRaw;
  String? _cachedOfferedGradesRaw;
  String? _cachedCustomEventsRaw;
  String? _cachedCalendarWeeksRaw;
  String? _cachedMarkbookJson;
  String? _cachedPeriodsJson;
  String? _cachedPaymentsJson;
  String? _cachedMailsJson;
  String? _cachedMailContentMapRaw;
  String? _cachedCourseDetailsMapRaw;
  String? _cachedRegPlannerDraftsRaw;
  String? _cachedRegCatalogRaw;
  String? _cachedUserAvatarBase64;
  Uint8List? _cachedAvatarBytes;
  String? _cachedFallbackColor;
  String? _cachedPersonalDataRaw;
  String? _cachedPersonalContactsRaw;
  String? _cachedPersonalDocumentsRaw;
  String? _cachedStudentCardRaw;
  String? _cachedBankAccountRaw;
  String? _cachedProfileSettingsRaw;
  String? _cachedStorageDashboardRaw;
  List<String> _cachedStorageForStudentDocsRaw = [];
  List<String> _cachedStorageByStudentDocsRaw = [];
  List<String> _cachedStorageTrDocsRaw = [];
  String? _userNickname;
  bool _isNicknameVisible = false;
  bool _isLoginNameVisible = true;

  String? _stickyServerId;
  String? _cachedDeviceCookie;

  late String? _icsLocationPath = '';
  late bool? _icsIsUploaded = false;

  static bool _connectivityListenerAttached = false;

  void _updateConnectivity(List<ConnectivityResult> results) {
    _hasNetwork = results.any((r) => r != ConnectivityResult.none);
    _hasWifiOrEthernet = results.any(
      (r) => r == ConnectivityResult.wifi || r == ConnectivityResult.ethernet,
    );
  }

  static Future<void> loadData() async{return _instance._loadData();}

  Future<void> _loadData() async{
    final prefs = await SharedPreferences.getInstance();
    Map<String, String> secMap = {};
    try {
      secMap = Map<String, String>.from(await _secureStorage.readAll());
    } catch (_) {}

    Future<String?> readSec(String key) async {
      final direct = secMap[key];
      if (direct != null && direct.isNotEmpty) return direct;
      final migrated = await _readSecure(key);
      if (migrated != null && migrated.isNotEmpty) {
        secMap[key] = migrated;
      }
      return migrated;
    }

    Future<String?> migratePlainStr(String plainKey, String secKey) async {
      String? val = await readSec(secKey);
      if (val == null || val.isEmpty) {
        val = prefs.getString(plainKey);
        if (val != null && val.isNotEmpty) {
          await _writeSecure(secKey, val);
          secMap[secKey] = val;
        }
      }
      if (prefs.containsKey(plainKey)) {
        await prefs.remove(plainKey);
      }
      return val;
    }

    Future<List<String>> migratePlainList(String plainKey, String secKey) async {
      final secVal = await readSec(secKey);
      if (secVal != null && secVal.isNotEmpty) {
        if (prefs.containsKey(plainKey)) {
          await prefs.remove(plainKey);
        }
        try {
          final decoded = conv.jsonDecode(secVal);
          if (decoded is List) {
            return decoded.map((e) => e.toString()).toList();
          }
        } catch (_) {}
      }
      final plainList = prefs.getStringList(plainKey) ?? [];
      if (plainList.isNotEmpty) {
        await _writeSecure(secKey, conv.jsonEncode(plainList));
      }
      if (prefs.containsKey(plainKey)) {
        await prefs.remove(plainKey);
      }
      return plainList;
    }

    int? tmp;

    _username = prefs.getString('Username');
    _instituteUrl = prefs.getString('URL');

    _password = await readSec('neptun_password');
    if (_password == null) {
      String? oldPassword = prefs.getString('Password');
      if (oldPassword != null && oldPassword.isNotEmpty) {
        _password = oldPassword;
        await _writeSecure('neptun_password', oldPassword);
      }
    }
    if ((_password ?? '').isNotEmpty && prefs.containsKey('Password')) {
      await prefs.remove('Password');
    }

    _accessToken = await readSec('neptun_jwt_token');
    if (_accessToken == null) {
      String? oldToken = prefs.getString('AccessToken');
      if (oldToken != null && oldToken.isNotEmpty) {
        _accessToken = oldToken;
        await _writeSecure('neptun_jwt_token', oldToken);
      }
    }
    if ((_accessToken ?? '').isNotEmpty && prefs.containsKey('AccessToken')) {
      await prefs.remove('AccessToken');
    }

    _refreshToken = await readSec('neptun_refresh_token');
    _sessionCookieName = await readSec('neptun_session_cookie_name');
    _stickyServerId = prefs.getString('StickyServerId');
    if (_username != null && _username!.isNotEmpty) {
      _cachedDeviceCookie = await readSec('devicecookie_${_username!.toUpperCase()}');
    }

    tmp = prefs.getInt('IsModernApi');
    _isModernApi = tmp != null && tmp != 0;

    tmp = prefs.getInt('HasLogin');
    _hasLogin = tmp != null && tmp != 0;

    tmp = prefs.getInt('HasCachedCalendar');
    _hasCachedCalendar = tmp != null && tmp != 0;

    tmp = prefs.getInt('HasCachedMarkbook');
    _hasCachedMarkbook = tmp != null && tmp != 0;

    tmp = prefs.getInt('HasCachedPayments');
    _hasCachedPayments = tmp != null && tmp != 0;

    tmp = prefs.getInt('HasCachedPeriods');
    _hasCachedPeriods = tmp != null && tmp != 0;

    tmp = prefs.getInt('HasCachedMail');
    _hasCachedMail = tmp != null && tmp != 0;

    try {
      final connResults = await Connectivity().checkConnectivity();
      _updateConnectivity(connResults);
    } catch (_) {
      _hasNetwork = true;
      _hasWifiOrEthernet = false;
    }
    if (!_connectivityListenerAttached) {
      _connectivityListenerAttached = true;
      Connectivity().onConnectivityChanged.listen((event) {
        _updateConnectivity(event);
      });
    }

    tmp = prefs.getInt('HasCachedFirstWeekEpoch');
    _hasCachedFirstWeekEpoch = tmp != null && tmp != 0;

    tmp = prefs.getInt('FirstWeekOfSemesterEpoch');
    _firstweekOfSemesterEpoch = tmp ?? 0;

    tmp = prefs.getInt('IsDemoAccount');
    _isDemoAccount = tmp != null && tmp != 0;

    _displayClasses = prefs.getBool('CALENDAR_DisplayClasses') ?? true;
    _displayExams = prefs.getBool('CALENDAR_DisplayExams') ?? true;
    _displayPeriods = prefs.getBool('CALENDAR_DisplayPeriods') ?? true;

    tmp = prefs.getInt('SETTING_IsFamilyFriendlyLoading');
    _persistentSetting_familyFriendlyLoadingComments = tmp != null && tmp != 0;
    if(tmp == null){
      _persistentSetting_familyFriendlyLoadingComments = false;
    }

    tmp = prefs.getInt('SETTING_IsNeedExamNotifications');
    _persistentSetting_showExamNotifications = tmp != null ? tmp != 0 : true;

    tmp = prefs.getInt('SETTING_IsNeedClassNotifications');
    _persistentSetting_showClassNotifications = tmp != null ? tmp != 0 : true;

    tmp = prefs.getInt('SETTING_IsNeedPaymentsNotifications');
    _persistentSetting_showPaymentsNotifications = tmp != null ? tmp != 0 : true;

    tmp = prefs.getInt('SETTING_IsNeedPeriodsNotifications');
    _persistentSetting_showPeriodsNotifications = tmp != null ? tmp != 0 : true;

    tmp = prefs.getInt('SETTING_IsNeedMessageNotifications');
    _persistentSetting_showMessageNotifications = tmp != null ? tmp != 0 : true;

    tmp = prefs.getInt('SETTING_IsNeedOfferedGradeNotifications');
    _persistentSetting_showOfferedGradeNotifications = tmp != null ? tmp != 0 : true;

    tmp = prefs.getInt('SETTING_EnableToOfficeToggler');
    _persistentSetting_enableToOfficeToggler = tmp != null ? tmp != 0 : true;

    tmp = prefs.getInt('SETTING_ShowToOfficeSchedule');
    _persistentSetting_showToOfficeSchedule = tmp != null ? tmp != 0 : true;

    tmp = prefs.getInt('SETTING_ShowPeriodsInCalendar');
    _persistentSetting_showPeriodsInCalendar = tmp != null ? tmp != 0 : true;

    tmp = prefs.getInt('SETTING_NeedHaptics');
    _persistentSetting_needBetterHaptics = tmp != null ? tmp != 0 : true;

    tmp = prefs.getInt('SETTING_EnablePaymentColoring');
    _persistentSetting_enablePaymentColoring = tmp != null && tmp != 0;

    tmp = prefs.getInt('SETTING_DataSavingMode');
    _persistentSetting_dataSavingMode = tmp != null && tmp != 0;

    _persistentSetting_tutorialStatus = prefs.getString('SETTING_TutorialStatus');
    _lastSeenChangelogVersion = prefs.getString('LastSeenChangelogVersion');

    tmp = prefs.getInt('SETTING_UserWeekOffset');
    _persistentSetting_weekOffset = tmp ?? 0;

    tmp = prefs.getInt('SETTING_UserSelectedLanguage');
    _persistentSetting_userSelectedLanguage = tmp ?? -1;

    _persistentSetting_userSelectedLanguageCode = prefs.getString('SETTING_UserSelectedLanguageCode');

    _selectedTermId = prefs.getString('SELECTED_TermId');
    _selectedTermName = prefs.getString('SELECTED_TermName');
    _cachedTermsList = prefs.getStringList('CACHED_TermsList') ?? [];

    // SEC-03+: Minden személyes, tanulmányi, pénzügyi, levelezési, kérvény és kérdőív gyorsítótár titkosítva
    _cachedCreditProgressJson = await migratePlainStr('CACHED_CreditProgressJson', 'sec_CACHED_CreditProgressJson');
    _cachedPetitionTemplatesRaw = await migratePlainList('CACHED_PetitionTemplates', 'sec_CACHED_PetitionTemplates');
    _cachedSubmittedPetitionsRaw = await migratePlainList('CACHED_SubmittedPetitions', 'sec_CACHED_SubmittedPetitions');
    _cachedStartedPetitionsRaw = await migratePlainList('CACHED_StartedPetitions', 'sec_CACHED_StartedPetitions');
    _cachedPetitionCountsRaw = await readSec('sec_CACHED_PetitionCounts');
    _cachedActiveQuestionnairesRaw = await readSec('sec_CACHED_ActiveQuestionnaires');
    _cachedFinishedQuestionnairesRaw = await readSec('sec_CACHED_FinishedQuestionnaires');
    _cachedDashboardTasksRaw = await readSec('sec_CACHED_DashboardTasks');
    _cachedTaskCountsRaw = await readSec('sec_CACHED_TaskCounts');
    _cachedOfferedGradesRaw = await readSec('sec_CACHED_OfferedGrades');
    _cachedCustomEventsRaw = await readSec('sec_USER_CustomCalendarEvents');
    _cachedCalendarWeeksRaw = await readSec('sec_CACHED_CalendarWeeks');
    _cachedMarkbookJson = await readSec('sec_CACHED_MarkbookData');
    _cachedPeriodsJson = await readSec('sec_CACHED_PeriodsData');
    _cachedPaymentsJson = await readSec('sec_CACHED_PaymentsData');
    _cachedMailsJson = await readSec('sec_CACHED_MailsData');
    _cachedMailContentMapRaw = await readSec('sec_CACHED_MailContentMap');
    _cachedCourseDetailsMapRaw = await readSec('sec_CACHED_CourseDetailsMap');
    _cachedRegPlannerDraftsRaw = await readSec('sec_REG_PlannerDrafts');
    _cachedRegCatalogRaw = await readSec('sec_REG_CatalogCache');

    _cachedUserAvatarBase64 = await migratePlainStr('USER_CachedAvatarBase64', 'sec_USER_CachedAvatarBase64');
    if (_cachedUserAvatarBase64 != null && _cachedUserAvatarBase64!.isNotEmpty) {
      try {
        _cachedAvatarBytes = conv.base64Decode(_cachedUserAvatarBase64!);
      } catch (_) {
        _cachedAvatarBytes = null;
      }
    } else {
      _cachedAvatarBytes = null;
    }
    _cachedFallbackColor = prefs.getString('USER_FallbackAvatarColor');

    _cachedPersonalDataRaw = await migratePlainStr('USER_PersonalDataRaw', 'sec_USER_PersonalDataRaw');
    _cachedPersonalContactsRaw = await migratePlainStr('USER_PersonalContactsRaw', 'sec_USER_PersonalContactsRaw');
    _cachedPersonalDocumentsRaw = await migratePlainStr('USER_PersonalDocumentsRaw', 'sec_USER_PersonalDocumentsRaw');
    _cachedStudentCardRaw = await migratePlainStr('USER_StudentCardRaw', 'sec_USER_StudentCardRaw');
    _cachedBankAccountRaw = await migratePlainStr('USER_BankAccountRaw', 'sec_USER_BankAccountRaw');
    _accountCollectiveBankAccount = await migratePlainStr('ACCOUNT_CollectiveBankAccount', 'sec_ACCOUNT_CollectiveBankAccount');
    _cachedProfileSettingsRaw = await migratePlainStr('USER_ProfileSettingsRaw', 'sec_USER_ProfileSettingsRaw');
    _cachedStorageDashboardRaw = await migratePlainStr('STORAGE_DashboardRaw', 'sec_STORAGE_DashboardRaw');
    _cachedStorageForStudentDocsRaw = await migratePlainList('STORAGE_ForStudentDocs', 'sec_STORAGE_ForStudentDocs');
    _cachedStorageByStudentDocsRaw = await migratePlainList('STORAGE_ByStudentDocs', 'sec_STORAGE_ByStudentDocs');
    _cachedStorageTrDocsRaw = await migratePlainList('STORAGE_TrDocs', 'sec_STORAGE_TrDocs');

    // Bankszámla egyenleg migráció titkosított tárolóba
    final balJson = await readSec('sec_ACCOUNT_BalanceJson');
    if (balJson != null && balJson.isNotEmpty) {
      try {
        final dec = conv.jsonDecode(balJson);
        _accountBalance = (dec['balance'] as num?)?.toDouble();
        _accountBalanceCurrency = dec['currency']?.toString() ?? 'HUF';
      } catch (_) {}
    } else if (prefs.containsKey('ACCOUNT_Balance')) {
      _accountBalance = prefs.getDouble('ACCOUNT_Balance');
      _accountBalanceCurrency = prefs.getString('ACCOUNT_BalanceCurrency') ?? 'HUF';
      if (_accountBalance != null) {
        await _writeSecure('sec_ACCOUNT_BalanceJson', conv.jsonEncode({
          'balance': _accountBalance,
          'currency': _accountBalanceCurrency,
        }));
      }
    }
    if (prefs.containsKey('ACCOUNT_Balance')) await prefs.remove('ACCOUNT_Balance');
    if (prefs.containsKey('ACCOUNT_BalanceCurrency')) await prefs.remove('ACCOUNT_BalanceCurrency');

    // Régi sima gyorsítótár kulcsok egyszeri biztonságos átemelése titkosított tárba
    await _migrateLegacyIndexedCaches(prefs);

    _studentTrainingId = prefs.getString('STUDENT_TrainingId');
    _userNickname = prefs.getString('USER_Nickname');
    final nickVis = prefs.getInt('USER_IsNicknameVisible');
    _isNicknameVisible = nickVis != null ? nickVis != 0 : false;
    final loginVis = prefs.getInt('USER_IsLoginNameVisible');
    _isLoginNameVisible = loginVis != null ? loginVis != 0 : true;

    tmp = prefs.getInt('CONFIG_IsInstalledFromGPlay');
    _permanentConfiguration_isInstalledFromGooglePlay = tmp ?? 0;

    _languageJsonSupportedLangs = prefs.getStringList('LANGUAGE_DownloadedSupportedLangs') ?? [];
    _languageJsonBatch = prefs.getStringList('LANGUAGE_DownloadedLanguagesJsonBatch') ?? [];

    _icsLocationPath = prefs.getString('ICS_FileLocation') ?? '';

    tmp = prefs.getInt('ICS_HasIcsUpload');
    _icsIsUploaded = tmp != null && tmp != 0;

    final fs = prefs.getDouble('FontScale');
    _fontScale = fs ?? 1.0;

    final unread = prefs.getInt('CachedMailsUnread');
    _unreadMailCount = unread ?? 0;
    if (_cachedMailsJson != null && _cachedMailsJson!.isNotEmpty) {
      try {
        final mDec = conv.jsonDecode(_cachedMailsJson!);
        if (mDec is Map && mDec['unread'] is int) {
          _unreadMailCount = mDec['unread'] as int;
        }
      } catch (_) {}
    }

    final syncInt = prefs.getInt('SETTING_BackgroundSyncInterval');
    _backgroundSyncIntervalMinutes = syncInt ?? 15;
    final syncWifi = prefs.getInt('SETTING_BackgroundSyncWifiOnly');
    _backgroundSyncWifiOnly = syncWifi == 1;
    final syncEn = prefs.getInt('SETTING_BackgroundSyncEnabled');
    _backgroundSyncEnabled = syncEn != 0;

    final wSync = prefs.getInt('SETTING_WidgetBackgroundSyncEnabled');
    _persistentSetting_widgetBackgroundSyncEnabled = wSync == null || wSync != 0;

    final seasonal = prefs.getInt('SETTING_SeasonalThemeEnabled');
    _persistentSetting_seasonalThemeEnabled = seasonal != null && seasonal != 0;
  }

  Future<void> _migrateLegacyIndexedCaches(SharedPreferences prefs) async {
    // Migrate Markbook if sec blob empty
    if ((_cachedMarkbookJson ?? '').isEmpty) {
      final len = prefs.getInt('CachedMarkbookLength') ?? 0;
      if (len > 0) {
        final entries = <String>[];
        for (int i = 0; i < len; i++) {
          final v = prefs.getString('CachedMarkbook_$i');
          if (v != null) entries.add(v);
        }
        if (entries.isNotEmpty) {
          final rawTime = prefs.getString('MarkbookCacheTime');
          final timeMs = rawTime != null ? (DateTime.tryParse(rawTime)?.millisecondsSinceEpoch ?? DateTime.now().millisecondsSinceEpoch) : DateTime.now().millisecondsSinceEpoch;
          final termId = prefs.getString('MarkbookCacheTermId') ?? (_selectedTermId ?? '');
          await setCachedMarkbookRaw(conv.jsonEncode({
            'termId': termId,
            'cacheTimeMs': timeMs,
            'entries': entries,
          }));
        }
      }
    }

    // Migrate Periods if sec blob empty
    if ((_cachedPeriodsJson ?? '').isEmpty) {
      final len = prefs.getInt('CachedPeriodsLength') ?? 0;
      if (len > 0) {
        final entries = <String>[];
        for (int i = 0; i < len; i++) {
          final v = prefs.getString('CachedPeriods_$i');
          if (v != null) entries.add(v);
        }
        if (entries.isNotEmpty) {
          final rawTime = prefs.getString('PeriodsCacheTime');
          final timeMs = rawTime != null ? (DateTime.tryParse(rawTime)?.millisecondsSinceEpoch ?? DateTime.now().millisecondsSinceEpoch) : DateTime.now().millisecondsSinceEpoch;
          final termId = prefs.getString('PeriodsCacheTermId') ?? (_selectedTermId ?? '');
          await setCachedPeriodsRaw(conv.jsonEncode({
            'termId': termId,
            'cacheTimeMs': timeMs,
            'entries': entries,
          }));
        }
      }
    }

    // Migrate Payments if sec blob empty
    if ((_cachedPaymentsJson ?? '').isEmpty) {
      final len = prefs.getInt('CachedPaymentsLength') ?? 0;
      if (len > 0) {
        final entries = <String>[];
        for (int i = 0; i < len; i++) {
          final v = prefs.getString('CachedPayments_$i');
          if (v != null) entries.add(v);
        }
        if (entries.isNotEmpty) {
          final rawTime = prefs.getString('PaymentsCacheTime');
          final timeMs = rawTime != null ? (DateTime.tryParse(rawTime)?.millisecondsSinceEpoch ?? DateTime.now().millisecondsSinceEpoch) : DateTime.now().millisecondsSinceEpoch;
          await setCachedPaymentsRaw(conv.jsonEncode({
            'cacheTimeMs': timeMs,
            'entries': entries,
          }));
        }
      }
    }

    // Migrate Mails if sec blob empty
    if ((_cachedMailsJson ?? '').isEmpty) {
      final len = prefs.getInt('CachedMailsLength') ?? 0;
      if (len > 0) {
        final entries = <String>[];
        for (int i = 0; i < len; i++) {
          final v = prefs.getString('CachedMails_$i');
          if (v != null) entries.add(v);
        }
        if (entries.isNotEmpty) {
          final rawTime = prefs.getString('MailCacheTime');
          final timeMs = rawTime != null ? (DateTime.tryParse(rawTime)?.millisecondsSinceEpoch ?? DateTime.now().millisecondsSinceEpoch) : DateTime.now().millisecondsSinceEpoch;
          await setCachedMailsRaw(conv.jsonEncode({
            'unread': prefs.getInt('CachedMailsUnread') ?? 0,
            'total': prefs.getInt('CachedMailsTotal') ?? entries.length,
            'cacheTimeMs': timeMs,
            'entries': entries,
          }));
        }
      }
    }

    // Migrate Calendar weeks if sec blob empty
    if ((_cachedCalendarWeeksRaw ?? '').isEmpty) {
      final weeksMap = <String, dynamic>{};
      final keys = prefs.getKeys().toList();
      for (final k in keys) {
        final m = RegExp(r'^PermanentCalendar_w(-?\d+)_len$').firstMatch(k);
        if (m != null) {
          final wStr = m.group(1)!;
          final len = prefs.getInt(k) ?? 0;
          if (len > 0) {
            final entries = <String>[];
            for (int i = 0; i < len; i++) {
              final v = prefs.getString('PermanentCalendar_w${wStr}_$i');
              if (v != null) entries.add(v);
            }
            if (entries.isNotEmpty) {
              weeksMap['w$wStr'] = {
                'termId': prefs.getString('PermanentCalendar_w${wStr}_term') ?? (_selectedTermId ?? ''),
                'cacheTimeMs': DateTime.now().millisecondsSinceEpoch,
                'entries': entries,
              };
            }
          }
        }
      }
      if (!weeksMap.containsKey('w1')) {
        final len = prefs.getInt('CachedCalendarLength') ?? 0;
        if (len > 0) {
          final entries = <String>[];
          for (int i = 0; i < len; i++) {
            final v = prefs.getString('CachedCalendar_$i');
            if (v != null) entries.add(v);
          }
          if (entries.isNotEmpty) {
            weeksMap['w1'] = {
              'termId': prefs.getString('CalendarCacheTermId') ?? (_selectedTermId ?? ''),
              'cacheTimeMs': DateTime.now().millisecondsSinceEpoch,
              'entries': entries,
            };
          }
        }
      }
      if (weeksMap.isNotEmpty) {
        await setCachedCalendarWeeksRaw(conv.jsonEncode(weeksMap));
      }
    }

    // Clean up legacy plaintext indexed keys
    for (final k in prefs.getKeys().toList()) {
      if (k.startsWith('CachedCalendar') ||
          k.startsWith('PermanentCalendar_') ||
          k.startsWith('CachedMarkbook') ||
          k.startsWith('CachedPayments') ||
          k.startsWith('CachedPeriods') ||
          k.startsWith('CachedMails_') ||
          k == 'CachedMailsLength' ||
          k == 'CachedMailsTotal' ||
          k == 'CalendarCacheTermId' ||
          k == 'CalendarCacheTime' ||
          k == 'MarkbookCacheTime' ||
          k == 'MarkbookCacheTermId' ||
          k == 'PaymentsCacheTime' ||
          k == 'PeriodsCacheTime' ||
          k == 'PeriodsCacheTermId' ||
          k == 'MailCacheTime') {
        await prefs.remove(k);
      }
    }
  }

  static Future<void> loadThemeOnly()async{
    _instance._themePreference = await getString('THEME_AppTheme') ?? 'Dark';
    _instance._themesJsonBatch = await getStringList('THEME_ThemesJsonBatch') ?? [];
  }

  static String? getUsername(){return _instance._username;}
  static Future<void> setUsername(String? value) async{
    _instance._username = value;
    await saveString('Username', value.toString());
  }

  // A kritikus adatoknak (jelszó, token, banki/személyes/tanulmányi adatok) hardveresen titkosított Secure Storage
  static const _legacySecureStorage = FlutterSecureStorage();
  static const _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static Future<void> _writeSecure(String key, String? value) async {
    if (value == null || value.isEmpty) {
      try {
        await _secureStorage.delete(key: key);
      } catch (_) {}
      try {
        await _legacySecureStorage.delete(key: key);
      } catch (_) {}
    } else {
      await _secureStorage.write(key: key, value: value);
    }
  }

  static Future<String?> _readSecure(String key) async {
    String? val;
    try {
      val = await _secureStorage.read(key: key);
    } catch (_) {}
    if (val == null || val.isEmpty) {
      try {
        val = await _legacySecureStorage.read(key: key);
        if (val != null && val.isNotEmpty) {
          await _secureStorage.write(key: key, value: val);
          await _legacySecureStorage.delete(key: key);
        }
      } catch (_) {}
    }
    return val;
  }

  // PASSWORD HANDLING:



// SZINKRON GETTER! Így a többi fájl nem fog pirosodni,
  // mert azonnal a memóriából kapják meg az adatot.
  static String? getPassword() {
    return _instance._password;
  }

  // ASZINKRON SETTER (Ide mentjük el biztonságosan)
  static Future<void> setPassword(String? password) async {
    _instance._password = password; // Frissítjük a memóriában is

    if (password == null) {
      await _secureStorage.delete(key: 'neptun_password');
    } else {
      await _secureStorage.write(key: 'neptun_password', value: password);
    }
  }

  static String? getInstituteUrl(){return _instance._instituteUrl;}

  static Future<void> setInstituteUrl(String? value) async{
    if (value != null && value.isNotEmpty && !value.endsWith('MobileService.svc')) {
      value = value.replaceAll(RegExp(r'/login(\.aspx)?$', caseSensitive: false), '');
    }
    _instance._instituteUrl = value;
    await saveString('URL', value.toString());
  }


// ASZINKRON SETTER
  static Future<void> setAccessToken(String? token) async {
    _instance._accessToken = token; // Frissítjük a memóriában

    if (token == null) {
      await _secureStorage.delete(key: 'neptun_jwt_token');
    } else {
      await _secureStorage.write(key: 'neptun_jwt_token', value: token);
    }
  }

  static String? getAccessToken() {
    return _instance._accessToken;
  }

  static String? getRefreshToken() {
    return _instance._refreshToken;
  }

  static Future<void> setRefreshToken(String? token) async {
    _instance._refreshToken = token;
    if (token == null) {
      await _secureStorage.delete(key: 'neptun_refresh_token');
    } else {
      await _secureStorage.write(key: 'neptun_refresh_token', value: token);
    }
  }

  static Future<String?> getDeviceCookie(String username) async {
    return await _readSecure('devicecookie_${username.toUpperCase()}');
  }

  static String? getDeviceCookieSync() => _instance._cachedDeviceCookie;

  static String? getStickyServerId() => _instance._stickyServerId;
  static Future<void> setStickyServerId(String? id) async {
    _instance._stickyServerId = id;
    if (id == null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('StickyServerId');
    } else {
      await saveString('StickyServerId', id);
    }
  }

  static Future<void> setDeviceCookie(String username, String? cookieValue) async {
    _instance._cachedDeviceCookie = cookieValue;
    if (cookieValue == null) {
      await _secureStorage.delete(key: 'devicecookie_${username.toUpperCase()}');
    } else {
      await _secureStorage.write(key: 'devicecookie_${username.toUpperCase()}', value: cookieValue);
    }
  }

// --- SECURE DATA clear ---
  static Future<void> clearSecureData() async {
    _instance._password = null;
    _instance._accessToken = null;
    _instance._refreshToken = null;
    _instance._sessionCookieName = null;
    _instance._cachedDeviceCookie = null;
    _instance._stickyServerId = null;
    _instance._accountBalance = null;
    _instance._accountBalanceCurrency = null;
    _instance._accountCollectiveBankAccount = null;
    _instance._cachedCustomEventsRaw = null;
    _instance._cachedCalendarWeeksRaw = null;
    _instance._cachedMarkbookJson = null;
    _instance._cachedPeriodsJson = null;
    _instance._cachedPaymentsJson = null;
    _instance._cachedMailsJson = null;
    _instance._cachedMailContentMapRaw = null;
    _instance._cachedCourseDetailsMapRaw = null;
    _instance._cachedCreditProgressJson = null;
    _instance._cachedRegPlannerDraftsRaw = null;
    _instance._cachedRegCatalogRaw = null;
    _instance._cachedPetitionTemplatesRaw = [];
    _instance._cachedSubmittedPetitionsRaw = [];
    _instance._cachedStartedPetitionsRaw = [];
    _instance._cachedPetitionCountsRaw = null;
    _instance._cachedActiveQuestionnairesRaw = null;
    _instance._cachedFinishedQuestionnairesRaw = null;
    _instance._cachedDashboardTasksRaw = null;
    _instance._cachedTaskCountsRaw = null;
    _instance._cachedOfferedGradesRaw = null;
    _instance._cachedUserAvatarBase64 = null;
    _instance._cachedAvatarBytes = null;
    _instance._cachedPersonalDataRaw = null;
    _instance._cachedPersonalContactsRaw = null;
    _instance._cachedPersonalDocumentsRaw = null;
    _instance._cachedStudentCardRaw = null;
    _instance._cachedBankAccountRaw = null;
    _instance._cachedProfileSettingsRaw = null;
    _instance._cachedStorageDashboardRaw = null;
    _instance._cachedStorageForStudentDocsRaw = [];
    _instance._cachedStorageByStudentDocsRaw = [];
    _instance._cachedStorageTrDocsRaw = [];
    await _secureStorage.deleteAll();
  }

  static String? getSessionCookieName() {
    return _instance._sessionCookieName;
  }

  static Future<void> setSessionCookieName(String? name) async {
    _instance._sessionCookieName = name;
    if (name == null) {
      await _secureStorage.delete(key: 'neptun_session_cookie_name');
    } else {
      await _secureStorage.write(key: 'neptun_session_cookie_name', value: name);
    }
  }

  static bool getHasNetwork(){return _instance._hasNetwork;}

  static Future<bool> checkAndRefreshNetwork() async {
    try {
      final connResults = await Connectivity().checkConnectivity();
      _instance._updateConnectivity(connResults);
    } catch (_) {
      _instance._hasNetwork = true;
    }
    return _instance._hasNetwork;
  }

  static bool isWifiConnected() => _instance._hasWifiOrEthernet;
  static bool isCellularOnly() => _instance._hasNetwork && !_instance._hasWifiOrEthernet;

  static bool getDataSavingMode() => _instance._persistentSetting_dataSavingMode;
  static Future<void> setDataSavingMode(bool value) async {
    _instance._persistentSetting_dataSavingMode = value;
    await saveInt('SETTING_DataSavingMode', value ? 1 : 0);
  }

  /// Wi-Fi / Ethernet esetén az adatforgalom-kímélő mód automatikusan szünetel.
  static bool isDataSavingActiveNow() {
    return _instance._persistentSetting_dataSavingMode && !_instance._hasWifiOrEthernet;
  }

  /// Csak akkor engedélyez automatikus (háttér / induló) hálózati frissítést,
  /// ha van hálózat és mobilnetes adatforgalom-kímélő mód nincs aktív állapotban.
  static bool isAutoNetworkAllowed() {
    return _instance._hasNetwork && !isDataSavingActiveNow();
  }

  static bool? getHasLogin(){return _instance._hasLogin;}
  static Future<void> setHasLogin(int? value) async {
    _instance._hasLogin = value != null && value != 0;
    await saveInt('HasLogin', value ?? 0);
  }

  static bool? getHasCachedCalendar(){return _instance._hasCachedCalendar;}
  static Future<void> setHasCachedCalendar(int? value) async {
    _instance._hasCachedCalendar = value != null && value != 0;
    await saveInt('HasCachedCalendar', value ?? 0);
  }

  static bool? getHasCachedMarkbook(){return _instance._hasCachedMarkbook;}
  static Future<void> setHasCachedMarkbook(int? value) async {
    _instance._hasCachedMarkbook = value != null && value != 0;
    await saveInt('HasCachedMarkbook', value ?? 0);
  }

  static bool? getHasCachedPayments(){return _instance._hasCachedPayments;}
  static Future<void> setHasCachedPayments(int? value) async{
    _instance._hasCachedPayments = value != null && value != 0;
    await saveInt('HasCachedPayments', value ?? 0);
  }

  static bool? getHasCachedPeriods(){return _instance._hasCachedPeriods;}
  static Future<void> setHasCachedPeriods(int? value) async{
    _instance._hasCachedPeriods = value != null && value != 0;
    await saveInt('HasCachedPeriods', value ?? 0);
  }

  static bool? getHasCachedMail(){return _instance._hasCachedMail;}
  static Future<void> setHasCachedMail(int? value) async{
    _instance._hasCachedMail = value != null && value != 0;
    await saveInt('HasCachedMail', value ?? 0);
  }

  static double? getAccountBalance() => _instance._accountBalance;
  static String getAccountBalanceCurrency() => _instance._accountBalanceCurrency ?? 'HUF';
  static Future<void> setAccountBalance(double? value, {String currency = 'HUF'}) async {
    _instance._accountBalance = value;
    _instance._accountBalanceCurrency = currency;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('ACCOUNT_Balance');
    await prefs.remove('ACCOUNT_BalanceCurrency');
    if (value != null) {
      await _writeSecure('sec_ACCOUNT_BalanceJson', conv.jsonEncode({
        'balance': value,
        'currency': currency,
      }));
    } else {
      await _writeSecure('sec_ACCOUNT_BalanceJson', null);
    }
  }

  static String? getAccountCollectiveBankAccount() => _instance._accountCollectiveBankAccount;
  static Future<void> setAccountCollectiveBankAccount(String? value) async {
    _instance._accountCollectiveBankAccount = value;
    if (value != null) {
      await _secureStorage.write(key: 'sec_ACCOUNT_CollectiveBankAccount', value: value);
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey('ACCOUNT_CollectiveBankAccount')) {
        await prefs.remove('ACCOUNT_CollectiveBankAccount');
      }
    } else {
      await _secureStorage.delete(key: 'sec_ACCOUNT_CollectiveBankAccount');
    }
  }

  static bool getWidgetBackgroundSyncEnabled() => _instance._persistentSetting_widgetBackgroundSyncEnabled;
  static Future<void> setWidgetBackgroundSyncEnabled(bool value) async {
    _instance._persistentSetting_widgetBackgroundSyncEnabled = value;
    await saveInt('SETTING_WidgetBackgroundSyncEnabled', value ? 1 : 0);
  }

  static bool getSeasonalThemeEnabled() => _instance._persistentSetting_seasonalThemeEnabled;
  static Future<void> setSeasonalThemeEnabled(bool value) async {
    _instance._persistentSetting_seasonalThemeEnabled = value;
    await saveInt('SETTING_SeasonalThemeEnabled', value ? 1 : 0);
  }

  static int getUnreadMailCount() => _instance._unreadMailCount;
  static Future<void> setUnreadMailCount(int value) async {
    _instance._unreadMailCount = value;
    await saveInt('CachedMailsUnread', value);
  }

  static bool? getHasCachedFirstWeekEpoch(){return _instance._hasCachedFirstWeekEpoch;}
  static Future<void> setHasCachedFirstWeekEpoch(int? value) async{
    _instance._hasCachedFirstWeekEpoch = value != null && value != 0;
    await saveInt('HasCachedFirstWeekEpoch', value ?? 0);
  }

  static int? getFirstWeekEpoch(){return _instance._firstweekOfSemesterEpoch;}
  static Future<void> setFirstWeekEpoch(int? value) async{
    _instance._firstweekOfSemesterEpoch = value ?? 0;
    await saveInt('FirstWeekOfSemesterEpoch', value ?? 0);
  }

  static bool? getIsDemoAccount(){return _instance._isDemoAccount;}
  static Future<void> setIsDemoAccount(int? value) async{
    _instance._isDemoAccount = value != null && value != 0;
    await saveInt('IsDemoAccount', value ?? 0);
  }

  static bool? getNeedFamilyFriendlyComments(){return _instance._persistentSetting_familyFriendlyLoadingComments;}
  static Future<void> setNeedFamilyFriendlyComments(int? value) async{
    _instance._persistentSetting_familyFriendlyLoadingComments = value != null && value != 0;
    await saveInt('SETTING_IsFamilyFriendlyLoading', value ?? 0);
  }

  static bool? getNeedExamNotifications(){return _instance._persistentSetting_showExamNotifications;}
  static Future<void> setNeedExamNotifications(int? value) async{
    _instance._persistentSetting_showExamNotifications = value != null && value != 0;
    await saveInt('SETTING_IsNeedExamNotifications', value ?? 1);
  }

  static bool? getNeedClassNotifications(){return _instance._persistentSetting_showClassNotifications;}
  static Future<void> setNeedClassNotifications(int? value) async{
    _instance._persistentSetting_showClassNotifications = value != null && value != 0;
    await saveInt('SETTING_IsNeedClassNotifications', value ?? 1);
  }

  static bool? getNeedPaymentsNotifications(){return _instance._persistentSetting_showPaymentsNotifications;}
  static Future<void> setNeedPaymentsNotifications(int? value) async{
    _instance._persistentSetting_showPaymentsNotifications = value != null && value != 0;
    await saveInt('SETTING_IsNeedPaymentsNotifications', value ?? 1);
  }

  static bool? getNeedPeriodsNotifications(){return _instance._persistentSetting_showPeriodsNotifications;}
  static Future<void> setNeedPeriodsNotifications(int? value) async{
    _instance._persistentSetting_showPeriodsNotifications = value != null && value != 0;
    await saveInt('SETTING_IsNeedPeriodsNotifications', value ?? 1);
  }

  static bool? getNeedMessageNotifications(){return _instance._persistentSetting_showMessageNotifications;}
  static Future<void> setNeedMessageNotifications(int? value) async{
    _instance._persistentSetting_showMessageNotifications = value != null && value != 0;
    await saveInt('SETTING_IsNeedMessageNotifications', value ?? 1);
  }

  static bool? getNeedOfferedGradeNotifications(){return _instance._persistentSetting_showOfferedGradeNotifications;}
  static Future<void> setNeedOfferedGradeNotifications(int? value) async{
    _instance._persistentSetting_showOfferedGradeNotifications = value != null && value != 0;
    await saveInt('SETTING_IsNeedOfferedGradeNotifications', value ?? 1);
  }

  static int getBackgroundSyncInterval() => _instance._backgroundSyncIntervalMinutes;
  static Future<void> setBackgroundSyncInterval(int minutes) async {
    _instance._backgroundSyncIntervalMinutes = minutes;
    await saveInt('SETTING_BackgroundSyncInterval', minutes);
  }

  static bool getBackgroundSyncWifiOnly() => _instance._backgroundSyncWifiOnly;
  static Future<void> setBackgroundSyncWifiOnly(bool value) async {
    _instance._backgroundSyncWifiOnly = value;
    await saveInt('SETTING_BackgroundSyncWifiOnly', value ? 1 : 0);
  }

  static bool getBackgroundSyncEnabled() => _instance._backgroundSyncEnabled;
  static Future<void> setBackgroundSyncEnabled(bool value) async {
    _instance._backgroundSyncEnabled = value;
    await saveInt('SETTING_BackgroundSyncEnabled', value ? 1 : 0);
  }

  static Future<void> clearLocalCachePreservingLogin() async {
    final prefs = await SharedPreferences.getInstance();
    final allKeys = prefs.getKeys().toList();
    for (final k in allKeys) {
      if (k.startsWith('CachedCalendar_') ||
          k.startsWith('PermanentCalendar_') ||
          k.startsWith('CachedMarkbook_') ||
          k.startsWith('CachedPayments_') ||
          k.startsWith('CachedPeriods_') ||
          k.startsWith('CachedMails_') ||
          k.startsWith('room_') ||
          k.startsWith('teacher_') ||
          k.startsWith('type_') ||
          k.startsWith('code_') ||
          k.startsWith('CACHED_') ||
          k.startsWith('STORAGE_') ||
          k == 'CachedMarkbook' ||
          k == 'CachedCalendar' ||
          k == 'CachedPayments' ||
          k == 'CachedPeriods' ||
          k == 'CachedMails' ||
          k == 'CalendarCacheTermId' ||
          k == 'CalendarCacheTime' ||
          k == 'MarkbookCacheTime' ||
          k == 'MarkbookCacheTermId' ||
          k == 'PaymentsCacheTime' ||
          k == 'PeriodsCacheTime' ||
          k == 'PeriodsCacheTermId' ||
          k == 'MailCacheTime' ||
          k == 'LastKnownTopMailId' ||
          k == 'NOTIF_SentMailIds' ||
          k == 'NOTIF_SentOfferedGradeIds' ||
          k == 'HasCachedMarkbook' ||
          k == 'HasCachedCalendar' ||
          k == 'HasCachedPayments' ||
          k == 'HasCachedPeriods' ||
          k == 'HasCachedMail' ||
          k == 'CachedTermsList' ||
          k == 'CachedMailsUnread' ||
          k == 'ACCOUNT_Balance' ||
          k == 'ACCOUNT_BalanceCurrency' ||
          k == 'ACCOUNT_CollectiveBankAccount' ||
          k == 'USER_CachedAvatarBase64' ||
          k == 'USER_PersonalDataRaw' ||
          k == 'USER_PersonalContactsRaw' ||
          k == 'USER_PersonalDocumentsRaw' ||
          k == 'USER_StudentCardRaw' ||
          k == 'USER_BankAccountRaw' ||
          k == 'USER_ProfileSettingsRaw') {
        await prefs.remove(k);
      }
    }
    const secCacheKeys = <String>[
      'sec_USER_CustomCalendarEvents',
      'sec_CACHED_CalendarWeeks',
      'sec_CACHED_MarkbookData',
      'sec_CACHED_PeriodsData',
      'sec_CACHED_PaymentsData',
      'sec_CACHED_MailsData',
      'sec_CACHED_MailContentMap',
      'sec_CACHED_CourseDetailsMap',
      'sec_CACHED_CreditProgressJson',
      'sec_REG_PlannerDrafts',
      'sec_REG_CatalogCache',
      'sec_CACHED_PetitionTemplates',
      'sec_CACHED_SubmittedPetitions',
      'sec_CACHED_StartedPetitions',
      'sec_CACHED_PetitionCounts',
      'sec_CACHED_ActiveQuestionnaires',
      'sec_CACHED_FinishedQuestionnaires',
      'sec_CACHED_DashboardTasks',
      'sec_CACHED_TaskCounts',
      'sec_CACHED_OfferedGrades',
      'sec_USER_CachedAvatarBase64',
      'sec_USER_PersonalDataRaw',
      'sec_USER_PersonalContactsRaw',
      'sec_USER_PersonalDocumentsRaw',
      'sec_USER_StudentCardRaw',
      'sec_USER_BankAccountRaw',
      'sec_USER_ProfileSettingsRaw',
      'sec_ACCOUNT_CollectiveBankAccount',
      'sec_ACCOUNT_BalanceJson',
      'sec_STORAGE_DashboardRaw',
      'sec_STORAGE_ForStudentDocs',
      'sec_STORAGE_ByStudentDocs',
      'sec_STORAGE_TrDocs',
    ];
    for (final k in secCacheKeys) {
      await _secureStorage.delete(key: k);
    }
    _instance._hasCachedCalendar = false;
    _instance._hasCachedMarkbook = false;
    _instance._hasCachedPayments = false;
    _instance._hasCachedPeriods = false;
    _instance._hasCachedMail = false;
    _instance._cachedTermsList = [];
    _instance._unreadMailCount = 0;
    _instance._accountBalance = null;
    _instance._accountBalanceCurrency = null;
    _instance._accountCollectiveBankAccount = null;
    _instance._cachedCustomEventsRaw = null;
    _instance._cachedCalendarWeeksRaw = null;
    _instance._cachedMarkbookJson = null;
    _instance._cachedPeriodsJson = null;
    _instance._cachedPaymentsJson = null;
    _instance._cachedMailsJson = null;
    _instance._cachedMailContentMapRaw = null;
    _instance._cachedCourseDetailsMapRaw = null;
    _instance._cachedCreditProgressJson = null;
    _instance._cachedRegPlannerDraftsRaw = null;
    _instance._cachedRegCatalogRaw = null;
    _instance._cachedPetitionTemplatesRaw = [];
    _instance._cachedSubmittedPetitionsRaw = [];
    _instance._cachedStartedPetitionsRaw = [];
    _instance._cachedPetitionCountsRaw = null;
    _instance._cachedActiveQuestionnairesRaw = null;
    _instance._cachedFinishedQuestionnairesRaw = null;
    _instance._cachedDashboardTasksRaw = null;
    _instance._cachedTaskCountsRaw = null;
    _instance._cachedOfferedGradesRaw = null;
    _instance._cachedUserAvatarBase64 = null;
    _instance._cachedAvatarBytes = null;
    _instance._cachedPersonalDataRaw = null;
    _instance._cachedPersonalContactsRaw = null;
    _instance._cachedPersonalDocumentsRaw = null;
    _instance._cachedStudentCardRaw = null;
    _instance._cachedBankAccountRaw = null;
    _instance._cachedProfileSettingsRaw = null;
    _instance._cachedStorageDashboardRaw = null;
    _instance._cachedStorageForStudentDocsRaw = [];
    _instance._cachedStorageByStudentDocsRaw = [];
    _instance._cachedStorageTrDocsRaw = [];
  }

  static bool getEnableToOfficeToggler() => _instance._persistentSetting_enableToOfficeToggler ?? true;
  static Future<void> setEnableToOfficeToggler(bool value) async {
    _instance._persistentSetting_enableToOfficeToggler = value;
    await saveInt('SETTING_EnableToOfficeToggler', value ? 1 : 0);
  }

  static bool getShowToOfficeSchedule() {
    if (!getEnableToOfficeToggler()) return false;
    return _instance._persistentSetting_showToOfficeSchedule ?? true;
  }
  static Future<void> setShowToOfficeSchedule(bool value) async {
    _instance._persistentSetting_showToOfficeSchedule = value;
    await saveInt('SETTING_ShowToOfficeSchedule', value ? 1 : 0);
  }

  static bool getShowPeriodsInCalendar() => _instance._persistentSetting_showPeriodsInCalendar ?? true;
  static Future<void> setShowPeriodsInCalendar(bool value) async {
    _instance._persistentSetting_showPeriodsInCalendar = value;
    await saveInt('SETTING_ShowPeriodsInCalendar', value ? 1 : 0);
  }

  static bool getEnablePaymentColoring() => _instance._persistentSetting_enablePaymentColoring;
  static Future<void> setEnablePaymentColoring(bool value) async {
    _instance._persistentSetting_enablePaymentColoring = value;
    await saveInt('SETTING_EnablePaymentColoring', value ? 1 : 0);
  }

  static String? getTutorialStatus() => _instance._persistentSetting_tutorialStatus;
  static Future<void> setTutorialStatus(String status) async {
    _instance._persistentSetting_tutorialStatus = status;
    await saveString('SETTING_TutorialStatus', status);
  }

  static String? getCachedCreditProgressJson() => _instance._cachedCreditProgressJson;
  static Future<void> setCachedCreditProgressJson(String? json) async {
    _instance._cachedCreditProgressJson = json;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('CACHED_CreditProgressJson');
    await _writeSecure('sec_CACHED_CreditProgressJson', json);
  }

  static String? getLastSeenChangelogVersion() => _instance._lastSeenChangelogVersion;
  static Future<void> setLastSeenChangelogVersion(String version) async {
    _instance._lastSeenChangelogVersion = version;
    await saveString('LastSeenChangelogVersion', version);
  }

  static int? getUserWeekOffset(){return _instance._persistentSetting_weekOffset;}
  static Future<void> setUserWeekOffset(int? value)async{
    _instance._persistentSetting_weekOffset = value ?? 0;
    await saveInt('SETTING_UserWeekOffset', value ?? 0);
  }

  static int? getUserSelectedLanguage(){return _instance._persistentSetting_userSelectedLanguage;}
  static Future<void> setUserSelectedLanguage(int? value)async{
    _instance._persistentSetting_userSelectedLanguage = value ?? -1;
    await saveInt('SETTING_UserSelectedLanguage', value ?? -1);
  }

  static String? getUserSelectedLanguageCode() => _instance._persistentSetting_userSelectedLanguageCode;
  static Future<void> setUserSelectedLanguageCode(String? value) async {
    _instance._persistentSetting_userSelectedLanguageCode = value;
    if (value == null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('SETTING_UserSelectedLanguageCode');
    } else {
      await saveString('SETTING_UserSelectedLanguageCode', value);
    }
  }

  static String? getSelectedTermId() => _instance._selectedTermId;
  static Future<void> setSelectedTermId(String? value) async {
    _instance._selectedTermId = value;
    if (value == null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('SELECTED_TermId');
    } else {
      await saveString('SELECTED_TermId', value);
    }
  }

  static String? getSelectedTermName() => _instance._selectedTermName;
  static Future<void> setSelectedTermName(String? value) async {
    _instance._selectedTermName = value;
    if (value == null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('SELECTED_TermName');
    } else {
      await saveString('SELECTED_TermName', value);
    }
  }

  static List<String> getCachedTermsRaw() => _instance._cachedTermsList;
  static Future<void> setCachedTermsRaw(List<String> value) async {
    _instance._cachedTermsList = value;
    await saveStringList('CACHED_TermsList', value);
  }

  static List<String> getCachedPetitionTemplatesRaw() => _instance._cachedPetitionTemplatesRaw;
  static Future<void> setCachedPetitionTemplatesRaw(List<String> value) async {
    _instance._cachedPetitionTemplatesRaw = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('CACHED_PetitionTemplates');
    await _writeSecure('sec_CACHED_PetitionTemplates', value.isEmpty ? null : conv.jsonEncode(value));
  }

  static List<String> getCachedSubmittedPetitionsRaw() => _instance._cachedSubmittedPetitionsRaw;
  static Future<void> setCachedSubmittedPetitionsRaw(List<String> value) async {
    _instance._cachedSubmittedPetitionsRaw = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('CACHED_SubmittedPetitions');
    await _writeSecure('sec_CACHED_SubmittedPetitions', value.isEmpty ? null : conv.jsonEncode(value));
  }

  static List<String> getCachedStartedPetitionsRaw() => _instance._cachedStartedPetitionsRaw;
  static Future<void> setCachedStartedPetitionsRaw(List<String> value) async {
    _instance._cachedStartedPetitionsRaw = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('CACHED_StartedPetitions');
    await _writeSecure('sec_CACHED_StartedPetitions', value.isEmpty ? null : conv.jsonEncode(value));
  }

  static String? getStudentTrainingId() => _instance._studentTrainingId;
  static Future<void> setStudentTrainingId(String? value) async {
    _instance._studentTrainingId = value;
    if (value == null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('STUDENT_TrainingId');
    } else {
      await saveString('STUDENT_TrainingId', value);
    }
  }

  static bool? getNeedsHaptics(){return _instance._persistentSetting_needBetterHaptics;}
  static Future<void> setNeedsHaptics(int? value)async{
    _instance._persistentSetting_needBetterHaptics =  value != null && value != 0;
    await saveInt('SETTING_NeedHaptics', value ?? 1);
  }

  static int? getIsInstalledFromGPlay({bool excludeDefaultState = true}){return _instance._permanentConfiguration_isInstalledFromGooglePlay! - (excludeDefaultState ? 1 : 0);}
  static Future<void> setIsInstalledFromGPlay(int? value)async{
    _instance._permanentConfiguration_isInstalledFromGooglePlay = value ?? 0;
    await saveInt('CONFIG_IsInstalledFromGPlay', value ?? 0);
  }

  static List<String> getDownloadedSupportedLanguages(){return _instance._languageJsonSupportedLangs;}
  static Future<void> setDownloadedSupportedLanguages(List<String>? value)async{
    _instance._languageJsonSupportedLangs = value ?? [];
    await saveStringList('LANGUAGE_DownloadedSupportedLangs', value ?? []);
  }

  static List<String> getDownloadedSupportedLanguagesData(){return _instance._languageJsonBatch;}
  static Future<void> setDownloadedSupportedLanguagesData(List<String>? value)async{
    _instance._languageJsonBatch = value ?? [];
    await saveStringList('LANGUAGE_DownloadedLanguagesJsonBatch', value ?? []);
  }

  static String? getPreferredAppTheme(){return _instance._themePreference;}
  static Future<void> setPreferredAppTheme(String? value)async{
    _instance._themePreference = value ?? 'Dark';
    await saveString('THEME_AppTheme', value ?? 'Dark');
  }

  static List<String> getAllDownloadedAppThemes(){return _instance._themesJsonBatch;}
  static Future<void> setAllDownloadedAppThemes(List<String>? value)async{
    _instance._themesJsonBatch = value ?? [];
    await saveStringList('THEME_ThemesJsonBatch', value ?? []);
  }

  static String? getICSFileLocation(){return _instance._icsLocationPath;}
  static Future<void> setICSFileLocation(String? value)async{
    _instance._icsLocationPath = value ?? '';
    await saveString('ICS_FileLocation', value ?? '');
  }

  static bool? getHasICSFile(){return _instance._icsIsUploaded;}
  static Future<void> setHasICSFile(bool? value)async{
    _instance._icsIsUploaded = value ?? false;
    await saveInt('ICS_HasIcsUpload', value == true ? 1 : 0);
  }
  // Saját memóriaváltozók, hogy ne kelljen a _prefs-re támaszkodni
  static bool? _displayClasses = true;
  static bool? _displayExams = true;
  static bool? _displayPeriods = true;

  static bool? getDisplayClasses() => _displayClasses;
  static Future<void> setDisplayClasses(bool? value) async {
    _displayClasses = value ?? true;
    // Saját mentés közvetlenül a SharedPreferences-be (nem kell hozzá saveBool)
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('CALENDAR_DisplayClasses', _displayClasses!);
  }

  static bool? getDisplayExams() => _displayExams;
  static Future<void> setDisplayExams(bool? value) async {
    _displayExams = value ?? true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('CALENDAR_DisplayExams', _displayExams!);
  }

  static bool? getDisplayPeriods() => _displayPeriods;
  static Future<void> setDisplayPeriods(bool? value) async {
    _displayPeriods = value ?? true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('CALENDAR_DisplayPeriods', _displayPeriods!);
  }

  // --- Profil és Avatar gyorsítótár ---
  static String? getCachedUserAvatarBase64() => _instance._cachedUserAvatarBase64;
  static Uint8List? getCachedAvatarBytes() => _instance._cachedAvatarBytes;
  static Future<void> setCachedUserAvatarBase64(String? value) async {
    _instance._cachedUserAvatarBase64 = value;
    if (value != null && value.isNotEmpty) {
      try {
        _instance._cachedAvatarBytes = conv.base64Decode(value);
      } catch (_) {
        _instance._cachedAvatarBytes = null;
      }
    } else {
      _instance._cachedAvatarBytes = null;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('USER_CachedAvatarBase64');
    await _writeSecure('sec_USER_CachedAvatarBase64', value);
  }

  static String? getCachedFallbackColor() => _instance._cachedFallbackColor;
  static Future<void> setCachedFallbackColor(String? value) async {
    _instance._cachedFallbackColor = value;
    if (value == null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('USER_FallbackAvatarColor');
    } else {
      await saveString('USER_FallbackAvatarColor', value);
    }
  }

  static String? getCachedPersonalDataRaw() => _instance._cachedPersonalDataRaw;
  static Future<void> setCachedPersonalDataRaw(String? value) async {
    _instance._cachedPersonalDataRaw = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('USER_PersonalDataRaw'); // SEC-03: Nem tárolunk titkosítatlan személyes adatot
    if (value == null) {
      await _secureStorage.delete(key: 'sec_USER_PersonalDataRaw');
    } else {
      await _secureStorage.write(key: 'sec_USER_PersonalDataRaw', value: value);
    }
  }

  static String? getCachedPersonalContactsRaw() => _instance._cachedPersonalContactsRaw;
  static Future<void> setCachedPersonalContactsRaw(String? value) async {
    _instance._cachedPersonalContactsRaw = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('USER_PersonalContactsRaw');
    if (value == null) {
      await _secureStorage.delete(key: 'sec_USER_PersonalContactsRaw');
    } else {
      await _secureStorage.write(key: 'sec_USER_PersonalContactsRaw', value: value);
    }
  }

  static String? getCachedPersonalDocumentsRaw() => _instance._cachedPersonalDocumentsRaw;
  static Future<void> setCachedPersonalDocumentsRaw(String? value) async {
    _instance._cachedPersonalDocumentsRaw = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('USER_PersonalDocumentsRaw');
    if (value == null) {
      await _secureStorage.delete(key: 'sec_USER_PersonalDocumentsRaw');
    } else {
      await _secureStorage.write(key: 'sec_USER_PersonalDocumentsRaw', value: value);
    }
  }

  static String? getCachedStudentCardRaw() => _instance._cachedStudentCardRaw;
  static Future<void> setCachedStudentCardRaw(String? value) async {
    _instance._cachedStudentCardRaw = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('USER_StudentCardRaw');
    if (value == null) {
      await _secureStorage.delete(key: 'sec_USER_StudentCardRaw');
    } else {
      await _secureStorage.write(key: 'sec_USER_StudentCardRaw', value: value);
    }
  }

  static String? getCachedBankAccountRaw() => _instance._cachedBankAccountRaw;
  static Future<void> setCachedBankAccountRaw(String? value) async {
    _instance._cachedBankAccountRaw = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('USER_BankAccountRaw'); // SEC-03: Bankszámlaszám azonnali törlése sima prefs-ből
    if (value == null) {
      await _secureStorage.delete(key: 'sec_USER_BankAccountRaw');
    } else {
      await _secureStorage.write(key: 'sec_USER_BankAccountRaw', value: value);
    }
  }

  static String? getCachedProfileSettingsRaw() => _instance._cachedProfileSettingsRaw;
  static Future<void> setCachedProfileSettingsRaw(String? value) async {
    _instance._cachedProfileSettingsRaw = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('USER_ProfileSettingsRaw');
    await _writeSecure('sec_USER_ProfileSettingsRaw', value);
  }

  static String? getCachedStorageDashboardRaw() => _instance._cachedStorageDashboardRaw;
  static Future<void> setCachedStorageDashboardRaw(String? value) async {
    _instance._cachedStorageDashboardRaw = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('STORAGE_DashboardRaw');
    await _writeSecure('sec_STORAGE_DashboardRaw', value);
  }

  static List<String> getCachedStorageForStudentDocsRaw() => _instance._cachedStorageForStudentDocsRaw;
  static Future<void> setCachedStorageForStudentDocsRaw(List<String> value) async {
    _instance._cachedStorageForStudentDocsRaw = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('STORAGE_ForStudentDocs');
    await _writeSecure('sec_STORAGE_ForStudentDocs', value.isEmpty ? null : conv.jsonEncode(value));
  }

  static List<String> getCachedStorageByStudentDocsRaw() => _instance._cachedStorageByStudentDocsRaw;
  static Future<void> setCachedStorageByStudentDocsRaw(List<String> value) async {
    _instance._cachedStorageByStudentDocsRaw = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('STORAGE_ByStudentDocs');
    await _writeSecure('sec_STORAGE_ByStudentDocs', value.isEmpty ? null : conv.jsonEncode(value));
  }

  static List<String> getCachedStorageTrDocsRaw() => _instance._cachedStorageTrDocsRaw;
  static Future<void> setCachedStorageTrDocsRaw(List<String> value) async {
    _instance._cachedStorageTrDocsRaw = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('STORAGE_TrDocs');
    await _writeSecure('sec_STORAGE_TrDocs', value.isEmpty ? null : conv.jsonEncode(value));
  }

  // --- Titkosított Custom Órarend & Fül-gyorsítótárak (Hardveres biztonság) ---

  static String? getCachedCustomEventsRaw() => _instance._cachedCustomEventsRaw;
  static Future<void> setCachedCustomEventsRaw(String? json) async {
    _instance._cachedCustomEventsRaw = json;
    await _writeSecure('sec_USER_CustomCalendarEvents', json);
  }

  static String? getCachedCalendarWeeksRaw() => _instance._cachedCalendarWeeksRaw;
  static Future<void> setCachedCalendarWeeksRaw(String? json) async {
    _instance._cachedCalendarWeeksRaw = json;
    await _writeSecure('sec_CACHED_CalendarWeeks', json);
  }

  static Map<String, dynamic>? getWeekCalendarCache(int weekOffset, {String? termId}) {
    final raw = _instance._cachedCalendarWeeksRaw;
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = conv.jsonDecode(raw);
      if (decoded is! Map) return null;
      final tId = termId ?? '';
      if (tId.isNotEmpty) {
        final exact = decoded['$tId::w$weekOffset'];
        if (exact is Map) return Map<String, dynamic>.from(exact);
      }
      final fallback = decoded['w$weekOffset'];
      if (fallback is Map) {
        final map = Map<String, dynamic>.from(fallback);
        final storedTerm = map['termId']?.toString() ?? '';
        if (tId.isEmpty || storedTerm.isEmpty || storedTerm == tId) {
          return map;
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<void> setWeekCalendarCache(int weekOffset, String termId, List<String> entries) async {
    final Map<String, dynamic> weeksMap = {};
    final raw = _instance._cachedCalendarWeeksRaw;
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = conv.jsonDecode(raw);
        if (decoded is Map) {
          decoded.forEach((k, v) {
            weeksMap[k.toString()] = v;
          });
        }
      } catch (_) {}
    }
    final payload = <String, dynamic>{
      'termId': termId,
      'cacheTimeMs': DateTime.now().millisecondsSinceEpoch,
      'entries': entries,
    };
    weeksMap['w$weekOffset'] = payload;
    if (termId.isNotEmpty) {
      weeksMap['$termId::w$weekOffset'] = payload;
    }
    // Limit stored week buckets so encrypted store stays fast
    if (weeksMap.length > 36) {
      final sorted = weeksMap.entries.toList()
        ..sort((a, b) {
          final ta = (a.value is Map) ? ((a.value['cacheTimeMs'] as num?)?.toInt() ?? 0) : 0;
          final tb = (b.value is Map) ? ((b.value['cacheTimeMs'] as num?)?.toInt() ?? 0) : 0;
          return tb.compareTo(ta);
        });
      weeksMap
        ..clear()
        ..addEntries(sorted.take(32));
    }
    await setHasCachedCalendar(1);
    await setCachedCalendarWeeksRaw(conv.jsonEncode(weeksMap));
  }

  static String? getCachedMarkbookRaw() => _instance._cachedMarkbookJson;
  static Future<void> setCachedMarkbookRaw(String? json) async {
    _instance._cachedMarkbookJson = json;
    if (json != null && json.isNotEmpty) {
      await setHasCachedMarkbook(1);
    }
    await _writeSecure('sec_CACHED_MarkbookData', json);
  }

  static String? getCachedPeriodsRaw() => _instance._cachedPeriodsJson;
  static Future<void> setCachedPeriodsRaw(String? json) async {
    _instance._cachedPeriodsJson = json;
    if (json != null && json.isNotEmpty) {
      await setHasCachedPeriods(1);
    }
    await _writeSecure('sec_CACHED_PeriodsData', json);
  }

  static String? getCachedPaymentsRaw() => _instance._cachedPaymentsJson;
  static Future<void> setCachedPaymentsRaw(String? json) async {
    _instance._cachedPaymentsJson = json;
    if (json != null && json.isNotEmpty) {
      await setHasCachedPayments(1);
    }
    await _writeSecure('sec_CACHED_PaymentsData', json);
  }

  static String? getCachedMailsRaw() => _instance._cachedMailsJson;
  static Future<void> setCachedMailsRaw(String? json) async {
    _instance._cachedMailsJson = json;
    if (json != null && json.isNotEmpty) {
      await setHasCachedMail(1);
    }
    await _writeSecure('sec_CACHED_MailsData', json);
  }

  static String? getCachedMailBody(String mailId) {
    final raw = _instance._cachedMailContentMapRaw;
    if (raw == null || raw.isEmpty) return null;
    try {
      final dec = conv.jsonDecode(raw);
      if (dec is Map && dec[mailId] != null) {
        return dec[mailId].toString();
      }
    } catch (_) {}
    return null;
  }

  static Future<void> setCachedMailBody(String mailId, String body) async {
    final map = <String, String>{};
    final raw = _instance._cachedMailContentMapRaw;
    if (raw != null && raw.isNotEmpty) {
      try {
        final dec = conv.jsonDecode(raw);
        if (dec is Map) {
          dec.forEach((k, v) {
            if (v != null) map[k.toString()] = v.toString();
          });
        }
      } catch (_) {}
    }
    map.remove(mailId);
    map[mailId] = body;
    while (map.length > 80) {
      map.remove(map.keys.first);
    }
    final encoded = conv.jsonEncode(map);
    _instance._cachedMailContentMapRaw = encoded;
    await _writeSecure('sec_CACHED_MailContentMap', encoded);
  }

  static Future<Map<String, String>?> getCachedCourseDetails(String courseId) async {
    final raw = _instance._cachedCourseDetailsMapRaw;
    if (raw != null && raw.isNotEmpty) {
      try {
        final dec = conv.jsonDecode(raw);
        if (dec is Map && dec[courseId] is Map) {
          return Map<String, String>.from(
            (dec[courseId] as Map).map((k, v) => MapEntry(k.toString(), v?.toString() ?? '')),
          );
        }
      } catch (_) {}
    }
    // Migráció régi SharedPreferences kulcsokról, ha léteznek még
    final prefs = await SharedPreferences.getInstance();
    final r = prefs.getString('room_$courseId');
    final t = prefs.getString('teacher_$courseId');
    final tp = prefs.getString('type_$courseId');
    final c = prefs.getString('code_$courseId');
    if (r != null || t != null || tp != null || c != null) {
      final details = <String, String>{
        'room': r ?? '',
        'teacher': t ?? '',
        'type': tp ?? '',
        'code': c ?? '',
      };
      await setCachedCourseDetails(courseId, details);
      await prefs.remove('room_$courseId');
      await prefs.remove('teacher_$courseId');
      await prefs.remove('type_$courseId');
      await prefs.remove('code_$courseId');
      return details;
    }
    return null;
  }

  static Future<void> setCachedCourseDetails(String courseId, Map<String, String> details) async {
    final map = <String, Map<String, String>>{};
    final raw = _instance._cachedCourseDetailsMapRaw;
    if (raw != null && raw.isNotEmpty) {
      try {
        final dec = conv.jsonDecode(raw);
        if (dec is Map) {
          dec.forEach((k, v) {
            if (v is Map) {
              map[k.toString()] = v.map((ek, ev) => MapEntry(ek.toString(), ev?.toString() ?? ''));
            }
          });
        }
      } catch (_) {}
    }
    map[courseId] = details;
    if (map.length > 200) {
      final keysToRemove = map.keys.take(map.length - 180).toList();
      for (final k in keysToRemove) {
        map.remove(k);
      }
    }
    final encoded = conv.jsonEncode(map);
    _instance._cachedCourseDetailsMapRaw = encoded;
    await _writeSecure('sec_CACHED_CourseDetailsMap', encoded);
  }

  static String? getCachedActiveQuestionnairesRaw() => _instance._cachedActiveQuestionnairesRaw;
  static Future<void> setCachedActiveQuestionnairesRaw(String? json) async {
    _instance._cachedActiveQuestionnairesRaw = json;
    await _writeSecure('sec_CACHED_ActiveQuestionnaires', json);
  }

  static String? getCachedFinishedQuestionnairesRaw() => _instance._cachedFinishedQuestionnairesRaw;
  static Future<void> setCachedFinishedQuestionnairesRaw(String? json) async {
    _instance._cachedFinishedQuestionnairesRaw = json;
    await _writeSecure('sec_CACHED_FinishedQuestionnaires', json);
  }

  static String? getCachedDashboardTasksRaw() => _instance._cachedDashboardTasksRaw;
  static Future<void> setCachedDashboardTasksRaw(String? json) async {
    _instance._cachedDashboardTasksRaw = json;
    await _writeSecure('sec_CACHED_DashboardTasks', json);
  }

  static String? getCachedTaskCountsRaw() => _instance._cachedTaskCountsRaw;
  static Future<void> setCachedTaskCountsRaw(String? json) async {
    _instance._cachedTaskCountsRaw = json;
    await _writeSecure('sec_CACHED_TaskCounts', json);
  }

  static String? getCachedOfferedGradesRaw() => _instance._cachedOfferedGradesRaw;
  static Future<void> setCachedOfferedGradesRaw(String? json) async {
    _instance._cachedOfferedGradesRaw = json;
    await _writeSecure('sec_CACHED_OfferedGrades', json);
  }

  static Future<void> _notifClaimQueue = Future<void>.value();

  static Future<T> _runSerializedNotifClaim<T>(Future<T> Function() action) {
    final prev = _notifClaimQueue;
    final next = prev.catchError((_) {}).then((_) => action());
    _notifClaimQueue = next.then((_) {}, onError: (_) {});
    return next;
  }

  /// Cross-isolate safe deduplication helper for incoming notifications.
  /// Always reloads SharedPreferences so background WorkManager isolate and
  /// foreground UI isolate never fire duplicate notifications for the same ID.
  static Future<List<String>> _claimUnnotifiedIds({
    required String storageKey,
    required List<String> allIdsNewestFirst,
    required List<String> actionableUnreadIds,
    String? legacyCursorKey,
    bool alertExistingOnFirstInit = false,
    int maxHistory = 250,
  }) {
    return _runSerializedNotifClaim(() async {
      final validActionable = actionableUnreadIds.where((id) => id.trim().isNotEmpty).map((id) => id.trim()).toList();
      final validAll = allIdsNewestFirst.where((id) => id.trim().isNotEmpty).map((id) => id.trim()).toList();
      if (validAll.isEmpty && validActionable.isEmpty) return <String>[];

      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();

      final hasSeededList = prefs.containsKey(storageKey);
      final existingList = List<String>.from(prefs.getStringList(storageKey) ?? const []);
      final seenSet = existingList.toSet();

      if (!hasSeededList) {
        final toNotifyFirstRun = <String>[];
        if (alertExistingOnFirstInit) {
          for (final id in validActionable) {
            if (!toNotifyFirstRun.contains(id)) {
              toNotifyFirstRun.add(id);
            }
          }
        } else if (legacyCursorKey != null) {
          final legacyTopId = prefs.getString(legacyCursorKey)?.trim();
          if (legacyTopId != null && legacyTopId.isNotEmpty && validAll.contains(legacyTopId)) {
            final actionableSet = validActionable.toSet();
            for (final id in validAll) {
              if (id == legacyTopId) break;
              if (actionableSet.contains(id) && !toNotifyFirstRun.contains(id)) {
                toNotifyFirstRun.add(id);
              }
            }
          }
        }

        // Seed chronologically (oldest first -> newest last) so sliding-window trim drops oldest IDs.
        final seeded = <String>[];
        final seededSet = <String>{};
        for (final id in <String>[...validActionable.reversed, ...validAll.reversed]) {
          if (seededSet.add(id)) {
            seeded.add(id);
          }
        }
        final bounded = seeded.length > maxHistory ? seeded.sublist(seeded.length - maxHistory) : seeded;
        await prefs.setStringList(storageKey, bounded);
        return toNotifyFirstRun;
      }

      final toNotify = <String>[];
      for (final id in validActionable) {
        if (!seenSet.contains(id) && !toNotify.contains(id)) {
          toNotify.add(id);
        }
      }

      bool changed = false;
      // Record newly observed IDs oldest-first so bounded trimming preserves newest entries.
      for (final id in <String>[...validAll.reversed, ...validActionable.reversed]) {
        if (seenSet.add(id)) {
          existingList.add(id);
          changed = true;
        }
      }

      if (changed) {
        final bounded = existingList.length > maxHistory
            ? existingList.sublist(existingList.length - maxHistory)
            : existingList;
        await prefs.setStringList(storageKey, bounded);
      }
      return toNotify;
    });
  }

  static Future<List<String>> claimNewMailNotificationIds({
    required List<String> allVisibleIdsNewestFirst,
    required List<String> unreadIds,
  }) {
    return _claimUnnotifiedIds(
      storageKey: 'NOTIF_SentMailIds',
      allIdsNewestFirst: allVisibleIdsNewestFirst,
      actionableUnreadIds: unreadIds,
      legacyCursorKey: 'LastKnownTopMailId',
      alertExistingOnFirstInit: false,
      maxHistory: 250,
    );
  }

  static Future<List<String>> claimNewOfferedGradeNotificationIds({
    required List<String> allIds,
    required List<String> pendingIds,
  }) {
    return _claimUnnotifiedIds(
      storageKey: 'NOTIF_SentOfferedGradeIds',
      allIdsNewestFirst: allIds,
      actionableUnreadIds: pendingIds,
      alertExistingOnFirstInit: true,
      maxHistory: 150,
    );
  }

  static const String _mutedMailIdsKey = 'NOTIF_MutedMailIds';

  static Future<Set<String>> getMutedMailConversationIds() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final list = prefs.getStringList(_mutedMailIdsKey) ?? const <String>[];
    return list.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet();
  }

  static Future<bool> isMailConversationMuted(String messageId) async {
    final trimmed = messageId.trim();
    if (trimmed.isEmpty) return false;
    final muted = await getMutedMailConversationIds();
    return muted.contains(trimmed);
  }

  static Future<void> muteMailConversation(String messageId) async {
    final trimmed = messageId.trim();
    if (trimmed.isEmpty) return;
    await _runSerializedNotifClaim(() async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final list = List<String>.from(prefs.getStringList(_mutedMailIdsKey) ?? const <String>[]);
      if (!list.contains(trimmed)) {
        list.add(trimmed);
        final bounded = list.length > 500 ? list.sublist(list.length - 500) : list;
        await prefs.setStringList(_mutedMailIdsKey, bounded);
      }
    });
  }

  static Future<void> unmuteMailConversation(String messageId) async {
    final trimmed = messageId.trim();
    if (trimmed.isEmpty) return;
    await _runSerializedNotifClaim(() async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final list = List<String>.from(prefs.getStringList(_mutedMailIdsKey) ?? const <String>[]);
      if (list.remove(trimmed)) {
        await prefs.setStringList(_mutedMailIdsKey, list);
      }
    });
  }

  static Future<bool> toggleMailConversationMuted(String messageId) async {
    final trimmed = messageId.trim();
    if (trimmed.isEmpty) return false;
    return _runSerializedNotifClaim(() async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final list = List<String>.from(prefs.getStringList(_mutedMailIdsKey) ?? const <String>[]);
      final nowMuted = !list.contains(trimmed);
      if (nowMuted) {
        list.add(trimmed);
      } else {
        list.remove(trimmed);
      }
      final bounded = list.length > 500 ? list.sublist(list.length - 500) : list;
      await prefs.setStringList(_mutedMailIdsKey, bounded);
      return nowMuted;
    });
  }

  /// Marks a single message ID as read inside the encrypted mails cache
  /// and keeps CachedMailsUnread synchronized across restarts and isolates.
  static Future<void> markMailIdReadInCache(String messageId, {int? serverUnreadCount}) async {
    final trimmed = messageId.trim();
    if (trimmed.isEmpty) return;
    final raw = _instance._cachedMailsJson;
    if (raw != null && raw.isNotEmpty) {
      try {
        final dec = conv.jsonDecode(raw);
        if (dec is Map && dec['entries'] is List) {
          final updatedEntries = <String>[];
          int unreadCount = 0;
          bool changed = false;
          for (final item in (dec['entries'] as List)) {
            if (item == null) continue;
            final parts = item.toString().split('\u0000');
            if (parts.length >= 6) {
              final entryId = parts[5].trim();
              final wasRead = parts[4].toLowerCase() == 'true';
              if (entryId == trimmed && !wasRead) {
                parts[4] = 'true';
                changed = true;
              }
              if (parts[4].toLowerCase() != 'true') {
                unreadCount++;
              }
              updatedEntries.add(parts.join('\u0000'));
            } else {
              updatedEntries.add(item.toString());
            }
          }
          final effectiveUnread = serverUnreadCount ?? unreadCount;
          if (changed || serverUnreadCount != null) {
            await setCachedMailsRaw(conv.jsonEncode({
              'unread': effectiveUnread,
              'total': dec['total'] ?? updatedEntries.length,
              'cacheTimeMs': dec['cacheTimeMs'] ?? DateTime.now().millisecondsSinceEpoch,
              'entries': updatedEntries,
            }));
          }
          await setUnreadMailCount(effectiveUnread);
          return;
        }
      } catch (_) {}
    }
    if (serverUnreadCount != null) {
      await setUnreadMailCount(serverUnreadCount);
    }
  }

  /// Marks the specified message IDs (or all cached mails if null) as seen in
  /// NOTIF_SentMailIds so acknowledged messages never re-notify.
  static Future<void> ensureMailIdsClaimed(List<String> messageIds) async {
    final valid = messageIds.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (valid.isEmpty) return;
    await _runSerializedNotifClaim(() async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final list = List<String>.from(prefs.getStringList('NOTIF_SentMailIds') ?? const <String>[]);
      final seen = list.toSet();
      bool changed = false;
      for (final id in valid) {
        if (seen.add(id)) {
          list.add(id);
          changed = true;
        }
      }
      if (changed) {
        final bounded = list.length > 250 ? list.sublist(list.length - 250) : list;
        await prefs.setStringList('NOTIF_SentMailIds', bounded);
      }
    });
  }

  static String? getCachedPetitionCountsRaw() => _instance._cachedPetitionCountsRaw;
  static Future<void> setCachedPetitionCountsRaw(String? json) async {
    _instance._cachedPetitionCountsRaw = json;
    await _writeSecure('sec_CACHED_PetitionCounts', json);
  }

  static String? getCachedRegPlannerDraftsRaw() => _instance._cachedRegPlannerDraftsRaw;
  static Future<void> setCachedRegPlannerDraftsRaw(String? json) async {
    _instance._cachedRegPlannerDraftsRaw = json;
    await _writeSecure('sec_REG_PlannerDrafts', json);
  }

  static String? getCachedRegCatalogRaw() => _instance._cachedRegCatalogRaw;
  static Future<void> setCachedRegCatalogRaw(String? json) async {
    _instance._cachedRegCatalogRaw = json;
    await _writeSecure('sec_REG_CatalogCache', json);
  }

  static String? getUserNickname() => _instance._userNickname;
  static Future<void> setUserNickname(String? value) async {
    _instance._userNickname = value;
    if (value == null || value.trim().isEmpty) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('USER_Nickname');
    } else {
      await saveString('USER_Nickname', value.trim());
    }
  }

  static bool getIsNicknameVisible() => _instance._isNicknameVisible;
  static Future<void> setIsNicknameVisible(bool value) async {
    _instance._isNicknameVisible = value;
    await saveInt('USER_IsNicknameVisible', value ? 1 : 0);
  }

  static bool getIsLoginNameVisible() => _instance._isLoginNameVisible;
  static Future<void> setIsLoginNameVisible(bool value) async {
    _instance._isLoginNameVisible = value;
    await saveInt('USER_IsLoginNameVisible', value ? 1 : 0);
  }

  static String getEffectiveDisplayName() {
    if (_instance._isNicknameVisible && _instance._userNickname != null && _instance._userNickname!.trim().isNotEmpty) {
      return _instance._userNickname!.trim();
    }
    return _instance._username ?? '';
  }

}

