// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get aboutTooltip => 'About';

  @override
  String aboutVersion(String version, String build) {
    return 'Version $version (build $build)';
  }

  @override
  String get aboutOpenSourceLicenses => 'Open Source Licenses';

  @override
  String get aboutRepository => 'GitHub';

  @override
  String get commonClose => 'Close';

  @override
  String aboutMenuItem(String appName) {
    return 'About $appName';
  }

  @override
  String get themeSystem => 'Follow System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get languageSystemShort => 'System';

  @override
  String get settingsTooltip => 'Settings';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsSectionAppearance => 'Appearance';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsMode => 'Mode';

  @override
  String get settingsModeSystem => 'System';

  @override
  String get settingsPalette => 'Color scheme';

  @override
  String get settingsPaletteSaturn => 'Saturn';

  @override
  String get settingsPaletteTeal => 'Teal';

  @override
  String get settingsPaletteAmber => 'Amber';

  @override
  String get settingsPaletteRose => 'Rose';

  @override
  String get settingsPaletteSlate => 'Slate';

  @override
  String get settingsPaletteHighContrast => 'High contrast';

  @override
  String get aboutTagline => 'A fast, lightweight text and code editor';

  @override
  String get aboutDescription =>
      'A text and code editor for Windows, macOS and Linux. It is still being built, so only basic editing works for now.';

  @override
  String get homeEmptyTitle => 'Drop files here';

  @override
  String get updateCheckMenuItem => 'Check for Updates';

  @override
  String get updateChecking => 'Checking for updates…';

  @override
  String get updateAvailableTitle => 'A new version is available';

  @override
  String updateAvailableBody(String appName, String current, String latest) {
    return '$appName $latest is available. You have $current.';
  }

  @override
  String get updateReleaseNotes => 'What\'s new';

  @override
  String updateMoreChanges(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'and $count more',
      one: 'and 1 more',
    );
    return '$_temp0';
  }

  @override
  String get updateViewReleaseNotes => 'Release notes';

  @override
  String get updateNow => 'Update now';

  @override
  String get updateLater => 'Later';

  @override
  String get updateSkipVersion => 'Skip this version';

  @override
  String get updateDownloading => 'Downloading…';

  @override
  String get updateVerifying => 'Verifying the file…';

  @override
  String updateDownloadProgress(String received, String total) {
    return '$received / $total';
  }

  @override
  String get updateCancel => 'Cancel';

  @override
  String get updateFailedTitle => 'Couldn\'t update';

  @override
  String get updateCheckFailedTitle => 'Couldn\'t check for updates';

  @override
  String get updateErrorNetwork =>
      'Couldn\'t reach the update server. Check your internet connection and try again.';

  @override
  String get updateErrorChecksum =>
      'The downloaded file didn\'t pass verification, so it was not installed. Please try again later.';

  @override
  String get updateErrorInstall => 'Couldn\'t start the installation.';

  @override
  String get updateErrorGeneric =>
      'The update server sent an unexpected response. Please try again later.';

  @override
  String get updateUpToDateTitle => 'You\'re up to date';

  @override
  String updateUpToDateBody(String version) {
    return 'You\'re using version $version.';
  }

  @override
  String get updateUnavailableTitle => 'Install it manually';

  @override
  String updateUnavailableBody(String latest) {
    return 'Version $latest is available, but the app can\'t install it automatically. Please download it from the release page.';
  }

  @override
  String get updateOpenReleasePage => 'Open release page';

  @override
  String get updateBrowserDownloadTitle => 'Downloading in your browser';

  @override
  String updateBrowserDownloadBody(String appName) {
    return 'Your browser is downloading the new version. Open the DMG and drag $appName to the Applications folder. If it\'s running, quit it first and replace the old copy.';
  }

  @override
  String get updateMacosOpenedTitle => 'The installer window is open';

  @override
  String updateMacosOpenedBody(String appName) {
    return 'In the window that opened, drag $appName to the Applications folder. If it\'s running, quit it first and replace the old copy.';
  }

  @override
  String get updateWindowsInstallTitle => 'The installer is open';

  @override
  String updateWindowsInstallBody(String appName) {
    return '$appName must quit before it can be updated. Follow the installer\'s instructions.';
  }

  @override
  String updateQuitApp(String appName) {
    return 'Quit $appName';
  }

  @override
  String get updateLinuxInstallTitle => 'Ready to install';

  @override
  String updateLinuxInstallBody(String appName) {
    return '$appName will quit and install the update, then start again automatically.';
  }

  @override
  String get updateQuitAndInstall => 'Quit and install';

  @override
  String get updateBusyTitle => 'Can\'t update right now';

  @override
  String get updateBusyBody =>
      'A task is in progress. Please try again when it has finished.';

  @override
  String get actionOpen => 'Open';

  @override
  String get actionNewFile => 'New file';

  @override
  String get actionFromClipboard => 'Import from clipboard';

  @override
  String get actionSave => 'Save';

  @override
  String get actionCloseTab => 'Close tab';

  @override
  String untitledName(int number) {
    return 'Untitled $number';
  }

  @override
  String get clipboardEmpty => 'The clipboard has no text';

  @override
  String openFailed(String error) {
    return 'Could not open: $error';
  }

  @override
  String saveLossy(String name) {
    return '$name was not read completely as text, so it is not saved: saving would corrupt it. If it is a text file, reopen it with another encoding from the status bar.';
  }

  @override
  String get saveReplacedTitle => 'Save with unreadable characters replaced?';

  @override
  String saveReplacedBody(String name) {
    return '$name has bytes that could not be read as text. The new file will contain � in their place. The original is left as it is.';
  }

  @override
  String get saveLossyOriginal =>
      'The original is not overwritten. Choose another name.';

  @override
  String get saveTypeText => 'Text documents (*.txt)';

  @override
  String saveTypeOther(String name, String extension) {
    return '$name files (*.$extension)';
  }

  @override
  String get saveTypeAll => 'All files (*.*)';

  @override
  String get overwriteExistsTitle => 'The file already exists';

  @override
  String overwriteExistsBody(String name) {
    return 'The content of $name will be replaced with this tab.';
  }

  @override
  String saveFailed(String error) {
    return 'Could not save: $error';
  }

  @override
  String saveUnencodable(
    String character,
    String encoding,
    int line,
    int column,
  ) {
    return '\'$character\' cannot be saved as $encoding (line $line, column $column). The file was not changed.';
  }

  @override
  String get readOnlyBinary => 'Opened read-only: this is a binary file';

  @override
  String get readOnlyUndecodable =>
      'Opened read-only: the encoding could not be recognized. Save it under another name to edit it.';

  @override
  String get readOnlyLineTooLong =>
      'Opened read-only: the file has an extremely long line';

  @override
  String get readOnlyTooLarge =>
      'Opened read-only: the file is larger than 50 MB';

  @override
  String get unsavedTitle => 'Unsaved changes';

  @override
  String unsavedBody(String name) {
    return 'Save changes to $name?';
  }

  @override
  String get unsavedDiscard => 'Don\'t save';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonCopy => 'Copy';

  @override
  String get homeEmptySubtitle => 'or open, create or import one below';

  @override
  String get dropRelease => 'Release to open';

  @override
  String get recentTitle => 'Recent files';

  @override
  String get recentRemove => 'Remove from list';

  @override
  String get recentPickFile => 'Choose file';

  @override
  String restoredUnsaved(int count) {
    return 'Restored $count unsaved document(s).';
  }

  @override
  String restoredChangedOnDisk(int count) {
    return '$count of them changed on disk in the meantime. Saving will overwrite the file on disk.';
  }

  @override
  String restoredMissing(int count) {
    return '$count file(s) from the last session no longer exist.';
  }

  @override
  String statusLineColumn(int line, int column) {
    return 'Ln $line, Col $column';
  }

  @override
  String statusSelection(int chars) {
    return '$chars selected';
  }

  @override
  String statusSelectionLines(int chars, int lines) {
    return '$chars selected in $lines lines';
  }

  @override
  String get statusReadOnly => 'Read-only';

  @override
  String get statusLargeFile => 'Large file';

  @override
  String get statusLargeFileTooltip =>
      'Folding, bracket matching and word completion are off so editing stays fast. Syntax highlighting covers the visible part';

  @override
  String get statusLanguageTooltip => 'Change the highlighting language';

  @override
  String get languagePlain => 'Plain text';

  @override
  String get statusEncodingTooltip => 'Encoding: reopen or convert';

  @override
  String get statusEncodingUnsure =>
      'The encoding was guessed. If text looks garbled, reopen with another encoding';

  @override
  String get encodingReopenHeader => 'Reopen with encoding';

  @override
  String get encodingConvertHeader => 'Save with encoding';

  @override
  String get statusLineEndingTooltip => 'Change line endings';

  @override
  String statusMixedLineEndings(String ending) {
    return 'Line endings are mixed. Saving converts them all to $ending';
  }

  @override
  String get reopenNeedsSave =>
      'Save or discard your changes before reopening with another encoding';

  @override
  String get settingsSectionEditor => 'Editor';

  @override
  String get settingsEditorColorTheme => 'Color theme';

  @override
  String get editorThemeApp => 'Follow app colors';

  @override
  String get settingsEditorColorThemeHint =>
      'Only \"Follow app colors\" changes with the appearance mode';

  @override
  String get settingsEditorThemeLight => 'Light themes';

  @override
  String get settingsEditorThemeDark => 'Dark themes';

  @override
  String get findHint => 'Find';

  @override
  String get findReplaceHint => 'Replace with';

  @override
  String get findNoResults => 'No results';

  @override
  String findCount(int current, int total) {
    return '$current/$total';
  }

  @override
  String get findMatchCase => 'Match case';

  @override
  String get findRegex => 'Regular expression';

  @override
  String get findPrevious => 'Previous (Shift+Enter)';

  @override
  String get findNext => 'Next (Enter)';

  @override
  String get findClose => 'Close find (Esc)';

  @override
  String get findToggleReplace => 'Show/hide replace';

  @override
  String get findReplaceOne => 'Replace';

  @override
  String get findReplaceAll => 'Replace all';

  @override
  String get findSearching => 'Searching…';

  @override
  String get goToLineTitle => 'Go to line';

  @override
  String goToLineHint(int count) {
    return 'Line (1–$count), or line:column';
  }

  @override
  String goToLineInvalid(int count) {
    return 'Enter a line number from 1 to $count';
  }

  @override
  String get goToLineGo => 'Go';

  @override
  String get statusPositionTooltip => 'Go to line (Ctrl+G)';

  @override
  String get actionFind => 'Find and replace';

  @override
  String get statusZoomReset => 'Reset zoom (Ctrl+0)';

  @override
  String get settingsEditorFont => 'Font';

  @override
  String get settingsEditorFontHint => 'Default monospace font';

  @override
  String get settingsEditorFontMono => 'Mono';

  @override
  String get settingsEditorFontSearch => 'Search fonts';

  @override
  String get settingsEditorFontNone => 'No matching font';

  @override
  String get toolbarCompare => 'Compare';

  @override
  String get settingsEditorFontDefault => 'Use default';

  @override
  String settingsEditorFontMissing(String name) {
    return 'Font \'$name\' was not found, so the default font is shown';
  }

  @override
  String get settingsEditorLineHeight => 'Line spacing';

  @override
  String get settingsEditorLigatures =>
      'Ligatures (show => != as joined glyphs)';

  @override
  String get settingsEditorPreview => 'Preview';

  @override
  String get menuFile => 'File';

  @override
  String get menuEdit => 'Edit';

  @override
  String get menuView => 'View';

  @override
  String get menuOpen => 'Open…';

  @override
  String get menuSaveAs => 'Save As…';

  @override
  String get menuRecentEmpty => 'No recent files';

  @override
  String get menuFind => 'Find';

  @override
  String get menuReplace => 'Replace';

  @override
  String get menuGoToLine => 'Go to Line…';

  @override
  String get menuToggleFold => 'Toggle Fold at Cursor';

  @override
  String get menuZoomIn => 'Zoom In';

  @override
  String get menuZoomOut => 'Zoom Out';

  @override
  String get menuZoomReset => 'Actual Size';

  @override
  String get menuFoldAll => 'Fold All';

  @override
  String get menuUnfoldAll => 'Unfold All';

  @override
  String markdownImage(String alt) {
    return '(image: $alt)';
  }

  @override
  String get markdownImageUnavailable => '(image unavailable)';

  @override
  String get actionPreview => 'Markdown preview';

  @override
  String get actionEditSource => 'Back to editing';

  @override
  String externalModified(String name) {
    return '\'$name\' changed on disk while this tab has unsaved changes.';
  }

  @override
  String externalDeleted(String name) {
    return '\'$name\' was deleted from disk. Saving creates it again.';
  }

  @override
  String get externalReload => 'Reload from disk';

  @override
  String get externalKeepMine => 'Keep mine';

  @override
  String get overwriteTitle => 'The file changed on disk';

  @override
  String get overwriteBody =>
      'This replaces the changes made by another program with this tab\'s text.';

  @override
  String get overwriteConfirm => 'Overwrite';

  @override
  String get menuSaveAll => 'Save All';

  @override
  String get menuCloseOtherTabs => 'Close Other Tabs';

  @override
  String get menuToggleComment => 'Toggle Line Comment';

  @override
  String get menuToggleBlockComment => 'Toggle Block Comment';

  @override
  String get menuWordWrap => 'Word Wrap';

  @override
  String get menuFullScreen => 'Full Screen';

  @override
  String get fullScreenHint => 'Full screen. Press F11 to leave.';

  @override
  String get fullScreenHintMac => 'Full screen. Press ⌃⌘F to leave.';

  @override
  String get fullScreenExit => 'Leave full screen';

  @override
  String get settingsAutoSave => 'Auto save';

  @override
  String get settingsAutoSaveHelp =>
      'Saves documents that have a file 3 seconds after you stop typing, or when you leave the window. New documents, files with mixed line endings, and files over 2 MB are not saved.';

  @override
  String autoSaveFailed(String name, String error) {
    return 'Could not auto save $name: $error';
  }

  @override
  String get menuCut => 'Cut';

  @override
  String get menuCopy => 'Copy';

  @override
  String get menuPaste => 'Paste';

  @override
  String get menuSelectAll => 'Select All';

  @override
  String get menuConvert => 'Convert';

  @override
  String get menuBase64Encode => 'Base64 Encode';

  @override
  String get menuBase64Decode => 'Base64 Decode';

  @override
  String get menuUrlEncode => 'URL Encode';

  @override
  String get menuUrlDecode => 'URL Decode';

  @override
  String get menuTimestampToDate => 'Timestamp to Date';

  @override
  String get menuDateToTimestamp => 'Date to Timestamp';

  @override
  String get menuHashes => 'Show Hashes…';

  @override
  String get hashTitleSelection => 'Hashes of the selection';

  @override
  String get hashTitleDocument => 'Hashes of the document';

  @override
  String get hashNote =>
      'Computed from the text in the editor as UTF-8 with LF line endings. It can differ from the hash of the file.';

  @override
  String get hashCopy => 'Copy';

  @override
  String get convertNeedsSelection => 'Select the text to convert first.';

  @override
  String get convertNotBase64 => 'This is not Base64.';

  @override
  String get convertNotUtf8 =>
      'The decoded bytes are not UTF-8 text, so nothing was changed.';

  @override
  String get convertNotUrl => 'This is not URL encoded text.';

  @override
  String get convertNotTimestamp => 'This is not a Unix timestamp (a number).';

  @override
  String get convertNotDate =>
      'This is not a date. Example: 2026-11-30 17:15:00';

  @override
  String get menuReopenClosed => 'Reopen Closed Tab';

  @override
  String get saveCopyTitle => 'A save did not finish';

  @override
  String saveCopyBody(String path) {
    return 'The app quit while saving $path. A copy of the original from before the save was kept.';
  }

  @override
  String get saveCopyOpen => 'Open the original in a new tab';

  @override
  String get saveCopyLater => 'Later';

  @override
  String get saveCopyDiscard => 'Delete the copy';

  @override
  String get menuFindInFolder => 'Find in Folder…';

  @override
  String get folderSearchTitle => 'Find in Folder';

  @override
  String get folderSearchOpenTitle => 'Find in Open Documents';

  @override
  String get folderSearchFolderHint => 'Folder';

  @override
  String get folderSearchPickFolder => 'Choose folder';

  @override
  String get folderSearchIncludeHint => 'Files to include (e.g. *.dart, *.md)';

  @override
  String get folderSearchExcludeHint => 'Files and folders to exclude';

  @override
  String get folderSearchWholeWord => 'Whole word';

  @override
  String get folderSearchStart => 'Search (Enter)';

  @override
  String get folderSearchStop => 'Stop';

  @override
  String get folderSearchNoFolder => 'Choose a folder to search';

  @override
  String folderSearchSearching(int scanned) {
    final intl.NumberFormat scannedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String scannedString = scannedNumberFormat.format(scanned);

    return 'Searching… $scannedString files';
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

    return '$matchesString matches · $matchedFilesString/$scannedString files · $seconds s';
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

    return 'Skipped: $binaryString binary · $largeString too large · $unreadableString unreadable';
  }

  @override
  String folderSearchLimit(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return 'Too many matches: stopped at $limitString';
  }

  @override
  String get folderSearchCancelled => 'Stopped';

  @override
  String get folderSearchClose => 'Close Find in Folder';

  @override
  String get folderSearchCollapseAll => 'Collapse all';

  @override
  String get folderSearchExpandAll => 'Expand all';

  @override
  String get folderSearchScopeFolder => 'Folder';

  @override
  String get folderSearchScopeOpen => 'Open documents';

  @override
  String get folderSearchRemoveFile => 'Remove from results (leave unchanged)';

  @override
  String get folderReplaceConfirmTitle => 'Replace all?';

  @override
  String folderReplaceConfirmBody(int files, int matches) {
    final intl.NumberFormat filesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String filesString = filesNumberFormat.format(files);
    final intl.NumberFormat matchesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String matchesString = matchesNumberFormat.format(matches);

    return '$matchesString matches in $filesString files will be replaced.';
  }

  @override
  String folderReplaceConfirmOpen(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString open documents change in the editor: you can undo, and you save them yourself.';
  }

  @override
  String folderReplaceConfirmDisk(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString files on disk are saved right away and cannot be undone.';
  }

  @override
  String get folderReplaceConfirmAction => 'Replace';

  @override
  String folderReplaceDone(int count, int files) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);
    final intl.NumberFormat filesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String filesString = filesNumberFormat.format(files);

    return 'Replaced $countString in $filesString files';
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

    return 'Skipped: $changedString changed meanwhile · $unencodableString cannot hold the text in their encoding · $failedString failed';
  }

  @override
  String get findInSelection => 'Find in selection (select some text first)';

  @override
  String get menuLines => 'Lines';

  @override
  String get menuCase => 'Convert Case';

  @override
  String get menuSortAscending => 'Sort Ascending';

  @override
  String get menuSortDescending => 'Sort Descending';

  @override
  String get menuSortIgnoreCase => 'Sort Ignoring Case';

  @override
  String get menuRemoveDuplicates => 'Remove Duplicate Lines';

  @override
  String get menuRemoveEmpty => 'Remove Empty Lines';

  @override
  String get menuTrimTrailing => 'Trim Trailing Whitespace';

  @override
  String get menuJoinLines => 'Join Lines';

  @override
  String get menuDuplicateLines => 'Duplicate Lines';

  @override
  String get menuUpperCase => 'UPPERCASE';

  @override
  String get menuLowerCase => 'lowercase';

  @override
  String get menuTitleCase => 'Title Case';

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
  String get menuFormatDocument => 'Format Document (JSON, XML)';

  @override
  String get menuCompactJson => 'Compact JSON';

  @override
  String formatFailed(int line, int column, String reason) {
    return 'Could not format: line $line, column $column — $reason';
  }

  @override
  String formatUnexpected(String found) {
    return 'unexpected ‘$found’';
  }

  @override
  String get formatUnexpectedEnd => 'the text ends too early';

  @override
  String formatMismatchedTag(String found, String expected) {
    return 'expected </$expected>, found </$found>';
  }

  @override
  String get statusIndentTooltip => 'Indentation';

  @override
  String get statusIndentTabs => 'Tabs';

  @override
  String statusIndentSpaces(int count) {
    return 'Spaces: $count';
  }

  @override
  String get indentUseTabs => 'Indent Using Tabs';

  @override
  String indentUseSpaces(int count) {
    return 'Indent Using $count Spaces';
  }

  @override
  String get indentConvertToTabs => 'Convert Indentation to Tabs';

  @override
  String get indentConvertToSpaces => 'Convert Indentation to Spaces';

  @override
  String indentConverted(int count) {
    return 'Changed the indentation of $count lines';
  }

  @override
  String get settingsDefaultIndent => 'Default indentation';

  @override
  String get settingsDefaultIndentHelp =>
      'Used for new documents and files without indented lines. Indented files keep their own.';

  @override
  String get settingsWordCompletion => 'Word completion';

  @override
  String get settingsWordCompletionHelp =>
      'After two characters, suggest words from the document (↑↓ to choose, Enter to insert). Off for files over 2 MB.';

  @override
  String get menuCommandPalette => 'Command Palette…';

  @override
  String get menuQuickOpen => 'Go to File…';

  @override
  String get paletteCommandHint => 'Command name';

  @override
  String get paletteFileHint => 'File name — start with > for commands';

  @override
  String get paletteNothing => 'No matches';

  @override
  String get paletteOpenTab => 'Open tab';

  @override
  String get menuBookmarks => 'Bookmarks';

  @override
  String get menuToggleBookmark => 'Toggle Bookmark';

  @override
  String get menuNextBookmark => 'Next Bookmark';

  @override
  String get menuPreviousBookmark => 'Previous Bookmark';

  @override
  String get menuClearBookmarks => 'Clear All Bookmarks';

  @override
  String get menuCopyBookmarkedLines => 'Copy Bookmarked Lines';

  @override
  String get menuDeleteBookmarkedLines => 'Delete Bookmarked Lines';

  @override
  String bookmarksCopied(int count) {
    return 'Copied $count bookmarked lines';
  }

  @override
  String get menuGoToMatchingBracket => 'Go to Matching Bracket';

  @override
  String get menuBlockSelection => 'Block Selection';

  @override
  String get menuBlockUp => 'Extend Block Up';

  @override
  String get menuBlockDown => 'Extend Block Down';

  @override
  String get menuBlockLeft => 'Extend Block Left';

  @override
  String get menuBlockRight => 'Extend Block Right';

  @override
  String get menuToggleReadOnly => 'Toggle Read-Only';

  @override
  String get readOnlyNoPermission =>
      'You don\'t have permission to write this file. Click to edit it anyway, then save it under another name.';

  @override
  String get readOnlyLocked => 'Locked as read-only. Click to unlock.';

  @override
  String saveDenied(String name) {
    return 'No permission to save $name. Save it under another name.';
  }

  @override
  String get sidebarTitle => 'Folder';

  @override
  String get sidebarOpenFolder => 'Open Folder…';

  @override
  String get sidebarRefresh => 'Refresh';

  @override
  String get sidebarClose => 'Close sidebar';

  @override
  String get sidebarEmpty =>
      'Open a folder to see its files here. You can also drop a folder onto the window.';

  @override
  String get menuToggleSidebar => 'Show/Hide Folder Sidebar';

  @override
  String get menuSplit => 'Split View';

  @override
  String get menuMoveToOtherPane => 'Move to Other View';

  @override
  String get menuFocusOtherPane => 'Go to Other View';

  @override
  String get menuToggleSplitAxis => 'Toggle Split Direction';

  @override
  String get menuUnsplit => 'Close Split';

  @override
  String get menuShowWhitespace => 'Show Spaces and Tabs';

  @override
  String get menuShowLineEnds => 'Show Line Endings';

  @override
  String get menuRevealInFolder => 'Show in Folder';

  @override
  String get menuCopyPath => 'Copy Path';

  @override
  String get menuOpenTerminal => 'Open Terminal Here';

  @override
  String get pathCopied => 'Path copied.';

  @override
  String launchFailed(String program) {
    return 'Couldn\'t start $program.';
  }

  @override
  String get shortcutsTitle => 'Keyboard Shortcuts';

  @override
  String get shortcutsSearch => 'Search by name or key';

  @override
  String get shortcutsSectionApp => 'App';

  @override
  String get shortcutsSectionEditor => 'Editor';

  @override
  String get shortcutsNone => 'No matching shortcuts.';

  @override
  String get shortcutsHint =>
      'Commands without a shortcut are in the command palette (⌘⇧P / Ctrl+Shift+P). Changing shortcuts comes later.';

  @override
  String get shortcutsUndoRedo => 'Undo · Redo';

  @override
  String get shortcutsWordMove => 'Move · select by word';

  @override
  String get shortcutsLineEdges => 'Line start/end · document start/end';

  @override
  String get shortcutsMoveLines => 'Move lines up/down';

  @override
  String get shortcutsDeleteLine => 'Delete line';

  @override
  String get shortcutsSelectLine => 'Select line';

  @override
  String get shortcutsFindNext => 'Find next/previous (in the find box)';

  @override
  String get encodingOther => 'Other encodings…';

  @override
  String get actionSplitPreview => 'Preview Side by Side';

  @override
  String get imageUnreadable => 'Couldn\'t draw this image.';

  @override
  String get svgUnreadable =>
      'Couldn\'t draw this SVG. The source is untouched — use 👁 to see it.';

  @override
  String get imageReadOnly => 'Images are view-only.';

  @override
  String get menuOpenAsHex => 'View as Hex';

  @override
  String get menuOpenAsText => 'View as Text';

  @override
  String get hexGoToHint => 'Go to offset (0x1F40, 8000)';

  @override
  String get hexFindHexHint => 'Bytes to find (4D 5A)';

  @override
  String get hexFindTextHint => 'Text to find';

  @override
  String get hexModeHex => 'Hex';

  @override
  String get hexModeText => 'Text';

  @override
  String get hexFindNext => 'Find Next';

  @override
  String get hexNotFound => 'Not found.';

  @override
  String get hexBadPattern => 'Use two-digit hex, e.g. 4D 5A.';

  @override
  String get hexBadOffset => 'Not an offset in this file.';

  @override
  String get hexSearching => 'Searching…';

  @override
  String get hexEmpty => 'Empty file.';

  @override
  String get hexOffset => 'Offset';

  @override
  String hexSelectedBytes(int count) {
    return '$count bytes';
  }

  @override
  String get csvDelimiter => 'Delimiter';

  @override
  String get csvTab => 'Tab';

  @override
  String get csvHeader => 'First row is header';

  @override
  String get csvFreeze => 'Freeze first column';

  @override
  String csvSize(int rows, int columns) {
    return '$rows rows × $columns columns';
  }

  @override
  String csvUnclosed(int row) {
    return 'A quote opened in row $row never closes — the rest is one cell.';
  }

  @override
  String csvCell(int row, int column) {
    return 'Row $row, column $column';
  }

  @override
  String get csvEmpty => 'Empty table.';

  @override
  String get treeExpandAll => 'Expand All';

  @override
  String get treeCollapseAll => 'Collapse All';

  @override
  String get treeCopyPath => 'Copy Path';

  @override
  String get treeReveal => 'Show in Source';

  @override
  String get treePathCopied => 'Path copied.';

  @override
  String get treeHint =>
      'Click a node for its path; double-click to go to it in the source.';

  @override
  String treeError(int line, int column, String reason) {
    return 'Couldn\'t read it: line $line, column $column — $reason';
  }

  @override
  String get treeRevealError => 'Go there in the source';

  @override
  String get menuCompare => 'Compare…';

  @override
  String compareWith(String name) {
    return 'Compare $name with';
  }

  @override
  String get compareSaved => 'The saved file on disk';

  @override
  String get compareFile => 'Choose a file…';

  @override
  String get compareNoTabs => 'No other tabs. Choose a file to compare.';

  @override
  String compareSavedTitle(String name) {
    return '$name (saved)';
  }

  @override
  String get compareNext => 'Next Difference';

  @override
  String get comparePrevious => 'Previous Difference';

  @override
  String get compareSwap => 'Swap Sides';

  @override
  String get compareRefresh => 'Compare Again';

  @override
  String get compareIgnoreWhitespace => 'Ignore whitespace';

  @override
  String get compareSame => 'Both sides are the same.';

  @override
  String compareSummary(int count, int removed, int added) {
    return '$count differences · $removed removed · $added added';
  }

  @override
  String get compareTruncated =>
      'Too many differences for the shortest comparison.';

  @override
  String comparePosition(int index, int count) {
    return '$index/$count';
  }

  @override
  String get hugeGoToHint => 'Go to line';

  @override
  String get hugeLineNotYet => 'That line isn\'t indexed yet.';

  @override
  String hugeBadLine(int count) {
    return 'Enter a line number from 1 to $count.';
  }

  @override
  String hugeCopied(int count) {
    return 'Copied $count lines.';
  }

  @override
  String hugeLines(String count) {
    return '$count lines';
  }

  @override
  String hugeIndexing(int percent) {
    return 'Indexing lines… $percent%';
  }

  @override
  String get hugeEncodingTooltip =>
      'Encoding (detected from the start of the file)';

  @override
  String get readOnlyTooLargeShort => 'Read-only';

  @override
  String get hugeFindHint =>
      'Find (⌘F/Ctrl+F, Enter next, Shift+Enter previous)';

  @override
  String get hugeFindNext => 'Find Next';

  @override
  String get hugeFindPrevious => 'Find Previous';

  @override
  String hugeSearching(int count, int percent) {
    return '$count · searching… $percent%';
  }

  @override
  String get hugeNoMatches => 'Not found.';

  @override
  String hugeMatches(int count) {
    return '$count matches';
  }

  @override
  String get hugeTruncated => '(stopped at 100,000)';

  @override
  String hugeBadRegex(String message) {
    return 'Invalid regular expression: $message';
  }

  @override
  String get hugeFollow => 'Follow';

  @override
  String get hugeFollowTooltip => 'Show the end as the file grows (tail -f)';

  @override
  String get hugeFollowing => 'following';

  @override
  String get hugeLevelColors => 'Level colors';

  @override
  String get hugeFilterHint =>
      'Filter: only lines with this text (with levels: both)';

  @override
  String hugeFiltering(String count) {
    return '$count lines · filtering…';
  }

  @override
  String hugeFiltered(String count) {
    return '$count lines';
  }

  @override
  String get hugeFilterTruncated => '(stopped at 1,000,000 lines)';
}
