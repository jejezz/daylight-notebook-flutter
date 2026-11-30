# 시험: 단일 인스턴스와 파일 열기

**상태: Windows 의 단일 인스턴스를 확인함 (2026-11-29). 파일 연결 등록과 macOS·Linux 는 확인하지 않음.**

```powershell
flutter create --project-name si_spike --platforms=windows <임시 폴더>
python tool/spikes/single_instance/setup.py <임시 폴더>
# <임시 폴더> 에서: flutter build windows --release
pwsh tool/spikes/single_instance/run.ps1 -Exe <임시 폴더>/build/windows/x64/runner/Release/si_spike.exe
```

## 방식

Flutter 엔진을 띄우기 **전에** 러너(C++)가 정한다.

1. 이름 있는 mutex 가 이미 있으면, 표시 속성(window property)이 있는 창을 찾는다 (최대 5초).
2. 인자를 `WM_COPYDATA` 로 보내고 창을 앞으로 가져온 뒤 끝낸다.
3. 받은 쪽은 Dart 가 준비됐다고 알릴 때까지 쌓아 두었다가 method channel 로 넘긴다.
4. 창을 못 찾거나 답이 없으면 평소처럼 시작한다.

## 결과

| 시험 | 결과 |
|---|---|
| 첫 실행이 자기 인자를 받음 | 됨 |
| 실행 중인 앱에 전달 (한글·공백 경로) 10회 | 10/10. 실행 → Dart 수신 **중앙값 60 ms** (52–65) |
| 둘째 프로세스가 사는 시간 | 최대 131 ms |
| 실행 중에 20개 동시 실행 | 20/20 전달, 프로세스 1개 |
| 아무것도 없을 때 20개 동시 실행 | 20/20 전달, 프로세스 1개 |

전달 60 ms 에 1 MB 열기 약 0.1 s 를 더해도 "실행 중 파일 열기 0.2초" 예산 안에 들 것으로 본다 (합쳐서 재지는 않았다).

## 결정

- Windows 는 **러너에서 직접 처리**한다. 패키지를 쓰지 않는다. Dart 에서 처리하면 둘째 프로세스도 엔진을 띄워야 해 약 0.5초가 든다 (추정).
- M1 에서 `windows/runner/` 로 옮기고, mutex·속성 이름은 시험과 같은 값을 쓴다.

## 앱에 옮김 (M1, 2026-11-29)

- Windows: `windows/runner/single_instance.h`, `flutter_window.cpp`·`main.cpp`. 채널 이름만 `art.zoomon.daylightnotebook/open` 으로 바꿨다. CI 빌드 확인(2026-11-29, `663d223`)에서 `/WX` 로 컴파일됨. Windows 에서 실행 확인이 필요하다.
- macOS: `macos/Runner/AppDelegate.swift` 의 `application(_:open:)`, `Info.plist` 의 `CFBundleDocumentTypes`. `open -a` 로 콜드 시작(한글·공백 이름)과 실행 중 열기를 확인했다 (프로세스 1개).
- Dart: `lib/core/platform/open_requests.dart`. 화면이 붙기 전에 온 요청은 쌓아 둔다.
- Linux: `linux/runner/my_application.cc` — 템플릿의 `G_APPLICATION_NON_UNIQUE` 를 빼고 `G_APPLICATION_HANDLES_COMMAND_LINE`. 둘째 실행의 명령줄은 GApplication 이 D-Bus 로 첫 실행에 넘기고, 첫 실행이 보낸 쪽의 작업 폴더 기준 절대 경로로 바꿔 같은 채널로 넘긴 뒤 창을 앞으로. 파일 없이 다시 실행하면 창만 앞으로. D-Bus 세션이 없으면 그냥 혼자 실행된다. CI 빌드 확인에서 컴파일됨. 실기기 실행 확인이 필요하다.
- Windows 파일 연결: `installer/windows/app.iss` 의 `[Registry]` — 앱의 ProgID 와 확장자별 `OpenWithProgids`, `Applications\daylight_notebook.exe\SupportedTypes`. "연결 프로그램" 목록에만 들어가고 기본 앱은 바꾸지 않는다 (macOS 의 `LSHandlerRank=Alternate` 와 같다). 제거하면 지운다. CI 에서 Inno Setup 컴파일 통과(설치 파일 14 MB). 우클릭 "Daylight Notebook 으로 편집"(O-05)은 M2.

## 남은 확인

| 항목 | 메모 |
|---|---|
| Windows 파일 연결 | 설치 프로그램에 넣음. 설치 뒤 "연결 프로그램"에 보이는지, 제거 뒤 남지 않는지 Windows 에서 확인 |
| 관리자 권한으로 실행한 앱에 전달 | 권한 수준이 다르면 `WM_COPYDATA` 가 막힐 수 있다 (확인 안 함) |
| macOS | 단일 인스턴스는 OS 가 해 준다. `AppDelegate` 의 파일 열기 이벤트를 Dart 로 넘기는 것을 Mac 에서 확인 |
| Linux | 러너에 넣음 (`command-line` 신호). 실기기에서 둘째 실행이 첫 창으로 가는지 확인 |
