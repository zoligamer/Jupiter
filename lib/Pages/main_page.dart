import 'dart:async';
import 'dart:convert' as conv;
import 'dart:io';
import 'dart:math';
import 'dart:ui';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:linked_scroll_controller/linked_scroll_controller.dart';
import 'package:jupiter/API/ics_calendar.dart';
import 'package:jupiter/MailElements/mail_element_widget.dart';
import 'package:jupiter/colors.dart';
import 'package:jupiter/language.dart';
import 'package:jupiter/notifications.dart';
import 'package:jupiter/Misc/emojirich_text.dart';
import 'package:jupiter/PaymentsElements/payment_element_widget.dart';
import '../API/api_coms.dart' as api;
import '../Misc/auto_updater.dart';
import '../Models/custom_calendar_event.dart';
import '../Widgets/custom_event_sheet.dart';
import '../haptics.dart';
import '../storage.dart' as storage;
import '../TimetableElements/timetable_element_widget.dart' as t_table;
import '../MarkbookElements/markbook_element_widget.dart' as mbook;
import '../MarkbookElements/progress_summary_header.dart';
import '../PeriodsElements/periods_element_widget.dart' as priods;
import '../Navigator/bottomnavigator.dart' as bottomnav;
import '../Navigator/topnavigator.dart' as topnav;
import '../Misc/to_office_service.dart';
import '../TimetableElements/to_office_widget.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../Pages/startup_page.dart' as root_page;
import '../Misc/app_drawer.dart';
import '../Misc/background_service.dart';
import '../Misc/notification_coordinator.dart';
import '../Widgets/collective_account_card.dart';
import '../local_file_actions.dart';
import '../Widgets/app_tutorial_modal.dart';
import '../Widgets/widget_data_service.dart';
import '../Pages/questionnaires_page.dart';

class HomePage extends StatefulWidget{
  const HomePage({super.key});

  @override
  State<HomePage> createState() => HomePageState();
}

class HomePageState extends State<HomePage> with TickerProviderStateMixin, WidgetsBindingObserver {

  final List<Widget> _confettiList = [];
  final List<ConfettiHelper> _confettiHelperList = [];

  late AnimationController _confettiController;
  late Animation<double> _confettiAnimation;

  bool _confettiCanGetFreshAnim = true;
  bool _confettiCanBePlayed = false;
  bool _confettiRefreshRetrigger = true;


  static HomePageState? _instance;
  HomePageState(){
    _instance = this;
  }

  static BuildContext? getContext() => _instance?.context;
  static int get currentWeekOffsetGlobal => _instance?.currentWeekOffset ?? 1;
  static Future<void> reloadCustomSchedule() async {
    await _instance?.reloadCustomScheduleAndWidgets();
  }

  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  static void showBlurPopup(bool b){
    if (_instance != null && _instance!.mounted) {
      _instance!.setBlurComplex(b);
    }
  }

  static void navigateToView(int to) {
    _instance?.switchView(to);
  }

  static Future<void> refreshMarkbookFromExternal() async {
    final inst = _instance;
    if (inst == null || !inst.mounted) return;
    await inst.onMarkbookRefresh();
  }

  static void applyExternalMailRead(String mailId) {
    final inst = _instance;
    if (inst == null || !inst.mounted) return;
    final trimmed = mailId.trim();
    if (trimmed.isEmpty) return;
    bool changed = false;
    for (final m in inst.mailEntries) {
      if (m.ID.trim() == trimmed && !m.isRead) {
        m.isRead = true;
        changed = true;
      }
    }
    if (changed) {
      inst.unreadMailCount = inst.mailEntries.where((m) => !m.isRead).length;
      inst.setupMails();
    }
  }

  static void refreshMailsUI() {
    final inst = _instance;
    if (inst == null || !inst.mounted) return;
    storage.DataCache.getMutedMailConversationIds().then((muted) {
      if (!inst.mounted) return;
      inst._mutedMailIds = muted;
      inst.setupMails();
    });
  }

  bool _showBlur = false;
  void setBlur(bool state){
    if (!mounted) return;
    setState(() {
      _showBlur = state;
    });
  }

  late AnimationController blurController;
  late Animation<double> blurAnimation;

  void setBlurComplex(bool state){
    if (!mounted) return;
    setState(() {
      if(state) {
        SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
            statusBarIconBrightness: AppColors.isDarktheme() ? Brightness.light : Brightness.dark,
            systemNavigationBarColor: AppColors.getTheme().navbarNavibarColor, // navigation bar color
            statusBarColor: AppColors.getTheme().navbarStatusBarColor, // status bar color
        ));
        blurController.forward();
        _showBlur = true;
        return;
      }
      SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
        statusBarIconBrightness: AppColors.isDarktheme() ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: AppColors.getTheme().rootBackground, // navigation bar color
        statusBarColor: AppColors.getTheme().rootBackground, // status bar color
      ));
      blurController.reverse().whenComplete((){
        if (mounted) {
          setState(() {
            _showBlur = false;
          });
        }
      });
    });
  }

  late List<api.CalendarEntry> calendarEntries = <api.CalendarEntry>[].toList();
  late List<api.Subject> markbookEntries = <api.Subject>[].toList();
  late List<api.CashinEntry> paymentsEntries = <api.CashinEntry>[].toList();
  late List<api.PeriodEntry> periodEntries = <api.PeriodEntry>[].toList();
  late List<api.MailEntry> mailEntries = <api.MailEntry>[].toList();

  late final List<Widget> mondayCalendar = <Widget>[].toList();
  late final List<Widget> tuesdayCalendar = <Widget>[].toList();
  late final List<Widget> wednessdayCalendar = <Widget>[].toList();
  late final List<Widget> thursdayCalendar = <Widget>[].toList();
  late final List<Widget> fridayCalendar = <Widget>[].toList();
  late final List<Widget> saturdayCalendar = <Widget>[].toList();
  late final List<Widget> sundayCalendar = <Widget>[].toList();

  late final List<Widget> markbookList = <Widget>[].toList();

  late final List<Widget> paymentsList = <Widget>[].toList();
  late final List<Widget> periodList = <Widget>[].toList();
  late final List<Widget> mailList = <Widget>[].toList();

  late final LinkedScrollControllerGroup bottomnavScrollCntroller;
  late final ScrollController bottomnavController;

  late final TextEditingController settingsUserWeekOffset;
  late int settingsUserWeekOffsetPrev;
  String prevSettingsUserWeekOffset = '';
  static TextEditingController getUserWeekOffsetTextController(){
    return _instance!.settingsUserWeekOffset;
  }
  static Timer? settingsUserWeekOffsetPeriodicLooper;

  bool canDoCalendarPaging = false;
  int weeksSinceStart = 1;
  int currentWeekOffset = 1;
  int? _pendingDayTabIndex;
  late TabController calendarTabController;
  int currentView = 0;
  String calendarGreetText = "";

  int totalCredits = 0;
  int totalMoney = 0;
  double totalAvg = 0;
  double totalAvg30 = 0;

  int currentSemester = -1;
  int countActivePeriods = 0;
  int countFuturePeriods = 0;
  int countExpiredPeriods = 0;

  int unreadMailCount = 0;
  int totalMailCount = 0;
  int allLoadedMailCount = 0;
  bool hasMoreMails = true;
  bool isLoadingMarkbook = true;
  Set<String> _mutedMailIds = <String>{};
  Future<void>? _fetchMailsInFlight;
  api.CreditProgressModel? creditProgress;
  final List<ScrollController> _dayScrollControllers = List.generate(7, (_) => ScrollController());

  double bottomNavSwitchValue = 0.0;
  bool bottomNavCanNavigate = true;
  static const int maxBottomNavWidgets = 5;

  double calendarWeekSwitchValue = 0.0;
  bool calendarWeekCanNavigate = true;
  bool isCalendarOffline = false;

  @override
  void initState() {
    super.initState();

    FlutterNativeSplash.remove();
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarIconBrightness: AppColors.isDarktheme() ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: AppColors.getTheme().rootBackground, // navigation bar color
      statusBarColor: AppColors.getTheme().rootBackground, // status bar color
    ));

    api.Generic.setupDaylightSavingsTime();

    if(storage.DataCache.getHasICSFile() ?? false){
      ICSCalendar.initialize().then((_) {
        if (mounted) {
          reloadCustomScheduleAndWidgets();
        }
      });
    }

    Future.microtask(() async {
      await ToOfficeService.initialize();
      await ToOfficeService.checkAndResolveFacultyAsync();
      await storage.DataCache.checkAndRefreshNetwork();
      if (storage.DataCache.isAutoNetworkAllowed()) {
        ToOfficeService.fetchAndRefreshSchedule();
        unawaited(api.MailRequest.bypassRequiredToReadMessages());
      }
    });

    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((_) async {
      await storage.DataCache.checkAndRefreshNetwork();
      final hasConn = storage.DataCache.getHasNetwork();
      if (mounted) {
        setState(() {
          isCalendarOffline = !hasConn;
        });
        if (storage.DataCache.isAutoNetworkAllowed()) {
          Future.microtask(() => onCalendarRefresh(false));
        }
      }
    });

    Future.delayed(const Duration(seconds: 4), () async {
      await LanguageManager.suggestLang(context, null, null);
    });
    Future.delayed(const Duration(seconds: 1), () async {
      await LanguageManager.refreshAllDownloadedLangs();
    });

    if(Platform.isAndroid){
      Future.delayed(Duration.zero, () async {
        try {
          tz.initializeTimeZones();
          final timeZoneInfo = await FlutterTimezone.getLocalTimezone();
          final String timeZone = timeZoneInfo.identifier;
          tz.setLocalLocation(tz.getLocation(timeZone));
        } catch (_) {
          try {
            tz.setLocalLocation(tz.getLocation('Europe/Budapest'));
          } catch (_) {
            tz.setLocalLocation(tz.UTC);
          }
        }
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        AppUpdater.initialize().then((_) {
          AppUpdater.checkSilentUpdate();
        });
      });
    }

    if(Platform.isAndroid && storage.DataCache.getIsInstalledFromGPlay() != 0){
      Future.delayed(const Duration(seconds: 4), ()async{
        final cacheTime = await storage.getInt('UpdateCacheTime') ?? -1;
        if(cacheTime <= 0){ // fresh app version
          storage.saveInt('UpdateCacheTime', DateTime.now().millisecondsSinceEpoch);
          return;
        }

        final conn = await Connectivity().checkConnectivity();
        final isOffline = conn.contains(ConnectivityResult.none) || !conn.any((c) => c != ConnectivityResult.none);
        final isCached = (DateTime.now().millisecondsSinceEpoch - cacheTime) < const Duration(hours: 24).inMilliseconds;
        if (isCached || isOffline) return;

        final appupdateInfo = await InAppUpdate.checkForUpdate();
        storage.saveInt('UpdateCacheTime', DateTime.now().millisecondsSinceEpoch); // save last checked update time
        if(appupdateInfo.updateAvailability == UpdateAvailability.updateAvailable){ // has new version
          AppHaptics.attentionImpact();
          await InAppUpdate.startFlexibleUpdate().then((value) async { // install update
            await InAppUpdate.completeFlexibleUpdate();
          });
        }
      });
    }

    bottomnavScrollCntroller = LinkedScrollControllerGroup();
    bottomnavController = bottomnavScrollCntroller.addAndGet();

    final userWeekOffserValue = storage.DataCache.getUserWeekOffset()!;
    settingsUserWeekOffset = TextEditingController(text: (userWeekOffserValue == 0 ? '' : userWeekOffserValue.toString()));
    prevSettingsUserWeekOffset = settingsUserWeekOffset.text;
    settingsUserWeekOffsetPrev = storage.DataCache.getUserWeekOffset()!;
    settingsUserWeekOffset.addListener(() {
      if(settingsUserWeekOffset.text != prevSettingsUserWeekOffset){
        _instance!.changedSettingsUserWeekOffset = true;
        _instance!.settingsUserWeekOffsetSetup();
      }
    });

    blurController = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 350),
    );
    blurAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: blurController, curve: Curves.linear),
    );

    _confettiController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    );
    _confettiAnimation = Tween<double>(begin: -0.2, end: 1.0).animate(
      CurvedAnimation(parent: _confettiController, curve: Curves.linear)
    );

    currentMailPageController = ScrollController();
    currentMailPageController.addListener(() {
      if (currentMailPageController.position.pixels >= currentMailPageController.position.maxScrollExtent - 250 &&
          !currentMailLoadingDebounce &&
          hasMoreMails &&
          (storage.DataCache.getHasNetwork() || mailEntries.isNotEmpty)) {
        _loadMoreMails();
      }
    });

    AppNotifications.initialize();
    BackgroundService.registerPeriodicCheck();
    WidgetsBinding.instance.addObserver(this);

    // Kezdőképernyő widget deep-link figyelő: koppintáskor a megfelelő fülre navigál
    WidgetDataService.initDeepLinking((tab) {
      if (!mounted) return;
      switch (tab.toLowerCase()) {
        case 'timetable':
        case 'calendar':
          switchView(0);
          break;
        case 'markbook':
        case 'credits':
          switchView(1);
          break;
        case 'payments':
        case 'finances':
          switchView(2);
          break;
        case 'periods':
          switchView(3);
          break;
        case 'messages':
        case 'mails':
          switchView(4);
          break;
        case 'tasks':
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const QuestionnairesPage()),
          );
          break;
      }
    });

    // Óra-reaktivitás: 30 másodpercenként újraszámolja a zajló órát és frissíti a visszaszámlálókat
    _calendarTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) {
        _setupCalendar(false);
        setState(() {});
      }
    });

    _mailCheckTimer = Timer.periodic(const Duration(minutes: 5), (_) async {
      await storage.DataCache.checkAndRefreshNetwork();
      if (mounted &&
          storage.DataCache.isAutoNetworkAllowed() &&
          (storage.DataCache.getNeedMessageNotifications() ?? true)) {
        await fetchMails(force: true);
        if (mounted) setupMails();
        await WidgetDataService.updateAllWidgets(
          calendarEntries: calendarEntries,
          periods: periodEntries,
          markbook: markbookEntries,
        );
      }
    });
    Future.delayed(Duration.zero, ()async{
      if(((await storage.getInt('NextFirstWeekCacheTime')) ?? 0) < DateTime.now().millisecondsSinceEpoch){
        storage.DataCache.setHasCachedFirstWeekEpoch(0);
        storage.saveInt('NextFirstWeekCacheTime', DateTime.now().add(Duration(days: 1)).millisecondsSinceEpoch);
      }
      if(storage.DataCache.getHasCachedFirstWeekEpoch()!){
        return;
      }
      final firstWeekOfSemester = await api.InstitutesRequest.getFirstStudyweek();
      storage.DataCache.setHasCachedFirstWeekEpoch(1);
      await storage.DataCache.setFirstWeekEpoch(firstWeekOfSemester);
    }).whenComplete((){
      Future.delayed(const Duration(seconds: 1), (){
        setState(() {weeksSinceStart = calcPassedWeeks();});
      });
    });

    Future.delayed(Duration.zero,() async{
      await AppNotifications.cancelScheduledNotifs();
    }).whenComplete((){
      Future.microtask(() async {
        await _performStartupPrefetch();
      });
    });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted) {
        await AppUpdater.showPostUpdateChangelogIfNeeded(context);
        if (mounted) {
          await AppTutorialModal.checkAndShow(context);
        }
      }
    });

    setupCalendarGreetText();
    final currWkday = DateTime.now().weekday;
    int todayIndex = currWkday - 1;
    if (todayIndex < 0 || todayIndex > 6) todayIndex = 0;
    _pendingDayTabIndex = todayIndex;
    setupCalendarController(true, true);

    // Instant paint (~0.05s) from permanent cache on launch
    _loadPermanentCalendarEntries(currentWeekOffset).then((hasCached) {
      if (hasCached && mounted) {
        setState(() {
          isCalendarOffline = !storage.DataCache.getHasNetwork();
          _setupCalendar(true);
          canDoCalendarPaging = true;
          setupCalendarController(false, false);
        });
      } else if (!hasCached && mounted) {
        // Friss bejelentkezés vagy üres gyorsítótár esetén azonnal elindítjuk a naptár lekérését
        onCalendarRefresh(false);
      }
    });

    AppColors.clearThemeChangeCallbacks();
    AppColors.subThemeChangeCallback((){
      if(!mounted){
        return;
      }
      setState(() {
        setupCalendar(currentWeekOffset == 1);
        setupMarkbook();
        setupPayments();
        setupPeriods();
        setupMails();
      });
    });
  }

  void userUnavailableAccountLogout(){
    Future.delayed(Duration.zero, ()async{
      await BackgroundService.cancelPeriodicCheck();
      ToOfficeService.reset();
      api.APISession.logout();
      await storage.DataCache.dataWipe();
      await WidgetDataService.clearAllWidgets();
      await AppNotifications.cancelScheduledNotifs();
      await LocalFileActions.clearTempFiles();
    }).whenComplete((){
      Navigator.popUntil(context, (route) => route.willHandlePopInternally);
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const root_page.Splitter()),
      );
    });
  }

  bool changedSettingsUserWeekOffset = false;

  void settingsUserWeekOffsetSetup(){
    if(settingsUserWeekOffset.text == '-'){
      return;
    }
    var newVal = int.tryParse(settingsUserWeekOffset.text);
    var correctedVal = 0;
    if(newVal == null || newVal == 0){
      settingsUserWeekOffset.text = '';
      prevSettingsUserWeekOffset = settingsUserWeekOffset.text;
      Future.delayed(Duration.zero, ()async{
        await storage.DataCache.setUserWeekOffset(correctedVal);
      });
      return;
    }
    correctedVal = clampDouble(newVal.toDouble(), -calcPassedWeekOffsetless().toDouble(), 51 - calcPassedWeekOffsetless().toDouble()).toInt();
    settingsUserWeekOffset.text = correctedVal.toString();
    settingsUserWeekOffset.text = correctedVal.toString();
    prevSettingsUserWeekOffset = settingsUserWeekOffset.text;
    Future.delayed(Duration.zero, ()async{
      await storage.DataCache.setUserWeekOffset(correctedVal);
    });
  }

  static void settingsUserWeekOffsetAdd(int val){
    _instance!.changedSettingsUserWeekOffset = true;
    final oldVal = storage.DataCache.getUserWeekOffset()!;
    var correctedVal = oldVal + val;
    correctedVal = clampDouble(correctedVal.toDouble(), -_instance!.calcPassedWeekOffsetless().toDouble(), 51 - _instance!.calcPassedWeekOffsetless().toDouble()).toInt();
    _instance!.settingsUserWeekOffset.text = correctedVal.toString();
    _instance!.prevSettingsUserWeekOffset = _instance!.settingsUserWeekOffset.text;
    Future.delayed(Duration.zero, ()async{
      await storage.DataCache.setUserWeekOffset(correctedVal);
    });
  }

  static void settingsUserWeekOffsetChangeDetect(){
    _instance?._settingsUserWeekOffsetChangeDetect();
  }

  static void onSemesterChanged(){
    _instance?._onSemesterChanged();
  }

  static void refreshCalendarView(){
    _instance?.setState(() {
      _instance?.setupCalendar(false);
    });
  }

  void _onSemesterChanged(){
    Future.delayed(Duration.zero, () async {
      await storage.DataCache.checkAndRefreshNetwork();
      await storage.DataCache.setHasCachedMarkbook(0);
      await storage.DataCache.setHasCachedPeriods(0);
      await storage.DataCache.setHasCachedCalendar(0);
      await storage.DataCache.setHasCachedFirstWeekEpoch(0);

      if (storage.DataCache.getHasNetwork()) {
        final firstWeekOfSemester = await api.InstitutesRequest.getFirstStudyweek();
        if (firstWeekOfSemester != null) {
          await storage.DataCache.setFirstWeekEpoch(firstWeekOfSemester);
          storage.DataCache.setHasCachedFirstWeekEpoch(1);
        }
      }

      if (mounted) {
        setState(() {
          weeksSinceStart = calcPassedWeeks();
        });
      }

      await Future.wait([
        onMarkbookRefresh(),
        onPeriodsRefresh(),
        onCalendarRefresh(false, manual: true),
      ]);
    });
  }

  void _settingsUserWeekOffsetChangeDetect(){
    final currentOffset = storage.DataCache.getUserWeekOffset()!;
    if(settingsUserWeekOffsetPrev != currentOffset){
      settingsUserWeekOffsetPrev = currentOffset;
      Future.delayed(Duration.zero,() async{
        await storage.DataCache.setHasCachedCalendar(0);
        await AppNotifications.cancelScheduledNotifs();
      }).whenComplete(()async{
        await onCalendarRefresh(false);
      });
    }
  }

  void setupCalendarGreetText(){
    final currentTimeHour = DateTime.now().hour;
    if(currentTimeHour > 1 && currentTimeHour <= 6){
      setState(() {
        calendarGreetText = AppStrings.getLanguagePack().topheader_calendar_greetMessage_1to6;
      });
    }
    else if(currentTimeHour > 6 && currentTimeHour <= 9){
      setState(() {
        calendarGreetText = AppStrings.getLanguagePack().topheader_calendar_greetMessage_6to9;
      });
    }
    else if(currentTimeHour > 9 && currentTimeHour <= 13){
      setState(() {
        calendarGreetText = AppStrings.getLanguagePack().topheader_calendar_greetMessage_9to13;
      });
    }
    else if(currentTimeHour > 13 && currentTimeHour <= 17){
      setState(() {
        calendarGreetText = AppStrings.getLanguagePack().topheader_calendar_greetMessage_13to17;
      });
    }
    else if(currentTimeHour > 17 && currentTimeHour <= 21){
      setState(() {
        calendarGreetText = AppStrings.getLanguagePack().topheader_calendar_greetMessage_17to21;
      });
    }
    else if(currentTimeHour > 21 || currentTimeHour <= 1){
      setState(() {
        calendarGreetText = AppStrings.getLanguagePack().topheader_calendar_greetMessage_21to1;
      });
    }
  }

  void clearCalendar(){
    setState(() {
      weeksSinceStart = calcPassedWeeks();
      calendarEntries.clear();
      mondayCalendar.clear();
      tuesdayCalendar.clear();
      wednessdayCalendar.clear();
      thursdayCalendar.clear();
      fridayCalendar.clear();
      saturdayCalendar.clear();
      sundayCalendar.clear();
    });
  }

  void clearMarkbook(){
    setState(() {
      creditProgress = null;
      markbookEntries.clear();
      markbookList.clear();
    });
  }

  void clearPayments(){
    setState(() {
      paymentsEntries.clear();
      paymentsList.clear();
    });
  }
  void clearPeriods(){
    setState(() {
      periodEntries.clear();
      periodList.clear();
      currentSemester = -1;
      countActivePeriods = 0;
      countExpiredPeriods = 0;
      countFuturePeriods = 0;
    });
  }

  void clearMails(){
    setState(() {
      hasMoreMails = true;
      mailEntries.clear();
      mailList.clear();
      currentMailPage = 1;
      currentMailLoadingDebounce = false;
      unreadMailCount = 0;
      totalMailCount = 0;
      allLoadedMailCount = 0;
    });
  }

  void setupCalendar(bool thisweekCalendar){
    setState(() {
      _setupCalendar(thisweekCalendar);
      canDoCalendarPaging = true;
      setupCalendarController(false, false);
    });
    WidgetDataService.updateAllWidgets(calendarEntries: calendarEntries);
  }
  void setupMarkbook(){
    setState(() {
      _setupMarkbook();
    });
    WidgetDataService.updateAllWidgets(markbook: markbookEntries);
  }

  void setupPayments(){
    setState(() {
      _setupPayments();
    });
    WidgetDataService.updateAllWidgets();
  }

  void setupPeriods(){
    setState(() {
      _setupPeriods();
    });
    WidgetDataService.updateAllWidgets(periods: periodEntries);
  }

  void setupMails({bool clear = false}){
    setState(() {
      _setupMails(clearLoader: clear);
    });
    WidgetDataService.updateAllWidgets();
  }

  static void setupExamNotifications(){
    Future.delayed(Duration.zero, ()async{
      await _instance!._setupExamNotifications(_instance!._examNotificationList);
    });
  }

  static void cancelExamNotifications(){
    Future.delayed(Duration.zero, ()async{
      await _instance!._cancelExamNotifications();
    });
  }

  final _examNotificationList = <api.CalendarEntry>[];
  
  Future<void> _skimForExams()async{
    _examNotificationList.clear();
    for(int i = 0; i < 3; i++){
      final result = await fetchCalendarToList(i);
      _examNotificationList.addAll(result);
    }

    _setupExamNotifications(_examNotificationList);
  }
  
  Future<void> _setupExamNotifications(List<api.CalendarEntry> items)async{
    await _cancelExamNotifications();
    if(_examNotificationList.isEmpty){
      return;
    }
    final now = DateTime.now();
    for(var item in items){ // add notifiers for exams
      if(!item.isExam || now.millisecondsSinceEpoch > item.startEpoch){
        continue;
      }
      await _setupNotificationsForSkimmedExams(item, now);
    }
  }

  Future<void> _setupNotificationsForSkimmedExams(api.CalendarEntry item, DateTime now)async{
    final daysTillExam = (Duration(milliseconds: item.startEpoch) - Duration(milliseconds: now.millisecondsSinceEpoch)).inDays;
    for(int i = 1; i <= daysTillExam + 1; i++){
      if(i == 1){
        await AppNotifications.scheduleNotification('Vizsga emlékeztető!', '"${item.title}" tárgyból vizsgád lesz MA!', DateTime(now.year, now.month, now.day + daysTillExam - i + 2, 06, 00), 0);
        continue;
      }
      else if(i == 2){
        await AppNotifications.scheduleNotification('Vizsga emlékeztető!', '"${item.title}" tárgyból vizsgád lesz HOLNAP!', DateTime(now.year, now.month, now.day + daysTillExam - i + 2, 09, 00), 0);
        continue;
      }
      await AppNotifications.scheduleNotification('Vizsga emlékeztető!', '"${item.title}" tárgyból vizsgád lesz $i nap múlva!', DateTime(now.year, now.month, now.day + daysTillExam - i + 2, 09, 00), 0);
    }
  }

  Future<void> _cancelExamNotifications()async{
    await AppNotifications.cancelScheduledNotifsId(0);
  }

  static void setupClassesNotifications(){
    Future.delayed(Duration.zero, ()async{
      await _instance!._setupClassesNotifications(_instance!._classesNotificationList);
    });
  }

  static void cancelClassesNotifications(){
    Future.delayed(Duration.zero, ()async{
      await _instance!._cancelClassesNotifications();
    });
  }

  final List<api.CalendarEntry> _classesNotificationList = <api.CalendarEntry>[].toList();

  Future<void> _setupClassesNotifications(List<api.CalendarEntry> items)async{
    await _cancelClassesNotifications();
    if(!storage.DataCache.getNeedClassNotifications()!){
      return;
    }
    for(var item in items){
      // set up notifications for today
      final now = DateTime.now();
      if(now.millisecondsSinceEpoch < item.startEpoch && !item.isExam){ // did not pass them in time

        String finalRoom = item.location;
        if (item.classInstanceId != null && item.classInstanceId!.isNotEmpty) {
          String? cachedRoom = await storage.getString('room_${item.classInstanceId}');
          if (cachedRoom != null && cachedRoom.isNotEmpty && cachedRoom != "Nincs terem") {
            finalRoom = cachedRoom;
          }
        }
        // -------------------------------------------------------------------------------

        await AppNotifications.scheduleNotification('Óra', '"${item.title}" órád lesz itt: "$finalRoom" 10 perc múlva!', DateTime.fromMillisecondsSinceEpoch((Duration(milliseconds: item.startEpoch) - const Duration(minutes: 10)).inMilliseconds), 1);
        await AppNotifications.scheduleNotification('Óra', '"${item.title}" órád lesz itt: "$finalRoom" 5 perc múlva!', DateTime.fromMillisecondsSinceEpoch((Duration(milliseconds: item.startEpoch) - const Duration(minutes: 5)).inMilliseconds), 1);
        await AppNotifications.scheduleNotification('Óra', '"${item.title}" órád van itt: "$finalRoom"!', DateTime.fromMillisecondsSinceEpoch(item.startEpoch), 1);
      }
    }
  }
  
  Future<void> _cancelClassesNotifications()async{
    await AppNotifications.cancelScheduledNotifsId(1);
  }

  static void setupPaymentsNotifications(){
    Future.delayed(Duration.zero, ()async{
      await _instance!._setupPaymentsNotification(_instance!._paymentsNotificationList);
    });
  }

  static void cancelPaymentsNotifications(){
    Future.delayed(Duration.zero, ()async{
      await _instance!._cancelPaymentsNotifications();
    });
  }

  final List<api.CashinEntry> _paymentsNotificationList = <api.CashinEntry>[].toList();

  Future<void> _setupPaymentsNotification(List<api.CashinEntry> items)async{
    await _cancelPaymentsNotifications();
    if(!storage.DataCache.getNeedPaymentsNotifications()! || _paymentsNotificationList.isEmpty){
      return;
    }
    final now = DateTime.now();
    for(var item in items){
      if(item.dueDateMs == 0){
        for(int i = 0; i <= 31; i++){
          await AppNotifications.scheduleNotification('Befizetés', '${item.ammount}Ft-al lógsz. Fizesd be! (Nincs határidő)', DateTime(now.year, now.month, now.day + i, 11, 00),2 );
        }
        continue;
      }
      final daysRemaining = (Duration(milliseconds: item.dueDateMs) - Duration(milliseconds: now.millisecondsSinceEpoch)).inDays;
      final time = DateTime.fromMillisecondsSinceEpoch(item.dueDateMs);
      for(int i = 0; i <= daysRemaining; i++){
        await AppNotifications.scheduleNotification('Befizetés', '${item.ammount}Ft-al lógsz. Fizesd be: ${daysRemaining > 61 ? "(${time.year})" : ""} ${api.Generic.monthToText(time.month)}. ${time.day}.-ig!', DateTime(now.year, now.month, now.day + i, 11, 00), 2);
      }
    }
  }

  Future<void> _cancelPaymentsNotifications()async{
    await AppNotifications.cancelScheduledNotifsId(2);
  }
  
  static void setupPeriodsNotifications(){
    Future.delayed(Duration.zero, ()async{
      await _instance!._setupPeriodsNotification(_instance!._periodsNotificationList);
    });
  }

  static void cancelPeriodsNotifications(){
    Future.delayed(Duration.zero, ()async{
      await _instance!._cancelPeriodsNotifications();
    });
  }

  final List<api.PeriodEntry> _periodsNotificationList = <api.PeriodEntry>[].toList();
  
  Future<void> _setupPeriodsNotification(List<api.PeriodEntry> items)async{
    await _cancelPeriodsNotifications();
    if(!storage.DataCache.getNeedPeriodsNotifications()! || _periodsNotificationList.isEmpty){
      return;
    }

    final now = DateTime.now();
    for(var item in items){
      final startTime = DateTime.fromMillisecondsSinceEpoch(item.startEpoch);
      final endTime = DateTime.fromMillisecondsSinceEpoch(item.endEpoch);
      final periodTitle = api.Generic.capitalizePeriodText(item.name);

      // Kezdeti értesítések (1 nappal előtte és az adott nap reggelén)
      final startDayBefore = DateTime(startTime.year, startTime.month, startTime.day - 1, 11, 00);
      if (startDayBefore.isAfter(now)) {
        await AppNotifications.scheduleNotification('Időszak', '"$periodTitle" időszak lesz HOLNAP!', startDayBefore, 3);
      }
      final startDay = DateTime(startTime.year, startTime.month, startTime.day, 06, 00);
      if (startDay.isAfter(now)) {
        await AppNotifications.scheduleNotification('Időszak', '"$periodTitle" időszak van MA!', startDay, 3);
      }

      // Lejárati értesítések (1 nappal előtte és a lejárat napján reggel)
      final endDayBefore = DateTime(endTime.year, endTime.month, endTime.day - 1, 11, 00);
      if (endDayBefore.isAfter(now)) {
        await AppNotifications.scheduleNotification('Időszak lejárata', '"$periodTitle" időszak HOLNAP véget ér! Ne maradj le!', endDayBefore, 3);
      }
      final endDay = DateTime(endTime.year, endTime.month, endTime.day, 06, 00);
      if (endDay.isAfter(now)) {
        await AppNotifications.scheduleNotification('Időszak lejárata', '"$periodTitle" időszak MA lezárul! Utolsó esély!', endDay, 3);
      }
    }
  }

  Future<void> _cancelPeriodsNotifications()async{
    await AppNotifications.cancelScheduledNotifsId(3);
  }

  void _setupCalendar(bool thisweekCalendar){
    mondayCalendar.clear();
    tuesdayCalendar.clear();
    wednessdayCalendar.clear();
    thursdayCalendar.clear();
    fridayCalendar.clear();
    saturdayCalendar.clear();
    sundayCalendar.clear();

    if (thisweekCalendar) {
      _classesNotificationList.clear();
    }

    // Sort entries chronologically
    calendarEntries.sort((a, b) => a.startEpoch.compareTo(b.startEpoch));

    // Pre-calculate embedded entries for overlapping classes
    final Map<int, List<api.CalendarEntry>> entriesByWeekday = {};
    for (var item in calendarEntries) {
      final wkday = DateTime.fromMillisecondsSinceEpoch(item.startEpoch).weekday;
      entriesByWeekday.putIfAbsent(wkday, () => []).add(item);
    }

    final Set<api.CalendarEntry> embeddedSet = {};
    final Map<api.CalendarEntry, List<api.CalendarEntry>> parentEmbeddedMap = {};
    final Map<api.CalendarEntry, int> effectiveEndEpochMap = {};

    for (int d = 1; d <= 7; d++) {
      final dayList = entriesByWeekday[d] ?? [];
      if (dayList.isEmpty) continue;

      // Sort candidate parents by duration descending to give preference to longer blocks (e.g. 8-hour blocks)
      final candidates = List<api.CalendarEntry>.from(dayList)
        ..sort((a, b) => (b.endEpoch - b.startEpoch).compareTo(a.endEpoch - a.startEpoch));

      for (var p in candidates) {
        if (embeddedSet.contains(p)) continue;
        final pDur = p.endEpoch - p.startEpoch;
        int maxEnd = p.endEpoch;

        for (var c in dayList) {
          if (identical(p, c) || embeddedSet.contains(c)) continue;
          final cDur = c.endEpoch - c.startEpoch;

          // Check overlap: c starts before p ends and ends after p starts
          final overlaps = (c.startEpoch < p.endEpoch && c.endEpoch > p.startEpoch);
          if (overlaps) {
            // p embeds c if p is longer or equal duration
            if (pDur > cDur || (pDur == cDur && p.startEpoch <= c.startEpoch)) {
              parentEmbeddedMap.putIfAbsent(p, () => []).add(c);
              embeddedSet.add(c);
              if (c.endEpoch > maxEnd) {
                maxEnd = c.endEpoch;
              }
            }
          }
        }

        if (parentEmbeddedMap.containsKey(p)) {
          parentEmbeddedMap[p]!.sort((a, b) => a.startEpoch.compareTo(b.startEpoch));
        }
        effectiveEndEpochMap[p] = maxEnd;
      }
    }

    int idx = 1;
    int prev = 0;
    api.CalendarEntry? prevEntry;
    final currWeekday = DateTime.now().weekday;
    final now = DateTime.now();
    final Map<int, api.CalendarEntry> prevClassPerWkday = {};
    final Map<int, int> prevEffectiveEndPerWkday = {};
    final Set<String> shownToSlotsKey = {};

    for(var item in calendarEntries){
      final wkday = DateTime.fromMillisecondsSinceEpoch(item.startEpoch).weekday;

      if(thisweekCalendar && currWeekday == wkday && !item.isExam){
        _classesNotificationList.add(item);
      }

      // If this item is embedded inside another card, skip top-level rendering
      if (embeddedSet.contains(item)) {
        continue;
      }

      if(prev != wkday){
        idx = 1;
        prev = wkday;
        prevEntry = item;
      } else if (prevEntry != null && item.startEpoch == prevEntry.startEpoch) {
        // Same timeslot
      } else {
        idx++;
      }
      prevEntry = item;

      // Szünet detektálása az azonos napon lévő egymást követő órák között
      final prevClass = prevClassPerWkday[wkday];
      final prevEnd = prevEffectiveEndPerWkday[wkday];
      if (prevClass != null && prevEnd != null && !prevClass.isExam && !item.isExam) {
        final breakStart = prevEnd;
        final breakEnd = item.startEpoch;
        final breakMs = breakEnd - breakStart;
        if (breakMs >= 5 * 60 * 1000 && breakMs < 24 * 3600 * 1000) { // legalább 5 perces és maximum 24 órás szünet
          final isCurrentBreak = now.millisecondsSinceEpoch >= breakStart &&
              now.millisecondsSinceEpoch < breakEnd &&
              wkday == currWeekday &&
              currentWeekOffset == 1;

          ToOfficeSlot? breakMatchedToSlot;
          if (storage.DataCache.getShowToOfficeSchedule()) {
            final toSlots = ToOfficeService.getSlotsForDay(wkday);
            final bStartDate = DateTime.fromMillisecondsSinceEpoch(breakStart);
            final bEndDate = DateTime.fromMillisecondsSinceEpoch(breakEnd);
            final bStartMin = bStartDate.hour * 60 + bStartDate.minute;
            final bEndMin = bEndDate.hour * 60 + bEndDate.minute;

            for (var slot in toSlots) {
              final sStartMin = slot.startHour * 60 + slot.startMinute;
              final sEndMin = slot.endHour * 60 + slot.endMinute;
              final slotKey = '$wkday-${slot.startHour}:${slot.startMinute}';
              if (bStartMin < sEndMin && bEndMin > sStartMin && !shownToSlotsKey.contains(slotKey)) {
                breakMatchedToSlot = slot;
                shownToSlotsKey.add(slotKey);
                break;
              }
            }
          }

          final breakWidget = t_table.BreakElementWidget(
            startEpoch: breakStart,
            endEpoch: breakEnd,
            isCurrent: isCurrentBreak,
            nextClassTitle: item.title,
            toOfficeSlot: breakMatchedToSlot,
          );

          switch(wkday){
            case 1: mondayCalendar.add(breakWidget); break;
            case 2: tuesdayCalendar.add(breakWidget); break;
            case 3: wednessdayCalendar.add(breakWidget); break;
            case 4: thursdayCalendar.add(breakWidget); break;
            case 5: fridayCalendar.add(breakWidget); break;
            case 6: saturdayCalendar.add(breakWidget); break;
            case 7: sundayCalendar.add(breakWidget); break;
          }
        }
      }

      final prevEndForOverlap = prevEffectiveEndPerWkday[wkday];
      final bool isOverlapping = (parentEmbeddedMap[item]?.isNotEmpty ?? false) ||
          (prevEndForOverlap != null && (item.startEpoch < prevEndForOverlap));

      prevClassPerWkday[wkday] = item;
      prevEffectiveEndPerWkday[wkday] = effectiveEndEpochMap[item] ?? item.endEpoch;

      final itemEffectiveEnd = effectiveEndEpochMap[item] ?? item.endEpoch;
      final isCurrent = !item.isExam &&
          now.millisecondsSinceEpoch >= item.startEpoch &&
          now.millisecondsSinceEpoch <= itemEffectiveEnd &&
          wkday == currWeekday &&
          currentWeekOffset == 1;

      final embeddedForThisItem = parentEmbeddedMap[item];

      Widget classWidget;
      if (storage.DataCache.getShowToOfficeSchedule()) {
        final toSlots = ToOfficeService.getSlotsForDay(wkday);
        final classStartDate = DateTime.fromMillisecondsSinceEpoch(item.startEpoch);
        final classEndDate = DateTime.fromMillisecondsSinceEpoch(itemEffectiveEnd);
        final cStartMin = classStartDate.hour * 60 + classStartDate.minute;
        final cEndMin = classEndDate.hour * 60 + classEndDate.minute;

        ToOfficeSlot? matchedSlot;
        for (var slot in toSlots) {
          final sStartMin = slot.startHour * 60 + slot.startMinute;
          final sEndMin = slot.endHour * 60 + slot.endMinute;
          final slotKey = '$wkday-${slot.startHour}:${slot.startMinute}';
          if (cStartMin < sEndMin && cEndMin > sStartMin && !shownToSlotsKey.contains(slotKey)) {
            matchedSlot = slot;
            shownToSlotsKey.add(slotKey);
            break;
          }
        }

        if (matchedSlot != null) {
          final isSlotCurrent = wkday == currWeekday && currentWeekOffset == 1 && ToOfficeService.isCurrentlyOpen();
          classWidget = Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: t_table.TimetableElementWidget(
                      entry: item,
                      position: idx,
                      isCurrent: isCurrent,
                      fullWidthMargin: false,
                      isOverlapping: isOverlapping,
                      embeddedEntries: embeddedForThisItem,
                      hasToOfficeOverlay: true,
                    ),
                  ),
                  const SizedBox(width: 6),
                  ToOfficeOverlayWidget(
                    slot: matchedSlot,
                    isCurrent: isSlotCurrent,
                  ),
                ],
              ),
            ),
          );
        } else {
          classWidget = t_table.TimetableElementWidget(
            entry: item,
            position: idx,
            isCurrent: isCurrent,
            isOverlapping: isOverlapping,
            embeddedEntries: embeddedForThisItem,
          );
        }
      } else {
        classWidget = t_table.TimetableElementWidget(
          entry: item,
          position: idx,
          isCurrent: isCurrent,
          isOverlapping: isOverlapping,
          embeddedEntries: embeddedForThisItem,
        );
      }

      switch(wkday){
        case 1:
          mondayCalendar.add(classWidget);
          break;
        case 2:
          tuesdayCalendar.add(classWidget);
          break;
        case 3:
          wednessdayCalendar.add(classWidget);
          break;
        case 4:
          thursdayCalendar.add(classWidget);
          break;
        case 5:
          fridayCalendar.add(classWidget);
          break;
        case 6:
          saturdayCalendar.add(classWidget);
          break;
        case 7:
          sundayCalendar.add(classWidget);
          break;
      }
    }

    if (storage.DataCache.getShowToOfficeSchedule()) {
      for (int d = 1; d <= 7; d++) {
        final daySlots = ToOfficeService.getSlotsForDay(d);
        for (var slot in daySlots) {
          final slotKey = '$d-${slot.startHour}:${slot.startMinute}';
          if (!shownToSlotsKey.contains(slotKey)) {
            final banner = ToOfficeStandaloneBanner(
              slot: slot,
              isCurrent: d == currWeekday && currentWeekOffset == 1 && ToOfficeService.isCurrentlyOpen(),
            );
            switch (d) {
              case 1: mondayCalendar.insert(0, banner); break;
              case 2: tuesdayCalendar.insert(0, banner); break;
              case 3: wednessdayCalendar.add(banner); break;
              case 4: thursdayCalendar.insert(0, banner); break;
              case 5: fridayCalendar.insert(0, banner); break;
              case 6: saturdayCalendar.insert(0, banner); break;
              case 7: sundayCalendar.insert(0, banner); break;
            }
          }
        }
      }
    }

    final dayLists = [
      mondayCalendar,
      tuesdayCalendar,
      wednessdayCalendar,
      thursdayCalendar,
      fridayCalendar,
      saturdayCalendar,
      sundayCalendar,
    ];

    if (storage.DataCache.getShowPeriodsInCalendar()) {
      final nowEpoch = DateTime.now().millisecondsSinceEpoch;
      final activePeriods = periodEntries.where((p) => nowEpoch >= p.startEpoch && nowEpoch <= p.endEpoch).toList();
      if (activePeriods.isNotEmpty) {
        final periodNames = activePeriods.map((p) => api.Generic.capitalizePeriodText(p.name)).join(' • ');
        final periodBadge = Container(
          margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.getTheme().primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.getTheme().primary.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.timer_rounded, size: 15, color: AppColors.getTheme().primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  periodNames,
                  style: TextStyle(
                    color: AppColors.getTheme().primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 11.5,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
        for (var list in dayLists) {
          if (list.isNotEmpty) {
            list.insert(0, periodBadge);
          }
        }
      }
    }

    int targetIndex = calendarTabController.index;
    if (_pendingDayTabIndex != null) {
      targetIndex = _pendingDayTabIndex!;
      _pendingDayTabIndex = null;
    }
    if (targetIndex < 0) targetIndex = 0;
    if (targetIndex >= calendarTabs.length && calendarTabs.isNotEmpty) {
      targetIndex = calendarTabs.length - 1;
    }

    if (calendarTabs.isNotEmpty && targetIndex < calendarTabController.length) {
      calendarTabController.index = targetIndex;
    }
  }

  List<Widget> calendarTabs = <Widget>[].toList();
  List<Widget> calendarTabViews = <Widget>[].toList();

  void setupCalendarController(bool replaceController, bool isLoading){
    calendarTabs = <Widget>[].toList();
    calendarTabViews = <Widget>[].toList();
    getCalendarTabViews(context, isLoading);
    if(replaceController) {
      int initialIdx = _pendingDayTabIndex ?? 0;
      _pendingDayTabIndex = null;
      if (initialIdx < 0 || (calendarTabs.isNotEmpty && initialIdx >= calendarTabs.length)) initialIdx = 0;
      calendarTabController = TabController(
        length: calendarTabs.length,
        vsync: this,
        initialIndex: initialIdx,
      );
      calendarTabController.addListener(() {
        if (!calendarTabController.indexIsChanging && mounted) {
          setState(() {});
        }
      });
    }
    setState(() {
      isLoadingCalendar = isLoading;
    });
  }

  void _fillOneCalendarElement(BuildContext context, List<Widget> w, String name, bool isLoading, int dayIndex){
    calendarTabs.add(Tab(
      height: 32,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(
          name,
          textAlign: TextAlign.center,
        ),
      ),
    ));

    // Valós idejű óra és görgetés: a mai napon automatikusan az aktuális vagy következő órára fókuszálunk
    final nowWk = DateTime.now().weekday;
    final isCurrentWeek = currentWeekOffset == 1;
    final isToday = (isCurrentWeek && nowWk == (dayIndex + 1));
    if (isToday && w.isNotEmpty) {
      int targetIndex = -1;
      final now = DateTime.now();
      for (int i = 0; i < w.length; i++) {
        final item = w[i];
        if (item is t_table.TimetableElementWidget) {
          if (item.isCurrent || item.endDateNormalized.isAfter(now)) {
            targetIndex = i;
            break;
          }
        }
      }
      if (targetIndex > 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_dayScrollControllers[dayIndex].hasClients) {
            final maxScroll = _dayScrollControllers[dayIndex].position.maxScrollExtent;
            final offset = (targetIndex * 115.0).clamp(0.0, maxScroll);
            _dayScrollControllers[dayIndex].animateTo(
              offset,
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
            );
          }
        });
      }
    }

    calendarTabViews.add(RefreshIndicator(
      onRefresh: () async {
        AppHaptics.lightImpact();
        await onCalendarRefresh(false, manual: true);
      },
      child: SingleChildScrollView(
        controller: _dayScrollControllers[dayIndex],
        physics: const AlwaysScrollableScrollPhysics(),
        scrollDirection: Axis.vertical,
        padding: const EdgeInsets.only(top: 4, bottom: 20),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          transitionBuilder: (Widget child, Animation<double> animation) {
            return FadeTransition(opacity: animation, child: child);
          },
          child: KeyedSubtree(
            key: ValueKey<String>('day_${name}_${weeksSinceStart}_${w.length}_$isLoading'),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: w.isNotEmpty ? w : isLoading ? <Widget>[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: AppColors.getTheme().primary,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  api.Generic.randomLoadingComment(storage.DataCache.getNeedFamilyFriendlyComments()!),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.getTheme().textColor.withValues(alpha: .3),
                    fontWeight: FontWeight.w400,
                    fontSize: 11,
                  ),
                ),
              ] : <Widget>[const t_table.FreedayElementWidget()],
            ),
          ),
        ),
      ),
    ));
  }

  void getCalendarTabViews(BuildContext context, bool isLoading){
    final nowWk = DateTime.now().weekday;
    final isCurrentWeek = currentWeekOffset == 1;
    String formatDayTab(int dayNum, String shortName) {
      if (isCurrentWeek && nowWk == dayNum) {
        return '$shortName (Ma)';
      }
      return shortName;
    }

    _fillOneCalendarElement(context, mondayCalendar, formatDayTab(1, 'H'), isLoading, 0);
    _fillOneCalendarElement(context, tuesdayCalendar, formatDayTab(2, 'K'), isLoading, 1);
    _fillOneCalendarElement(context, wednessdayCalendar, formatDayTab(3, 'Sze'), isLoading, 2);
    _fillOneCalendarElement(context, thursdayCalendar, formatDayTab(4, 'Cs'), isLoading, 3);
    _fillOneCalendarElement(context, fridayCalendar, formatDayTab(5, 'P'), isLoading, 4);
    _fillOneCalendarElement(context, saturdayCalendar, formatDayTab(6, 'Szo'), isLoading, 5);
    _fillOneCalendarElement(context, sundayCalendar, formatDayTab(7, 'V'), isLoading, 6);
  }

  void _mbookPopupResult(int result, int idx){
    final e = markbookList[idx] as mbook.MarkbookElementWidget;
    setState(() {
      markbookList[idx] = mbook.MarkbookElementWidget(
        name: e.name,
        credit: e.credit,
        completed: e.completed,
        grade: e.grade,
        isFailed: e.isFailed,
        onPopupResult: e.onPopupResult,
        listIndex: e.listIndex,
        ghostGrade: result == -1 ? -1 : result + 1,
        resultName: e.resultName,
        statusText: e.statusText,
      );
      _markbookCalcGhostAvg();
    });
  }
  
  void _setupMarkbook(){
    markbookList.clear();
    totalCredits = 0;
    totalAvg = 5;
    totalAvg30 = 5;
    if(markbookEntries.isEmpty){
      markbookList.add(Container(
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 25),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Center(
          child: EmojiRichText(
            text: AppStrings.getLanguagePack().markbookPage_Empty,
            defaultStyle: TextStyle(
              color: AppColors.getTheme().onPrimaryContainer,
              fontWeight: FontWeight.w900,
              fontSize: 26.0,
            ),
            emojiStyle: TextStyle(
                color: AppColors.getTheme().onPrimaryContainer,
                fontSize: 26.0,
                fontFamily: "Noto Color Emoji"
            ),
          ),
        ),
      ));
    }

    //order them
    for (int i = 0; i < markbookEntries.length; i++){
      for (int j = i; j < markbookEntries.length; j++){
        if(markbookEntries[j].credit > markbookEntries[i].credit){
          final tmp = markbookEntries[i];
          markbookEntries[i] = markbookEntries[j];
          markbookEntries[j] = tmp;
        }
      }
    }

    // set them up
    totalCredits = 0;
    totalAvg = 0;
    totalAvg30 = 0;
    var hasCompleted = false;
    var hasIncomplete = false;
    int idx = 0;
    for (var item in markbookEntries){
      totalCredits += item.credit;
      if(item.completed){
        hasCompleted = true;
        continue;
      }
      hasIncomplete = true;
      markbookList.add(mbook.MarkbookElementWidget(
        name: item.name,
        credit: item.credit,
        completed: item.completed,
        grade: item.grade,
        isFailed: item.failState == 1,
        onPopupResult: _mbookPopupResult,
        listIndex: idx,
        ghostGrade: -1,
        resultName: item.resultName,
        statusText: item.statusText,
      ));
      idx++;
    }
    if(hasCompleted) {
      if(hasIncomplete){
        markbookList.add(
            _getSeparatorLine(AppStrings.getLanguagePack().markbookPage_CompletedLine)
        );
        idx++;
      }

      for (var item in markbookEntries) {
        if (!item.completed) {
          continue;
        }
        markbookList.add(mbook.MarkbookElementWidget(
          name: item.name,
          credit: item.credit,
          completed: item.completed,
          grade: item.grade,
          isFailed: item.failState == 1,
          onPopupResult: _mbookPopupResult,
          listIndex: idx,
          ghostGrade: -1,
          resultName: item.resultName,
          statusText: item.statusText,
        ));
        idx++;
      }
    }
    _confettiCanBePlayed = !hasIncomplete && hasCompleted; // all finished
    _markbookCalcAvg();
  }

  void _markbookCalcAvg(){
    if(markbookEntries.isEmpty){
      return;
    }
    var currCredits = 0;
    for(var item in markbookEntries){
      if (!item.completed) {
        continue;
      }
      if (item.grade >= 2) {
        currCredits += item.credit;
        totalAvg += item.grade * item.credit;
      }
    }
    totalAvg30 = totalAvg / 30;
    totalAvg = currCredits > 0 ? totalAvg / currCredits : 0;
  }

  void _markbookCalcGhostAvg(){
    if(markbookEntries.isEmpty){
      return;
    }
    var currCredits = 0;
    totalAvg = 0;
    totalAvg30 = 0;
    for(var item in markbookList){
      try{
        final itm = item as mbook.MarkbookElementWidget;
        if(!itm.completed && itm.ghostGrade == -1){
          continue;
        }
        if (item.grade >= 2) {
          currCredits += item.credit;
          totalAvg += item.grade * item.credit;
        }
        else if(item.ghostGrade != -1){
          currCredits += item.credit;
          totalAvg += item.ghostGrade * item.credit;
        }
      }
      catch(_){}
    }
    totalAvg30 = totalAvg / 30;
    totalAvg = currCredits > 0 ? totalAvg / currCredits : 0;
  }

  void refreshPayments(){
    setState(() {
      _setupPayments();
    });
  }

  void _setupPayments(){
    _paymentsNotificationList.clear();
    paymentsList.clear();
    totalMoney = 0;

    // Sort descending by date (newest first)
    paymentsEntries.sort((a, b) => b.dueDateMs.compareTo(a.dueDateMs));

    final bool enableColoring = storage.DataCache.getEnablePaymentColoring();
    for(var item in paymentsEntries){
      if(!item.isIgnored && item.completed && (item.ammount < 0 || !enableColoring)){
        totalMoney += item.ammount.abs();
      }
      if(!item.completed && !item.isIgnored && (item.dueDateMs > DateTime.now().millisecondsSinceEpoch || item.dueDateMs == 0)){
        _paymentsNotificationList.add(item);
      }
      paymentsList.add(PaymentElementWidget(
        ammount: item.ammount,
        dueDateMs: item.dueDateMs,
        ID: item.ID,
        name: item.comment,
        completed: item.completed,
        direction: item.direction,
        note: item.note,
        currency: item.currency,
        isIgnored: item.isIgnored,
      ));
    }

    if(_paymentsNotificationList.isNotEmpty){
      Future.delayed(Duration.zero,()async{
        await _setupPaymentsNotification(_paymentsNotificationList);
      });
    }

    if(paymentsEntries.isEmpty){
      paymentsList.add(Container(
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 25),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Center(
          child: EmojiRichText(
            text: AppStrings.getLanguagePack().paymentPage_Empty,
            defaultStyle: TextStyle(
              color: AppColors.getTheme().onPrimaryContainer,
              fontWeight: FontWeight.w900,
              fontSize: 26.0,
            ),
            emojiStyle: TextStyle(
                color: AppColors.getTheme().onPrimaryContainer,
                fontSize: 26.0,
                fontFamily: "Noto Color Emoji"
            ),
          ),
        ),
      ));
    }
  }

  Widget _getSeparatorLine(String text, {bool expired = false}) {
    final theme = AppColors.getTheme();
    final badgeColor = expired ? theme.errorRed : theme.textColor;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    badgeColor.withValues(alpha: 0.0),
                    badgeColor.withValues(alpha: 0.25),
                  ],
                ),
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 12.0),
            padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 5.0),
            decoration: BoxDecoration(
              color: expired
                  ? theme.errorRed.withValues(alpha: 0.12)
                  : theme.secondary.withValues(alpha: 0.40),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: expired
                    ? theme.errorRed.withValues(alpha: 0.35)
                    : theme.textColor.withValues(alpha: 0.12),
                width: 1,
              ),
            ),
            child: Text(
              text.toUpperCase(),
              style: TextStyle(
                color: expired
                    ? theme.errorRed
                    : theme.textColor.withValues(alpha: 0.85),
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
          ),
          Expanded(
            child: Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    badgeColor.withValues(alpha: 0.25),
                    badgeColor.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _setupPeriods(){
    _periodsNotificationList.clear();
    periodList.clear();
    countActivePeriods = 0;
    countFuturePeriods = 0;
    countExpiredPeriods = 0;
    //order them
    for (int i = 0; i < periodEntries.length; i++){
      for (int j = i; j < periodEntries.length; j++){
        if(periodEntries[j].startEpoch < periodEntries[i].startEpoch){
          final tmp = periodEntries[i];
          periodEntries[i] = periodEntries[j];
          periodEntries[j] = tmp;
        }
      }
    }

    int prevSemester = -1;

    List<api.PeriodEntry> expiredPeriods = [];
    bool hasFuturePeriodLine = false;
    for(var item in periodEntries){
      if(item.isActive){
        countActivePeriods++;
      }
      else if(item.endEpoch > DateTime.now().millisecondsSinceEpoch){
        if(!hasFuturePeriodLine){
          hasFuturePeriodLine = true;
          periodList.add(
              const Padding(padding: EdgeInsets.only(top: 10))
          );
          periodList.add(
              _getSeparatorLine(AppStrings.getLanguagePack().topheader_periods_FutureText)
          );
        }
        countFuturePeriods++;
      }
      else{
        countExpiredPeriods++;
      }

      final starttime = DateTime.fromMillisecondsSinceEpoch(item.startEpoch);
      final endtime = DateTime.fromMillisecondsSinceEpoch(item.endEpoch);
      final now = DateTime.now().millisecondsSinceEpoch;
      if(now > endtime.millisecondsSinceEpoch){
        expiredPeriods.add(item);
        continue; // expired
      }
      if(prevSemester == -1 && countActivePeriods != 0){
        prevSemester = item.partofSemester;
        periodList.add(
            const Padding(padding: EdgeInsets.only(top: 10))
        );
        periodList.add(
            _getSeparatorLine(AppStrings.getLanguagePack().topheader_periods_ActiveText)
        );
      }
      else if(item.partofSemester != prevSemester){
        prevSemester = item.partofSemester;
      }
      if(!item.isActive){ // exclude today
        _periodsNotificationList.add(item);
      }
      periodList.add(priods.PeriodsElementWidget(
        displayName: api.Generic.capitalizePeriodText(item.name),
        formattedStartTime: '${api.Generic.monthToText(starttime.month)}. ${starttime.day}.',
        formattedStartTimeYear: '${starttime.year}',
        formattedEndTime: '${api.Generic.monthToText(endtime.month)}. ${endtime.day}.',
        formattedEndTimeYear: '${endtime.year}',
        isActive: item.isActive,
        periodType: item.type,
        startTime: item.startEpoch,
        endTime: (DateTime.fromMillisecondsSinceEpoch(item.endEpoch).millisecondsSinceEpoch),
        expired: false,
      ));
      if(currentSemester == -1) {
        currentSemester = item.partofSemester;
      }
    }

    if(expiredPeriods.isNotEmpty){
      periodList.add(
          const Padding(padding: EdgeInsets.only(top: 10))
      );

      periodList.add(
          _getSeparatorLine(AppStrings.getLanguagePack().topheader_periods_ExpiredText, expired: true)
      );
    }
    
    for(var item in expiredPeriods){
      final starttime = DateTime.fromMillisecondsSinceEpoch(item.startEpoch);
      final endtime = DateTime.fromMillisecondsSinceEpoch(item.endEpoch);
      periodList.add(priods.PeriodsElementWidget(
        displayName: api.Generic.capitalizePeriodText(item.name),
        formattedStartTime: '${api.Generic.monthToText(starttime.month)}. ${starttime.day}.',
        formattedStartTimeYear: '${starttime.year}',
        formattedEndTime: '${api.Generic.monthToText(endtime.month)}. ${endtime.day}.',
        formattedEndTimeYear: '${endtime.year}',
        isActive: item.isActive,
        periodType: item.type,
        startTime: item.startEpoch,
        endTime: (DateTime.fromMillisecondsSinceEpoch(item.endEpoch).millisecondsSinceEpoch),
        expired: true,
      ));
    }

    if(_periodsNotificationList.isNotEmpty){
      Future.delayed(Duration.zero,()async{
        await _setupPeriodsNotification(_periodsNotificationList);
      });
    }

    if(periodEntries.isEmpty){
      periodList.add(Container(
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 25),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Center(
          child: EmojiRichText(
            text: AppStrings.getLanguagePack().periodPage_Empty,
            defaultStyle: TextStyle(
              color: AppColors.getTheme().onPrimaryContainer,
              fontWeight: FontWeight.w900,
              fontSize: 26.0,
            ),
            emojiStyle: TextStyle(
                color: AppColors.getTheme().onPrimaryContainer,
                fontSize: 26.0,
                fontFamily: "Noto Color Emoji"
            ),
          ),
        ),
      ));
    }
  }

  Future<void> _loadMoreMails() async {
    if (currentMailLoadingDebounce || !hasMoreMails) return;
    currentMailLoadingDebounce = true;
    if (mounted) {
      setState(() {
        _setupMails();
      });
    }
    try {
      await fetchMails(force: true, isPaging: true);
    } catch (e) {
      debugPrint("Hiba további üzenetek betöltésekor: $e");
    } finally {
      currentMailLoadingDebounce = false;
      if (mounted) {
        setState(() {
          _setupMails();
        });
      }
    }
  }

  void _setupMails({bool clearLoader = false}){
    isLoadingMails = false;
    mailList.clear();
    allLoadedMailCount = mailEntries.length;

    if(mailEntries.isEmpty){
      mailList.add(Container(
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 25),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Center(
          child: EmojiRichText(
            text: AppStrings.getLanguagePack().messagePage_Empty,
            defaultStyle: TextStyle(
              color: AppColors.getTheme().onPrimaryContainer,
              fontWeight: FontWeight.w900,
              fontSize: 26.0,
            ),
            emojiStyle: TextStyle(
                color: AppColors.getTheme().onPrimaryContainer,
                fontSize: 26.0,
                fontFamily: "Noto Color Emoji"
            ),
          ),
        ),
      ));
      return;
    }

    var prevDate = DateTime.fromMillisecondsSinceEpoch(0);
    mailList.add(
        const Padding(padding: EdgeInsets.only(top: 10))
    );
    for(var item in mailEntries){
      final date = DateTime.fromMillisecondsSinceEpoch(item.sendDateMs);
      final currDate = DateTime(date.year, date.month, date.day);
      if(prevDate != currDate){
        prevDate = currDate;
        mailList.add(_getSeparatorLine('${currDate.year}. ${api.Generic.monthToText(date.month)}. ${date.day}.'));
      }
      mailList.add(MailElementWidget(
        subject: item.subject,
        details: item.detail,
        sender: item.senderName,
        sendTime: item.sendDateMs,
        isRead: item.isRead,
        mailID: item.ID,
        isMuted: _mutedMailIds.contains(item.ID.trim()),
        callback: (element){
          if (element.isRead) {
            return;
          }
          setState(() {
            item.isRead = true;
            _setupMails();
            final remainingUnread = mailEntries.where((m) => !m.isRead).length;
            unreadMailCount = remainingUnread;
          });
          storage.saveInt('CachedMailsUnread', unreadMailCount);
          storage.DataCache.setUnreadMailCount(unreadMailCount);
          unawaited(AppNotifications.cancelMailNotification(element.mailID));
          Future.delayed(Duration.zero, ()async{
            final ok = await api.MailRequest.setMailRead(element.mailID);
            if (!ok) {
              // Revert local read state only if backend explicitly failed to acknowledge
              if (mounted) {
                setState(() {
                  item.isRead = false;
                  unreadMailCount = mailEntries.where((m) => !m.isRead).length;
                  _setupMails();
                });
                await storage.DataCache.setUnreadMailCount(unreadMailCount);
              }
              return;
            }
            if (mounted) {
              setState(() {
                unreadMailCount = mailEntries.where((m) => !m.isRead).length;
              });
              await storage.DataCache.setUnreadMailCount(unreadMailCount);
            }
          });
        },
      ));
    }

    if (currentMailLoadingDebounce) {
      mailList.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            CircularProgressIndicator(
              color: AppColors.getTheme().primary,
            ),
            const SizedBox(height: 8),
            Text(
              api.Generic.randomLoadingCommentMini(storage.DataCache.getNeedFamilyFriendlyComments() ?? true),
              style: TextStyle(
                color: AppColors.getTheme().textColor.withValues(alpha: .5),
                fontSize: 11,
              ),
            ),
          ],
        ),
      ));
    }
  }

  Future<void> markAllMailsAsRead() async {
    final unreadItems = mailEntries.where((m) => !m.isRead).toList();
    if (unreadItems.isEmpty) return;

    int failedCount = 0;
    for (final item in unreadItems) {
      final ok = await api.MailRequest.setMailRead(item.ID);
      if (ok) {
        item.isRead = true;
        await AppNotifications.cancelMailNotification(item.ID);
      } else {
        failedCount++;
      }
    }

    final remainingUnread = mailEntries.where((m) => !m.isRead).length;
    unreadMailCount = remainingUnread;
    await storage.saveInt('CachedMailsUnread', unreadMailCount);
    await storage.DataCache.setUnreadMailCount(unreadMailCount);
    setupMails(clear: true);

    Fluttertoast.showToast(
      msg: failedCount == 0
          ? AppStrings.getLanguagePack().messagePage_AllMarkedAsReadToast
          : 'Néhány üzenetet ($failedCount db) nem sikerült olvasottnak jelölni.',
      toastLength: Toast.LENGTH_SHORT,
      gravity: ToastGravity.SNACKBAR,
      backgroundColor: AppColors.getTheme().rootBackground,
      textColor: AppColors.getTheme().textColor,
    );
    if (mounted) setState(() {});
  }

  Future<void> stepCalendarBack() async{
    currentWeekOffset--;
    AppHaptics.lightImpact();
    await onCalendarRefresh(true);
  }
  Future<void> stepCalendarForward() async{
    currentWeekOffset++;
    AppHaptics.lightImpact();
    await onCalendarRefresh(true);
  }

  Future<void> jumpToCurrentWeekAndToday() async {
    AppHaptics.lightImpact();
    currentWeekOffset = 1;
    final currWkday = DateTime.now().weekday;
    int todayIndex = currWkday - 1;
    if (todayIndex < 0 || todayIndex > 6) todayIndex = 0;
    _pendingDayTabIndex = todayIndex;
    await onCalendarRefresh(true);
    if (mounted && calendarTabController.length > todayIndex) {
      calendarTabController.animateTo(todayIndex);
    }
  }

  Future<void> stepCalendarToWeek({required bool next, required int targetDayIndex}) async {
    if (!canDoCalendarPaging) return;
    canDoCalendarPaging = false;
    AppHaptics.mediumImpact();
    if (next) {
      currentWeekOffset++;
    } else {
      currentWeekOffset--;
    }
    _pendingDayTabIndex = targetDayIndex;
    await onCalendarRefresh(true);
    if (mounted && calendarTabController.length > targetDayIndex) {
      calendarTabController.index = targetDayIndex;
    }
    canDoCalendarPaging = true;
  }

  bool _isCalendarIdentical(List<api.CalendarEntry> a, List<api.CalendarEntry> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i].startEpoch != b[i].startEpoch ||
          a[i].endEpoch != b[i].endEpoch ||
          a[i].title != b[i].title ||
          a[i].location != b[i].location ||
          a[i].eventType != b[i].eventType ||
          a[i].classInstanceId != b[i].classInstanceId ||
          a[i].teacher != b[i].teacher) {
        return false;
      }
    }
    return true;
  }

  Future<void> reloadCustomScheduleAndWidgets() async {
    await _loadPermanentCalendarEntries(currentWeekOffset);
    if (mounted) {
      setupCalendar(currentWeekOffset == 1);
      setState(() {});
    }
    await WidgetDataService.updateAllWidgets(
      calendarEntries: calendarEntries,
      periods: periodEntries,
      markbook: markbookEntries,
    );
  }

  Future<bool> _loadPermanentCalendarEntries(int weekOffset) async {
    if (storage.DataCache.getHasICSFile() ?? false) {
      final weekMonday = CustomScheduleService.getMondayForWeekOffset(weekOffset);
      final endOfTargetWeek = weekMonday.add(const Duration(days: 6, hours: 23, minutes: 59, seconds: 59, milliseconds: 999));
      final baseIcs = ICSCalendar.getCalendarInterval(
        weekMonday.millisecondsSinceEpoch,
        endOfTargetWeek.millisecondsSinceEpoch,
      );
      calendarEntries = CustomScheduleService.mergeWithTimetable(baseIcs, weekOffset);
      storage.DataCache.setHasCachedFirstWeekEpoch(1);
      if (weekOffset == 1) {
        Future.delayed(Duration.zero, () async {
          await _setupClassesNotifications(_classesNotificationList);
        });
      }
      return true;
    }

    final activeTerm = storage.DataCache.getSelectedTermId() ?? '';
    final bool hasNetwork = storage.DataCache.getHasNetwork();
    final weekCache = storage.DataCache.getWeekCalendarCache(weekOffset, termId: activeTerm);
    final List<api.CalendarEntry> baseLoaded = [];

    if (weekCache != null && weekCache['entries'] is List) {
      for (final item in (weekCache['entries'] as List)) {
        final rawStr = item?.toString();
        if (rawStr != null && rawStr.isNotEmpty) {
          try {
            baseLoaded.add(api.CalendarEntry('0', '0', 'NULL', 'NULL', false).fillWithExisting(rawStr));
          } catch (_) {}
        }
      }
    }

    final merged = CustomScheduleService.mergeWithTimetable(baseLoaded, weekOffset);
    final bool canUseEmptyBaseOffline = !hasNetwork || !storage.DataCache.isAutoNetworkAllowed();

    if (baseLoaded.isNotEmpty || (merged.isNotEmpty && canUseEmptyBaseOffline)) {
      calendarEntries = merged;
      storage.DataCache.setHasCachedFirstWeekEpoch(1);
      api.CalendarRequest.fillMissingDetails(calendarEntries, () {
        if (mounted) setState(() {});
      });
      if (weekOffset == 1) {
        Future.delayed(Duration.zero, () async {
          await _setupClassesNotifications(_classesNotificationList);
        });
      }
      return true;
    }

    if (merged.isNotEmpty && calendarEntries.isEmpty) {
      calendarEntries = merged;
    }
    return false;
  }

  Future<List<api.CalendarEntry>> fetchCalendarToList(int offset) async{
    final request = await api.CalendarRequest.makeCalendarRequest(api.CalendarRequest.getCalendarOneWeekJSON(storage.DataCache.getUsername()!, storage.DataCache.getPassword()!, currentWeekOffset + offset));
    final list = api.CalendarRequest.getCalendarEntriesFromJSON(request);
    return list;
  }

  Future<void> fetchCalendar({bool allowCache = true, bool silentRefreshIfOnline = true, bool manual = false}) async{
    if(storage.DataCache.getHasICSFile() ?? false){
      final DateTime now = DateTime.now();
      final mondayThisWeek = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
      final int deltaWeeks = currentWeekOffset - 1;

      final startOfTargetWeek = mondayThisWeek.add(Duration(days: deltaWeeks * 7));
      final endOfTargetWeek = startOfTargetWeek.add(const Duration(days: 6, hours: 23, minutes: 59, seconds: 59, milliseconds: 999));

      final epochStart = startOfTargetWeek.millisecondsSinceEpoch;
      final epochEnd = endOfTargetWeek.millisecondsSinceEpoch;

      final icsEntries = ICSCalendar.getCalendarInterval(epochStart, epochEnd);
      calendarEntries = CustomScheduleService.mergeWithTimetable(icsEntries, currentWeekOffset);

      storage.DataCache.setHasCachedFirstWeekEpoch(1);
      return;
    }

    final activeTerm = storage.DataCache.getSelectedTermId() ?? '';
    await storage.DataCache.checkAndRefreshNetwork();
    final bool hasNetwork = storage.DataCache.getHasNetwork();
    final bool allowAuto = manual ? hasNetwork : storage.DataCache.isAutoNetworkAllowed();

    // 1. Helyi tárolóból betöltés offline használathoz és azonnali megjelenítéshez (~0.05s)
    if (allowCache) {
      final loaded = await _loadPermanentCalendarEntries(currentWeekOffset);
      if (loaded) {
        isCalendarOffline = !hasNetwork;

        if (mounted) {
          _setupCalendar(currentWeekOffset == 1);
          canDoCalendarPaging = true;
          setupCalendarController(false, false);
        }

        if (!allowAuto || !silentRefreshIfOnline) {
          return;
        }
      }
    }

    // 2. Ha nincs internet vagy adatforgalom-kímélő mód tiltja az automata letöltést
    if (!hasNetwork || !allowAuto) {
      isCalendarOffline = !hasNetwork;
      calendarEntries = CustomScheduleService.mergeWithTimetable(
        calendarEntries.where((e) => !CustomScheduleService.isCustomCalendarEntry(e)).toList(),
        currentWeekOffset,
      );
      if (mounted) {
        _setupCalendar(currentWeekOffset == 1);
        canDoCalendarPaging = true;
        setupCalendarController(false, false);
      }
      return;
    }

    // 3. Friss adatok lekérése a hálózatról
    try {
      final request = await api.CalendarRequest.makeCalendarRequest(
        api.CalendarRequest.getCalendarOneWeekJSON(
          storage.DataCache.getUsername()!,
          storage.DataCache.getPassword()!,
          currentWeekOffset,
        ),
      );
      final list = api.CalendarRequest.getCalendarEntriesFromJSON(request);
      final existingNonCustom = calendarEntries.where((e) => !CustomScheduleService.isCustomCalendarEntry(e)).toList();

      // Smart Dual-Cache: SOHA ne írjuk felül 0/üres adattal a meglévő naptárat!
      if (list.isNotEmpty) {
        final bool changed = !_isCalendarIdentical(existingNonCustom, list) ||
            storage.DataCache.getWeekCalendarCache(currentWeekOffset, termId: activeTerm) == null;
        calendarEntries = CustomScheduleService.mergeWithTimetable(list, currentWeekOffset);
        isCalendarOffline = false;

        api.CalendarRequest.fillMissingDetails(calendarEntries, () {
          if (mounted) setState(() {});
        });

        if (changed) {
          await storage.DataCache.setWeekCalendarCache(
            currentWeekOffset,
            activeTerm,
            list.map((e) => e.toString()).toList(),
          );
          if (currentWeekOffset == 1) {
            await storage.DataCache.setHasCachedCalendar(1);
          }
        }

        if (mounted) {
          setupCalendar(currentWeekOffset == 1);
        }

        if (currentWeekOffset == 1) {
          Future.delayed(Duration.zero, () async {
            await _setupClassesNotifications(_classesNotificationList);
          });
          await WidgetDataService.updateAllWidgets(
            calendarEntries: calendarEntries,
            periods: periodEntries,
            markbook: markbookEntries,
          );
          // Következő hét előreolvasása titkosított gyorsítótárba
          Future.microtask(() async {
            try {
              final nextWeekEntries = await fetchCalendarToList(1);
              if (nextWeekEntries.isNotEmpty) {
                await storage.DataCache.setWeekCalendarCache(
                  2,
                  activeTerm,
                  nextWeekEntries.map((e) => e.toString()).toList(),
                );
                await WidgetDataService.updateAllWidgets(
                  calendarEntries: calendarEntries,
                  periods: periodEntries,
                  markbook: markbookEntries,
                );
              }
            } catch (_) {}
          });
        }
      } else {
        final hasNetworkNow = storage.DataCache.getHasNetwork();
        if (hasNetworkNow && request.isNotEmpty && request != "ERROR" && !request.contains('"statusCode": 401')) {
          isCalendarOffline = false;
        } else {
          isCalendarOffline = true;
        }
        if (existingNonCustom.isEmpty) {
          final restored = await _loadPermanentCalendarEntries(currentWeekOffset);
          if (!restored) {
            calendarEntries = CustomScheduleService.mergeWithTimetable([], currentWeekOffset);
          }
          if (mounted) {
            setupCalendar(currentWeekOffset == 1);
          }
        } else {
          calendarEntries = CustomScheduleService.mergeWithTimetable(existingNonCustom, currentWeekOffset);
          if (mounted) setState(() {});
        }
      }
    } catch (e) {
      debugPrint("Hiba a naptár hálózati lekérésekor: $e");
      isCalendarOffline = true;
      final existingNonCustom = calendarEntries.where((e) => !CustomScheduleService.isCustomCalendarEntry(e)).toList();
      if (existingNonCustom.isEmpty) {
        final restored = await _loadPermanentCalendarEntries(currentWeekOffset);
        if (!restored) {
          calendarEntries = CustomScheduleService.mergeWithTimetable([], currentWeekOffset);
        }
      } else {
        calendarEntries = CustomScheduleService.mergeWithTimetable(existingNonCustom, currentWeekOffset);
      }
      if (mounted) {
        setupCalendar(currentWeekOffset == 1);
      }
    }
  }

  Future<void> _performStartupPrefetch() async {
    // 0. Biztosítjuk a valós idejű hálózati állapotot
    await storage.DataCache.checkAndRefreshNetwork();

    // 1. Azonnali helyi megjelenítés titkosított cache-ből (0ms késleltetés a felületen)
    await fetchMarkbook(forceOnline: false);
    if (mounted) setupMarkbook();
    await fetchPayments(forceOnline: false);
    if (mounted) setupPayments();
    await fetchPeriods(forceOnline: false);
    if (mounted) setupPeriods();
    await fetchMails(force: false);
    if (mounted) setupMails();

    // Azonnali widget frissítés helyi cache adatokkal + egyéni eseményekkel
    await WidgetDataService.updateAllWidgets(
      calendarEntries: calendarEntries,
      periods: periodEntries,
      markbook: markbookEntries,
    );

    // 2. Ha megengedett az automata szinkron (van net + nincs aktív mobilnetes adatforgalom-kímélő mód)
    if (storage.DataCache.isAutoNetworkAllowed()) {
      try {
        await api.Generic.getSafeAccessToken();

        await fetchCalendar(allowCache: true, silentRefreshIfOnline: true);
        if (mounted) setupCalendar(true);

        if (storage.DataCache.getNeedExamNotifications() ?? false) {
          await _skimForExams();
        }

        // Párhuzamosított háttérlekérdezések (hibánál a cache megmarad!)
        await Future.wait([
          fetchMails(force: true).then((_) {
            if (mounted) setupMails();
          }).catchError((e) => debugPrint("fetchMails háttérhiba: $e")),

          fetchMarkbook(forceOnline: true).then((_) {
            if (mounted) setupMarkbook();
          }).catchError((e) => debugPrint("fetchMarkbook háttérhiba: $e")),

          fetchPayments(forceOnline: true).then((_) {
            if (mounted) setupPayments();
          }).catchError((e) => debugPrint("fetchPayments háttérhiba: $e")),

          fetchPeriods(forceOnline: true).then((_) {
            if (mounted) setupPeriods();
          }).catchError((e) => debugPrint("fetchPeriods háttérhiba: $e")),

          api.TasksRequest.getTaskCounts().then((counts) async {
            if (counts != null) {
              await NotificationCoordinator.checkAndNotifyOfferedGrades(
                hintedSuggestedMarkCount: counts.numberOfSuggestedMark,
              );
            }
          }).catchError((e) {
            debugPrint("getTaskCounts háttérhiba: $e");
          }),

          api.TasksRequest.getTasks().catchError((e) {
            debugPrint("fetchTasks háttérhiba: $e");
            return null;
          }),
        ]);
      } catch (e) {
        debugPrint("Hiba az indításkori háttér-előreolvasás során: $e");
      } finally {
        await WidgetDataService.updateAllWidgets(
          calendarEntries: calendarEntries,
          periods: periodEntries,
          markbook: markbookEntries,
        );
        if (mounted && isLoadingCalendar) {
          setState(() {
            isLoadingCalendar = false;
            canDoCalendarPaging = true;
          });
        }
      }
    } else {
      if (mounted && isLoadingCalendar) {
        setState(() {
          isLoadingCalendar = false;
          canDoCalendarPaging = true;
        });
      }
    }
  }

  Future<void> fetchMarkbook({bool forceOnline = false}) async{
    final currentTerm = storage.DataCache.getSelectedTermId() ?? '';
    final bool hasNetwork = storage.DataCache.getHasNetwork();

    if (!forceOnline) {
      try {
        final raw = storage.DataCache.getCachedMarkbookRaw();
        if (raw != null && raw.isNotEmpty) {
          final dec = conv.jsonDecode(raw);
          if (dec is Map) {
            final cachedTerm = dec['termId']?.toString() ?? '';
            final entries = dec['entries'];
            if ((cachedTerm == currentTerm || currentTerm.isEmpty || !hasNetwork) && entries is List) {
              final loaded = <api.Subject>[];
              for (final item in entries) {
                if (item != null) {
                  loaded.add(api.Subject(false, 0, 'NULL', 0, 0, 0).fillWithExisting(item.toString()));
                }
              }
              if (loaded.isNotEmpty) {
                markbookEntries = loaded;
              }
            }
          }
        }
        creditProgress = await api.MarkbookRequest.getCreditProgress();
      } catch (e) {
        debugPrint("Markbook cache parse hiba: $e");
      } finally {
        isLoadingMarkbook = false;
      }
      return;
    }

    if (!hasNetwork) {
      isLoadingMarkbook = false;
      return;
    }

    try {
      final request = await api.MarkbookRequest.getMarkbookSubjects(termId: currentTerm.isNotEmpty ? currentTerm : null);
      creditProgress = await api.MarkbookRequest.getCreditProgress();

      if (request == null) {
        return;
      }
      if (request.isEmpty && markbookEntries.isNotEmpty) {
        return;
      }

      markbookEntries = request;
      if (markbookEntries.isNotEmpty) {
        await storage.DataCache.setCachedMarkbookRaw(conv.jsonEncode({
          'termId': currentTerm,
          'cacheTimeMs': DateTime.now().millisecondsSinceEpoch,
          'entries': markbookEntries.map((e) => e.toString()).toList(),
        }));
      }
    } finally {
      isLoadingMarkbook = false;
    }
  }

  Future<void> fetchPayments({bool forceOnline = false}) async{
    if (!forceOnline) {
      final raw = storage.DataCache.getCachedPaymentsRaw();
      if (raw != null && raw.isNotEmpty) {
        try {
          final dec = conv.jsonDecode(raw);
          if (dec is Map && dec['entries'] is List) {
            final loaded = <api.CashinEntry>[];
            for (final item in (dec['entries'] as List)) {
              if (item != null) {
                loaded.add(api.CashinEntry(0, 0, "ERROR", "ERROR", "").fillWithExisting(item.toString()));
              }
            }
            if (loaded.isNotEmpty) {
              paymentsEntries = loaded;
            }
          }
        } catch (e) {
          debugPrint("Payments cache parse hiba: $e");
        }
      }
      return;
    }

    if (!storage.DataCache.getHasNetwork()) return;

    final request = await api.CashinRequest.getAllCashins();
    await api.CashinRequest.getCollectiveInvoiceBalance();
    if (request == null) {
      return;
    }
    if (request.isEmpty && paymentsEntries.isNotEmpty) {
      return;
    }

    paymentsEntries = request;
    if (paymentsEntries.isNotEmpty) {
      await storage.DataCache.setCachedPaymentsRaw(conv.jsonEncode({
        'cacheTimeMs': DateTime.now().millisecondsSinceEpoch,
        'entries': paymentsEntries.map((e) => e.toString()).toList(),
      }));
    }
  }

  Future<void> fetchPeriods({bool forceOnline = false}) async{
    final currentTerm = storage.DataCache.getSelectedTermId() ?? '';
    final bool hasNetwork = storage.DataCache.getHasNetwork();

    if (!forceOnline) {
      final raw = storage.DataCache.getCachedPeriodsRaw();
      if (raw != null && raw.isNotEmpty) {
        try {
          final dec = conv.jsonDecode(raw);
          if (dec is Map) {
            final cachedTerm = dec['termId']?.toString() ?? '';
            final entries = dec['entries'];
            if ((cachedTerm == currentTerm || currentTerm.isEmpty || !hasNetwork) && entries is List) {
              final loaded = <api.PeriodEntry>[];
              for (final item in entries) {
                if (item != null) {
                  loaded.add(api.PeriodEntry("ERROR", 0, 0, 0).fillWithExisting(item.toString()));
                }
              }
              if (loaded.isNotEmpty) {
                periodEntries = loaded;
              }
            }
          }
        } catch (e) {
          debugPrint("Periods cache parse hiba: $e");
        }
      }
      return;
    }

    if (!hasNetwork) return;

    final request = await api.PeriodsRequest.getPeriods(termId: currentTerm.isNotEmpty ? currentTerm : null);
    if (request == null) {
      return;
    }
    if (request.isEmpty && periodEntries.isNotEmpty) {
      return;
    }

    periodEntries = request;
    if (periodEntries.isNotEmpty) {
      await storage.DataCache.setCachedPeriodsRaw(conv.jsonEncode({
        'termId': currentTerm,
        'cacheTimeMs': DateTime.now().millisecondsSinceEpoch,
        'entries': periodEntries.map((e) => e.toString()).toList(),
      }));
    }
  }

  int currentMailPage = 1;
  bool currentMailLoadingDebounce = false;
  bool isLoadingMails = true;
  late ScrollController currentMailPageController;
  Future<void> fetchMails({bool force = false, bool isPaging = false}) async {
    // Deduplicate concurrent non-paging fetches so startup/resume/timer/refresh don't race
    if (!isPaging && _fetchMailsInFlight != null) {
      await _fetchMailsInFlight;
      return;
    }

    final future = _fetchMailsInternal(force: force, isPaging: isPaging);
    if (!isPaging) {
      _fetchMailsInFlight = future;
    }
    try {
      await future;
    } finally {
      if (!isPaging && identical(_fetchMailsInFlight, future)) {
        _fetchMailsInFlight = null;
      }
    }
  }

  Future<void> _fetchMailsInternal({bool force = false, bool isPaging = false}) async {
    try {
      _mutedMailIds = await storage.DataCache.getMutedMailConversationIds();

      if (!force && !isPaging) {
        final raw = storage.DataCache.getCachedMailsRaw();
        if (raw != null && raw.isNotEmpty) {
          try {
            final dec = conv.jsonDecode(raw);
            if (dec is Map && dec['entries'] is List) {
              final loaded = <api.MailEntry>[];
              for (final item in (dec['entries'] as List)) {
                if (item != null) {
                  loaded.add(api.MailEntry("ERROR", "ERROR", "ERROR", 0, false, "").fillWithExisting(item.toString()));
                }
              }
              if (loaded.isNotEmpty) {
                mailEntries = loaded;
              }
              final cachedUnread = (dec['unread'] as num?)?.toInt() ?? 0;
              final cachedTotal = (dec['total'] as num?)?.toInt() ?? mailEntries.length;
              final localUnread = mailEntries.where((m) => !m.isRead).length;
              unreadMailCount = localUnread > 0 ? localUnread : cachedUnread;
              totalMailCount = cachedTotal;
              storage.DataCache.setUnreadMailCount(unreadMailCount);
            }
          } catch (e) {
            debugPrint("Mails cache parse hiba: $e");
          }
        }
        return;
      }

      if (!storage.DataCache.getHasNetwork()) {
        return;
      }

      int targetPage = isPaging ? (currentMailPage + 1) : 1;
      final request = await api.MailRequest.getMails(targetPage);
      if (request == null) {
        return;
      }
      if (request.isEmpty) {
        if (isPaging) {
          hasMoreMails = false;
        } else {
          mailEntries.clear();
          currentMailPage = 1;
          hasMoreMails = false;
          unreadMailCount = 0;
          totalMailCount = 0;
          storage.DataCache.setUnreadMailCount(0);
          await storage.DataCache.setCachedMailsRaw(conv.jsonEncode({
            'unread': 0,
            'total': 0,
            'cacheTimeMs': DateTime.now().millisecondsSinceEpoch,
            'entries': const [],
          }));
        }
        return;
      }

      if (request.length < 20) {
        hasMoreMails = false;
      }

      // Új olvasatlan üzenetek figyelése és egyszeri, izolátumok közötti szinkronizált értesítés küldése
      if (!isPaging) {
        await NotificationCoordinator.notifyIfNewMails(request);
      }

      if (isPaging) {
        currentMailPage = targetPage;
        final existingIds = mailEntries.map((m) => m.ID).toSet();
        final newUnique = request.where((m) => !existingIds.contains(m.ID)).toList();
        if (newUnique.isEmpty) {
          hasMoreMails = false;
        } else {
          mailEntries.addAll(newUnique);
        }
      } else {
        mailEntries = List<api.MailEntry>.from(request);
        currentMailPage = 1;
        hasMoreMails = request.length >= 20;
      }

      final nums = await api.MailRequest.getUnreadMessagesAndAllMessages();
      final localUnread = mailEntries.where((m) => !m.isRead).length;
      unreadMailCount = (nums.isNotEmpty && nums[0] > 0) ? nums[0] : localUnread;
      totalMailCount = (nums.length > 1 && nums[1] > 0) ? nums[1] : mailEntries.length;

      storage.DataCache.setUnreadMailCount(unreadMailCount);
      await storage.DataCache.setCachedMailsRaw(conv.jsonEncode({
        'unread': unreadMailCount,
        'total': totalMailCount,
        'cacheTimeMs': DateTime.now().millisecondsSinceEpoch,
        'entries': mailEntries.map((e) => e.toString()).toList(),
      }));
    } catch (e) {
      debugPrint("Hiba az üzenetek lekérésekor: $e");
    } finally {
      isLoadingMails = false;
    }
  }

  Timer? _calendarTimer;
  Timer? _mailCheckTimer;

  bool _calendarDebounce = false;
  bool isLoadingCalendar = true;

  bool keepHomeButtonHidden = true;

  bool _noRefreshCalendar = false;

  Future<void> onCalendarRefresh(bool isPaging, {bool manual = false}) async{
    if(_noRefreshCalendar){
      Future.delayed(const Duration(seconds: 2), (){
        _noRefreshCalendar = false;
      });
    }
    if(_calendarDebounce || _noRefreshCalendar){
      return;
    }
    _calendarDebounce = true;
    keepHomeButtonHidden = false;
    setState(() {
      weeksSinceStart = calcPassedWeeks();
      canDoCalendarPaging = false;
      if (isPaging) {
        isLoadingCalendar = false;
      } else {
        isLoadingCalendar = calendarEntries.isEmpty;
      }
    });

    try {
      await fetchCalendar(
        allowCache: isPaging || !manual,
        silentRefreshIfOnline: manual || storage.DataCache.isAutoNetworkAllowed(),
        manual: manual,
      );
      setupCalendar(currentWeekOffset == 1);
    } catch (e) {
      debugPrint("Hiba az onCalendarRefresh során: $e");
    } finally {
      _calendarDebounce = false;
      if (mounted) {
        setState(() {
          isLoadingCalendar = false;
          canDoCalendarPaging = true;
        });
      }
    }
  }

  bool _markbookDebounce = false;
  bool _noRefreshMarkbook = false;
  Future<void> onMarkbookRefresh() async{
    if(_noRefreshMarkbook){
      Future.delayed(Duration(seconds: 2), (){
        _noRefreshMarkbook = false;
      });
    }
    await storage.DataCache.checkAndRefreshNetwork();
    if(!storage.DataCache.getHasNetwork() || _markbookDebounce || _noRefreshMarkbook){
      if (!storage.DataCache.getHasNetwork()) {
        Fluttertoast.showToast(msg: 'Offline mód – gyorsítótárazott tárgyak láthatók.');
      }
      return;
    }
    _markbookDebounce = true;
    if (markbookEntries.isEmpty && mounted) {
      setState(() {
        isLoadingMarkbook = true;
      });
    }
    try {
      await api.TermsRequest.getTerms(forceRefresh: true);
      await fetchMarkbook(forceOnline: true);
    } finally {
      isLoadingMarkbook = false;
      _markbookDebounce = false;
      if (mounted) setupMarkbook();
    }
  }

  bool _paymentsDebounce = false;
  bool _noRefreshPayments = false;

  Future<void> onPaymentsRefresh() async{
    if(_noRefreshPayments){
      Future.delayed(Duration(seconds: 2), (){
        _noRefreshPayments = false;
      });
    }
    await storage.DataCache.checkAndRefreshNetwork();
    if(!storage.DataCache.getHasNetwork() || _paymentsDebounce || _noRefreshPayments){
      if (!storage.DataCache.getHasNetwork()) {
        Fluttertoast.showToast(msg: 'Offline mód – gyorsítótárazott pénzügyek láthatók.');
      }
      return;
    }
    _paymentsDebounce = true;
    try {
      await fetchPayments(forceOnline: true);
      if (mounted) setupPayments();
    } finally {
      _paymentsDebounce = false;
    }
  }

  bool _periodsDebounce = false;
  bool _noRefreshPeriods = false;

  Future<void> onPeriodsRefresh()async{
    if(_noRefreshPeriods){
      Future.delayed(Duration(seconds: 2), (){
        _noRefreshPeriods = false;
      });
    }
    await storage.DataCache.checkAndRefreshNetwork();
    if(!storage.DataCache.getHasNetwork() || _periodsDebounce || _noRefreshPeriods){
      if (!storage.DataCache.getHasNetwork()) {
        Fluttertoast.showToast(msg: 'Offline mód – gyorsítótárazott időszakok láthatók.');
      }
      return;
    }
    _periodsDebounce = true;
    try {
      await api.TermsRequest.getTerms(forceRefresh: true);
      await fetchPeriods(forceOnline: true);
      if (mounted) setupPeriods();
      await WidgetDataService.updateAllWidgets(
        calendarEntries: calendarEntries,
        periods: periodEntries,
        markbook: markbookEntries,
      );
    } finally {
      _periodsDebounce = false;
    }
  }

  bool _mailsDebounce = false;
  bool _noRefreshMail = false;

  Future<void> onMailRefresh()async{
    if(_noRefreshMail){
      Future.delayed(Duration(seconds: 2), (){
        _noRefreshMail = false;
      });
    }
    await storage.DataCache.checkAndRefreshNetwork();
    if(!storage.DataCache.getHasNetwork() || _mailsDebounce || _noRefreshMail){
      if (!storage.DataCache.getHasNetwork()) {
        if (mounted) {
          isLoadingMails = false;
          setupMails();
        }
        Fluttertoast.showToast(msg: 'Offline mód – gyorsítótárazott üzenetek láthatók.');
      }
      return;
    }
    _mailsDebounce = true;
    if (mailEntries.isEmpty && mounted) {
      setState(() {
        isLoadingMails = true;
      });
    }
    try {
      await fetchMails(force: true);
      await WidgetDataService.updateAllWidgets(
        calendarEntries: calendarEntries,
        periods: periodEntries,
        markbook: markbookEntries,
      );
    } finally {
      isLoadingMails = false;
      _mailsDebounce = false;
      if (mounted) setupMails();
    }
  }

  DateTime getClosestMondayTo(DateTime time){
    if(time.weekday == DateTime.monday){
      return time;
    }
    final result = time.add(Duration(days: 8 - time.weekday));
    return result;
  }

  int calcPassedWeeks() {
    final epochsemester = storage.DataCache.getFirstWeekEpoch()!;
    final now = DateTime.now();
    final determiner = epochsemester > 0 ? DateTime.fromMillisecondsSinceEpoch(epochsemester) : getClosestMondayTo(DateTime(now.year - (now.millisecondsSinceEpoch > DateTime(now.year, 9, 1).millisecondsSinceEpoch ? 0 : 1), 9, 1));
    final yearlessNow = DateTime(1, now.month, now.day);
    final sepOne = DateTime(yearlessNow.year - 1, determiner.month, determiner.day); // first week

    final timepassSinceSepOne = Duration(milliseconds: (yearlessNow.millisecondsSinceEpoch - sepOne.millisecondsSinceEpoch));
    final weeksPassed = timepassSinceSepOne.inDays / 7;
    final userOffset = storage.DataCache.getUserWeekOffset()!;
    int rawWeek = (weeksPassed.floor() + currentWeekOffset + userOffset);
    if (rawWeek <= 0) {
      return ((rawWeek % 52) + 52);
    }
    return ((rawWeek - 1) % 52) + 1;
  }
  
  int calcPassedWeekOffsetless(){
    final epochsemester = storage.DataCache.getFirstWeekEpoch()!;
    final now = DateTime.now();
    final determiner = epochsemester > 0 ? DateTime.fromMillisecondsSinceEpoch(epochsemester) : getClosestMondayTo(DateTime(now.year - (now.millisecondsSinceEpoch > DateTime(now.year, 9, 1).millisecondsSinceEpoch ? 0 : 1), 9, 1));
    final yearlessNow = DateTime(1, now.month, now.day);
    final sepOne = DateTime(yearlessNow.year - 1, determiner.month, determiner.day); // first week

    final timepassSinceSepOne = Duration(milliseconds: (yearlessNow.millisecondsSinceEpoch - sepOne.millisecondsSinceEpoch));
    final weeksPassed = timepassSinceSepOne.inDays / 7;

    return ((weeksPassed.floor() % 52));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      unawaited(WidgetDataService.updateAllWidgets(
        calendarEntries: calendarEntries,
        periods: periodEntries,
        markbook: markbookEntries,
      ));
      return;
    }

    if (state == AppLifecycleState.resumed) {
      Future.microtask(() async {
        await storage.DataCache.checkAndRefreshNetwork();
        if (mounted) {
          _setupCalendar(currentWeekOffset == 1);
          setState(() {
            isCalendarOffline = !storage.DataCache.getHasNetwork();
          });
        }
        await WidgetDataService.updateAllWidgets(
          calendarEntries: calendarEntries,
          periods: periodEntries,
          markbook: markbookEntries,
        );

        if (storage.DataCache.isAutoNetworkAllowed()) {
          await fetchCalendar(allowCache: true, silentRefreshIfOnline: true);
          if (mounted) setupCalendar(currentWeekOffset == 1);
          await fetchMails(force: true);
          if (mounted) setupMails();
          await fetchPeriods(forceOnline: true);
          if (mounted) setupPeriods();
          final taskCounts = await api.TasksRequest.getTaskCounts();
          await api.TasksRequest.getTasks();
          await NotificationCoordinator.checkAndNotifyOfferedGrades(
            hintedSuggestedMarkCount: taskCounts?.numberOfSuggestedMark,
          );
          await WidgetDataService.updateAllWidgets(
            calendarEntries: calendarEntries,
            periods: periodEntries,
            markbook: markbookEntries,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    if (_instance == this) {
      _instance = null;
    }
    _connectivitySubscription?.cancel();
    _calendarTimer?.cancel();
    _mailCheckTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
    calendarEntries.clear();
    mondayCalendar.clear();
    tuesdayCalendar.clear();
    wednessdayCalendar.clear();
    thursdayCalendar.clear();
    fridayCalendar.clear();
    saturdayCalendar.clear();
    sundayCalendar.clear();
    markbookEntries.clear();
    markbookList.clear();
    calendarTabController.dispose();
    paymentsEntries.clear();
    paymentsList.clear();
    periodList.clear();
    periodEntries.clear();
    mailList.clear();
    mailEntries.clear();
    currentMailPageController.dispose();
    for (final c in _dayScrollControllers) {
      c.dispose();
    }
    blurController.dispose();
  }

  static Container getSeparatorLine(BuildContext context){
    return Container(
      width: MediaQuery.of(context).size.width,
      height: 1,
      color: AppColors.getTheme().textColor.withValues(alpha: 0.08),
    );
  }

  void switchView(int to){
    if(currentView == to){
      return;
    }
    setState(() {
      currentView = to;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.getTheme().rootBackground,
      drawer: AppDrawer(
          loggedInUsername: storage.DataCache.getUsername() ?? '',
          loggedInURL: (storage.DataCache.getInstituteUrl() ?? '').replaceAll(RegExp(r'/hallgato/MobileService\.svc'), '').replaceAll("https://", '')
      ),
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Visibility(
                visible: currentView == 0,
                maintainState: true,
                child: CalendarPageWidget(homePage: this, greetText: calendarGreetText, calendarTabs: calendarTabs, calendarTabViews: calendarTabViews)
            ),
            Visibility(
                visible: currentView == 1,
                maintainState: true,
                child: MarkbookPageWidget(homePage: this, totalCredits: totalCredits, totalAvg: totalAvg, totalAvg30: totalAvg30,)
            ),
            Visibility(
                visible: currentView == 2,
                maintainState: true,
                child: PaymentsPageWidget(homePage: this, totalMoney: totalMoney)
            ),
            Visibility(
              visible: currentView == 3,
              maintainState: true,
              child: PeriodsPageWidget(homePage: this, currentSemester: currentSemester),
            ),
            Visibility(
              visible: currentView == 4,
              maintainState: true,
              child: MailsPageWidget(homePage: this),
            ),
            Visibility(
              visible: _showBlur,
              child: AnimatedBuilder(
                animation: blurController,
                builder: (context, widget) {
                  return Positioned.fill(
                    child: BackdropFilter(
                       filter: ImageFilter.blur(sigmaX: blurAnimation.value * 15, sigmaY: blurAnimation.value * 15),
                       child: Container(
                         color: Colors.black.withValues(alpha: blurAnimation.value * 0.4),
                       ),
                     ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: bottomnav.BottomNavigatorWidget(homePage: this),
    );
  }
}

class CalendarPageWidget extends StatefulWidget {
  final HomePageState homePage;
  final String greetText;
  final List<Widget> calendarTabs;
  final List<Widget> calendarTabViews;
  const CalendarPageWidget({
    super.key,
    required this.homePage,
    required this.greetText,
    required this.calendarTabs,
    required this.calendarTabViews,
  });

  @override
  State<CalendarPageWidget> createState() => _CalendarPageWidgetState();
}

class _CalendarPageWidgetState extends State<CalendarPageWidget> {
  double _accumulatedOverscroll = 0.0;
  bool _isSwitchingWeek = false;

  void _handleHorizontalScroll(ScrollNotification notification) {
    if (!widget.homePage.canDoCalendarPaging || _isSwitchingWeek) return;
    if (notification.metrics.axis != Axis.horizontal) return;

    if (notification is OverscrollNotification) {
      _accumulatedOverscroll += notification.overscroll;
    } else if (notification is ScrollUpdateNotification) {
      if (notification.metrics.pixels <= notification.metrics.minScrollExtent && (notification.scrollDelta ?? 0) < 0) {
        _accumulatedOverscroll += notification.scrollDelta!;
      } else if (notification.metrics.pixels >= notification.metrics.maxScrollExtent && (notification.scrollDelta ?? 0) > 0) {
        _accumulatedOverscroll += notification.scrollDelta!;
      }
    } else if (notification is ScrollEndNotification || notification is UserScrollNotification) {
      _accumulatedOverscroll = 0.0;
    }

    if (_accumulatedOverscroll > 45) {
      _isSwitchingWeek = true;
      _accumulatedOverscroll = 0.0;
      widget.homePage.stepCalendarToWeek(next: true, targetDayIndex: 0).whenComplete(() {
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) _isSwitchingWeek = false;
        });
      });
    } else if (_accumulatedOverscroll < -45) {
      _isSwitchingWeek = true;
      _accumulatedOverscroll = 0.0;
      final lastDayIdx = widget.calendarTabs.isNotEmpty ? widget.calendarTabs.length - 1 : 6;
      widget.homePage.stepCalendarToWeek(next: false, targetDayIndex: lastDayIdx).whenComplete(() {
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) _isSwitchingWeek = false;
        });
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final homePage = widget.homePage;

    final now = DateTime.now();
    final mondayThisWeek = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    final int deltaWeeks = homePage.currentWeekOffset - 1;
    final startOfTargetWeek = mondayThisWeek.add(Duration(days: deltaWeeks * 7));
    final endOfTargetWeek = startOfTargetWeek.add(const Duration(days: 6));

    return Column(
      mainAxisAlignment: MainAxisAlignment.start,
      children: <Widget>[
        topnav.TopNavigatorWidget(
          homePage: homePage,
          displayString: AppStrings.getLanguagePack().view_header_Calendar,
          smallHintText: '',
          loggedInUsername: storage.DataCache.getUsername() ?? '',
          loggedInURL: (storage.DataCache.getInstituteUrl() ?? '').replaceAll(RegExp(r'/hallgato/MobileService\.svc'), '').replaceAll("https://", ''),
        ),
        t_table.WeekoffseterElementWidget(
          week: homePage.weeksSinceStart,
          from: startOfTargetWeek,
          to: endOfTargetWeek,
          onBackPressed: homePage.stepCalendarBack,
          onForwardPressed: homePage.stepCalendarForward,
          canDoPaging: homePage.canDoCalendarPaging,
          homePage: homePage,
          isLoading: homePage.isLoadingCalendar,
        ),
        if (!storage.DataCache.getHasNetwork() ||
            storage.DataCache.isDataSavingActiveNow() ||
            homePage.isCalendarOffline)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 2),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: (!storage.DataCache.getHasNetwork() || homePage.isCalendarOffline)
                    ? AppColors.getTheme().errorRed.withValues(alpha: 0.12)
                    : AppColors.getTheme().primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: (!storage.DataCache.getHasNetwork() || homePage.isCalendarOffline)
                      ? AppColors.getTheme().errorRed.withValues(alpha: 0.28)
                      : AppColors.getTheme().primary.withValues(alpha: 0.28),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    (!storage.DataCache.getHasNetwork() || homePage.isCalendarOffline)
                        ? Icons.cloud_off_rounded
                        : Icons.data_saver_on_rounded,
                    size: 14,
                    color: (!storage.DataCache.getHasNetwork() || homePage.isCalendarOffline)
                        ? AppColors.getTheme().errorRed
                        : AppColors.getTheme().primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      (!storage.DataCache.getHasNetwork() || homePage.isCalendarOffline)
                          ? 'Offline mód • Helyi gyorsítótár'
                          : 'Adatforgalom-kímélő mód aktív (Wi-Fi-n szinkronizál)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.getTheme().textColor.withValues(alpha: 0.85),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () => homePage.onCalendarRefresh(false, manual: true),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      child: Text(
                        'Frissítés',
                        style: TextStyle(
                          color: AppColors.getTheme().primary,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          decoration: BoxDecoration(
            color: AppColors.getTheme().textColor.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppColors.getTheme().textColor.withValues(alpha: 0.08),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: TabBar(
                  tabs: widget.calendarTabs,
                  isScrollable: true,
                  tabAlignment: TabAlignment.center,
                  dividerColor: Colors.transparent,
                  controller: homePage.calendarTabController,
                  indicator: UnderlineTabIndicator(
                    borderSide: BorderSide(
                      width: 2.5,
                      color: AppColors.getTheme().onPrimaryContainer,
                    ),
                    insets: const EdgeInsets.symmetric(horizontal: 4),
                  ),
                  indicatorSize: TabBarIndicatorSize.label,
                  labelColor: AppColors.getTheme().onPrimaryContainer,
                  unselectedLabelColor: AppColors.getTheme().textColor.withValues(alpha: 0.5),
                  labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                ),
              ),
              Tooltip(
                message: 'Saját óra / esemény hozzáadása',
                child: Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Material(
                    color: AppColors.getTheme().primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () async {
                        AppHaptics.lightImpact();
                        final changed = await showCustomEventEditorSheet(
                          context,
                          currentWeekOffset: homePage.currentWeekOffset,
                        );
                        if (changed == true) {
                          await homePage.reloadCustomScheduleAndWidgets();
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        child: Icon(
                          Icons.add_rounded,
                          size: 19,
                          color: AppColors.getTheme().primary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: NotificationListener<ScrollNotification>(
            onNotification: (ScrollNotification notification) {
              _handleHorizontalScroll(notification);
              return false;
            },
            child: TabBarView(
              controller: homePage.calendarTabController,
              physics: const BouncingScrollPhysics(),
              children: widget.calendarTabViews,
            ),
          ),
        ),
      ],
    );
  }
}

class MarkbookPageWidget extends StatelessWidget{
  final HomePageState homePage;
  final int totalCredits;
  final double totalAvg;
  final double totalAvg30;
  const MarkbookPageWidget({super.key, required this.homePage, required this.totalCredits, required this.totalAvg, required this.totalAvg30});

  Future<void> onRefresh() async{
    AppHaptics.lightImpact();
    homePage._confettiRefreshRetrigger = true;
    homePage.onMarkbookRefresh();
  }

  List<Widget> _getConfetti(BuildContext context){
    if(homePage._confettiList.isNotEmpty){
      return homePage._confettiList;
    }
    final confettiAmount = 55 + Random().nextInt(30);
    for(int i = 0; i < confettiAmount; i++){
      final r = 100 + Random().nextInt(156);
      final g = 100 + Random().nextInt(156);
      final b = 100 + Random().nextInt(156);
      final confetti = ConfettiHelper(
        confettiColor: Color.fromARGB(255, r, g, b),
        startOffset: Offset(lerpDouble(0, MediaQuery.of(context).size.width, Random().nextDouble())!, lerpDouble(-MediaQuery.of(context).size.height, -50, Random().nextDouble())!),
        startRotation: Random().nextDouble() * 360.0,
        rotationMultiplier: -60 + Random().nextInt(60*2),
        startSize: Size((8 + Random().nextInt(12)).toDouble(), (8 + Random().nextInt(12)).toDouble()),
        offsetMultiplier: -200 + Random().nextInt(200*2),
        startRadius: BorderRadius.only(
          topLeft: Radius.circular(4 + 12 * Random().nextDouble()),
          topRight: Radius.circular(4 + 12 * Random().nextDouble()),
          bottomRight: Radius.circular(4 + 12 * Random().nextDouble()),
          bottomLeft: Radius.circular(4 + 12 * Random().nextDouble()),
        ),
      );
      homePage._confettiHelperList.add(confetti);
      homePage._confettiList.add(
        IgnorePointer(
          child: AnimatedBuilder(
            animation: homePage._confettiController,
            builder: (context, _) {
              return Transform.translate(
                offset: Offset(
                    confetti.startOffset.dx + confetti.offsetMultiplier * homePage._confettiAnimation.value,
                    lerpDouble(confetti.startOffset.dy, confetti.startOffset.dy + MediaQuery.of(context).size.height * 2 + (confetti.offsetMultiplier < 0 ? -confetti.offsetMultiplier : confetti.offsetMultiplier) * 6 * homePage._confettiAnimation.value, homePage._confettiAnimation.value)!
                ),
                child: Transform.rotate(
                  angle: confetti.startRotation + confetti.rotationMultiplier * homePage._confettiAnimation.value,
                  child: Container(
                    decoration: BoxDecoration(
                      color: confetti.confettiColor,
                      borderRadius: confetti.startRadius
                    ),
                    width: confetti.startSize.width,
                    height: confetti.startSize.height,
                  ),
                ),
              );
            }
          ),
        )
      );
    }
    return homePage._confettiList;
  }

  @override
  Widget build(BuildContext context){
    if(homePage._confettiCanBePlayed && homePage._confettiCanGetFreshAnim && homePage._confettiRefreshRetrigger){
      homePage._confettiCanGetFreshAnim = false;
      homePage._confettiRefreshRetrigger = false;
      homePage._confettiController.forward().whenComplete((){
        homePage._confettiCanGetFreshAnim = true;
        homePage._confettiList.clear();
        homePage._confettiHelperList.clear();
        homePage._confettiController.reset();
      });
    }
    return Stack(
      children: [
        Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: <Widget>[
            topnav.TopNavigatorWidget(homePage: homePage, displayString: AppStrings.getLanguagePack().view_header_Subjects, smallHintText: AppStrings.getStringWithParams(AppStrings.getLanguagePack().topheader_subjects_CreditsInSemester, [totalCredits]), loggedInUsername: storage.DataCache.getUsername() ?? '', loggedInURL: (storage.DataCache.getInstituteUrl() ?? '').replaceAll(RegExp(r'/hallgato/MobileService\.svc'), '').replaceAll("https://", '')),
            HomePageState.getSeparatorLine(context),
            Expanded(
                child: RefreshIndicator(
                  onRefresh: onRefresh,
                  child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      scrollDirection: Axis.vertical,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        mainAxisSize: MainAxisSize.max,
                        children: [
                          Visibility(
                            visible: homePage.markbookList.isNotEmpty,
                            child: ProgressSummaryHeader(
                              creditProgress: homePage.creditProgress,
                              semesterWeightedAvg: totalAvg,
                              semesterScholarshipIndex: totalAvg30,
                              semesterCredits: homePage.markbookEntries.fold(0, (sum, e) => sum + e.credit) > 0
                                  ? homePage.markbookEntries.fold(0, (sum, e) => sum + e.credit)
                                  : totalCredits,
                              semesterCompletedCredits: totalCredits,
                              termName: storage.DataCache.getSelectedTermName(),
                            ),
                          ),
                          if (homePage.markbookEntries.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Icon(Icons.library_books_rounded, size: 16, color: AppColors.getTheme().primary),
                                      const SizedBox(width: 6),
                                      Text(
                                        "${homePage.markbookEntries.length} felvett tantárgy",
                                        style: TextStyle(
                                          color: AppColors.getTheme().textColor,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.2,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: AppColors.getTheme().primary.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      "${homePage.markbookEntries.fold(0, (sum, e) => sum + e.credit)} kredit",
                                      style: TextStyle(
                                        color: AppColors.getTheme().primary,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.only(top: 6, bottom: 90),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.start,
                              mainAxisSize: MainAxisSize.max,
                              children: homePage.markbookList.isNotEmpty
                                  ? homePage.markbookList
                                  : (homePage.isLoadingMarkbook
                                      ? <Widget>[
                                          Center(
                                            child: SizedBox(
                                              height: MediaQuery.of(context).size.width < MediaQuery.of(context).size.height ? MediaQuery.of(context).size.width * 0.10 : MediaQuery.of(context).size.height * 0.10,
                                              width: MediaQuery.of(context).size.width < MediaQuery.of(context).size.height ? MediaQuery.of(context).size.width * 0.10 : MediaQuery.of(context).size.height * 0.10,
                                              child: CircularProgressIndicator(
                                                color: AppColors.getTheme().textColor,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 20),
                                          Text(
                                            api.Generic.randomLoadingComment(storage.DataCache.getNeedFamilyFriendlyComments()!),
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                                color: AppColors.getTheme().textColor.withValues(alpha: .2),
                                                fontWeight: FontWeight.w300,
                                                fontSize: 10
                                            ),
                                          )
                                        ]
                                      : <Widget>[
                                          const SizedBox(height: 28),
                                          Center(
                                            child: EmojiRichText(
                                              text: AppStrings.getLanguagePack().markbookPage_Empty,
                                              defaultStyle: TextStyle(
                                                color: AppColors.getTheme().onPrimaryContainer,
                                                fontWeight: FontWeight.w900,
                                                fontSize: 22.0,
                                              ),
                                              emojiStyle: TextStyle(
                                                color: AppColors.getTheme().onPrimaryContainer,
                                                fontSize: 22.0,
                                                fontFamily: "Noto Color Emoji",
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 16),
                                          ElevatedButton.icon(
                                            onPressed: onRefresh,
                                            icon: const Icon(Icons.refresh_rounded, size: 18),
                                            label: const Text("Frissítés"),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: AppColors.getTheme().primary,
                                              foregroundColor: Colors.white,
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                            ),
                                          ),
                                        ])
                            ),
                          ),
                        ],
                      ),
                  )
                )
            ),
          ],
        ),
        Stack(
          children: _getConfetti(context),
        )
      ],
    );
  }
}

class ConfettiHelper{
  final Color confettiColor;
  final Offset startOffset;
  final double startRotation;
  final int rotationMultiplier;
  final Size startSize;
  final int offsetMultiplier;
  final BorderRadius startRadius;

  const ConfettiHelper({required this.startRadius, required this.confettiColor, required this.startOffset, required this.startRotation, required this.rotationMultiplier, required this.startSize, required this.offsetMultiplier});
}

class PaymentsPageWidget extends StatelessWidget{
  final HomePageState homePage;
  final int totalMoney;
  const PaymentsPageWidget({super.key, required this.homePage, required this.totalMoney});

  Future<void> onRefresh() async{
    AppHaptics.lightImpact();
    homePage.onPaymentsRefresh();
  }

  @override
  Widget build(BuildContext context){
    return Column(
      mainAxisAlignment: MainAxisAlignment.start,
      children: <Widget>[
        topnav.TopNavigatorWidget(homePage: homePage, displayString: AppStrings.getLanguagePack().view_header_Payments, smallHintText: AppStrings.getStringWithParams(AppStrings.getLanguagePack().topheader_payments_TotalMoneySpent, [totalMoney]), loggedInUsername: storage.DataCache.getUsername() ?? '', loggedInURL: (storage.DataCache.getInstituteUrl() ?? '').replaceAll(RegExp(r'/hallgato/MobileService\.svc'), '').replaceAll("https://", '')),
        HomePageState.getSeparatorLine(context),
        // Fix Gyűjtőszámla Egyenleg Card a lap tetején
        CollectiveAccountCard(onRefreshRequested: onRefresh),
        // Intelligens színezés kapcsoló kártya a lap tetején
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.getTheme().secondary.withValues(alpha: AppColors.isDarktheme() ? 0.25 : 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.getTheme().secondary.withValues(alpha: AppColors.isDarktheme() ? 0.40 : 0.18),
              ),
            ),
            child: SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
              secondary: Icon(Icons.palette_outlined, color: AppColors.getTheme().primary, size: 22),
              title: Text(
                'Intelligens színezés (+/-)',
                style: TextStyle(
                  color: AppColors.getTheme().textColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              subtitle: Text(
                'Ösztöndíjak és kiadások megkülönböztetése',
                style: TextStyle(
                  color: AppColors.getTheme().textColor.withValues(alpha: 0.60),
                  fontSize: 10.5,
                ),
              ),
              value: storage.DataCache.getEnablePaymentColoring(),
              activeThumbColor: AppColors.getTheme().primary,
              activeTrackColor: AppColors.getTheme().primary.withValues(alpha: 0.35),
              onChanged: (val) async {
                AppHaptics.lightImpact();
                await storage.DataCache.setEnablePaymentColoring(val);
                homePage.refreshPayments();
              },
            ),
          ),
        ),
        Expanded(
            child: RefreshIndicator(
                onRefresh: onRefresh,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  scrollDirection: Axis.vertical,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 90),
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.start,
                        mainAxisSize: MainAxisSize.max,
                        children: homePage.paymentsList.isNotEmpty ? homePage.paymentsList : <Widget>[
                          Center(
                            child: SizedBox(
                              height: MediaQuery.of(context).size.width < MediaQuery.of(context).size.height ? MediaQuery.of(context).size.width * 0.10 : MediaQuery.of(context).size.height * 0.10,
                              width: MediaQuery.of(context).size.width < MediaQuery.of(context).size.height ? MediaQuery.of(context).size.width * 0.10 : MediaQuery.of(context).size.height * 0.10,
                              child: CircularProgressIndicator(
                                color: AppColors.getTheme().textColor,
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            api.Generic.randomLoadingComment(storage.DataCache.getNeedFamilyFriendlyComments()!),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: AppColors.getTheme().textColor.withValues(alpha: .2),
                                fontWeight: FontWeight.w300,
                                fontSize: 10
                            ),
                          )
                        ]
                    ),
                  ),
                )
            )
        ),
      ],
    );
  }
}

class PeriodsPageWidget extends StatelessWidget{
  final HomePageState homePage;
  final int currentSemester;
  const PeriodsPageWidget({super.key, required this.homePage, required this.currentSemester});

  Future<void> onRefresh() async{
    AppHaptics.lightImpact();
    homePage.onPeriodsRefresh();
  }

  @override
  Widget build(BuildContext context){
    return Column(
      mainAxisAlignment: MainAxisAlignment.start,
      children: <Widget>[
        topnav.TopNavigatorWidget(homePage: homePage, displayString: AppStrings.getLanguagePack().view_header_Periods, smallHintText: AppStrings.getStringWithParams(AppStrings.getLanguagePack().topheader_periods_MainHeader, [homePage.countActivePeriods, AppStrings.getLanguagePack().topheader_periods_ActiveText, homePage.countFuturePeriods, AppStrings.getLanguagePack().topheader_periods_FutureText, homePage.countExpiredPeriods, AppStrings.getLanguagePack().topheader_periods_ExpiredText]), loggedInUsername: storage.DataCache.getUsername() ?? '', loggedInURL: (storage.DataCache.getInstituteUrl() ?? '').replaceAll(RegExp(r'/hallgato/MobileService\.svc'), '').replaceAll("https://", '')),
        HomePageState.getSeparatorLine(context),
        Expanded(
            child: RefreshIndicator(
                onRefresh: onRefresh,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  scrollDirection: Axis.vertical,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 90),
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.start,
                        mainAxisSize: MainAxisSize.max,
                        children: homePage.periodList.isNotEmpty ? homePage.periodList : <Widget>[
                          Center(
                            child: SizedBox(
                              height: MediaQuery.of(context).size.width < MediaQuery.of(context).size.height ? MediaQuery.of(context).size.width * 0.10 : MediaQuery.of(context).size.height * 0.10,
                              width: MediaQuery.of(context).size.width < MediaQuery.of(context).size.height ? MediaQuery.of(context).size.width * 0.10 : MediaQuery.of(context).size.height * 0.10,
                              child: CircularProgressIndicator(
                                color: AppColors.getTheme().textColor,
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            api.Generic.randomLoadingComment(storage.DataCache.getNeedFamilyFriendlyComments()!),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: AppColors.getTheme().textColor.withValues(alpha: .2),
                                fontWeight: FontWeight.w300,
                                fontSize: 10
                            ),
                          )
                        ]
                    ),
                  ),
                )
            )
        ),
      ],
    );
  }
}

class MailsPageWidget extends StatelessWidget{
  final HomePageState homePage;
  const MailsPageWidget({super.key, required this.homePage});

  Future<void> onRefresh() async{
    AppHaptics.lightImpact();
    homePage.onMailRefresh();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.start,
      children: <Widget>[
        topnav.TopNavigatorWidget(homePage: homePage, displayString: AppStrings.getLanguagePack().view_header_Messages, smallHintText: AppStrings.getStringWithParams(AppStrings.getLanguagePack().topheader_messages_UnreadMessages, [homePage.unreadMailCount]), loggedInUsername: storage.DataCache.getUsername() ?? '', loggedInURL: (storage.DataCache.getInstituteUrl() ?? '').replaceAll(RegExp(r'/hallgato/MobileService\.svc'), '').replaceAll("https://", '')),
                HomePageState.getSeparatorLine(context),
                if (homePage.mailEntries.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.getTheme().textColor.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppColors.getTheme().textColor.withValues(alpha: 0.08),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              homePage.unreadMailCount > 0 ? Icons.mark_email_unread_rounded : Icons.mark_email_read_rounded,
                              size: 18,
                              color: homePage.unreadMailCount > 0 ? AppColors.getTheme().primary : AppColors.getTheme().currentClassGreen,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              homePage.unreadMailCount > 0
                                  ? AppStrings.getStringWithParams(AppStrings.getLanguagePack().topmenu_UnreadMessagesBadge, [homePage.unreadMailCount])
                                  : AppStrings.getLanguagePack().topmenu_NoUnreadMessages,
                              style: TextStyle(
                                color: AppColors.getTheme().textColor,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        if (homePage.unreadMailCount > 0)
                          InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () async {
                              AppHaptics.lightImpact();
                              await homePage.markAllMailsAsRead();
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppColors.getTheme().primary.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.getTheme().primary,
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.done_all_rounded,
                                    size: 16,
                                    color: AppColors.getTheme().primary,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    AppStrings.getLanguagePack().messagePage_MarkAllAsRead,
                                    style: TextStyle(
                                      color: AppColors.getTheme().primary,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                Expanded(
                    child: RefreshIndicator(
                        onRefresh: onRefresh,
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          scrollDirection: Axis.vertical,
                          controller: homePage.currentMailPageController,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 6, bottom: 90),
                            child: Column(
                                mainAxisAlignment: MainAxisAlignment.start,
                                mainAxisSize: MainAxisSize.max,
                                children: homePage.mailList.isNotEmpty
                                    ? homePage.mailList
                                    : (homePage.isLoadingMails
                                        ? <Widget>[
                                            Center(
                                              child: SizedBox(
                                                height: MediaQuery.of(context).size.width < MediaQuery.of(context).size.height ? MediaQuery.of(context).size.width * 0.10 : MediaQuery.of(context).size.height * 0.10,
                                                width: MediaQuery.of(context).size.width < MediaQuery.of(context).size.height ? MediaQuery.of(context).size.width * 0.10 : MediaQuery.of(context).size.height * 0.10,
                                                child: CircularProgressIndicator(
                                                  color: AppColors.getTheme().textColor,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 20),
                                            Text(
                                              api.Generic.randomLoadingComment(storage.DataCache.getNeedFamilyFriendlyComments()!),
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                  color: AppColors.getTheme().textColor.withValues(alpha: .2),
                                                  fontWeight: FontWeight.w300,
                                                  fontSize: 10
                                              ),
                                            )
                                          ]
                                        : <Widget>[
                                            const SizedBox(height: 28),
                                            Center(
                                              child: EmojiRichText(
                                                text: AppStrings.getLanguagePack().messagePage_Empty,
                                                defaultStyle: TextStyle(
                                                  color: AppColors.getTheme().onPrimaryContainer,
                                                  fontWeight: FontWeight.w900,
                                                  fontSize: 22.0,
                                                ),
                                                emojiStyle: TextStyle(
                                                  color: AppColors.getTheme().onPrimaryContainer,
                                                  fontSize: 22.0,
                                                  fontFamily: "Noto Color Emoji",
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 16),
                                            ElevatedButton.icon(
                                              onPressed: onRefresh,
                                              icon: const Icon(Icons.refresh_rounded, size: 18),
                                              label: const Text("Frissítés"),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: AppColors.getTheme().primary,
                                                foregroundColor: Colors.white,
                                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                              ),
                                            ),
                                          ])
                            ),
                          ),
                        )
                    )
                ),
              ],
            );
  }
}