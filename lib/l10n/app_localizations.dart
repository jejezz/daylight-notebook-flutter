import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ko.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ko'),
  ];

  /// No description provided for @aboutTooltip.
  ///
  /// In ko, this message translates to:
  /// **'정보'**
  String get aboutTooltip;

  /// No description provided for @aboutVersion.
  ///
  /// In ko, this message translates to:
  /// **'버전 {version} (빌드 {build})'**
  String aboutVersion(String version, String build);

  /// No description provided for @aboutOpenSourceLicenses.
  ///
  /// In ko, this message translates to:
  /// **'오픈소스 라이선스'**
  String get aboutOpenSourceLicenses;

  /// No description provided for @aboutRepository.
  ///
  /// In ko, this message translates to:
  /// **'GitHub'**
  String get aboutRepository;

  /// No description provided for @commonClose.
  ///
  /// In ko, this message translates to:
  /// **'닫기'**
  String get commonClose;

  /// No description provided for @aboutMenuItem.
  ///
  /// In ko, this message translates to:
  /// **'{appName} 정보'**
  String aboutMenuItem(String appName);

  /// No description provided for @themeSystem.
  ///
  /// In ko, this message translates to:
  /// **'시스템 설정 따르기'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In ko, this message translates to:
  /// **'라이트'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In ko, this message translates to:
  /// **'다크'**
  String get themeDark;

  /// No description provided for @languageSystemShort.
  ///
  /// In ko, this message translates to:
  /// **'시스템'**
  String get languageSystemShort;

  /// No description provided for @settingsTooltip.
  ///
  /// In ko, this message translates to:
  /// **'설정'**
  String get settingsTooltip;

  /// No description provided for @settingsTitle.
  ///
  /// In ko, this message translates to:
  /// **'설정'**
  String get settingsTitle;

  /// No description provided for @settingsSectionAppearance.
  ///
  /// In ko, this message translates to:
  /// **'외형'**
  String get settingsSectionAppearance;

  /// No description provided for @settingsLanguage.
  ///
  /// In ko, this message translates to:
  /// **'언어'**
  String get settingsLanguage;

  /// No description provided for @settingsMode.
  ///
  /// In ko, this message translates to:
  /// **'모드'**
  String get settingsMode;

  /// No description provided for @settingsModeSystem.
  ///
  /// In ko, this message translates to:
  /// **'시스템'**
  String get settingsModeSystem;

  /// No description provided for @settingsPalette.
  ///
  /// In ko, this message translates to:
  /// **'색 구성'**
  String get settingsPalette;

  /// No description provided for @settingsPaletteSaturn.
  ///
  /// In ko, this message translates to:
  /// **'새턴'**
  String get settingsPaletteSaturn;

  /// No description provided for @settingsPaletteTeal.
  ///
  /// In ko, this message translates to:
  /// **'청록'**
  String get settingsPaletteTeal;

  /// No description provided for @settingsPaletteAmber.
  ///
  /// In ko, this message translates to:
  /// **'호박'**
  String get settingsPaletteAmber;

  /// No description provided for @settingsPaletteRose.
  ///
  /// In ko, this message translates to:
  /// **'장미'**
  String get settingsPaletteRose;

  /// No description provided for @settingsPaletteSlate.
  ///
  /// In ko, this message translates to:
  /// **'슬레이트'**
  String get settingsPaletteSlate;

  /// No description provided for @settingsPaletteHighContrast.
  ///
  /// In ko, this message translates to:
  /// **'고대비'**
  String get settingsPaletteHighContrast;

  /// No description provided for @aboutTagline.
  ///
  /// In ko, this message translates to:
  /// **'가볍고 빠른 텍스트·코드 편집기'**
  String get aboutTagline;

  /// No description provided for @aboutDescription.
  ///
  /// In ko, this message translates to:
  /// **'Windows, macOS, Linux 에서 쓰는 가볍고 빠른 텍스트·코드 편집기입니다. 지금은 만드는 중이라 기본 편집만 됩니다.'**
  String get aboutDescription;

  /// No description provided for @homeEmptyTitle.
  ///
  /// In ko, this message translates to:
  /// **'파일을 여기에 끌어다 놓으세요'**
  String get homeEmptyTitle;

  /// No description provided for @updateCheckMenuItem.
  ///
  /// In ko, this message translates to:
  /// **'업데이트 확인'**
  String get updateCheckMenuItem;

  /// No description provided for @updateChecking.
  ///
  /// In ko, this message translates to:
  /// **'업데이트를 확인하는 중…'**
  String get updateChecking;

  /// No description provided for @updateAvailableTitle.
  ///
  /// In ko, this message translates to:
  /// **'새 버전이 있습니다'**
  String get updateAvailableTitle;

  /// No description provided for @updateAvailableBody.
  ///
  /// In ko, this message translates to:
  /// **'{appName} {latest} 버전이 나왔습니다. (현재 {current})'**
  String updateAvailableBody(String appName, String current, String latest);

  /// No description provided for @updateReleaseNotes.
  ///
  /// In ko, this message translates to:
  /// **'변경 내용'**
  String get updateReleaseNotes;

  /// 업데이트 알림의 변경 항목 아래. 개수 제한으로 뺀 항목이 있을 때.
  ///
  /// In ko, this message translates to:
  /// **'외 {count}건'**
  String updateMoreChanges(int count);

  /// No description provided for @updateViewReleaseNotes.
  ///
  /// In ko, this message translates to:
  /// **'릴리스 노트 보기'**
  String get updateViewReleaseNotes;

  /// No description provided for @updateNow.
  ///
  /// In ko, this message translates to:
  /// **'지금 업데이트'**
  String get updateNow;

  /// No description provided for @updateLater.
  ///
  /// In ko, this message translates to:
  /// **'나중에'**
  String get updateLater;

  /// No description provided for @updateSkipVersion.
  ///
  /// In ko, this message translates to:
  /// **'이 버전 건너뛰기'**
  String get updateSkipVersion;

  /// No description provided for @updateDownloading.
  ///
  /// In ko, this message translates to:
  /// **'내려받는 중…'**
  String get updateDownloading;

  /// No description provided for @updateVerifying.
  ///
  /// In ko, this message translates to:
  /// **'파일을 확인하는 중…'**
  String get updateVerifying;

  /// No description provided for @updateDownloadProgress.
  ///
  /// In ko, this message translates to:
  /// **'{received} / {total}'**
  String updateDownloadProgress(String received, String total);

  /// No description provided for @updateCancel.
  ///
  /// In ko, this message translates to:
  /// **'취소'**
  String get updateCancel;

  /// No description provided for @updateFailedTitle.
  ///
  /// In ko, this message translates to:
  /// **'업데이트하지 못했습니다'**
  String get updateFailedTitle;

  /// No description provided for @updateCheckFailedTitle.
  ///
  /// In ko, this message translates to:
  /// **'업데이트를 확인하지 못했습니다'**
  String get updateCheckFailedTitle;

  /// No description provided for @updateErrorNetwork.
  ///
  /// In ko, this message translates to:
  /// **'업데이트 서버에 연결하지 못했습니다. 인터넷 연결을 확인한 뒤 다시 시도해 주세요.'**
  String get updateErrorNetwork;

  /// No description provided for @updateErrorChecksum.
  ///
  /// In ko, this message translates to:
  /// **'내려받은 파일이 올바르지 않아 설치하지 않았습니다. 잠시 뒤에 다시 시도해 주세요.'**
  String get updateErrorChecksum;

  /// No description provided for @updateErrorInstall.
  ///
  /// In ko, this message translates to:
  /// **'설치를 시작하지 못했습니다.'**
  String get updateErrorInstall;

  /// No description provided for @updateErrorGeneric.
  ///
  /// In ko, this message translates to:
  /// **'업데이트 서버에서 예상하지 못한 응답을 받았습니다. 잠시 뒤에 다시 시도해 주세요.'**
  String get updateErrorGeneric;

  /// No description provided for @updateUpToDateTitle.
  ///
  /// In ko, this message translates to:
  /// **'최신 버전입니다'**
  String get updateUpToDateTitle;

  /// No description provided for @updateUpToDateBody.
  ///
  /// In ko, this message translates to:
  /// **'{version} 버전을 사용 중입니다.'**
  String updateUpToDateBody(String version);

  /// No description provided for @updateUnavailableTitle.
  ///
  /// In ko, this message translates to:
  /// **'직접 설치해 주세요'**
  String get updateUnavailableTitle;

  /// No description provided for @updateUnavailableBody.
  ///
  /// In ko, this message translates to:
  /// **'{latest} 버전이 있지만 앱에서 자동으로 설치할 수 없습니다. 릴리스 페이지에서 받아 주세요.'**
  String updateUnavailableBody(String latest);

  /// No description provided for @updateOpenReleasePage.
  ///
  /// In ko, this message translates to:
  /// **'릴리스 페이지 열기'**
  String get updateOpenReleasePage;

  /// No description provided for @updateBrowserDownloadTitle.
  ///
  /// In ko, this message translates to:
  /// **'브라우저에서 내려받습니다'**
  String get updateBrowserDownloadTitle;

  /// No description provided for @updateBrowserDownloadBody.
  ///
  /// In ko, this message translates to:
  /// **'브라우저가 새 버전 내려받기를 시작합니다. 받은 DMG를 열어 {appName} 을(를) Applications 폴더로 끌어다 놓아 주세요. 실행 중이면 종료한 뒤 덮어쓰세요.'**
  String updateBrowserDownloadBody(String appName);

  /// No description provided for @updateMacosOpenedTitle.
  ///
  /// In ko, this message translates to:
  /// **'설치 창이 열렸습니다'**
  String get updateMacosOpenedTitle;

  /// No description provided for @updateMacosOpenedBody.
  ///
  /// In ko, this message translates to:
  /// **'열린 창에서 {appName} 을(를) Applications 폴더로 끌어다 놓아 주세요. 실행 중이면 종료한 뒤 덮어쓰세요.'**
  String updateMacosOpenedBody(String appName);

  /// No description provided for @updateWindowsInstallTitle.
  ///
  /// In ko, this message translates to:
  /// **'설치 프로그램을 열었습니다'**
  String get updateWindowsInstallTitle;

  /// No description provided for @updateWindowsInstallBody.
  ///
  /// In ko, this message translates to:
  /// **'설치하려면 {appName} 을(를) 종료해야 합니다. 설치 프로그램의 안내를 따라 주세요.'**
  String updateWindowsInstallBody(String appName);

  /// No description provided for @updateQuitApp.
  ///
  /// In ko, this message translates to:
  /// **'{appName} 종료'**
  String updateQuitApp(String appName);

  /// No description provided for @updateLinuxInstallTitle.
  ///
  /// In ko, this message translates to:
  /// **'설치를 준비했습니다'**
  String get updateLinuxInstallTitle;

  /// No description provided for @updateLinuxInstallBody.
  ///
  /// In ko, this message translates to:
  /// **'{appName} 을(를) 종료하고 설치합니다. 설치가 끝나면 자동으로 다시 시작됩니다.'**
  String updateLinuxInstallBody(String appName);

  /// No description provided for @updateQuitAndInstall.
  ///
  /// In ko, this message translates to:
  /// **'종료하고 설치'**
  String get updateQuitAndInstall;

  /// No description provided for @updateBusyTitle.
  ///
  /// In ko, this message translates to:
  /// **'지금은 업데이트할 수 없습니다'**
  String get updateBusyTitle;

  /// No description provided for @updateBusyBody.
  ///
  /// In ko, this message translates to:
  /// **'작업이 진행 중입니다. 끝난 뒤에 다시 시도해 주세요.'**
  String get updateBusyBody;

  /// No description provided for @actionOpen.
  ///
  /// In ko, this message translates to:
  /// **'열기'**
  String get actionOpen;

  /// No description provided for @actionNewFile.
  ///
  /// In ko, this message translates to:
  /// **'새 파일'**
  String get actionNewFile;

  /// No description provided for @actionFromClipboard.
  ///
  /// In ko, this message translates to:
  /// **'클립보드에서 가져오기'**
  String get actionFromClipboard;

  /// No description provided for @actionSave.
  ///
  /// In ko, this message translates to:
  /// **'저장'**
  String get actionSave;

  /// No description provided for @actionCloseTab.
  ///
  /// In ko, this message translates to:
  /// **'탭 닫기'**
  String get actionCloseTab;

  /// No description provided for @untitledName.
  ///
  /// In ko, this message translates to:
  /// **'새 문서 {number}'**
  String untitledName(int number);

  /// No description provided for @clipboardEmpty.
  ///
  /// In ko, this message translates to:
  /// **'클립보드에 글이 없습니다'**
  String get clipboardEmpty;

  /// No description provided for @openFailed.
  ///
  /// In ko, this message translates to:
  /// **'열지 못했습니다: {error}'**
  String openFailed(String error);

  /// No description provided for @saveLossy.
  ///
  /// In ko, this message translates to:
  /// **'{name} 은(는) 글로 모두 읽지 못한 파일이라 저장하지 않습니다. 저장하면 내용이 깨집니다. 글 파일이면 상태 줄에서 인코딩을 골라 다시 여세요.'**
  String saveLossy(String name);

  /// No description provided for @saveReplacedTitle.
  ///
  /// In ko, this message translates to:
  /// **'깨진 글자를 바꿔 저장할까요?'**
  String get saveReplacedTitle;

  /// No description provided for @saveReplacedBody.
  ///
  /// In ko, this message translates to:
  /// **'{name} 에는 글로 읽지 못한 바이트가 있습니다. 새 파일에는 그 자리가 � 로 바뀌어 저장됩니다. 원본은 그대로 둡니다.'**
  String saveReplacedBody(String name);

  /// No description provided for @saveLossyOriginal.
  ///
  /// In ko, this message translates to:
  /// **'원본에는 덮어쓰지 않습니다. 다른 이름을 고르세요.'**
  String get saveLossyOriginal;

  /// No description provided for @saveTypeText.
  ///
  /// In ko, this message translates to:
  /// **'텍스트 문서 (*.txt)'**
  String get saveTypeText;

  /// No description provided for @saveTypeOther.
  ///
  /// In ko, this message translates to:
  /// **'{name} 파일 (*.{extension})'**
  String saveTypeOther(String name, String extension);

  /// No description provided for @saveTypeAll.
  ///
  /// In ko, this message translates to:
  /// **'모든 파일 (*.*)'**
  String get saveTypeAll;

  /// No description provided for @overwriteExistsTitle.
  ///
  /// In ko, this message translates to:
  /// **'파일이 이미 있습니다'**
  String get overwriteExistsTitle;

  /// No description provided for @overwriteExistsBody.
  ///
  /// In ko, this message translates to:
  /// **'{name} 의 내용을 지우고 이 탭의 글로 덮어씁니다.'**
  String overwriteExistsBody(String name);

  /// No description provided for @saveFailed.
  ///
  /// In ko, this message translates to:
  /// **'저장하지 못했습니다: {error}'**
  String saveFailed(String error);

  /// No description provided for @saveUnencodable.
  ///
  /// In ko, this message translates to:
  /// **'\'{character}\'는 {encoding}으로 저장할 수 없습니다 ({line}줄 {column}열). 파일은 바뀌지 않았습니다.'**
  String saveUnencodable(
    String character,
    String encoding,
    int line,
    int column,
  );

  /// No description provided for @readOnlyBinary.
  ///
  /// In ko, this message translates to:
  /// **'바이너리 파일이라 읽기 전용으로 열었습니다'**
  String get readOnlyBinary;

  /// No description provided for @readOnlyUndecodable.
  ///
  /// In ko, this message translates to:
  /// **'인코딩을 알 수 없어 읽기 전용으로 열었습니다. 고치려면 다른 이름으로 저장하세요.'**
  String get readOnlyUndecodable;

  /// No description provided for @readOnlyLineTooLong.
  ///
  /// In ko, this message translates to:
  /// **'너무 긴 줄이 있어 읽기 전용으로 열었습니다'**
  String get readOnlyLineTooLong;

  /// No description provided for @readOnlyTooLarge.
  ///
  /// In ko, this message translates to:
  /// **'50 MB 가 넘는 파일이라 읽기 전용으로 열었습니다'**
  String get readOnlyTooLarge;

  /// No description provided for @unsavedTitle.
  ///
  /// In ko, this message translates to:
  /// **'저장하지 않은 변경'**
  String get unsavedTitle;

  /// No description provided for @unsavedBody.
  ///
  /// In ko, this message translates to:
  /// **'{name}의 변경을 저장할까요?'**
  String unsavedBody(String name);

  /// No description provided for @unsavedDiscard.
  ///
  /// In ko, this message translates to:
  /// **'저장 안 함'**
  String get unsavedDiscard;

  /// No description provided for @commonCancel.
  ///
  /// In ko, this message translates to:
  /// **'취소'**
  String get commonCancel;

  /// No description provided for @commonCopy.
  ///
  /// In ko, this message translates to:
  /// **'복사'**
  String get commonCopy;

  /// No description provided for @homeEmptySubtitle.
  ///
  /// In ko, this message translates to:
  /// **'또는 아래에서 열거나 새로 만드세요'**
  String get homeEmptySubtitle;

  /// No description provided for @dropRelease.
  ///
  /// In ko, this message translates to:
  /// **'놓으면 엽니다'**
  String get dropRelease;

  /// No description provided for @recentTitle.
  ///
  /// In ko, this message translates to:
  /// **'최근 파일'**
  String get recentTitle;

  /// No description provided for @recentRemove.
  ///
  /// In ko, this message translates to:
  /// **'목록에서 빼기'**
  String get recentRemove;

  /// No description provided for @recentPickFile.
  ///
  /// In ko, this message translates to:
  /// **'파일 고르기'**
  String get recentPickFile;

  /// No description provided for @restoredUnsaved.
  ///
  /// In ko, this message translates to:
  /// **'저장하지 않은 문서 {count}개를 되살렸습니다.'**
  String restoredUnsaved(int count);

  /// No description provided for @restoredChangedOnDisk.
  ///
  /// In ko, this message translates to:
  /// **'그중 {count}개는 그 사이 디스크의 파일이 바뀌었습니다. 저장하면 디스크의 내용을 덮어씁니다.'**
  String restoredChangedOnDisk(int count);

  /// No description provided for @restoredMissing.
  ///
  /// In ko, this message translates to:
  /// **'없어진 파일 {count}개는 열지 못했습니다.'**
  String restoredMissing(int count);

  /// No description provided for @statusLineColumn.
  ///
  /// In ko, this message translates to:
  /// **'줄 {line}, 열 {column}'**
  String statusLineColumn(int line, int column);

  /// No description provided for @statusSelection.
  ///
  /// In ko, this message translates to:
  /// **'{chars}자 선택'**
  String statusSelection(int chars);

  /// No description provided for @statusSelectionLines.
  ///
  /// In ko, this message translates to:
  /// **'{lines}줄 {chars}자 선택'**
  String statusSelectionLines(int chars, int lines);

  /// No description provided for @statusReadOnly.
  ///
  /// In ko, this message translates to:
  /// **'읽기 전용'**
  String get statusReadOnly;

  /// No description provided for @statusLargeFile.
  ///
  /// In ko, this message translates to:
  /// **'큰 파일'**
  String get statusLargeFile;

  /// No description provided for @statusLargeFileTooltip.
  ///
  /// In ko, this message translates to:
  /// **'빠르게 편집하도록 접기·짝 괄호·자동 완성을 껐습니다. 구문 강조는 보이는 부분 둘레만 합니다'**
  String get statusLargeFileTooltip;

  /// No description provided for @statusLanguageTooltip.
  ///
  /// In ko, this message translates to:
  /// **'구문 강조 언어 바꾸기'**
  String get statusLanguageTooltip;

  /// No description provided for @languagePlain.
  ///
  /// In ko, this message translates to:
  /// **'일반 텍스트'**
  String get languagePlain;

  /// No description provided for @statusEncodingTooltip.
  ///
  /// In ko, this message translates to:
  /// **'인코딩: 다시 열기 또는 변환'**
  String get statusEncodingTooltip;

  /// No description provided for @statusEncodingUnsure.
  ///
  /// In ko, this message translates to:
  /// **'인코딩을 추측했습니다. 글자가 깨져 보이면 다른 인코딩으로 다시 여세요'**
  String get statusEncodingUnsure;

  /// No description provided for @encodingReopenHeader.
  ///
  /// In ko, this message translates to:
  /// **'다른 인코딩으로 다시 열기'**
  String get encodingReopenHeader;

  /// No description provided for @encodingConvertHeader.
  ///
  /// In ko, this message translates to:
  /// **'저장할 인코딩 바꾸기'**
  String get encodingConvertHeader;

  /// No description provided for @statusLineEndingTooltip.
  ///
  /// In ko, this message translates to:
  /// **'줄끝 바꾸기'**
  String get statusLineEndingTooltip;

  /// No description provided for @statusMixedLineEndings.
  ///
  /// In ko, this message translates to:
  /// **'줄끝이 섞여 있습니다. 저장하면 모두 {ending}로 바뀝니다'**
  String statusMixedLineEndings(String ending);

  /// No description provided for @reopenNeedsSave.
  ///
  /// In ko, this message translates to:
  /// **'수정한 문서는 다른 인코딩으로 다시 열 수 없습니다. 먼저 저장하거나 바뀐 것을 버리세요'**
  String get reopenNeedsSave;

  /// No description provided for @settingsSectionEditor.
  ///
  /// In ko, this message translates to:
  /// **'편집기'**
  String get settingsSectionEditor;

  /// No description provided for @settingsEditorColorTheme.
  ///
  /// In ko, this message translates to:
  /// **'색 테마'**
  String get settingsEditorColorTheme;

  /// No description provided for @editorThemeApp.
  ///
  /// In ko, this message translates to:
  /// **'앱 색 따르기'**
  String get editorThemeApp;

  /// No description provided for @settingsEditorColorThemeHint.
  ///
  /// In ko, this message translates to:
  /// **'\'앱 색 따르기\'만 외형의 모드를 따릅니다'**
  String get settingsEditorColorThemeHint;

  /// No description provided for @settingsEditorThemeLight.
  ///
  /// In ko, this message translates to:
  /// **'밝은 테마'**
  String get settingsEditorThemeLight;

  /// No description provided for @settingsEditorThemeDark.
  ///
  /// In ko, this message translates to:
  /// **'어두운 테마'**
  String get settingsEditorThemeDark;

  /// No description provided for @findHint.
  ///
  /// In ko, this message translates to:
  /// **'찾기'**
  String get findHint;

  /// No description provided for @findReplaceHint.
  ///
  /// In ko, this message translates to:
  /// **'바꿀 내용'**
  String get findReplaceHint;

  /// No description provided for @findNoResults.
  ///
  /// In ko, this message translates to:
  /// **'결과 없음'**
  String get findNoResults;

  /// No description provided for @findCount.
  ///
  /// In ko, this message translates to:
  /// **'{current}/{total}'**
  String findCount(int current, int total);

  /// No description provided for @findMatchCase.
  ///
  /// In ko, this message translates to:
  /// **'대소문자 구분'**
  String get findMatchCase;

  /// No description provided for @findRegex.
  ///
  /// In ko, this message translates to:
  /// **'정규식'**
  String get findRegex;

  /// No description provided for @findPrevious.
  ///
  /// In ko, this message translates to:
  /// **'이전 (Shift+Enter)'**
  String get findPrevious;

  /// No description provided for @findNext.
  ///
  /// In ko, this message translates to:
  /// **'다음 (Enter)'**
  String get findNext;

  /// No description provided for @findClose.
  ///
  /// In ko, this message translates to:
  /// **'찾기 닫기 (Esc)'**
  String get findClose;

  /// No description provided for @findToggleReplace.
  ///
  /// In ko, this message translates to:
  /// **'바꾸기 보기/숨기기'**
  String get findToggleReplace;

  /// No description provided for @findReplaceOne.
  ///
  /// In ko, this message translates to:
  /// **'바꾸기'**
  String get findReplaceOne;

  /// No description provided for @findReplaceAll.
  ///
  /// In ko, this message translates to:
  /// **'모두 바꾸기'**
  String get findReplaceAll;

  /// No description provided for @findSearching.
  ///
  /// In ko, this message translates to:
  /// **'찾는 중…'**
  String get findSearching;

  /// No description provided for @goToLineTitle.
  ///
  /// In ko, this message translates to:
  /// **'줄로 이동'**
  String get goToLineTitle;

  /// No description provided for @goToLineHint.
  ///
  /// In ko, this message translates to:
  /// **'줄 번호 (1–{count}), 줄:열 도 됩니다'**
  String goToLineHint(int count);

  /// No description provided for @goToLineInvalid.
  ///
  /// In ko, this message translates to:
  /// **'1부터 {count} 사이의 줄 번호를 적으세요'**
  String goToLineInvalid(int count);

  /// No description provided for @goToLineGo.
  ///
  /// In ko, this message translates to:
  /// **'이동'**
  String get goToLineGo;

  /// No description provided for @statusPositionTooltip.
  ///
  /// In ko, this message translates to:
  /// **'줄로 이동 (Ctrl+G)'**
  String get statusPositionTooltip;

  /// No description provided for @actionFind.
  ///
  /// In ko, this message translates to:
  /// **'찾기·바꾸기'**
  String get actionFind;

  /// No description provided for @statusZoomReset.
  ///
  /// In ko, this message translates to:
  /// **'기본 크기로 (Ctrl+0)'**
  String get statusZoomReset;

  /// No description provided for @settingsEditorFont.
  ///
  /// In ko, this message translates to:
  /// **'글꼴'**
  String get settingsEditorFont;

  /// No description provided for @settingsEditorFontHint.
  ///
  /// In ko, this message translates to:
  /// **'기본 고정폭 글꼴'**
  String get settingsEditorFontHint;

  /// No description provided for @settingsEditorFontMono.
  ///
  /// In ko, this message translates to:
  /// **'고정폭'**
  String get settingsEditorFontMono;

  /// No description provided for @settingsEditorFontSearch.
  ///
  /// In ko, this message translates to:
  /// **'글꼴 찾기'**
  String get settingsEditorFontSearch;

  /// No description provided for @settingsEditorFontNone.
  ///
  /// In ko, this message translates to:
  /// **'맞는 글꼴이 없습니다'**
  String get settingsEditorFontNone;

  /// No description provided for @toolbarCompare.
  ///
  /// In ko, this message translates to:
  /// **'비교'**
  String get toolbarCompare;

  /// No description provided for @settingsEditorFontDefault.
  ///
  /// In ko, this message translates to:
  /// **'기본으로'**
  String get settingsEditorFontDefault;

  /// No description provided for @settingsEditorFontMissing.
  ///
  /// In ko, this message translates to:
  /// **'\'{name}\' 글꼴을 찾지 못해 기본 글꼴로 보입니다'**
  String settingsEditorFontMissing(String name);

  /// No description provided for @settingsEditorLineHeight.
  ///
  /// In ko, this message translates to:
  /// **'줄 간격'**
  String get settingsEditorLineHeight;

  /// No description provided for @settingsEditorLigatures.
  ///
  /// In ko, this message translates to:
  /// **'합자 (=> != 같은 글자를 합쳐 보이기)'**
  String get settingsEditorLigatures;

  /// No description provided for @settingsEditorPreview.
  ///
  /// In ko, this message translates to:
  /// **'미리 보기'**
  String get settingsEditorPreview;

  /// No description provided for @menuFile.
  ///
  /// In ko, this message translates to:
  /// **'파일'**
  String get menuFile;

  /// No description provided for @menuEdit.
  ///
  /// In ko, this message translates to:
  /// **'편집'**
  String get menuEdit;

  /// No description provided for @menuView.
  ///
  /// In ko, this message translates to:
  /// **'보기'**
  String get menuView;

  /// No description provided for @menuOpen.
  ///
  /// In ko, this message translates to:
  /// **'열기…'**
  String get menuOpen;

  /// No description provided for @menuSaveAs.
  ///
  /// In ko, this message translates to:
  /// **'다른 이름으로 저장…'**
  String get menuSaveAs;

  /// No description provided for @menuRecentEmpty.
  ///
  /// In ko, this message translates to:
  /// **'최근 파일 없음'**
  String get menuRecentEmpty;

  /// No description provided for @menuFind.
  ///
  /// In ko, this message translates to:
  /// **'찾기'**
  String get menuFind;

  /// No description provided for @menuReplace.
  ///
  /// In ko, this message translates to:
  /// **'바꾸기'**
  String get menuReplace;

  /// No description provided for @menuGoToLine.
  ///
  /// In ko, this message translates to:
  /// **'줄로 이동…'**
  String get menuGoToLine;

  /// No description provided for @menuToggleFold.
  ///
  /// In ko, this message translates to:
  /// **'커서 구간 접기·펴기'**
  String get menuToggleFold;

  /// No description provided for @menuZoomIn.
  ///
  /// In ko, this message translates to:
  /// **'확대'**
  String get menuZoomIn;

  /// No description provided for @menuZoomOut.
  ///
  /// In ko, this message translates to:
  /// **'축소'**
  String get menuZoomOut;

  /// No description provided for @menuZoomReset.
  ///
  /// In ko, this message translates to:
  /// **'기본 크기'**
  String get menuZoomReset;

  /// No description provided for @menuFoldAll.
  ///
  /// In ko, this message translates to:
  /// **'모두 접기'**
  String get menuFoldAll;

  /// No description provided for @menuUnfoldAll.
  ///
  /// In ko, this message translates to:
  /// **'모두 펴기'**
  String get menuUnfoldAll;

  /// No description provided for @markdownImage.
  ///
  /// In ko, this message translates to:
  /// **'(이미지: {alt})'**
  String markdownImage(String alt);

  /// No description provided for @markdownImageUnavailable.
  ///
  /// In ko, this message translates to:
  /// **'(이미지를 불러올 수 없습니다)'**
  String get markdownImageUnavailable;

  /// No description provided for @actionPreview.
  ///
  /// In ko, this message translates to:
  /// **'Markdown 미리 보기'**
  String get actionPreview;

  /// No description provided for @actionEditSource.
  ///
  /// In ko, this message translates to:
  /// **'편집으로 돌아가기'**
  String get actionEditSource;

  /// No description provided for @externalModified.
  ///
  /// In ko, this message translates to:
  /// **'\'{name}\' 이(가) 디스크에서 바뀌었습니다. 이 탭에는 저장하지 않은 수정이 있습니다.'**
  String externalModified(String name);

  /// No description provided for @externalDeleted.
  ///
  /// In ko, this message translates to:
  /// **'\'{name}\' 이(가) 디스크에서 지워졌습니다. 저장하면 다시 만듭니다.'**
  String externalDeleted(String name);

  /// No description provided for @externalReload.
  ///
  /// In ko, this message translates to:
  /// **'디스크 내용으로 다시 읽기'**
  String get externalReload;

  /// No description provided for @externalKeepMine.
  ///
  /// In ko, this message translates to:
  /// **'내 것 유지'**
  String get externalKeepMine;

  /// No description provided for @overwriteTitle.
  ///
  /// In ko, this message translates to:
  /// **'디스크의 파일이 바뀌었습니다'**
  String get overwriteTitle;

  /// No description provided for @overwriteBody.
  ///
  /// In ko, this message translates to:
  /// **'다른 프로그램이 바꾼 내용을 지우고 이 탭의 글로 덮어씁니다.'**
  String get overwriteBody;

  /// No description provided for @overwriteConfirm.
  ///
  /// In ko, this message translates to:
  /// **'덮어쓰기'**
  String get overwriteConfirm;

  /// No description provided for @menuSaveAll.
  ///
  /// In ko, this message translates to:
  /// **'모두 저장'**
  String get menuSaveAll;

  /// No description provided for @menuCloseOtherTabs.
  ///
  /// In ko, this message translates to:
  /// **'다른 탭 모두 닫기'**
  String get menuCloseOtherTabs;

  /// No description provided for @menuToggleComment.
  ///
  /// In ko, this message translates to:
  /// **'줄 주석 전환'**
  String get menuToggleComment;

  /// No description provided for @menuToggleBlockComment.
  ///
  /// In ko, this message translates to:
  /// **'블록 주석 전환'**
  String get menuToggleBlockComment;

  /// No description provided for @menuWordWrap.
  ///
  /// In ko, this message translates to:
  /// **'자동 줄 바꿈'**
  String get menuWordWrap;

  /// No description provided for @menuFullScreen.
  ///
  /// In ko, this message translates to:
  /// **'전체 화면'**
  String get menuFullScreen;

  /// No description provided for @fullScreenHint.
  ///
  /// In ko, this message translates to:
  /// **'전체 화면입니다. F11 로 나갑니다.'**
  String get fullScreenHint;

  /// No description provided for @fullScreenHintMac.
  ///
  /// In ko, this message translates to:
  /// **'전체 화면입니다. ⌃⌘F 로 나갑니다.'**
  String get fullScreenHintMac;

  /// No description provided for @fullScreenExit.
  ///
  /// In ko, this message translates to:
  /// **'전체 화면 나가기'**
  String get fullScreenExit;

  /// No description provided for @settingsAutoSave.
  ///
  /// In ko, this message translates to:
  /// **'자동 저장'**
  String get settingsAutoSave;

  /// No description provided for @settingsAutoSaveHelp.
  ///
  /// In ko, this message translates to:
  /// **'파일이 있는 문서를 입력이 멈추고 3초 뒤나 창을 벗어날 때 저장합니다. 새 문서, 줄끝이 섞인 파일, 2 MB 넘는 파일은 저장하지 않습니다.'**
  String get settingsAutoSaveHelp;

  /// No description provided for @autoSaveFailed.
  ///
  /// In ko, this message translates to:
  /// **'{name} 을(를) 자동 저장하지 못했습니다: {error}'**
  String autoSaveFailed(String name, String error);

  /// No description provided for @menuCut.
  ///
  /// In ko, this message translates to:
  /// **'잘라내기'**
  String get menuCut;

  /// No description provided for @menuCopy.
  ///
  /// In ko, this message translates to:
  /// **'복사'**
  String get menuCopy;

  /// No description provided for @menuPaste.
  ///
  /// In ko, this message translates to:
  /// **'붙여넣기'**
  String get menuPaste;

  /// No description provided for @menuSelectAll.
  ///
  /// In ko, this message translates to:
  /// **'모두 선택'**
  String get menuSelectAll;

  /// No description provided for @menuConvert.
  ///
  /// In ko, this message translates to:
  /// **'변환'**
  String get menuConvert;

  /// No description provided for @menuBase64Encode.
  ///
  /// In ko, this message translates to:
  /// **'Base64 인코딩'**
  String get menuBase64Encode;

  /// No description provided for @menuBase64Decode.
  ///
  /// In ko, this message translates to:
  /// **'Base64 해석'**
  String get menuBase64Decode;

  /// No description provided for @menuUrlEncode.
  ///
  /// In ko, this message translates to:
  /// **'URL 인코딩'**
  String get menuUrlEncode;

  /// No description provided for @menuUrlDecode.
  ///
  /// In ko, this message translates to:
  /// **'URL 해석'**
  String get menuUrlDecode;

  /// No description provided for @menuTimestampToDate.
  ///
  /// In ko, this message translates to:
  /// **'타임스탬프 → 날짜'**
  String get menuTimestampToDate;

  /// No description provided for @menuDateToTimestamp.
  ///
  /// In ko, this message translates to:
  /// **'날짜 → 타임스탬프'**
  String get menuDateToTimestamp;

  /// No description provided for @menuHashes.
  ///
  /// In ko, this message translates to:
  /// **'해시 보기…'**
  String get menuHashes;

  /// No description provided for @hashTitleSelection.
  ///
  /// In ko, this message translates to:
  /// **'고른 글의 해시'**
  String get hashTitleSelection;

  /// No description provided for @hashTitleDocument.
  ///
  /// In ko, this message translates to:
  /// **'문서 전체의 해시'**
  String get hashTitleDocument;

  /// No description provided for @hashNote.
  ///
  /// In ko, this message translates to:
  /// **'편집기의 글을 UTF-8, 줄끝 LF 로 계산합니다. 파일의 해시와 다를 수 있습니다.'**
  String get hashNote;

  /// No description provided for @hashCopy.
  ///
  /// In ko, this message translates to:
  /// **'복사'**
  String get hashCopy;

  /// No description provided for @convertNeedsSelection.
  ///
  /// In ko, this message translates to:
  /// **'바꿀 글을 먼저 선택하세요.'**
  String get convertNeedsSelection;

  /// No description provided for @convertNotBase64.
  ///
  /// In ko, this message translates to:
  /// **'Base64 가 아닙니다.'**
  String get convertNotBase64;

  /// No description provided for @convertNotUtf8.
  ///
  /// In ko, this message translates to:
  /// **'해석한 결과가 글(UTF-8)이 아니어서 바꾸지 않았습니다.'**
  String get convertNotUtf8;

  /// No description provided for @convertNotUrl.
  ///
  /// In ko, this message translates to:
  /// **'URL 인코딩된 글이 아닙니다.'**
  String get convertNotUrl;

  /// No description provided for @convertNotTimestamp.
  ///
  /// In ko, this message translates to:
  /// **'유닉스 타임스탬프(숫자)가 아닙니다.'**
  String get convertNotTimestamp;

  /// No description provided for @convertNotDate.
  ///
  /// In ko, this message translates to:
  /// **'날짜가 아닙니다. 예: 2026-11-30 17:15:00'**
  String get convertNotDate;

  /// No description provided for @menuReopenClosed.
  ///
  /// In ko, this message translates to:
  /// **'닫은 탭 다시 열기'**
  String get menuReopenClosed;

  /// No description provided for @saveCopyTitle.
  ///
  /// In ko, this message translates to:
  /// **'저장이 끝나지 않은 파일'**
  String get saveCopyTitle;

  /// No description provided for @saveCopyBody.
  ///
  /// In ko, this message translates to:
  /// **'{path} 을(를) 저장하다가 앱이 꺼졌습니다. 저장하기 전의 원본을 복사해 두었습니다.'**
  String saveCopyBody(String path);

  /// No description provided for @saveCopyOpen.
  ///
  /// In ko, this message translates to:
  /// **'원본을 새 탭으로 열기'**
  String get saveCopyOpen;

  /// No description provided for @saveCopyLater.
  ///
  /// In ko, this message translates to:
  /// **'나중에'**
  String get saveCopyLater;

  /// No description provided for @saveCopyDiscard.
  ///
  /// In ko, this message translates to:
  /// **'복사본 지우기'**
  String get saveCopyDiscard;

  /// No description provided for @menuFindInFolder.
  ///
  /// In ko, this message translates to:
  /// **'폴더에서 찾기…'**
  String get menuFindInFolder;

  /// No description provided for @folderSearchTitle.
  ///
  /// In ko, this message translates to:
  /// **'폴더에서 찾기'**
  String get folderSearchTitle;

  /// No description provided for @folderSearchOpenTitle.
  ///
  /// In ko, this message translates to:
  /// **'열린 문서에서 찾기'**
  String get folderSearchOpenTitle;

  /// No description provided for @folderSearchFolderHint.
  ///
  /// In ko, this message translates to:
  /// **'폴더'**
  String get folderSearchFolderHint;

  /// No description provided for @folderSearchPickFolder.
  ///
  /// In ko, this message translates to:
  /// **'폴더 고르기'**
  String get folderSearchPickFolder;

  /// No description provided for @folderSearchIncludeHint.
  ///
  /// In ko, this message translates to:
  /// **'포함할 파일 (예: *.dart, *.md)'**
  String get folderSearchIncludeHint;

  /// No description provided for @folderSearchExcludeHint.
  ///
  /// In ko, this message translates to:
  /// **'제외할 파일·폴더'**
  String get folderSearchExcludeHint;

  /// No description provided for @folderSearchWholeWord.
  ///
  /// In ko, this message translates to:
  /// **'단어 단위'**
  String get folderSearchWholeWord;

  /// No description provided for @folderSearchStart.
  ///
  /// In ko, this message translates to:
  /// **'찾기 (Enter)'**
  String get folderSearchStart;

  /// No description provided for @folderSearchStop.
  ///
  /// In ko, this message translates to:
  /// **'멈추기'**
  String get folderSearchStop;

  /// No description provided for @folderSearchNoFolder.
  ///
  /// In ko, this message translates to:
  /// **'찾을 폴더를 고르세요'**
  String get folderSearchNoFolder;

  /// No description provided for @folderSearchSearching.
  ///
  /// In ko, this message translates to:
  /// **'찾는 중… 파일 {scanned}개'**
  String folderSearchSearching(int scanned);

  /// No description provided for @folderSearchSummary.
  ///
  /// In ko, this message translates to:
  /// **'일치 {matches}개 · 파일 {matchedFiles}/{scanned}개 · {seconds}초'**
  String folderSearchSummary(
    int matches,
    int matchedFiles,
    int scanned,
    String seconds,
  );

  /// No description provided for @folderSearchSkipped.
  ///
  /// In ko, this message translates to:
  /// **'건너뜀: 바이너리 {binary} · 큰 파일 {large} · 읽지 못함 {unreadable}'**
  String folderSearchSkipped(int binary, int large, int unreadable);

  /// No description provided for @folderSearchLimit.
  ///
  /// In ko, this message translates to:
  /// **'일치가 너무 많아 {limit}개에서 멈췄습니다'**
  String folderSearchLimit(int limit);

  /// No description provided for @folderSearchCancelled.
  ///
  /// In ko, this message translates to:
  /// **'멈췄습니다'**
  String get folderSearchCancelled;

  /// No description provided for @folderSearchClose.
  ///
  /// In ko, this message translates to:
  /// **'찾기 패널 닫기'**
  String get folderSearchClose;

  /// No description provided for @folderSearchCollapseAll.
  ///
  /// In ko, this message translates to:
  /// **'모두 접기'**
  String get folderSearchCollapseAll;

  /// No description provided for @folderSearchExpandAll.
  ///
  /// In ko, this message translates to:
  /// **'모두 펴기'**
  String get folderSearchExpandAll;

  /// No description provided for @folderSearchScopeFolder.
  ///
  /// In ko, this message translates to:
  /// **'폴더'**
  String get folderSearchScopeFolder;

  /// No description provided for @folderSearchScopeOpen.
  ///
  /// In ko, this message translates to:
  /// **'열린 문서'**
  String get folderSearchScopeOpen;

  /// No description provided for @folderSearchRemoveFile.
  ///
  /// In ko, this message translates to:
  /// **'결과에서 빼기 (바꾸지 않음)'**
  String get folderSearchRemoveFile;

  /// No description provided for @folderReplaceConfirmTitle.
  ///
  /// In ko, this message translates to:
  /// **'모두 바꿀까요?'**
  String get folderReplaceConfirmTitle;

  /// No description provided for @folderReplaceConfirmBody.
  ///
  /// In ko, this message translates to:
  /// **'파일 {files}개에서 일치 {matches}개를 바꿉니다.'**
  String folderReplaceConfirmBody(int files, int matches);

  /// No description provided for @folderReplaceConfirmOpen.
  ///
  /// In ko, this message translates to:
  /// **'열린 문서 {count}개는 편집기에서 바뀝니다. 실행 취소할 수 있고, 저장은 직접 합니다.'**
  String folderReplaceConfirmOpen(int count);

  /// No description provided for @folderReplaceConfirmDisk.
  ///
  /// In ko, this message translates to:
  /// **'디스크의 파일 {count}개는 바로 저장되며 되돌릴 수 없습니다.'**
  String folderReplaceConfirmDisk(int count);

  /// No description provided for @folderReplaceConfirmAction.
  ///
  /// In ko, this message translates to:
  /// **'바꾸기'**
  String get folderReplaceConfirmAction;

  /// No description provided for @folderReplaceDone.
  ///
  /// In ko, this message translates to:
  /// **'파일 {files}개에서 {count}개를 바꿨습니다'**
  String folderReplaceDone(int count, int files);

  /// No description provided for @folderReplaceSkipped.
  ///
  /// In ko, this message translates to:
  /// **'건너뜀: 그 사이 바뀐 파일 {changed} · 인코딩으로 쓸 수 없음 {unencodable} · 실패 {failed}'**
  String folderReplaceSkipped(int changed, int unencodable, int failed);

  /// No description provided for @findInSelection.
  ///
  /// In ko, this message translates to:
  /// **'선택 영역에서 찾기 (여러 글자를 선택하고 켠다)'**
  String get findInSelection;

  /// No description provided for @menuLines.
  ///
  /// In ko, this message translates to:
  /// **'줄'**
  String get menuLines;

  /// No description provided for @menuCase.
  ///
  /// In ko, this message translates to:
  /// **'대소문자·이름 표기'**
  String get menuCase;

  /// No description provided for @menuSortAscending.
  ///
  /// In ko, this message translates to:
  /// **'오름차순 정렬'**
  String get menuSortAscending;

  /// No description provided for @menuSortDescending.
  ///
  /// In ko, this message translates to:
  /// **'내림차순 정렬'**
  String get menuSortDescending;

  /// No description provided for @menuSortIgnoreCase.
  ///
  /// In ko, this message translates to:
  /// **'대소문자 무시하고 정렬'**
  String get menuSortIgnoreCase;

  /// No description provided for @menuRemoveDuplicates.
  ///
  /// In ko, this message translates to:
  /// **'중복 줄 지우기'**
  String get menuRemoveDuplicates;

  /// No description provided for @menuRemoveEmpty.
  ///
  /// In ko, this message translates to:
  /// **'빈 줄 지우기'**
  String get menuRemoveEmpty;

  /// No description provided for @menuTrimTrailing.
  ///
  /// In ko, this message translates to:
  /// **'줄 끝 공백 지우기'**
  String get menuTrimTrailing;

  /// No description provided for @menuJoinLines.
  ///
  /// In ko, this message translates to:
  /// **'줄 합치기'**
  String get menuJoinLines;

  /// No description provided for @menuDuplicateLines.
  ///
  /// In ko, this message translates to:
  /// **'줄 복제'**
  String get menuDuplicateLines;

  /// No description provided for @menuUpperCase.
  ///
  /// In ko, this message translates to:
  /// **'대문자로'**
  String get menuUpperCase;

  /// No description provided for @menuLowerCase.
  ///
  /// In ko, this message translates to:
  /// **'소문자로'**
  String get menuLowerCase;

  /// No description provided for @menuTitleCase.
  ///
  /// In ko, this message translates to:
  /// **'낱말 첫 글자 대문자'**
  String get menuTitleCase;

  /// No description provided for @menuCamelCase.
  ///
  /// In ko, this message translates to:
  /// **'camelCase'**
  String get menuCamelCase;

  /// No description provided for @menuPascalCase.
  ///
  /// In ko, this message translates to:
  /// **'PascalCase'**
  String get menuPascalCase;

  /// No description provided for @menuSnakeCase.
  ///
  /// In ko, this message translates to:
  /// **'snake_case'**
  String get menuSnakeCase;

  /// No description provided for @menuKebabCase.
  ///
  /// In ko, this message translates to:
  /// **'kebab-case'**
  String get menuKebabCase;

  /// No description provided for @menuConstantCase.
  ///
  /// In ko, this message translates to:
  /// **'CONSTANT_CASE'**
  String get menuConstantCase;

  /// No description provided for @menuFormatDocument.
  ///
  /// In ko, this message translates to:
  /// **'문서 정렬 (JSON·XML)'**
  String get menuFormatDocument;

  /// No description provided for @menuCompactJson.
  ///
  /// In ko, this message translates to:
  /// **'JSON 한 줄로'**
  String get menuCompactJson;

  /// No description provided for @formatFailed.
  ///
  /// In ko, this message translates to:
  /// **'정렬하지 못했습니다: {line}줄 {column}열 — {reason}'**
  String formatFailed(int line, int column, String reason);

  /// No description provided for @formatUnexpected.
  ///
  /// In ko, this message translates to:
  /// **'예상하지 못한 ‘{found}’'**
  String formatUnexpected(String found);

  /// No description provided for @formatUnexpectedEnd.
  ///
  /// In ko, this message translates to:
  /// **'글이 도중에 끝났습니다'**
  String get formatUnexpectedEnd;

  /// No description provided for @formatMismatchedTag.
  ///
  /// In ko, this message translates to:
  /// **'</{expected}> 가 와야 하는데 </{found}> 입니다'**
  String formatMismatchedTag(String found, String expected);

  /// No description provided for @statusIndentTooltip.
  ///
  /// In ko, this message translates to:
  /// **'들여쓰기'**
  String get statusIndentTooltip;

  /// No description provided for @statusIndentTabs.
  ///
  /// In ko, this message translates to:
  /// **'탭'**
  String get statusIndentTabs;

  /// No description provided for @statusIndentSpaces.
  ///
  /// In ko, this message translates to:
  /// **'공백 {count}'**
  String statusIndentSpaces(int count);

  /// No description provided for @indentUseTabs.
  ///
  /// In ko, this message translates to:
  /// **'탭으로 들여쓰기'**
  String get indentUseTabs;

  /// No description provided for @indentUseSpaces.
  ///
  /// In ko, this message translates to:
  /// **'공백 {count}칸으로 들여쓰기'**
  String indentUseSpaces(int count);

  /// No description provided for @indentConvertToTabs.
  ///
  /// In ko, this message translates to:
  /// **'들여쓰기를 탭으로 바꾸기'**
  String get indentConvertToTabs;

  /// No description provided for @indentConvertToSpaces.
  ///
  /// In ko, this message translates to:
  /// **'들여쓰기를 공백으로 바꾸기'**
  String get indentConvertToSpaces;

  /// No description provided for @indentConverted.
  ///
  /// In ko, this message translates to:
  /// **'줄 {count}개의 들여쓰기를 바꿨습니다'**
  String indentConverted(int count);

  /// No description provided for @settingsDefaultIndent.
  ///
  /// In ko, this message translates to:
  /// **'새 문서의 들여쓰기'**
  String get settingsDefaultIndent;

  /// No description provided for @settingsDefaultIndentHelp.
  ///
  /// In ko, this message translates to:
  /// **'들여 쓴 줄이 없는 파일과 새 문서에 쓴다. 들여 쓴 파일은 그 파일의 방식을 따른다.'**
  String get settingsDefaultIndentHelp;

  /// No description provided for @settingsWordCompletion.
  ///
  /// In ko, this message translates to:
  /// **'단어 자동 완성'**
  String get settingsWordCompletion;

  /// No description provided for @settingsWordCompletionHelp.
  ///
  /// In ko, this message translates to:
  /// **'두 글자 이상 쓰면 문서 안 낱말을 제안한다 (↑↓ 로 고르고 Enter). 2 MB 가 넘는 파일에서는 꺼진다.'**
  String get settingsWordCompletionHelp;

  /// No description provided for @menuCommandPalette.
  ///
  /// In ko, this message translates to:
  /// **'명령 팔레트…'**
  String get menuCommandPalette;

  /// No description provided for @menuQuickOpen.
  ///
  /// In ko, this message translates to:
  /// **'빠른 파일 전환…'**
  String get menuQuickOpen;

  /// No description provided for @paletteCommandHint.
  ///
  /// In ko, this message translates to:
  /// **'명령 이름 (한글 초성도 된다)'**
  String get paletteCommandHint;

  /// No description provided for @paletteFileHint.
  ///
  /// In ko, this message translates to:
  /// **'파일 이름 — 명령은 > 로 시작'**
  String get paletteFileHint;

  /// No description provided for @paletteNothing.
  ///
  /// In ko, this message translates to:
  /// **'맞는 것이 없습니다'**
  String get paletteNothing;

  /// No description provided for @paletteOpenTab.
  ///
  /// In ko, this message translates to:
  /// **'열린 탭'**
  String get paletteOpenTab;

  /// No description provided for @menuBookmarks.
  ///
  /// In ko, this message translates to:
  /// **'북마크'**
  String get menuBookmarks;

  /// No description provided for @menuToggleBookmark.
  ///
  /// In ko, this message translates to:
  /// **'북마크 켜기·끄기'**
  String get menuToggleBookmark;

  /// No description provided for @menuNextBookmark.
  ///
  /// In ko, this message translates to:
  /// **'다음 북마크'**
  String get menuNextBookmark;

  /// No description provided for @menuPreviousBookmark.
  ///
  /// In ko, this message translates to:
  /// **'이전 북마크'**
  String get menuPreviousBookmark;

  /// No description provided for @menuClearBookmarks.
  ///
  /// In ko, this message translates to:
  /// **'북마크 모두 지우기'**
  String get menuClearBookmarks;

  /// No description provided for @menuCopyBookmarkedLines.
  ///
  /// In ko, this message translates to:
  /// **'북마크한 줄 복사'**
  String get menuCopyBookmarkedLines;

  /// No description provided for @menuDeleteBookmarkedLines.
  ///
  /// In ko, this message translates to:
  /// **'북마크한 줄 지우기'**
  String get menuDeleteBookmarkedLines;

  /// No description provided for @bookmarksCopied.
  ///
  /// In ko, this message translates to:
  /// **'북마크한 줄 {count}개를 복사했습니다'**
  String bookmarksCopied(int count);

  /// No description provided for @menuGoToMatchingBracket.
  ///
  /// In ko, this message translates to:
  /// **'짝 괄호로 이동'**
  String get menuGoToMatchingBracket;

  /// No description provided for @menuBlockSelection.
  ///
  /// In ko, this message translates to:
  /// **'블록 선택'**
  String get menuBlockSelection;

  /// No description provided for @menuBlockUp.
  ///
  /// In ko, this message translates to:
  /// **'블록 선택 위로 넓히기'**
  String get menuBlockUp;

  /// No description provided for @menuBlockDown.
  ///
  /// In ko, this message translates to:
  /// **'블록 선택 아래로 넓히기'**
  String get menuBlockDown;

  /// No description provided for @menuBlockLeft.
  ///
  /// In ko, this message translates to:
  /// **'블록 선택 왼쪽으로 넓히기'**
  String get menuBlockLeft;

  /// No description provided for @menuBlockRight.
  ///
  /// In ko, this message translates to:
  /// **'블록 선택 오른쪽으로 넓히기'**
  String get menuBlockRight;

  /// No description provided for @menuToggleReadOnly.
  ///
  /// In ko, this message translates to:
  /// **'읽기 전용 켜기·끄기'**
  String get menuToggleReadOnly;

  /// No description provided for @readOnlyNoPermission.
  ///
  /// In ko, this message translates to:
  /// **'쓰기 권한이 없는 파일입니다. 눌러서 고칠 수 있게 할 수 있지만 저장은 다른 이름으로 하세요.'**
  String get readOnlyNoPermission;

  /// No description provided for @readOnlyLocked.
  ///
  /// In ko, this message translates to:
  /// **'직접 읽기 전용으로 잠갔습니다. 눌러서 풀기.'**
  String get readOnlyLocked;

  /// No description provided for @saveDenied.
  ///
  /// In ko, this message translates to:
  /// **'{name} 에 저장할 권한이 없습니다. 다른 이름으로 저장하세요.'**
  String saveDenied(String name);

  /// No description provided for @sidebarTitle.
  ///
  /// In ko, this message translates to:
  /// **'폴더'**
  String get sidebarTitle;

  /// No description provided for @sidebarOpenFolder.
  ///
  /// In ko, this message translates to:
  /// **'폴더 열기…'**
  String get sidebarOpenFolder;

  /// No description provided for @sidebarRefresh.
  ///
  /// In ko, this message translates to:
  /// **'다시 읽기'**
  String get sidebarRefresh;

  /// No description provided for @sidebarClose.
  ///
  /// In ko, this message translates to:
  /// **'사이드바 닫기'**
  String get sidebarClose;

  /// No description provided for @sidebarEmpty.
  ///
  /// In ko, this message translates to:
  /// **'폴더를 열면 여기에 파일이 보입니다. 폴더를 창에 끌어다 놓아도 됩니다.'**
  String get sidebarEmpty;

  /// No description provided for @menuToggleSidebar.
  ///
  /// In ko, this message translates to:
  /// **'폴더 사이드바 보이기·숨기기'**
  String get menuToggleSidebar;

  /// No description provided for @menuSplit.
  ///
  /// In ko, this message translates to:
  /// **'화면 분할'**
  String get menuSplit;

  /// No description provided for @menuMoveToOtherPane.
  ///
  /// In ko, this message translates to:
  /// **'다른 쪽 화면으로 옮기기'**
  String get menuMoveToOtherPane;

  /// No description provided for @menuFocusOtherPane.
  ///
  /// In ko, this message translates to:
  /// **'다른 쪽 화면으로 가기'**
  String get menuFocusOtherPane;

  /// No description provided for @menuToggleSplitAxis.
  ///
  /// In ko, this message translates to:
  /// **'분할 방향 바꾸기 (좌우·상하)'**
  String get menuToggleSplitAxis;

  /// No description provided for @menuUnsplit.
  ///
  /// In ko, this message translates to:
  /// **'분할 닫기'**
  String get menuUnsplit;

  /// No description provided for @menuShowWhitespace.
  ///
  /// In ko, this message translates to:
  /// **'공백·탭 보기'**
  String get menuShowWhitespace;

  /// No description provided for @menuShowLineEnds.
  ///
  /// In ko, this message translates to:
  /// **'줄끝 보기'**
  String get menuShowLineEnds;

  /// No description provided for @menuRevealInFolder.
  ///
  /// In ko, this message translates to:
  /// **'파일 위치 열기'**
  String get menuRevealInFolder;

  /// No description provided for @menuCopyPath.
  ///
  /// In ko, this message translates to:
  /// **'경로 복사'**
  String get menuCopyPath;

  /// No description provided for @menuOpenTerminal.
  ///
  /// In ko, this message translates to:
  /// **'여기서 터미널 열기'**
  String get menuOpenTerminal;

  /// No description provided for @pathCopied.
  ///
  /// In ko, this message translates to:
  /// **'경로를 복사했습니다.'**
  String get pathCopied;

  /// No description provided for @launchFailed.
  ///
  /// In ko, this message translates to:
  /// **'{program} 을(를) 띄우지 못했습니다.'**
  String launchFailed(String program);

  /// No description provided for @shortcutsTitle.
  ///
  /// In ko, this message translates to:
  /// **'단축키 목록'**
  String get shortcutsTitle;

  /// No description provided for @shortcutsSearch.
  ///
  /// In ko, this message translates to:
  /// **'이름이나 키로 찾기'**
  String get shortcutsSearch;

  /// No description provided for @shortcutsSectionApp.
  ///
  /// In ko, this message translates to:
  /// **'앱'**
  String get shortcutsSectionApp;

  /// No description provided for @shortcutsSectionEditor.
  ///
  /// In ko, this message translates to:
  /// **'편집기'**
  String get shortcutsSectionEditor;

  /// No description provided for @shortcutsNone.
  ///
  /// In ko, this message translates to:
  /// **'맞는 단축키가 없습니다.'**
  String get shortcutsNone;

  /// No description provided for @shortcutsHint.
  ///
  /// In ko, this message translates to:
  /// **'단축키가 없는 명령은 명령 팔레트(⌘⇧P / Ctrl+Shift+P)에서 이름으로 찾습니다. 단축키 바꾸기는 나중에 됩니다.'**
  String get shortcutsHint;

  /// No description provided for @shortcutsUndoRedo.
  ///
  /// In ko, this message translates to:
  /// **'실행 취소 · 다시 실행'**
  String get shortcutsUndoRedo;

  /// No description provided for @shortcutsWordMove.
  ///
  /// In ko, this message translates to:
  /// **'낱말 단위 이동 · 선택'**
  String get shortcutsWordMove;

  /// No description provided for @shortcutsLineEdges.
  ///
  /// In ko, this message translates to:
  /// **'줄 처음·끝 · 문서 처음·끝'**
  String get shortcutsLineEdges;

  /// No description provided for @shortcutsMoveLines.
  ///
  /// In ko, this message translates to:
  /// **'줄 위·아래로 옮기기'**
  String get shortcutsMoveLines;

  /// No description provided for @shortcutsDeleteLine.
  ///
  /// In ko, this message translates to:
  /// **'줄 지우기'**
  String get shortcutsDeleteLine;

  /// No description provided for @shortcutsSelectLine.
  ///
  /// In ko, this message translates to:
  /// **'줄 선택'**
  String get shortcutsSelectLine;

  /// No description provided for @shortcutsFindNext.
  ///
  /// In ko, this message translates to:
  /// **'다음·이전 찾기 (찾기 칸에서)'**
  String get shortcutsFindNext;

  /// No description provided for @encodingOther.
  ///
  /// In ko, this message translates to:
  /// **'그 밖의 인코딩…'**
  String get encodingOther;

  /// No description provided for @actionSplitPreview.
  ///
  /// In ko, this message translates to:
  /// **'나란히 미리 보기'**
  String get actionSplitPreview;

  /// No description provided for @imageUnreadable.
  ///
  /// In ko, this message translates to:
  /// **'그림을 그리지 못했습니다.'**
  String get imageUnreadable;

  /// No description provided for @svgUnreadable.
  ///
  /// In ko, this message translates to:
  /// **'이 SVG 는 그리지 못했습니다. 원문은 그대로입니다 — 👁 로 원문을 보세요.'**
  String get svgUnreadable;

  /// No description provided for @imageReadOnly.
  ///
  /// In ko, this message translates to:
  /// **'그림 파일은 보기만 합니다.'**
  String get imageReadOnly;

  /// No description provided for @menuOpenAsHex.
  ///
  /// In ko, this message translates to:
  /// **'Hex 로 보기'**
  String get menuOpenAsHex;

  /// No description provided for @menuOpenAsText.
  ///
  /// In ko, this message translates to:
  /// **'글로 보기'**
  String get menuOpenAsText;

  /// No description provided for @hexGoToHint.
  ///
  /// In ko, this message translates to:
  /// **'오프셋으로 가기 (0x1F40, 8000)'**
  String get hexGoToHint;

  /// No description provided for @hexFindHexHint.
  ///
  /// In ko, this message translates to:
  /// **'찾을 바이트 (4D 5A)'**
  String get hexFindHexHint;

  /// No description provided for @hexFindTextHint.
  ///
  /// In ko, this message translates to:
  /// **'찾을 글'**
  String get hexFindTextHint;

  /// No description provided for @hexModeHex.
  ///
  /// In ko, this message translates to:
  /// **'Hex'**
  String get hexModeHex;

  /// No description provided for @hexModeText.
  ///
  /// In ko, this message translates to:
  /// **'글'**
  String get hexModeText;

  /// No description provided for @hexFindNext.
  ///
  /// In ko, this message translates to:
  /// **'다음 찾기'**
  String get hexFindNext;

  /// No description provided for @hexNotFound.
  ///
  /// In ko, this message translates to:
  /// **'찾지 못했습니다.'**
  String get hexNotFound;

  /// No description provided for @hexBadPattern.
  ///
  /// In ko, this message translates to:
  /// **'두 자리 16진수로 적어 주세요 (예: 4D 5A).'**
  String get hexBadPattern;

  /// No description provided for @hexBadOffset.
  ///
  /// In ko, this message translates to:
  /// **'파일 안의 오프셋이 아닙니다.'**
  String get hexBadOffset;

  /// No description provided for @hexSearching.
  ///
  /// In ko, this message translates to:
  /// **'찾는 중…'**
  String get hexSearching;

  /// No description provided for @hexEmpty.
  ///
  /// In ko, this message translates to:
  /// **'빈 파일입니다.'**
  String get hexEmpty;

  /// No description provided for @hexOffset.
  ///
  /// In ko, this message translates to:
  /// **'오프셋'**
  String get hexOffset;

  /// No description provided for @hexSelectedBytes.
  ///
  /// In ko, this message translates to:
  /// **'{count}바이트'**
  String hexSelectedBytes(int count);

  /// No description provided for @csvDelimiter.
  ///
  /// In ko, this message translates to:
  /// **'구분자'**
  String get csvDelimiter;

  /// No description provided for @csvTab.
  ///
  /// In ko, this message translates to:
  /// **'탭'**
  String get csvTab;

  /// No description provided for @csvHeader.
  ///
  /// In ko, this message translates to:
  /// **'첫 줄은 머리글'**
  String get csvHeader;

  /// No description provided for @csvFreeze.
  ///
  /// In ko, this message translates to:
  /// **'첫 열 고정'**
  String get csvFreeze;

  /// No description provided for @csvSize.
  ///
  /// In ko, this message translates to:
  /// **'{rows}행 × {columns}열'**
  String csvSize(int rows, int columns);

  /// No description provided for @csvUnclosed.
  ///
  /// In ko, this message translates to:
  /// **'{row}행의 따옴표가 닫히지 않았습니다 — 끝까지 한 칸으로 봅니다.'**
  String csvUnclosed(int row);

  /// No description provided for @csvCell.
  ///
  /// In ko, this message translates to:
  /// **'{row}행 {column}열'**
  String csvCell(int row, int column);

  /// No description provided for @csvEmpty.
  ///
  /// In ko, this message translates to:
  /// **'빈 표입니다.'**
  String get csvEmpty;

  /// No description provided for @treeExpandAll.
  ///
  /// In ko, this message translates to:
  /// **'모두 펴기'**
  String get treeExpandAll;

  /// No description provided for @treeCollapseAll.
  ///
  /// In ko, this message translates to:
  /// **'모두 접기'**
  String get treeCollapseAll;

  /// No description provided for @treeCopyPath.
  ///
  /// In ko, this message translates to:
  /// **'경로 복사'**
  String get treeCopyPath;

  /// No description provided for @treeReveal.
  ///
  /// In ko, this message translates to:
  /// **'원문으로'**
  String get treeReveal;

  /// No description provided for @treePathCopied.
  ///
  /// In ko, this message translates to:
  /// **'경로를 복사했습니다.'**
  String get treePathCopied;

  /// No description provided for @treeHint.
  ///
  /// In ko, this message translates to:
  /// **'마디를 누르면 경로, 두 번 누르면 원문의 그 자리로 갑니다.'**
  String get treeHint;

  /// No description provided for @treeError.
  ///
  /// In ko, this message translates to:
  /// **'읽지 못했습니다: {line}줄 {column}열 — {reason}'**
  String treeError(int line, int column, String reason);

  /// No description provided for @treeRevealError.
  ///
  /// In ko, this message translates to:
  /// **'원문의 그 자리로'**
  String get treeRevealError;

  /// No description provided for @menuCompare.
  ///
  /// In ko, this message translates to:
  /// **'비교…'**
  String get menuCompare;

  /// No description provided for @compareWith.
  ///
  /// In ko, this message translates to:
  /// **'{name} 와(과) 비교'**
  String compareWith(String name);

  /// No description provided for @compareSaved.
  ///
  /// In ko, this message translates to:
  /// **'디스크에 저장된 것'**
  String get compareSaved;

  /// No description provided for @compareFile.
  ///
  /// In ko, this message translates to:
  /// **'파일 고르기…'**
  String get compareFile;

  /// No description provided for @compareNoTabs.
  ///
  /// In ko, this message translates to:
  /// **'다른 탭이 없습니다. 파일을 골라 비교하세요.'**
  String get compareNoTabs;

  /// No description provided for @compareSavedTitle.
  ///
  /// In ko, this message translates to:
  /// **'{name} (저장된 것)'**
  String compareSavedTitle(String name);

  /// No description provided for @compareNext.
  ///
  /// In ko, this message translates to:
  /// **'다음 차이'**
  String get compareNext;

  /// No description provided for @comparePrevious.
  ///
  /// In ko, this message translates to:
  /// **'이전 차이'**
  String get comparePrevious;

  /// No description provided for @compareSwap.
  ///
  /// In ko, this message translates to:
  /// **'좌우 바꾸기'**
  String get compareSwap;

  /// No description provided for @compareRefresh.
  ///
  /// In ko, this message translates to:
  /// **'다시 비교'**
  String get compareRefresh;

  /// No description provided for @compareIgnoreWhitespace.
  ///
  /// In ko, this message translates to:
  /// **'공백 무시'**
  String get compareIgnoreWhitespace;

  /// No description provided for @compareSame.
  ///
  /// In ko, this message translates to:
  /// **'두 쪽이 같습니다.'**
  String get compareSame;

  /// No description provided for @compareSummary.
  ///
  /// In ko, this message translates to:
  /// **'차이 {count}곳 · 지운 줄 {removed} · 넣은 줄 {added}'**
  String compareSummary(int count, int removed, int added);

  /// No description provided for @compareTruncated.
  ///
  /// In ko, this message translates to:
  /// **'다른 곳이 너무 많아 가장 짧은 비교는 아닙니다.'**
  String get compareTruncated;

  /// No description provided for @comparePosition.
  ///
  /// In ko, this message translates to:
  /// **'{index}/{count}'**
  String comparePosition(int index, int count);

  /// No description provided for @hugeGoToHint.
  ///
  /// In ko, this message translates to:
  /// **'줄로 가기'**
  String get hugeGoToHint;

  /// No description provided for @hugeLineNotYet.
  ///
  /// In ko, this message translates to:
  /// **'그 줄은 아직 색인하지 않았습니다.'**
  String get hugeLineNotYet;

  /// No description provided for @hugeBadLine.
  ///
  /// In ko, this message translates to:
  /// **'1–{count} 사이의 줄 번호를 적어 주세요.'**
  String hugeBadLine(int count);

  /// No description provided for @hugeCopied.
  ///
  /// In ko, this message translates to:
  /// **'{count}줄을 복사했습니다.'**
  String hugeCopied(int count);

  /// No description provided for @hugeLines.
  ///
  /// In ko, this message translates to:
  /// **'{count}줄'**
  String hugeLines(String count);

  /// No description provided for @hugeIndexing.
  ///
  /// In ko, this message translates to:
  /// **'줄 색인 중… {percent}%'**
  String hugeIndexing(int percent);

  /// No description provided for @hugeEncodingTooltip.
  ///
  /// In ko, this message translates to:
  /// **'인코딩 (앞부분으로 정했습니다)'**
  String get hugeEncodingTooltip;

  /// No description provided for @readOnlyTooLargeShort.
  ///
  /// In ko, this message translates to:
  /// **'읽기 전용'**
  String get readOnlyTooLargeShort;

  /// No description provided for @hugeFindHint.
  ///
  /// In ko, this message translates to:
  /// **'찾기 (⌘F·Ctrl+F, Enter 다음, Shift+Enter 이전)'**
  String get hugeFindHint;

  /// No description provided for @hugeFindNext.
  ///
  /// In ko, this message translates to:
  /// **'다음 찾기'**
  String get hugeFindNext;

  /// No description provided for @hugeFindPrevious.
  ///
  /// In ko, this message translates to:
  /// **'이전 찾기'**
  String get hugeFindPrevious;

  /// No description provided for @hugeSearching.
  ///
  /// In ko, this message translates to:
  /// **'{count}개 · 찾는 중… {percent}%'**
  String hugeSearching(int count, int percent);

  /// No description provided for @hugeNoMatches.
  ///
  /// In ko, this message translates to:
  /// **'찾지 못했습니다.'**
  String get hugeNoMatches;

  /// No description provided for @hugeMatches.
  ///
  /// In ko, this message translates to:
  /// **'{count}개'**
  String hugeMatches(int count);

  /// No description provided for @hugeTruncated.
  ///
  /// In ko, this message translates to:
  /// **'(10만 개에서 멈춤)'**
  String get hugeTruncated;

  /// No description provided for @hugeBadRegex.
  ///
  /// In ko, this message translates to:
  /// **'정규식이 틀렸습니다: {message}'**
  String hugeBadRegex(String message);

  /// No description provided for @hugeFollow.
  ///
  /// In ko, this message translates to:
  /// **'따라가기'**
  String get hugeFollow;

  /// No description provided for @hugeFollowTooltip.
  ///
  /// In ko, this message translates to:
  /// **'파일이 늘면 끝을 보인다 (tail -f)'**
  String get hugeFollowTooltip;

  /// No description provided for @hugeFollowing.
  ///
  /// In ko, this message translates to:
  /// **'따라가는 중'**
  String get hugeFollowing;

  /// No description provided for @hugeLevelColors.
  ///
  /// In ko, this message translates to:
  /// **'레벨 색'**
  String get hugeLevelColors;

  /// No description provided for @hugeFilterHint.
  ///
  /// In ko, this message translates to:
  /// **'필터: 이 글이 든 줄만 (레벨과 함께 쓰면 둘 다)'**
  String get hugeFilterHint;

  /// No description provided for @hugeFiltering.
  ///
  /// In ko, this message translates to:
  /// **'{count}줄 걸림 · 거르는 중…'**
  String hugeFiltering(String count);

  /// No description provided for @hugeFiltered.
  ///
  /// In ko, this message translates to:
  /// **'{count}줄 걸림'**
  String hugeFiltered(String count);

  /// No description provided for @hugeFilterTruncated.
  ///
  /// In ko, this message translates to:
  /// **'(100만 줄에서 멈춤)'**
  String get hugeFilterTruncated;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ko'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ko':
      return AppLocalizationsKo();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
