import 'package:daylight_notebook/app_identity.dart';
import 'package:daylight_notebook/theme/app_theme.dart';
import 'package:daylight_notebook/window/app_bar_title.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 앱 바의 앱 이름과 파일 이름 (conventions/title-bar.md §3).
void main() {
  Future<void> pump(WidgetTester tester, double width, AppBarTitle title) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: Center(child: SizedBox(width: width, child: title))),
    ),
  );

  testWidgets('넓으면 앱 이름과 파일 이름을 함께 보인다', (tester) async {
    await pump(tester, 600, const AppBarTitle(file: 'a.md', path: r'C:\x\a.md', dirty: true, showFile: true));
    expect(find.text(AppIdentity.displayName), findsOneWidget);
    expect(find.text('● a.md'), findsOneWidget);
    expect(find.byTooltip(r'C:\x\a.md'), findsOneWidget);
  });

  testWidgets('좁으면 앱 이름을 접고 파일 이름을 남긴다', (tester) async {
    await pump(tester, 200, AppBarTitle(file: '${'긴이름' * 30}.md', showFile: true));
    expect(find.text(AppIdentity.displayName), findsNothing);
    expect(find.byKey(const ValueKey('app-bar-file')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('파일이 없거나 제목 표시줄이 제목을 보이는 OS면 앱 이름만 보인다', (tester) async {
    await pump(tester, 120, const AppBarTitle(showFile: true));
    expect(find.text(AppIdentity.displayName), findsOneWidget);
    await pump(tester, 600, const AppBarTitle(file: 'a.md', showFile: false));
    expect(find.byKey(const ValueKey('app-bar-file')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
