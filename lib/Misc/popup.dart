import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:linked_scroll_controller/linked_scroll_controller.dart';
import 'package:jupiter/Pages/main_page.dart';
import 'package:jupiter/colors.dart';
import 'package:jupiter/haptics.dart';
import 'package:jupiter/language.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../API/api_coms.dart' as api;
import '../MailElements/mail_element_widget.dart';
import '../TimetableElements/timetable_element_widget.dart';
import '../notifications.dart';
import '../storage.dart' as storage;
import 'emojirich_text.dart';

typedef Callback = void Function(dynamic);

class PopupWidgetHandler{
  static bool _hasPopupActive = false;
  static PopupWidgetHandler? _instance;
  bool _inUse = false;
  final linkedScroller = LinkedScrollControllerGroup();
  late ScrollController scrollController;

  final Callback callback;
  final VoidCallback? onCloseCallback;

  final int mode;

  AnimationController? widgetAnimController;

  static Duration animDuration = const Duration(milliseconds: 350);

  PopupWidgetHandler({required this.mode, required this.callback, this.onCloseCallback}){
    if(_hasPopupActive){
      return;
    }
    _instance = this;
    scrollController = linkedScroller.addAndGet();
  }

  bool _closeCallbackFired = false;
  bool hasListener = false;
  VoidCallback? _closeBlurCallback;

  void _fireCloseCallbackOnce() {
    if (_closeCallbackFired) return;
    _closeCallbackFired = true;
    onCloseCallback?.call();
  }

  static void doPopup(BuildContext context, {VoidCallback? blur, VoidCallback? closeBlur}){
    if(_instance == null || _instance!._inUse || PopupWidgetHandler._hasPopupActive){
      return;
    }
    final activeInstance = _instance!;
    activeInstance._closeBlurCallback = closeBlur;
    activeInstance._closeCallbackFired = false;
    PopupWidgetHandler._hasPopupActive = true;
    activeInstance._inUse = true;

    if(blur == null){
      HomePageState.showBlurPopup(true);
    }
    else{
      blur();
    }
    AppHaptics.lightImpact();

    PackageInfo.fromPlatform().then((pinfo){
      if (!context.mounted) {
        activeInstance._inUse = false;
        PopupWidgetHandler._hasPopupActive = false;
        if (activeInstance._closeBlurCallback == null) {
          HomePageState.showBlurPopup(false);
        } else {
          activeInstance._closeBlurCallback!();
        }
        return;
      }
      Navigator.of(context).push(
          PageRouteBuilder(
              pageBuilder: (context, anim, anim2) => PopupWidgetState(topPadding: MediaQuery.of(context).padding, mode: activeInstance.mode, pinfo: pinfo),
              opaque: false,
              barrierDismissible: true,
              transitionDuration: PopupWidgetHandler.animDuration,
              reverseTransitionDuration: Duration.zero,
              fullscreenDialog: true,
              transitionsBuilder: (_, __, ___, widget){
                return widget;
              }
          )
      );
    }).catchError((_) {
      activeInstance._inUse = false;
      PopupWidgetHandler._hasPopupActive = false;
      if (activeInstance._closeBlurCallback == null) {
        HomePageState.showBlurPopup(false);
      } else {
        activeInstance._closeBlurCallback!();
      }
    });
  }

  static void closePopup(BuildContext context){
    if(_instance == null || !_instance!._inUse){
      PopupWidgetHandler._hasPopupActive = false;
      return;
    }
    final activeInstance = _instance!;
    activeInstance._inUse = false;
    PopupWidgetHandler._hasPopupActive = false;
    if(activeInstance.widgetAnimController != null){
      activeInstance.widgetAnimController!.reverse(from: 1).whenComplete((){
        Future.delayed(Duration.zero, (){
          if (context.mounted && Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          }
        });
      });
    }

    if(activeInstance._closeBlurCallback == null){
      HomePageState.showBlurPopup(false);
    }
    else{
      activeInstance._closeBlurCallback!();
    }

    activeInstance._fireCloseCallbackOnce();
  }
}

class PopupWidgetState extends StatefulWidget{
  const PopupWidgetState({super.key, required this.topPadding, required this.mode, required this.pinfo});

  final EdgeInsets topPadding;
  final int mode;
  final PackageInfo? pinfo;

  @override
  State<StatefulWidget> createState() => PopupWidget();
}

class PopupWidget extends State<PopupWidgetState> with TickerProviderStateMixin{

  late AnimationController popupController;
  late Animation<double> poppuAnimation;

  late String _mailId;
  late String _mailTitle;
  late String _mailFallbackText;
  bool _isMailMuted = false;

  @override
  void initState() {
    super.initState();
    _mailId = MailPopupDisplayTexts.mailID;
    _mailTitle = MailPopupDisplayTexts.title;
    _mailFallbackText = MailPopupDisplayTexts.description.map((e) => e.toPlainText()).join();
    if (widget.mode == 3 && _mailId.isNotEmpty) {
      storage.DataCache.isMailConversationMuted(_mailId).then((muted) {
        if (mounted) {
          setState(() {
            _isMailMuted = muted;
          });
        }
      });
    }

    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarIconBrightness: AppColors.isDarktheme() ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: AppColors.getTheme().navbarNavibarColor,
      statusBarColor: AppColors.getTheme().navbarStatusBarColor,
    ));

    popupController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    poppuAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
          parent: popupController, curve: Curves.easeInOutCubic),
    );
    PopupWidgetHandler._instance?.widgetAnimController = popupController;
    popupController.forward(from: 0);
  }

  @override
  void dispose() {
    PopupWidgetHandler._hasPopupActive = false;
    if (PopupWidgetHandler._instance != null) {
      PopupWidgetHandler._instance!._inUse = false;
      PopupWidgetHandler._instance!._fireCloseCallbackOnce();
      if (PopupWidgetHandler._instance!._closeBlurCallback != null) {
        PopupWidgetHandler._instance!._closeBlurCallback!();
      } else {
        HomePageState.showBlurPopup(false);
      }
    }
    popupController.dispose();
    super.dispose();
  }

  int selectionValue = -1;
  Future<String>? _mailContentFuture;
  String? _loadedMailFutureId;

  Future<String> _getOrStartMailContentFuture() {
    if (_mailContentFuture == null || _loadedMailFutureId != _mailId) {
      _loadedMailFutureId = _mailId;
      _mailContentFuture = api.MailRequest.getMailContent(
        _mailId,
        _mailFallbackText,
      );
    }
    return _mailContentFuture!;
  }

  void _retryMailContentFuture() {
    setState(() {
      _loadedMailFutureId = _mailId;
      _mailContentFuture = api.MailRequest.getMailContent(
        _mailId,
        _mailFallbackText,
      );
    });
  }

  
  Widget _buildActionButton({
    required BuildContext context,
    required String text,
    required VoidCallback onPressed,
    Color? customColor,
  }) {
    final theme = AppColors.getTheme();
    final primaryColor = customColor ?? theme.primary;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withValues(alpha: 0.15),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: TextButton(
        onPressed: onPressed,
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.all(primaryColor.withValues(alpha: 0.16)),
          overlayColor: WidgetStateProperty.all(primaryColor.withValues(alpha: 0.25)),
          shape: WidgetStateProperty.all(RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: primaryColor.withValues(alpha: 0.40),
              width: 1.2,
            ),
          )),
          padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 40, vertical: 14)),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: theme.onPrimaryContainer,
            fontWeight: FontWeight.w800,
            fontSize: 16.0,
            letterSpacing: 0.3,
          ),
        ),
      ),
    );
  }

  List<Widget> getWidgets(int mode){
    List<Widget> list = <Widget>[];
    switch (mode){
      case 0:
        list.add(EmojiRichText(
          text: AppStrings.getLanguagePack().popup_case0_GhostGradeHeader,
          defaultStyle: TextStyle(
            color: AppColors.getTheme().textColor,
            fontWeight: FontWeight.w500,
            fontSize: 22.0,
          ),
          emojiStyle: TextStyle(
              color: AppColors.getTheme().textColor,
              fontSize: 19.0,
              fontFamily: "Noto Color Emoji"
          ),
        ));
        list.add(const SizedBox(height: 3));
        list.add(Container(
          color: AppColors.getTheme().textColor.withValues(alpha: 0.3),
          margin: const EdgeInsets.symmetric(vertical: 10),
          height: 2,
        ));
        list.add(const SizedBox(height: 20));
        if(selectionValue == -1) {
          list.add(Text(
            AppStrings.getLanguagePack().popup_case0_SelectGrade,
            style: TextStyle(
                color: AppColors.getTheme().textColor.withValues(alpha: .7),
                fontSize: 15,
                fontWeight: FontWeight.w400
            ),
          ));
        }
        list.add(
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(
                  decelerationRate: ScrollDecelerationRate.fast
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: (){
                      if(!PopupWidgetHandler._instance!._inUse || !mounted){
                        return;
                      }
                      AppHaptics.lightImpact();
                      setState(() {
                        selectionValue = 0;
                      });
                    },
                    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
                    icon: Text(
                      '1',
                      style: TextStyle(
                          color: selectionValue == -1 || selectionValue == 0 ? AppColors.getTheme().grade1 : AppColors.getTheme().grade1.withValues(alpha: .4),
                          fontSize: 30,
                          fontWeight: selectionValue != -1 && selectionValue == 0 ? FontWeight.w800 : FontWeight.normal
                      ),
                    ),
                    color: AppColors.getTheme().grade1,
                    enableFeedback: true,
                  ),
                  IconButton(
                    onPressed: (){
                      if(!PopupWidgetHandler._instance!._inUse || !mounted){
                        return;
                      }
                      AppHaptics.lightImpact();
                      setState(() {
                        selectionValue = 1;
                      });
                    },
                    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
                    icon: Text(
                      '2',
                      style: TextStyle(
                          color: selectionValue == -1 || selectionValue == 1 ? AppColors.getTheme().grade2 : AppColors.getTheme().grade2.withValues(alpha: .4),
                          fontSize: 30,
                          fontWeight: selectionValue != -1 && selectionValue == 1 ? FontWeight.w800 : FontWeight.normal
                      ),
                    ),
                    color: AppColors.getTheme().grade2,
                    enableFeedback: true,
                  ),
                  IconButton(
                    onPressed: (){
                      if(!PopupWidgetHandler._instance!._inUse || !mounted){
                        return;
                      }
                      AppHaptics.lightImpact();
                      setState(() {
                        selectionValue = 2;
                      });
                    },
                    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
                    icon: Text(
                      '3',
                      style: TextStyle(
                          color: selectionValue == -1 || selectionValue == 2 ? AppColors.getTheme().grade3 : AppColors.getTheme().grade3.withValues(alpha: .4),
                          fontSize: 30,
                          fontWeight: selectionValue != -1 && selectionValue == 2 ? FontWeight.w800 : FontWeight.normal
                      ),
                    ),
                    color: AppColors.getTheme().grade3,
                    enableFeedback: true,
                  ),
                  IconButton(
                    onPressed: (){
                      if(!PopupWidgetHandler._instance!._inUse || !mounted){
                        return;
                      }
                      AppHaptics.lightImpact();
                      setState(() {
                        selectionValue = 3;
                      });
                    },
                    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
                    icon: Text(
                      '4',
                      style: TextStyle(
                          color: selectionValue == -1 || selectionValue == 3 ? AppColors.getTheme().grade4 : AppColors.getTheme().grade4.withValues(alpha: .4),
                          fontSize: 30,
                          fontWeight: selectionValue != -1 && selectionValue == 3 ? FontWeight.w800 : FontWeight.normal
                      ),
                    ),
                    color: AppColors.getTheme().grade4,
                    enableFeedback: true,
                  ),
                  IconButton(
                    onPressed: (){
                      if(!PopupWidgetHandler._instance!._inUse || !mounted){
                        return;
                      }
                      AppHaptics.lightImpact();
                      setState(() {
                        selectionValue = 4;
                      });
                    },
                    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
                    icon: Text(
                      '5',
                      style: TextStyle(
                          color: selectionValue == -1 || selectionValue == 4 ? AppColors.getTheme().grade5 : AppColors.getTheme().grade5.withValues(alpha: .4),
                          fontSize: 30,
                          fontWeight: selectionValue != -1 && selectionValue == 4 ? FontWeight.w800 : FontWeight.normal
                      ),
                    ),
                    color: AppColors.getTheme().grade5,
                    enableFeedback: true,
                  ),
                ],
              ),
            )
        );
        list.add(const SizedBox(height: 24));
        list.add(_buildActionButton(
          context: context,
          text: AppStrings.getLanguagePack().popup_caseAll_OkButton,
          onPressed: () {
            if(!PopupWidgetHandler._instance!._inUse || !mounted) return;
            PopupWidgetHandler._instance!.callback(selectionValue);
            PopupWidgetHandler.closePopup(context);
            AppHaptics.lightImpact();
          },
        ));

        return list;

      case 3:
        list.add(Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: EmojiRichText(
                text: AppStrings.getLanguagePack().popup_case3_MessagesHeader,
                defaultStyle: TextStyle(
                  color: AppColors.getTheme().textColor,
                  fontWeight: FontWeight.w500,
                  fontSize: 22.0,
                ),
                emojiStyle: TextStyle(
                  color: AppColors.getTheme().textColor,
                  fontSize: 19.0,
                  fontFamily: "Noto Color Emoji",
                ),
              ),
            ),
            if (_mailId.isNotEmpty) ...[
              const SizedBox(width: 8),
              IconButton(
                tooltip: _isMailMuted
                    ? 'Beszélgetés értesítéseinek visszakapcsolása'
                    : 'Beszélgetés értesítéseinek némítása',
                onPressed: () async {
                  AppHaptics.lightImpact();
                  final nowMuted = await storage.DataCache.toggleMailConversationMuted(_mailId);
                  if (nowMuted) {
                    await AppNotifications.cancelMailNotification(_mailId);
                  }
                  if (mounted) {
                    setState(() {
                      _isMailMuted = nowMuted;
                    });
                  }
                  HomePageState.refreshMailsUI();
                },
                icon: Icon(
                  _isMailMuted
                      ? Icons.notifications_off_rounded
                      : Icons.notifications_active_outlined,
                  color: _isMailMuted
                      ? AppColors.getTheme().textColor.withValues(alpha: 0.55)
                      : AppColors.getTheme().primary,
                  size: 21,
                ),
              ),
            ],
          ],
        ));
        list.add(const SizedBox(height: 3));
        list.add(Container(
          color: AppColors.getTheme().textColor.withValues(alpha: 0.3),
          margin: const EdgeInsets.symmetric(vertical: 10),
          height: 2,
        ));

        list.add(SelectableText.rich(
          TextSpan(
            text: _mailTitle,
            style: TextStyle(
                color: AppColors.getTheme().onPrimaryContainer,
                fontWeight: FontWeight.w600,
                fontSize: 20
            ),
          ),
          textAlign: TextAlign.start,
        ));
        list.add(const SizedBox(height: 20));
        list.add(FutureBuilder<String>(
          future: _getOrStartMailContentFuture(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox(
                  height: 100,
                  child: Center(child: CircularProgressIndicator())
              );
            }
            if (snapshot.hasError) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.getTheme().errorRed.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.getTheme().errorRed.withValues(alpha: 0.3)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      "Az üzenet szövege jelenleg nem tölthető be.\n(${snapshot.error})",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.getTheme().errorRed, fontSize: 13),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      onPressed: _retryMailContentFuture,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text("Újrapróbálás"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.getTheme().primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ],
                ),
              );
            }

            return SelectableText.rich(
              TextSpan(
                children: api.Generic.textToInlineSpan(snapshot.data ?? "Üres üzenet."),
                style: TextStyle(
                    color: AppColors.getTheme().textColor,
                    fontWeight: FontWeight.w400,
                    fontSize: 14
                ),
              ),
              textAlign: TextAlign.start,
            );
          },
        ));

        list.add(const SizedBox(height: 20));
        list.add(TextButton(
          onPressed: (){
            if(PopupWidgetHandler._instance == null || !PopupWidgetHandler._instance!._inUse || !mounted){
              return;
            }
            PopupWidgetHandler._instance!.callback(null);
            PopupWidgetHandler.closePopup(context);
            AppHaptics.lightImpact();
            unawaited(AppNotifications.cancelMailNotification(_mailId));
          },
          style: ButtonStyle(
            backgroundColor: WidgetStateProperty.all(AppColors.getTheme().textColor.withValues(alpha: .1)),
            overlayColor: WidgetStateProperty.all(AppColors.getTheme().textColor.withValues(alpha: .05)),
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 45, vertical: 15),
            child: Text(AppStrings.getLanguagePack().popup_caseAll_OkButton,
              style: TextStyle(
                color: AppColors.getTheme().onPrimaryContainer,
                fontWeight: FontWeight.w900,
                fontSize: 18.0,
              ),
            ),
          ),
        ));
        return list;
      case 4:
        list.add(EmojiRichText(
          text: AppStrings.getLanguagePack().popup_case4_SubjectInfo,
          defaultStyle: TextStyle(
            color: AppColors.getTheme().textColor,
            fontWeight: FontWeight.w600,
            fontSize: 22.0,
          ),
          emojiStyle: TextStyle(
              color: AppColors.getTheme().textColor,
              fontSize: 19.0,
              fontFamily: "Noto Color Emoji"
          ),
        ));
        list.add(Container(
          color: AppColors.getTheme().textColor.withValues(alpha: 0.12),
          margin: const EdgeInsets.symmetric(vertical: 12),
          height: 1.2,
        ));
        final entry = TimetableCurrentlySelected.entry;
        final theme = AppColors.getTheme();
        list.add(SelectableText(
          entry!.title,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: theme.textColor,
            fontWeight: FontWeight.bold,
            fontSize: 18.5,
          ),
        ));
        list.add(const SizedBox(height: 16));

        Widget buildDetailCard({
          required IconData icon,
          required String label,
          required String value,
          Color? accentColor,
        }) {
          final col = accentColor ?? theme.primary;
          return Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: theme.textColor.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: theme.textColor.withValues(alpha: 0.08),
                width: 1.0,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: col.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: col, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          color: theme.textColor.withValues(alpha: 0.5),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SelectableText(
                        value,
                        style: TextStyle(
                          color: theme.textColor,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        if (entry.teacher.trim().isNotEmpty && entry.teacher != 'Nincs megadva' && entry.teacher != 'Nincs tanár') {
          list.add(buildDetailCard(
            icon: Icons.person_rounded,
            label: "Oktató",
            value: entry.teacher,
            accentColor: theme.onPrimaryContainer,
          ));
        }

        if (entry.courseType != null && entry.courseType!.trim().isNotEmpty && entry.courseType != '-') {
          list.add(buildDetailCard(
            icon: Icons.menu_book_rounded,
            label: "Típus",
            value: entry.courseType!,
            accentColor: theme.currentClassGreen,
          ));
        }

        if (entry.location.trim().isNotEmpty && entry.location != 'NULL' && entry.location != 'Nincs megadva') {
          list.add(buildDetailCard(
            icon: Icons.location_on_rounded,
            label: "Terem / Helyszín",
            value: entry.location,
            accentColor: theme.roomHighlightColor,
          ));
        }

        final timeStart = DateTime.fromMillisecondsSinceEpoch(entry.startEpoch);
        final timeEnd = DateTime.fromMillisecondsSinceEpoch(entry.endEpoch);
        list.add(buildDetailCard(
          icon: Icons.access_time_filled_rounded,
          label: "Időtartam",
          value: '${timeStart.hour.toString().padLeft(2, '0')}:${timeStart.minute.toString().padLeft(2, '0')} - ${timeEnd.hour.toString().padLeft(2, '0')}:${timeEnd.minute.toString().padLeft(2, '0')}',
          accentColor: theme.primary,
        ));

        list.add(const SizedBox(height: 24));
        list.add(_buildActionButton(
          context: context,
          text: AppStrings.getLanguagePack().popup_caseAll_OkButton,
          onPressed: () {
            if(!PopupWidgetHandler._instance!._inUse || !mounted) return;
            PopupWidgetHandler._instance!.callback(null);
            PopupWidgetHandler.closePopup(context);
            AppHaptics.lightImpact();
          },
        ));
        return list;

      case 5:
        list.add(EmojiRichText(
          text: AppStrings.getLanguagePack().popup_case5_ExamInfo,
          defaultStyle: TextStyle(
            color: AppColors.getTheme().textColor,
            fontWeight: FontWeight.w600,
            fontSize: 22.0,
          ),
          emojiStyle: TextStyle(
              color: AppColors.getTheme().textColor,
              fontSize: 19.0,
              fontFamily: "Noto Color Emoji"
          ),
        ));
        list.add(Container(
          color: AppColors.getTheme().textColor.withValues(alpha: 0.12),
          margin: const EdgeInsets.symmetric(vertical: 12),
          height: 1.2,
        ));
        final entryExam = TimetableCurrentlySelected.entry;
        final themeExam = AppColors.getTheme();
        list.add(SelectableText(
          entryExam!.title,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: themeExam.textColor,
            fontWeight: FontWeight.bold,
            fontSize: 18.5,
          ),
        ));
        list.add(const SizedBox(height: 16));

        Widget buildExamDetailCard({
          required IconData icon,
          required String label,
          required String value,
          Color? accentColor,
        }) {
          final col = accentColor ?? themeExam.primary;
          return Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: themeExam.textColor.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: themeExam.textColor.withValues(alpha: 0.08),
                width: 1.0,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: col.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: col, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          color: themeExam.textColor.withValues(alpha: 0.5),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SelectableText(
                        value,
                        style: TextStyle(
                          color: themeExam.textColor,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        if (entryExam.subjectCode.trim().isNotEmpty && entryExam.subjectCode != '-') {
          list.add(buildExamDetailCard(
            icon: Icons.tag_rounded,
            label: "Tárgykód",
            value: entryExam.subjectCode,
            accentColor: themeExam.onPrimaryContainer,
          ));
        }

        if (entryExam.location.trim().isNotEmpty && entryExam.location != 'NULL' && entryExam.location != 'Nincs megadva') {
          list.add(buildExamDetailCard(
            icon: Icons.location_on_rounded,
            label: "Terem / Helyszín",
            value: entryExam.location,
            accentColor: themeExam.roomHighlightColor,
          ));
        }

        final timeStartExam = DateTime.fromMillisecondsSinceEpoch(entryExam.startEpoch);
        list.add(buildExamDetailCard(
          icon: Icons.access_time_filled_rounded,
          label: "Kezdés",
          value: '${timeStartExam.hour.toString().padLeft(2, '0')}:${timeStartExam.minute.toString().padLeft(2, '0')}',
          accentColor: themeExam.errorRed,
        ));

        list.add(const SizedBox(height: 24));
        list.add(_buildActionButton(
          context: context,
          text: AppStrings.getLanguagePack().popup_caseAll_OkButton,
          onPressed: () {
            if(!PopupWidgetHandler._instance!._inUse || !mounted) return;
            PopupWidgetHandler._instance!.callback(null);
            PopupWidgetHandler.closePopup(context);
            AppHaptics.lightImpact();
          },
        ));
        return list;
      case 8:
        list.add(EmojiRichText(
          text: AppStrings.popupLangPrev_Header,
          defaultStyle: TextStyle(
            color: AppColors.getTheme().textColor,
            fontWeight: FontWeight.w500,
            fontSize: 22.0,
          ),
          emojiStyle: TextStyle(
              color: AppColors.getTheme().textColor,
              fontSize: 19.0,
              fontFamily: "Noto Color Emoji"
          ),
        ));
        list.add(const SizedBox(height: 3));
        list.add(Container(
          color: AppColors.getTheme().textColor.withValues(alpha: 0.3),
          margin: const EdgeInsets.symmetric(vertical: 10),
          height: 2,
        ));
        list.add(EmojiRichText(
          text: AppStrings.popupLangPrev_Description,
          defaultStyle: TextStyle(
            color: AppColors.getTheme().textColor,
            fontWeight: FontWeight.w500,
            fontSize: 14.0,
          ),
          emojiStyle: TextStyle(
              color: AppColors.getTheme().textColor,
              fontSize: 14.0,
              fontFamily: "Noto Color Emoji"
          ),
        ));
        list.add(const SizedBox(height: 24));
        list.add(_buildActionButton(
          context: context,
          text: AppStrings.popupLangPrev_Button,
          onPressed: () {
            if(!PopupWidgetHandler._instance!._inUse || !mounted) return;
            PopupWidgetHandler._instance!.callback(null);
            PopupWidgetHandler.closePopup(context);
            AppHaptics.lightImpact();
          },
        ));
        return list;
      case 9: // 2FA Mód
        list.add(Text(
          AppStrings.getLanguagePack().popup_2fa_title,
          style: TextStyle(
            color: AppColors.getTheme().textColor,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ));
        list.add(const SizedBox(height: 10));
        list.add(Text(
          AppStrings.getLanguagePack().popup_2fa_desc,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.getTheme().textColor.withValues(alpha: 0.7),
            fontSize: 14,
          ),
        ));
        list.add(const SizedBox(height: 25));
        list.add(TextField(
          autofocus: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.getTheme().textColor,
            fontSize: 28,
            letterSpacing: 8,
            fontWeight: FontWeight.bold,
          ),
          decoration: InputDecoration(
            counterText: "",
            filled: true,
            fillColor: AppColors.getTheme().textColor.withValues(alpha: 0.05),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: AppColors.getTheme().textColor.withValues(alpha: 0.15),
                width: 1.2,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: AppColors.getTheme().primary,
                width: 1.8,
              ),
            ),
          ),
          onChanged: (val) {
            if (val.length == 6) {
              PopupWidgetHandler._instance!.callback(val);
            }
          },
        ));
        list.add(const SizedBox(height: 15));
        list.add(Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(
              onPressed: () {
                PopupWidgetHandler.closePopup(context);
              },
              style: ButtonStyle(
                padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 24, vertical: 10)),
                shape: WidgetStateProperty.all(RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: AppColors.getTheme().textColor.withValues(alpha: 0.20),
                    width: 1.0,
                  ),
                )),
              ),
              child: Text(
                AppStrings.getLanguagePack().popup_2fa_cancel,
                style: TextStyle(
                  color: AppColors.getTheme().textColor.withValues(alpha: 0.75),
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ));
        return list;
      default:
        list.add(EmojiRichText(
          text: AppStrings.getLanguagePack().popup_caseDefault_InvalidPopupState,
          defaultStyle: TextStyle(
            color: AppColors.getTheme().textColor,
            fontWeight: FontWeight.w500,
            fontSize: 22.0,
          ),
          emojiStyle: TextStyle(
              color: AppColors.getTheme().textColor,
              fontSize: 19.0,
              fontFamily: "Noto Color Emoji"
          ),
        ));
        list.add(const SizedBox(height: 24));
        list.add(_buildActionButton(
          context: context,
          text: AppStrings.getLanguagePack().popup_caseAll_OkButton,
          onPressed: () {
            if(!PopupWidgetHandler._instance!._inUse || !mounted) return;
            PopupWidgetHandler._instance!.callback(null);
            PopupWidgetHandler.closePopup(context);
            AppHaptics.lightImpact();
          },
        ));
        return list;
    }
  }

  Widget getPopup(BuildContext context){
    return Material(
      type: MaterialType.transparency,
      child: GestureDetector(
        onTap: (){
          PopupWidgetHandler.closePopup(context);
        },
        behavior: HitTestBehavior.deferToChild,
        child: PopScope(
          canPop: false,
          onPopInvokedWithResult: (bool didPop, dynamic result) { // <-- DYNAMIC RESULT
            if (didPop) return;
            PopupWidgetHandler.closePopup(context);
          },
          child: Stack(
            alignment: Alignment.center,
            children: [
              SafeArea(
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: mounted
                        ? (MediaQuery.of(context).viewInsets.bottom + 8)
                        : 8,
                  ),
                  child: Center(
                    child: GestureDetector(
                      onTap: () {}, // Prevent taps inside dialog from closing it
                      child: Container(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.of(context).size.height * 0.82,
                          maxWidth: 520,
                        ),
                        margin: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
                        decoration: BoxDecoration(
                          color: AppColors.getTheme().rootBackground,
                          borderRadius: const BorderRadius.all(Radius.circular(22)),
                          border: Border.all(
                            color: AppColors.getTheme().textColor.withValues(alpha: 0.12),
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.35),
                              blurRadius: 25,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          controller: PopupWidgetHandler._instance!.scrollController,
                          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 14),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            mainAxisAlignment: MainAxisAlignment.start,
                            children: getWidgets(PopupWidgetHandler._instance!.mode),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
        animation: popupController,
        builder: (context, _) {
          return Transform.scale(
              scale: poppuAnimation.value,
              child: getPopup(context)
          );
        }
    );
  }
}