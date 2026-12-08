# Daylight Notebook

가볍고 빠른 크로스플랫폼(Windows / macOS / Linux) 텍스트·코드 편집기. Notepad++ 같은 편집기를 새로 만든다.

릴리스·버전·패키징·정보 창·아이콘·라이선스·UI/UX·글꼴·언어·테마는
https://github.com/jejezz/application-release-templates/tree/main/conventions
규약을 따른다. 이 앱에 적용된 규약 버전: conventions-v1 (미적용: README 스크린샷·데모 GIF — 앱 아이콘 소품은 임시).
  v1 이후 규약 중 **앱 안 UI 아이콘은 Phosphor Duotone**(icons.md)을 따른다. `phosphor_flutter` 2.1.0 이 Flutter 3.47 에서
  컴파일되지 않아 그 글꼴을 앱에 두고 `AppIcon` 하나로 그린다 (`lib/theme/app_icons.dart`, `tool/icons/gen_phosphor.py`).
  `Icons.*`(Material)를 쓰지 않는다 — 시험이 막는다

- 표시 이름 `Daylight Notebook`, 파일 이름 `DaylightNotebook`, 패키지 `daylight_notebook`,
  식별자 `art.zoomon.daylightnotebook` (macOS Debug 빌드는 `.dev`), 저장소 `daylight-notebook-flutter`.
- 식별자에 상표("Notepad++", "Flutter")를 넣지 않는다.
- **계획은 [PLAN.md](PLAN.md), 기능은 [FEATURES.md](FEATURES.md)가 기준이다.** 이어서 작업할 때 PLAN.md §5, §8 을 먼저 읽는다.
- 편집기 동작은 `daylight-editor-flutter` 저장소에서 고치고 새 태그를 달아 `ref`를 올린다. 이 저장소에 복사본을 두지 않는다.
- 형제 앱(Taskbench, Commander)은 수정하지 않는다. 필요한 코드는 복사해 오고 출처와 달라진 곳을 주석으로 남긴다.
- 성능 예산(PLAN.md §2)을 깨는 변경은 넣기 전에 알린다.
- 데스크톱 릴리스는 로컬 방식(`scripts/package.sh`, conventions/workflow.md "로컬 방식")이다. 태그를 `main`에 푸시한 뒤 OS마다
  태그에서 `scripts/package.sh --upload vX.Y.Z`(Windows는 Git Bash), 모두 올린 뒤 `gh release edit vX.Y.Z --draft=false`.

## 확인

- `flutter gen-l10n && flutter analyze && flutter test --reporter=failures-only`
- `window_manager` 0.5.x, `screen_retriever` 0.2.x 로 고정한다 — 템플릿의 `window_placement.dart`가 0.6 에서 컴파일되지 않는다.
- 아이콘을 다시 만들 때 고양이 원본(템플릿의 `common/tool/icon/`)은 경로로만 넘기고 이 저장소에 복사하지 않는다.
- 임시 소품 아이콘(`assets/icon/source_glyph.png`)은 Icons8 글리프로 바꿔야 한다.
