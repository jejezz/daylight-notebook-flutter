# Daylight Notebook

가볍고 빠른 크로스플랫폼(Windows / macOS / Linux) 텍스트·코드 편집기. Notepad++ 같은 편집기를 새로 만든다.

릴리스·버전·패키징·정보 창·아이콘·라이선스·UI/UX·글꼴·언어·테마는
https://github.com/jejezz/application-release-templates/tree/main/conventions
규약을 따른다. 이 앱에 적용된 규약 버전: conventions-v1 (미적용: README 스크린샷·데모 GIF — 앱 아이콘 소품은 임시).
  v1 이후 규약 중 **앱 안 UI 아이콘은 Phosphor Duotone**(icons.md)을 따른다. `phosphor_flutter` 2.1.0 이 Flutter 3.47 에서
  컴파일되지 않아 그 글꼴을 앱에 두고 `AppIcon` 하나로 그린다 (`lib/theme/app_icons.dart`, `tool/icons/gen_phosphor.py`).
  `Icons.*`(Material)를 쓰지 않는다 — 시험이 막는다

- 아이콘은 현재 스프링 노트 + 연필 그림 위에 도장이다(2026-12-18, 규약 icons.md의 "도장 방식"). `python3 tool/icon/make_notebook_icon.py`가 만든다. 소품 그림 원본은 `assets/icon/source_prop.png`(Icons8)이고 스크립트가 그 위에 도장을 붙여 `source_glyph.png`를 만든다. 판은 크림색 단색, Windows·Linux는 판 없이 모양만. 도장은 모든 앱이 같은 크기(마스터 1024px에서 388px)다. 손으로 고치지 않는다. `generate_icons.py`는 공통 파일 사본이라 건드리지 않는다. 고양이 원본·`cat.json`은 쓰지 않는다.

- 표시 이름 `Daylight Notebook`, 파일 이름 `DaylightNotebook`, 패키지 `daylight_notebook`,
  식별자 `art.zoomon.daylightnotebook` (macOS Debug 빌드는 `.dev`), 저장소 `daylight-notebook-flutter`.
- 식별자에 상표("Notepad++", "Flutter")를 넣지 않는다.
- **계획은 [PLAN.md](PLAN.md), 기능은 [FEATURES.md](FEATURES.md)가 기준이다.** 이어서 작업할 때 PLAN.md §5, §8 을 먼저 읽는다.
- 편집기 동작은 `daylight-editor-flutter` 저장소에서 고치고 새 태그를 달아 `ref`를 올린다. 이 저장소에 복사본을 두지 않는다.
- 형제 앱(Taskbench, Commander)은 수정하지 않는다. 필요한 코드는 복사해 오고 출처와 달라진 곳을 주석으로 남긴다.
- 성능 예산(PLAN.md §2)을 깨는 변경은 넣기 전에 알린다.

## 확인

- `flutter gen-l10n && flutter analyze --no-fatal-infos && flutter test --reporter=failures-only`
- `window_manager` 0.5.x, `screen_retriever` 0.2.x 로 고정한다 — 템플릿의 `window_placement.dart`가 0.6 에서 컴파일되지 않는다.
- 아이콘을 다시 만들 때 고양이 원본(템플릿의 `common/tool/icon/`)은 경로로만 넘기고 이 저장소에 복사하지 않는다.
- 임시 소품 아이콘(`assets/icon/source_glyph.png`)은 Icons8 글리프로 바꿔야 한다.

## 제목 표시줄과 앱 바

- 공통 규약 `conventions/title-bar.md` 적용(2026-12-30). OS가 그리는 제목 표시줄을 바로 아래 앱 바와 같은 색으로 잇고, 창 테두리는 구분선 색을 그 위에 섞어 그린다(`lib/window/title_bar_style.dart`, `windows/runner/title_bar.*`, `MainFlutterWindow.swift`의 `TitleBarStyle`). 제목은 숨기고 앱 바에 아이콘·앱 이름·보고 있는 파일 이름(저장 안 됨 `●`, 툴팁에 경로)을 둔다. 좁으면 앱 이름을 접는다(`lib/window/app_bar_title.dart`). 창 제목은 `● 파일 이름 - Daylight Notebook`이다(`lib/window/window_title.dart`). macOS는 **미확인**. `FocusTint`는 다시 넣지 않는다.
