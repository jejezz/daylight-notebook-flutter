<!-- From jejezz/application-release-templates common/tool/readme @ conventions-v1.
     tool/readme/init_readme.py가 만든 파일입니다 — conventions/readme-guide.md 참고. -->

<p align="center">
  <img src="assets/icon/app_icon.png" width="128" alt="Daylight Notebook 아이콘">
</p>

<h1 align="center">Daylight Notebook</h1>

<p align="center">
  가볍고 빠른 <b>크로스플랫폼 Notepad++ 대안</b> — Windows, macOS, Linux 용 텍스트·코드 편집기. 한국어 옛 인코딩, 수 GB 로그, 매일 하는 정규식 정리를 다룹니다.
</p>

<p align="center">
  <a href="https://github.com/jejezz/daylight-notebook-flutter/releases/latest"><img src="https://img.shields.io/github/v/release/jejezz/daylight-notebook-flutter?style=flat-square&color=4c9dff" alt="최신 릴리스"></a>
  <a href="https://github.com/jejezz/daylight-notebook-flutter/releases"><img src="https://img.shields.io/github/downloads/jejezz/daylight-notebook-flutter/total?style=flat-square&color=7c5cff" alt="다운로드"></a>
  <img src="https://img.shields.io/badge/platform-macOS%20%C2%B7%20Windows%20%C2%B7%20Linux-34d399?style=flat-square" alt="macOS · Windows · Linux">
  <img src="https://img.shields.io/badge/built%20with-Flutter-02569b?style=flat-square" alt="Flutter">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/jejezz/daylight-notebook-flutter?style=flat-square" alt="MIT 라이선스"></a>
</p>

<p align="center">
  <a href="README.md">English</a> · <b>한국어</b>
</p>

<p align="center">
  <img src="docs/screenshots/demo.gif" width="720" alt="Daylight Notebook 데모: 프로젝트 열기, 오른쪽 클릭 메뉴, Markdown 미리 보기, 폴더에서 찾기">
</p>

## 기능

- **Notepad++ 에서 하던 일** — 탭, 화면 나누기, 구문 강조와 접기, `$1` 을 쓰는 정규식 찾기·바꾸기(선택 영역·열린 문서 모두·폴더 전체, 미리보기), 줄 정렬·정리, 대소문자 바꾸기, Base64·URL·해시·타임스탬프 변환, JSON·XML 정리, 북마크, 블록 선택(Alt/Option + 끌기), 오른쪽 클릭 메뉴, 명령 팔레트, 선택할 수 있는 자동 저장, 그리고 강제 종료 뒤에도 저장 안 한 글을 되살리는 세션 복원
- **인코딩을 제대로** — UTF-8(BOM 있음·없음), UTF-16 LE/BE, **CP949 / EUC-KR** 을 알아서 감지하고, Shift-JIS·GBK·Big5·Windows-125x 도 고를 수 있습니다. CP949 파일을 열어 그대로 저장하면 바이트가 같고, 그 인코딩에 없는 글자는 저장 전에 알려 줍니다. 줄끝 LF / CRLF / CR 표시·변환
- **큰 파일과 로그** — 50 MB 넘는 파일은 줄을 뒤에서 색인하는 읽기 전용 보기로 엽니다. 1 GB 파일도 첫 화면은 몇 밀리초, 끝까지 찾기는 약 4초. 늘어나는 로그를 따라가고, 레벨·글로 거르고, 레벨마다 색을 입힙니다
- **뷰어 내장** — 스크롤이 맞춰지는 Markdown 나란히 미리 보기, 이미지(PNG·JPEG·GIF·WebP·BMP)와 SVG, Hex, 정렬되는 표로 보는 CSV/TSV, 경로를 복사할 수 있는 JSON/XML 트리, 두 파일 나란히 비교
- **빨리 뜨고, 빨리 쳐진다** — 창이 macOS 약 0.25초, Windows 약 0.5초에 뜨고, 10 MB 파일에서 강조를 켠 채로 입력해도 한 프레임 안에 넉넉히 들어옵니다. 파일을 창에 끌어다 놓거나 *연결 프로그램* 으로 열거나 명령줄에 `파일:줄:열` 을 주면 열리고, 켜져 있는 창은 새 탭으로 받습니다
- **라이트·다크, 한국어·English** — 시스템 설정을 따르거나, 설정에서 모드·강조색·편집기 색 테마·언어를 고를 수 있습니다

<p align="center">
  <img src="docs/screenshots/home.png" width="360" alt="탭·구문 강조·폴더 사이드바가 있는 편집 화면">
  <img src="docs/screenshots/detail.png" width="360" alt="폴더에서 찾기와 결과 패널">
</p>

## 설치

[**Releases**](https://github.com/jejezz/daylight-notebook-flutter/releases/latest)에서 받습니다.

| OS | 파일 |
|---|---|
| macOS 12.0 이상 | `DaylightNotebook-<버전>-macos-universal.dmg` — 열어서 앱을 Applications 폴더로 끌어다 놓으세요 |
| Windows 10/11 (x64) | `DaylightNotebook-<버전>-windows-x64-setup.exe` |
| Linux (x64) | `DaylightNotebook-<버전>-linux-x64.tar.gz` — 압축을 풀고 `./install.sh` 실행 (`--remove`로 제거) |

**Windows:** 설치 프로그램에 아직 코드 서명이 없어서 SmartScreen이 "Windows의 PC 보호" 창을 띄웁니다. **추가 정보 → 실행**을 누르세요.

**Linux:** CI 가 패키지를 만들지만 아직 실제 기기에서 써 보지 못했습니다. 문제는 [Issues](https://github.com/jejezz/daylight-notebook-flutter/issues)에 알려 주세요.

**아직 없는 것:** 다중 커서(블록 선택이나 찾기·바꾸기를 쓰세요), 매크로, 컬럼 편집기, 함수 목록, 단축키 바꾸기.

## 동작 방식

편집기는 [re_editor](https://github.com/reqable/re-editor) 를 큰 문서에 맞게 고친 포크 [daylight-editor-flutter](https://github.com/jejezz/daylight-editor-flutter) 입니다. 줄 찾기는 조각 색인으로 하고, 긴 문서는 보이는 줄 둘레만 강조합니다. 파일 읽기·인코딩 풀기, 줄 목록 만들기, 폴더 찾기, 큰 파일 색인처럼 입력을 막을 일은 모두 다른 isolate 에서 합니다. 50 MB 넘는 파일은 편집기에 넣지 않고, 32줄마다 시작 위치만 기억하는 읽기 전용 보기가 화면에 보이는 256줄 쪽만 읽습니다.

## 개발

Flutter 3.50.3 으로 만듭니다.

```bash
flutter pub get
flutter run -d macos   # 또는 -d windows, -d linux
```

확인:

```bash
flutter gen-l10n && flutter analyze --no-fatal-infos && flutter test
```

문서: [기능 목록](FEATURES.md), [구현 계획](PLAN.md).

[프레임워크 선택 기준](https://github.com/jejezz/application-release-templates/blob/main/FRAMEWORKS.md)은 데스크톱 전용 앱에
Avalonia 를 권하지만, 이 앱은 예외로 **Flutter** 를 씁니다. Daylight 앱들이 함께 쓰는 Flutter 에디터
[daylight-editor-flutter](https://github.com/jejezz/daylight-editor-flutter)와 형제 앱의 편집기 코드를 재사용하기 위해서입니다.

릴리스: `scripts/bump-version.sh patch` → 병합 → `vX.Y.Z` 태그. 그 태그에서 `gh workflow run release.yml --ref vX.Y.Z -f publish=true`를 실행하면(Daylight Taskbench가 실행) CI가 모든 플랫폼을 빌드해서 올립니다. 규칙: [application-release-templates/conventions](https://github.com/jejezz/application-release-templates/tree/main/conventions).

## 크레딧

- 글꼴: [고운돋움](https://github.com/yangheeryu/Gowun-Dodum) (SIL OFL)
- 편집기 위젯: [re_editor](https://github.com/reqable/re-editor) (MIT)
- UI 아이콘: [Phosphor Icons](https://phosphoricons.com) (MIT)
- 앱 아이콘 그림: [Icons8](https://icons8.com)

## 라이선스

[MIT](LICENSE) © 2026 Jongyun Ahn
