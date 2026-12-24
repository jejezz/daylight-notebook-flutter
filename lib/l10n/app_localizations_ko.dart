// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get aboutTooltip => '정보';

  @override
  String aboutVersion(String version, String build) {
    return '버전 $version (빌드 $build)';
  }

  @override
  String get aboutOpenSourceLicenses => '오픈소스 라이선스';

  @override
  String get aboutRepository => 'GitHub';

  @override
  String get commonClose => '닫기';

  @override
  String aboutMenuItem(String appName) {
    return '$appName 정보';
  }

  @override
  String get themeSystem => '시스템 설정 따르기';

  @override
  String get themeLight => '라이트';

  @override
  String get themeDark => '다크';

  @override
  String get languageSystemShort => '시스템';

  @override
  String get settingsTooltip => '설정';

  @override
  String get settingsTitle => '설정';

  @override
  String get settingsSectionAppearance => '외형';

  @override
  String get settingsLanguage => '언어';

  @override
  String get settingsMode => '모드';

  @override
  String get settingsModeSystem => '시스템';

  @override
  String get settingsPalette => '색 구성';

  @override
  String get settingsPaletteSaturn => '새턴';

  @override
  String get settingsPaletteTeal => '청록';

  @override
  String get settingsPaletteAmber => '호박';

  @override
  String get settingsPaletteRose => '장미';

  @override
  String get settingsPaletteSlate => '슬레이트';

  @override
  String get settingsPaletteHighContrast => '고대비';

  @override
  String get aboutTagline => '가볍고 빠른 텍스트·코드 편집기';

  @override
  String get aboutDescription =>
      'Windows, macOS, Linux 에서 쓰는 가볍고 빠른 텍스트·코드 편집기입니다. 지금은 만드는 중이라 기본 편집만 됩니다.';

  @override
  String get homeEmptyTitle => '파일을 여기에 끌어다 놓으세요';

  @override
  String get updateCheckMenuItem => '업데이트 확인';

  @override
  String get updateChecking => '업데이트를 확인하는 중…';

  @override
  String get updateAvailableTitle => '새 버전이 있습니다';

  @override
  String updateAvailableBody(String appName, String current, String latest) {
    return '$appName $latest 버전이 나왔습니다. (현재 $current)';
  }

  @override
  String get updateReleaseNotes => '변경 내용';

  @override
  String updateMoreChanges(int count) {
    return '외 $count건';
  }

  @override
  String get updateViewReleaseNotes => '릴리스 노트 보기';

  @override
  String get updateNow => '지금 업데이트';

  @override
  String get updateLater => '나중에';

  @override
  String get updateSkipVersion => '이 버전 건너뛰기';

  @override
  String get updateDownloading => '내려받는 중…';

  @override
  String get updateVerifying => '파일을 확인하는 중…';

  @override
  String updateDownloadProgress(String received, String total) {
    return '$received / $total';
  }

  @override
  String get updateCancel => '취소';

  @override
  String get updateFailedTitle => '업데이트하지 못했습니다';

  @override
  String get updateCheckFailedTitle => '업데이트를 확인하지 못했습니다';

  @override
  String get updateErrorNetwork =>
      '업데이트 서버에 연결하지 못했습니다. 인터넷 연결을 확인한 뒤 다시 시도해 주세요.';

  @override
  String get updateErrorChecksum =>
      '내려받은 파일이 올바르지 않아 설치하지 않았습니다. 잠시 뒤에 다시 시도해 주세요.';

  @override
  String get updateErrorInstall => '설치를 시작하지 못했습니다.';

  @override
  String get updateErrorGeneric =>
      '업데이트 서버에서 예상하지 못한 응답을 받았습니다. 잠시 뒤에 다시 시도해 주세요.';

  @override
  String get updateUpToDateTitle => '최신 버전입니다';

  @override
  String updateUpToDateBody(String version) {
    return '$version 버전을 사용 중입니다.';
  }

  @override
  String get updateUnavailableTitle => '직접 설치해 주세요';

  @override
  String updateUnavailableBody(String latest) {
    return '$latest 버전이 있지만 앱에서 자동으로 설치할 수 없습니다. 릴리스 페이지에서 받아 주세요.';
  }

  @override
  String get updateOpenReleasePage => '릴리스 페이지 열기';

  @override
  String get updateBrowserDownloadTitle => '브라우저에서 내려받습니다';

  @override
  String updateBrowserDownloadBody(String appName) {
    return '브라우저가 새 버전 내려받기를 시작합니다. 받은 DMG를 열어 $appName 을(를) Applications 폴더로 끌어다 놓아 주세요. 실행 중이면 종료한 뒤 덮어쓰세요.';
  }

  @override
  String get updateMacosOpenedTitle => '설치 창이 열렸습니다';

  @override
  String updateMacosOpenedBody(String appName) {
    return '열린 창에서 $appName 을(를) Applications 폴더로 끌어다 놓아 주세요. 실행 중이면 종료한 뒤 덮어쓰세요.';
  }

  @override
  String get updateWindowsInstallTitle => '설치 프로그램을 열었습니다';

  @override
  String updateWindowsInstallBody(String appName) {
    return '설치하려면 $appName 을(를) 종료해야 합니다. 설치 프로그램의 안내를 따라 주세요.';
  }

  @override
  String updateQuitApp(String appName) {
    return '$appName 종료';
  }

  @override
  String get updateLinuxInstallTitle => '설치를 준비했습니다';

  @override
  String updateLinuxInstallBody(String appName) {
    return '$appName 을(를) 종료하고 설치합니다. 설치가 끝나면 자동으로 다시 시작됩니다.';
  }

  @override
  String get updateQuitAndInstall => '종료하고 설치';

  @override
  String get updateBusyTitle => '지금은 업데이트할 수 없습니다';

  @override
  String get updateBusyBody => '작업이 진행 중입니다. 끝난 뒤에 다시 시도해 주세요.';

  @override
  String get actionOpen => '열기';

  @override
  String get actionNewFile => '새 파일';

  @override
  String get actionFromClipboard => '클립보드에서 가져오기';

  @override
  String get actionSave => '저장';

  @override
  String get actionCloseTab => '탭 닫기';

  @override
  String untitledName(int number) {
    return '새 문서 $number';
  }

  @override
  String get clipboardEmpty => '클립보드에 글이 없습니다';

  @override
  String openFailed(String error) {
    return '열지 못했습니다: $error';
  }

  @override
  String saveLossy(String name) {
    return '$name 은(는) 글로 모두 읽지 못한 파일이라 저장하지 않습니다. 저장하면 내용이 깨집니다. 글 파일이면 상태 줄에서 인코딩을 골라 다시 여세요.';
  }

  @override
  String get saveReplacedTitle => '깨진 글자를 바꿔 저장할까요?';

  @override
  String saveReplacedBody(String name) {
    return '$name 에는 글로 읽지 못한 바이트가 있습니다. 새 파일에는 그 자리가 � 로 바뀌어 저장됩니다. 원본은 그대로 둡니다.';
  }

  @override
  String get saveLossyOriginal => '원본에는 덮어쓰지 않습니다. 다른 이름을 고르세요.';

  @override
  String get saveTypeText => '텍스트 문서 (*.txt)';

  @override
  String saveTypeOther(String name, String extension) {
    return '$name 파일 (*.$extension)';
  }

  @override
  String get saveTypeAll => '모든 파일 (*.*)';

  @override
  String get overwriteExistsTitle => '파일이 이미 있습니다';

  @override
  String overwriteExistsBody(String name) {
    return '$name 의 내용을 지우고 이 탭의 글로 덮어씁니다.';
  }

  @override
  String saveFailed(String error) {
    return '저장하지 못했습니다: $error';
  }

  @override
  String saveUnencodable(
    String character,
    String encoding,
    int line,
    int column,
  ) {
    return '\'$character\'는 $encoding으로 저장할 수 없습니다 ($line줄 $column열). 파일은 바뀌지 않았습니다.';
  }

  @override
  String get readOnlyBinary => '바이너리 파일이라 읽기 전용으로 열었습니다';

  @override
  String get readOnlyUndecodable =>
      '인코딩을 알 수 없어 읽기 전용으로 열었습니다. 고치려면 다른 이름으로 저장하세요.';

  @override
  String get readOnlyLineTooLong => '너무 긴 줄이 있어 읽기 전용으로 열었습니다';

  @override
  String get readOnlyTooLarge => '50 MB 가 넘는 파일이라 읽기 전용으로 열었습니다';

  @override
  String get unsavedTitle => '저장하지 않은 변경';

  @override
  String unsavedBody(String name) {
    return '$name의 변경을 저장할까요?';
  }

  @override
  String get unsavedDiscard => '저장 안 함';

  @override
  String get commonCancel => '취소';

  @override
  String get commonCopy => '복사';

  @override
  String get homeEmptySubtitle => '또는 아래에서 열거나 새로 만드세요';

  @override
  String get dropRelease => '놓으면 엽니다';

  @override
  String get recentTitle => '최근 파일';

  @override
  String get recentRemove => '목록에서 빼기';

  @override
  String get recentPickFile => '파일 고르기';

  @override
  String restoredUnsaved(int count) {
    return '저장하지 않은 문서 $count개를 되살렸습니다.';
  }

  @override
  String restoredChangedOnDisk(int count) {
    return '그중 $count개는 그 사이 디스크의 파일이 바뀌었습니다. 저장하면 디스크의 내용을 덮어씁니다.';
  }

  @override
  String restoredMissing(int count) {
    return '없어진 파일 $count개는 열지 못했습니다.';
  }

  @override
  String statusLineColumn(int line, int column) {
    return '줄 $line, 열 $column';
  }

  @override
  String statusSelection(int chars) {
    return '$chars자 선택';
  }

  @override
  String statusSelectionLines(int chars, int lines) {
    return '$lines줄 $chars자 선택';
  }

  @override
  String get statusReadOnly => '읽기 전용';

  @override
  String get statusLargeFile => '큰 파일';

  @override
  String get statusLargeFileTooltip =>
      '빠르게 편집하도록 접기·짝 괄호·자동 완성을 껐습니다. 구문 강조는 보이는 부분 둘레만 합니다';

  @override
  String get statusLanguageTooltip => '구문 강조 언어 바꾸기';

  @override
  String get languagePlain => '일반 텍스트';

  @override
  String get statusEncodingTooltip => '인코딩: 다시 열기 또는 변환';

  @override
  String get statusEncodingUnsure => '인코딩을 추측했습니다. 글자가 깨져 보이면 다른 인코딩으로 다시 여세요';

  @override
  String get encodingReopenHeader => '다른 인코딩으로 다시 열기';

  @override
  String get encodingConvertHeader => '저장할 인코딩 바꾸기';

  @override
  String get statusLineEndingTooltip => '줄끝 바꾸기';

  @override
  String statusMixedLineEndings(String ending) {
    return '줄끝이 섞여 있습니다. 저장하면 모두 $ending로 바뀝니다';
  }

  @override
  String get reopenNeedsSave =>
      '수정한 문서는 다른 인코딩으로 다시 열 수 없습니다. 먼저 저장하거나 바뀐 것을 버리세요';

  @override
  String get settingsSectionEditor => '편집기';

  @override
  String get settingsEditorColorTheme => '색 테마';

  @override
  String get editorThemeApp => '앱 색 따르기';

  @override
  String get settingsEditorColorThemeHint => '\'앱 색 따르기\'만 외형의 모드를 따릅니다';

  @override
  String get settingsEditorThemeLight => '밝은 테마';

  @override
  String get settingsEditorThemeDark => '어두운 테마';

  @override
  String get findHint => '찾기';

  @override
  String get findReplaceHint => '바꿀 내용';

  @override
  String get findNoResults => '결과 없음';

  @override
  String findCount(int current, int total) {
    return '$current/$total';
  }

  @override
  String get findMatchCase => '대소문자 구분';

  @override
  String get findRegex => '정규식';

  @override
  String get findPrevious => '이전 (Shift+Enter)';

  @override
  String get findNext => '다음 (Enter)';

  @override
  String get findClose => '찾기 닫기 (Esc)';

  @override
  String get findToggleReplace => '바꾸기 보기/숨기기';

  @override
  String get findReplaceOne => '바꾸기';

  @override
  String get findReplaceAll => '모두 바꾸기';

  @override
  String get findSearching => '찾는 중…';

  @override
  String get goToLineTitle => '줄로 이동';

  @override
  String goToLineHint(int count) {
    return '줄 번호 (1–$count), 줄:열 도 됩니다';
  }

  @override
  String goToLineInvalid(int count) {
    return '1부터 $count 사이의 줄 번호를 적으세요';
  }

  @override
  String get goToLineGo => '이동';

  @override
  String get statusPositionTooltip => '줄로 이동 (Ctrl+G)';

  @override
  String get actionFind => '찾기·바꾸기';

  @override
  String get statusZoomReset => '기본 크기로 (Ctrl+0)';

  @override
  String get settingsEditorFont => '글꼴';

  @override
  String get settingsEditorFontHint => '기본 고정폭 글꼴';

  @override
  String get settingsEditorFontMono => '고정폭';

  @override
  String get settingsEditorFontSearch => '글꼴 찾기';

  @override
  String get settingsEditorFontNone => '맞는 글꼴이 없습니다';

  @override
  String get toolbarCompare => '비교';

  @override
  String get settingsEditorFontDefault => '기본으로';

  @override
  String settingsEditorFontMissing(String name) {
    return '\'$name\' 글꼴을 찾지 못해 기본 글꼴로 보입니다';
  }

  @override
  String get settingsEditorLineHeight => '줄 간격';

  @override
  String get settingsEditorLigatures => '합자 (=> != 같은 글자를 합쳐 보이기)';

  @override
  String get settingsEditorPreview => '미리 보기';

  @override
  String get menuFile => '파일';

  @override
  String get menuEdit => '편집';

  @override
  String get menuView => '보기';

  @override
  String get menuOpen => '열기…';

  @override
  String get menuSaveAs => '다른 이름으로 저장…';

  @override
  String get menuRecentEmpty => '최근 파일 없음';

  @override
  String get menuFind => '찾기';

  @override
  String get menuReplace => '바꾸기';

  @override
  String get menuGoToLine => '줄로 이동…';

  @override
  String get menuToggleFold => '커서 구간 접기·펴기';

  @override
  String get menuZoomIn => '확대';

  @override
  String get menuZoomOut => '축소';

  @override
  String get menuZoomReset => '기본 크기';

  @override
  String get menuFoldAll => '모두 접기';

  @override
  String get menuUnfoldAll => '모두 펴기';

  @override
  String markdownImage(String alt) {
    return '(이미지: $alt)';
  }

  @override
  String get markdownImageUnavailable => '(이미지를 불러올 수 없습니다)';

  @override
  String get actionPreview => 'Markdown 미리 보기';

  @override
  String get actionEditSource => '편집으로 돌아가기';

  @override
  String externalModified(String name) {
    return '\'$name\' 이(가) 디스크에서 바뀌었습니다. 이 탭에는 저장하지 않은 수정이 있습니다.';
  }

  @override
  String externalDeleted(String name) {
    return '\'$name\' 이(가) 디스크에서 지워졌습니다. 저장하면 다시 만듭니다.';
  }

  @override
  String get externalReload => '디스크 내용으로 다시 읽기';

  @override
  String get externalKeepMine => '내 것 유지';

  @override
  String get overwriteTitle => '디스크의 파일이 바뀌었습니다';

  @override
  String get overwriteBody => '다른 프로그램이 바꾼 내용을 지우고 이 탭의 글로 덮어씁니다.';

  @override
  String get overwriteConfirm => '덮어쓰기';

  @override
  String get menuSaveAll => '모두 저장';

  @override
  String get menuCloseOtherTabs => '다른 탭 모두 닫기';

  @override
  String get menuToggleComment => '줄 주석 전환';

  @override
  String get menuToggleBlockComment => '블록 주석 전환';

  @override
  String get menuWordWrap => '자동 줄 바꿈';

  @override
  String get menuFullScreen => '전체 화면';

  @override
  String get fullScreenHint => '전체 화면입니다. F11 로 나갑니다.';

  @override
  String get fullScreenHintMac => '전체 화면입니다. ⌃⌘F 로 나갑니다.';

  @override
  String get fullScreenExit => '전체 화면 나가기';

  @override
  String get settingsAutoSave => '자동 저장';

  @override
  String get settingsAutoSaveHelp =>
      '파일이 있는 문서를 입력이 멈추고 3초 뒤나 창을 벗어날 때 저장합니다. 새 문서, 줄끝이 섞인 파일, 2 MB 넘는 파일은 저장하지 않습니다.';

  @override
  String autoSaveFailed(String name, String error) {
    return '$name 을(를) 자동 저장하지 못했습니다: $error';
  }

  @override
  String get menuCut => '잘라내기';

  @override
  String get menuCopy => '복사';

  @override
  String get menuPaste => '붙여넣기';

  @override
  String get menuSelectAll => '모두 선택';

  @override
  String get menuConvert => '변환';

  @override
  String get menuBase64Encode => 'Base64 인코딩';

  @override
  String get menuBase64Decode => 'Base64 해석';

  @override
  String get menuUrlEncode => 'URL 인코딩';

  @override
  String get menuUrlDecode => 'URL 해석';

  @override
  String get menuTimestampToDate => '타임스탬프 → 날짜';

  @override
  String get menuDateToTimestamp => '날짜 → 타임스탬프';

  @override
  String get menuHashes => '해시 보기…';

  @override
  String get hashTitleSelection => '고른 글의 해시';

  @override
  String get hashTitleDocument => '문서 전체의 해시';

  @override
  String get hashNote => '편집기의 글을 UTF-8, 줄끝 LF 로 계산합니다. 파일의 해시와 다를 수 있습니다.';

  @override
  String get hashCopy => '복사';

  @override
  String get convertNeedsSelection => '바꿀 글을 먼저 선택하세요.';

  @override
  String get convertNotBase64 => 'Base64 가 아닙니다.';

  @override
  String get convertNotUtf8 => '해석한 결과가 글(UTF-8)이 아니어서 바꾸지 않았습니다.';

  @override
  String get convertNotUrl => 'URL 인코딩된 글이 아닙니다.';

  @override
  String get convertNotTimestamp => '유닉스 타임스탬프(숫자)가 아닙니다.';

  @override
  String get convertNotDate => '날짜가 아닙니다. 예: 2026-11-30 17:15:00';

  @override
  String get menuReopenClosed => '닫은 탭 다시 열기';

  @override
  String get saveCopyTitle => '저장이 끝나지 않은 파일';

  @override
  String saveCopyBody(String path) {
    return '$path 을(를) 저장하다가 앱이 꺼졌습니다. 저장하기 전의 원본을 복사해 두었습니다.';
  }

  @override
  String get saveCopyOpen => '원본을 새 탭으로 열기';

  @override
  String get saveCopyLater => '나중에';

  @override
  String get saveCopyDiscard => '복사본 지우기';

  @override
  String get menuFindInFolder => '폴더에서 찾기…';

  @override
  String get folderSearchTitle => '폴더에서 찾기';

  @override
  String get folderSearchOpenTitle => '열린 문서에서 찾기';

  @override
  String get folderSearchFolderHint => '폴더';

  @override
  String get folderSearchPickFolder => '폴더 고르기';

  @override
  String get folderSearchIncludeHint => '포함할 파일 (예: *.dart, *.md)';

  @override
  String get folderSearchExcludeHint => '제외할 파일·폴더';

  @override
  String get folderSearchWholeWord => '단어 단위';

  @override
  String get folderSearchStart => '찾기 (Enter)';

  @override
  String get folderSearchStop => '멈추기';

  @override
  String get folderSearchNoFolder => '찾을 폴더를 고르세요';

  @override
  String folderSearchSearching(int scanned) {
    final intl.NumberFormat scannedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String scannedString = scannedNumberFormat.format(scanned);

    return '찾는 중… 파일 $scannedString개';
  }

  @override
  String folderSearchSummary(
    int matches,
    int matchedFiles,
    int scanned,
    String seconds,
  ) {
    final intl.NumberFormat matchesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String matchesString = matchesNumberFormat.format(matches);
    final intl.NumberFormat matchedFilesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String matchedFilesString = matchedFilesNumberFormat.format(
      matchedFiles,
    );
    final intl.NumberFormat scannedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String scannedString = scannedNumberFormat.format(scanned);

    return '일치 $matchesString개 · 파일 $matchedFilesString/$scannedString개 · $seconds초';
  }

  @override
  String folderSearchSkipped(int binary, int large, int unreadable) {
    final intl.NumberFormat binaryNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String binaryString = binaryNumberFormat.format(binary);
    final intl.NumberFormat largeNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String largeString = largeNumberFormat.format(large);
    final intl.NumberFormat unreadableNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String unreadableString = unreadableNumberFormat.format(unreadable);

    return '건너뜀: 바이너리 $binaryString · 큰 파일 $largeString · 읽지 못함 $unreadableString';
  }

  @override
  String folderSearchLimit(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return '일치가 너무 많아 $limitString개에서 멈췄습니다';
  }

  @override
  String get folderSearchCancelled => '멈췄습니다';

  @override
  String get folderSearchClose => '찾기 패널 닫기';

  @override
  String get folderSearchCollapseAll => '모두 접기';

  @override
  String get folderSearchExpandAll => '모두 펴기';

  @override
  String get folderSearchScopeFolder => '폴더';

  @override
  String get folderSearchScopeOpen => '열린 문서';

  @override
  String get folderSearchRemoveFile => '결과에서 빼기 (바꾸지 않음)';

  @override
  String get folderReplaceConfirmTitle => '모두 바꿀까요?';

  @override
  String folderReplaceConfirmBody(int files, int matches) {
    final intl.NumberFormat filesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String filesString = filesNumberFormat.format(files);
    final intl.NumberFormat matchesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String matchesString = matchesNumberFormat.format(matches);

    return '파일 $filesString개에서 일치 $matchesString개를 바꿉니다.';
  }

  @override
  String folderReplaceConfirmOpen(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '열린 문서 $countString개는 편집기에서 바뀝니다. 실행 취소할 수 있고, 저장은 직접 합니다.';
  }

  @override
  String folderReplaceConfirmDisk(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '디스크의 파일 $countString개는 바로 저장되며 되돌릴 수 없습니다.';
  }

  @override
  String get folderReplaceConfirmAction => '바꾸기';

  @override
  String folderReplaceDone(int count, int files) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);
    final intl.NumberFormat filesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String filesString = filesNumberFormat.format(files);

    return '파일 $filesString개에서 $countString개를 바꿨습니다';
  }

  @override
  String folderReplaceSkipped(int changed, int unencodable, int failed) {
    final intl.NumberFormat changedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String changedString = changedNumberFormat.format(changed);
    final intl.NumberFormat unencodableNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String unencodableString = unencodableNumberFormat.format(
      unencodable,
    );
    final intl.NumberFormat failedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String failedString = failedNumberFormat.format(failed);

    return '건너뜀: 그 사이 바뀐 파일 $changedString · 인코딩으로 쓸 수 없음 $unencodableString · 실패 $failedString';
  }

  @override
  String get findInSelection => '선택 영역에서 찾기 (여러 글자를 선택하고 켠다)';

  @override
  String get menuLines => '줄';

  @override
  String get menuCase => '대소문자·이름 표기';

  @override
  String get menuSortAscending => '오름차순 정렬';

  @override
  String get menuSortDescending => '내림차순 정렬';

  @override
  String get menuSortIgnoreCase => '대소문자 무시하고 정렬';

  @override
  String get menuRemoveDuplicates => '중복 줄 지우기';

  @override
  String get menuRemoveEmpty => '빈 줄 지우기';

  @override
  String get menuTrimTrailing => '줄 끝 공백 지우기';

  @override
  String get menuJoinLines => '줄 합치기';

  @override
  String get menuDuplicateLines => '줄 복제';

  @override
  String get menuUpperCase => '대문자로';

  @override
  String get menuLowerCase => '소문자로';

  @override
  String get menuTitleCase => '낱말 첫 글자 대문자';

  @override
  String get menuCamelCase => 'camelCase';

  @override
  String get menuPascalCase => 'PascalCase';

  @override
  String get menuSnakeCase => 'snake_case';

  @override
  String get menuKebabCase => 'kebab-case';

  @override
  String get menuConstantCase => 'CONSTANT_CASE';

  @override
  String get menuFormatDocument => '문서 정렬 (JSON·XML)';

  @override
  String get menuCompactJson => 'JSON 한 줄로';

  @override
  String formatFailed(int line, int column, String reason) {
    return '정렬하지 못했습니다: $line줄 $column열 — $reason';
  }

  @override
  String formatUnexpected(String found) {
    return '예상하지 못한 ‘$found’';
  }

  @override
  String get formatUnexpectedEnd => '글이 도중에 끝났습니다';

  @override
  String formatMismatchedTag(String found, String expected) {
    return '</$expected> 가 와야 하는데 </$found> 입니다';
  }

  @override
  String get statusIndentTooltip => '들여쓰기';

  @override
  String get statusIndentTabs => '탭';

  @override
  String statusIndentSpaces(int count) {
    return '공백 $count';
  }

  @override
  String get indentUseTabs => '탭으로 들여쓰기';

  @override
  String indentUseSpaces(int count) {
    return '공백 $count칸으로 들여쓰기';
  }

  @override
  String get indentConvertToTabs => '들여쓰기를 탭으로 바꾸기';

  @override
  String get indentConvertToSpaces => '들여쓰기를 공백으로 바꾸기';

  @override
  String indentConverted(int count) {
    return '줄 $count개의 들여쓰기를 바꿨습니다';
  }

  @override
  String get settingsDefaultIndent => '새 문서의 들여쓰기';

  @override
  String get settingsDefaultIndentHelp =>
      '들여 쓴 줄이 없는 파일과 새 문서에 쓴다. 들여 쓴 파일은 그 파일의 방식을 따른다.';

  @override
  String get settingsWordCompletion => '단어 자동 완성';

  @override
  String get settingsWordCompletionHelp =>
      '두 글자 이상 쓰면 문서 안 낱말을 제안한다 (↑↓ 로 고르고 Enter). 2 MB 가 넘는 파일에서는 꺼진다.';

  @override
  String get menuCommandPalette => '명령 팔레트…';

  @override
  String get menuQuickOpen => '빠른 파일 전환…';

  @override
  String get paletteCommandHint => '명령 이름 (한글 초성도 된다)';

  @override
  String get paletteFileHint => '파일 이름 — 명령은 > 로 시작';

  @override
  String get paletteNothing => '맞는 것이 없습니다';

  @override
  String get paletteOpenTab => '열린 탭';

  @override
  String get menuBookmarks => '북마크';

  @override
  String get menuToggleBookmark => '북마크 켜기·끄기';

  @override
  String get menuNextBookmark => '다음 북마크';

  @override
  String get menuPreviousBookmark => '이전 북마크';

  @override
  String get menuClearBookmarks => '북마크 모두 지우기';

  @override
  String get menuCopyBookmarkedLines => '북마크한 줄 복사';

  @override
  String get menuDeleteBookmarkedLines => '북마크한 줄 지우기';

  @override
  String bookmarksCopied(int count) {
    return '북마크한 줄 $count개를 복사했습니다';
  }

  @override
  String get menuGoToMatchingBracket => '짝 괄호로 이동';

  @override
  String get menuBlockSelection => '블록 선택';

  @override
  String get menuBlockUp => '블록 선택 위로 넓히기';

  @override
  String get menuBlockDown => '블록 선택 아래로 넓히기';

  @override
  String get menuBlockLeft => '블록 선택 왼쪽으로 넓히기';

  @override
  String get menuBlockRight => '블록 선택 오른쪽으로 넓히기';

  @override
  String get menuToggleReadOnly => '읽기 전용 켜기·끄기';

  @override
  String get readOnlyNoPermission =>
      '쓰기 권한이 없는 파일입니다. 눌러서 고칠 수 있게 할 수 있지만 저장은 다른 이름으로 하세요.';

  @override
  String get readOnlyLocked => '직접 읽기 전용으로 잠갔습니다. 눌러서 풀기.';

  @override
  String saveDenied(String name) {
    return '$name 에 저장할 권한이 없습니다. 다른 이름으로 저장하세요.';
  }

  @override
  String get sidebarTitle => '폴더';

  @override
  String get sidebarOpenFolder => '폴더 열기…';

  @override
  String get sidebarRefresh => '다시 읽기';

  @override
  String get sidebarClose => '사이드바 닫기';

  @override
  String get sidebarEmpty => '폴더를 열면 여기에 파일이 보입니다. 폴더를 창에 끌어다 놓아도 됩니다.';

  @override
  String get menuToggleSidebar => '폴더 사이드바 보이기·숨기기';

  @override
  String get menuSplit => '화면 분할';

  @override
  String get menuMoveToOtherPane => '다른 쪽 화면으로 옮기기';

  @override
  String get menuFocusOtherPane => '다른 쪽 화면으로 가기';

  @override
  String get menuToggleSplitAxis => '분할 방향 바꾸기 (좌우·상하)';

  @override
  String get menuUnsplit => '분할 닫기';

  @override
  String get menuShowWhitespace => '공백·탭 보기';

  @override
  String get menuShowLineEnds => '줄끝 보기';

  @override
  String get menuRevealInFolder => '파일 위치 열기';

  @override
  String get menuCopyPath => '경로 복사';

  @override
  String get menuOpenTerminal => '여기서 터미널 열기';

  @override
  String get pathCopied => '경로를 복사했습니다.';

  @override
  String launchFailed(String program) {
    return '$program 을(를) 띄우지 못했습니다.';
  }

  @override
  String get shortcutsTitle => '단축키 목록';

  @override
  String get shortcutsSearch => '이름이나 키로 찾기';

  @override
  String get shortcutsSectionApp => '앱';

  @override
  String get shortcutsSectionEditor => '편집기';

  @override
  String get shortcutsNone => '맞는 단축키가 없습니다.';

  @override
  String get shortcutsHint =>
      '단축키가 없는 명령은 명령 팔레트(⌘⇧P / Ctrl+Shift+P)에서 이름으로 찾습니다. 단축키 바꾸기는 나중에 됩니다.';

  @override
  String get shortcutsUndoRedo => '실행 취소 · 다시 실행';

  @override
  String get shortcutsWordMove => '낱말 단위 이동 · 선택';

  @override
  String get shortcutsLineEdges => '줄 처음·끝 · 문서 처음·끝';

  @override
  String get shortcutsMoveLines => '줄 위·아래로 옮기기';

  @override
  String get shortcutsDeleteLine => '줄 지우기';

  @override
  String get shortcutsSelectLine => '줄 선택';

  @override
  String get shortcutsFindNext => '다음·이전 찾기 (찾기 칸에서)';

  @override
  String get encodingOther => '그 밖의 인코딩…';

  @override
  String get actionSplitPreview => '나란히 미리 보기';

  @override
  String get imageUnreadable => '그림을 그리지 못했습니다.';

  @override
  String get svgUnreadable => '이 SVG 는 그리지 못했습니다. 원문은 그대로입니다 — 👁 로 원문을 보세요.';

  @override
  String get imageReadOnly => '그림 파일은 보기만 합니다.';

  @override
  String get menuOpenAsHex => 'Hex 로 보기';

  @override
  String get menuOpenAsText => '글로 보기';

  @override
  String get hexGoToHint => '오프셋으로 가기 (0x1F40, 8000)';

  @override
  String get hexFindHexHint => '찾을 바이트 (4D 5A)';

  @override
  String get hexFindTextHint => '찾을 글';

  @override
  String get hexModeHex => 'Hex';

  @override
  String get hexModeText => '글';

  @override
  String get hexFindNext => '다음 찾기';

  @override
  String get hexNotFound => '찾지 못했습니다.';

  @override
  String get hexBadPattern => '두 자리 16진수로 적어 주세요 (예: 4D 5A).';

  @override
  String get hexBadOffset => '파일 안의 오프셋이 아닙니다.';

  @override
  String get hexSearching => '찾는 중…';

  @override
  String get hexEmpty => '빈 파일입니다.';

  @override
  String get hexOffset => '오프셋';

  @override
  String hexSelectedBytes(int count) {
    return '$count바이트';
  }

  @override
  String get csvDelimiter => '구분자';

  @override
  String get csvTab => '탭';

  @override
  String get csvHeader => '첫 줄은 머리글';

  @override
  String get csvFreeze => '첫 열 고정';

  @override
  String csvSize(int rows, int columns) {
    return '$rows행 × $columns열';
  }

  @override
  String csvUnclosed(int row) {
    return '$row행의 따옴표가 닫히지 않았습니다 — 끝까지 한 칸으로 봅니다.';
  }

  @override
  String csvCell(int row, int column) {
    return '$row행 $column열';
  }

  @override
  String get csvEmpty => '빈 표입니다.';

  @override
  String get treeExpandAll => '모두 펴기';

  @override
  String get treeCollapseAll => '모두 접기';

  @override
  String get treeCopyPath => '경로 복사';

  @override
  String get treeReveal => '원문으로';

  @override
  String get treePathCopied => '경로를 복사했습니다.';

  @override
  String get treeHint => '마디를 누르면 경로, 두 번 누르면 원문의 그 자리로 갑니다.';

  @override
  String treeError(int line, int column, String reason) {
    return '읽지 못했습니다: $line줄 $column열 — $reason';
  }

  @override
  String get treeRevealError => '원문의 그 자리로';

  @override
  String get menuCompare => '비교…';

  @override
  String compareWith(String name) {
    return '$name 와(과) 비교';
  }

  @override
  String get compareSaved => '디스크에 저장된 것';

  @override
  String get compareFile => '파일 고르기…';

  @override
  String get compareNoTabs => '다른 탭이 없습니다. 파일을 골라 비교하세요.';

  @override
  String compareSavedTitle(String name) {
    return '$name (저장된 것)';
  }

  @override
  String get compareNext => '다음 차이';

  @override
  String get comparePrevious => '이전 차이';

  @override
  String get compareSwap => '좌우 바꾸기';

  @override
  String get compareRefresh => '다시 비교';

  @override
  String get compareIgnoreWhitespace => '공백 무시';

  @override
  String get compareSame => '두 쪽이 같습니다.';

  @override
  String compareSummary(int count, int removed, int added) {
    return '차이 $count곳 · 지운 줄 $removed · 넣은 줄 $added';
  }

  @override
  String get compareTruncated => '다른 곳이 너무 많아 가장 짧은 비교는 아닙니다.';

  @override
  String comparePosition(int index, int count) {
    return '$index/$count';
  }

  @override
  String get hugeGoToHint => '줄로 가기';

  @override
  String get hugeLineNotYet => '그 줄은 아직 색인하지 않았습니다.';

  @override
  String hugeBadLine(int count) {
    return '1–$count 사이의 줄 번호를 적어 주세요.';
  }

  @override
  String hugeCopied(int count) {
    return '$count줄을 복사했습니다.';
  }

  @override
  String hugeLines(String count) {
    return '$count줄';
  }

  @override
  String hugeIndexing(int percent) {
    return '줄 색인 중… $percent%';
  }

  @override
  String get hugeEncodingTooltip => '인코딩 (앞부분으로 정했습니다)';

  @override
  String get readOnlyTooLargeShort => '읽기 전용';

  @override
  String get hugeFindHint => '찾기 (⌘F·Ctrl+F, Enter 다음, Shift+Enter 이전)';

  @override
  String get hugeFindNext => '다음 찾기';

  @override
  String get hugeFindPrevious => '이전 찾기';

  @override
  String hugeSearching(int count, int percent) {
    return '$count개 · 찾는 중… $percent%';
  }

  @override
  String get hugeNoMatches => '찾지 못했습니다.';

  @override
  String hugeMatches(int count) {
    return '$count개';
  }

  @override
  String get hugeTruncated => '(10만 개에서 멈춤)';

  @override
  String hugeBadRegex(String message) {
    return '정규식이 틀렸습니다: $message';
  }

  @override
  String get hugeFollow => '따라가기';

  @override
  String get hugeFollowTooltip => '파일이 늘면 끝을 보인다 (tail -f)';

  @override
  String get hugeFollowing => '따라가는 중';

  @override
  String get hugeLevelColors => '레벨 색';

  @override
  String get hugeFilterHint => '필터: 이 글이 든 줄만 (레벨과 함께 쓰면 둘 다)';

  @override
  String hugeFiltering(String count) {
    return '$count줄 걸림 · 거르는 중…';
  }

  @override
  String hugeFiltered(String count) {
    return '$count줄 걸림';
  }

  @override
  String get hugeFilterTruncated => '(100만 줄에서 멈춤)';
}
