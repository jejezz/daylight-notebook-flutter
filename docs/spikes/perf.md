# 시험: 성능

## macOS, 앱 전체 (M1 4단계, 2026-11-29)

도구: `tool/perf/app_perf_main.dart` — 편집기 위젯 하나가 아니라 실제 화면·문서 계층·세션·백업·상태 줄을 함께 띄운다. 아래 Windows 표와 방법이 달라 바로 비교하지 않는다.

```bash
flutter build macos --release -t tool/perf/app_perf_main.dart
DN_PERF="size=10 out=/tmp/perf_10.json" "build/macos/Build/Products/Release/Daylight Notebook.app/Contents/MacOS/Daylight Notebook"
```

환경: Apple Silicon Mac, Flutter 3.47.5 release, Impeller(기본). 시험 파일은 위 Windows 시험과 같은 모양의 Dart 글. 2 MB 넘으면 강조·접기를 끈다(§4.3).
`멈춤` = 그동안 UI isolate 가 1 ms 타이머를 돌리지 못한 가장 긴 시간. 입력은 문서 가운데에서 30회, 120 ms 간격.

| 크기 | | 열기 | 여는 동안 멈춤 | 입력 호출 p95 | 입력 뒤 멈춤 p95 / 최대 | 입력을 멈춘 뒤 백업 멈춤 | 찾기(흔한 말) |
|---|---|---|---|---|---|---|---|
| 1 MB | 전 | 85 ms | 63 ms | 2.0 ms | 4.7 / 23 ms | 6 ms | 16 ms |
| | **후** | 46 ms | 30 ms | 0.1 ms | 5.0 / 15 ms | 5 ms | 9 ms |
| 5 MB | 전 | 211 ms | 157 ms | 5.1 ms | 12 / 31 ms | 18 ms | 65 ms |
| | **후** | 103 ms | 6 ms | 0.9 ms | 9 / 9 ms | 10 ms | 93 ms (멈춤 44 ms) |
| 10 MB | 전 | 357 ms | 294 ms | 5.4 ms | 31 / 50 ms | 26 ms | 137 ms (멈춤 38 ms) |
| | **후** | 160 ms | 6 ms | 1.6 ms | 11 / 11 ms | 7–10 ms | 152 ms (멈춤 35–43 ms) |

찾은 것 (CPU 표본, profile 빌드):
- **편집마다 문서 전체를 다시 셌다.** 포크의 줄 조각은 줄 수를 캐시하지만, 편집마다 다른 모든 조각을 `copyWith(dirty: true)` 로 복사하면서 다시 셌다(PLAN §3.2 P5). 포크 0.10.0+3 에서 고침.
- **접기를 꺼도 편집마다 문서 전체를 접기 isolate 로 복사해 보냈다.** 10 MB 에서 입력 뒤 30–50 ms 멈춤. 포크 0.10.0+3 에서 고침.
- **줄 목록 만들기가 UI 를 막았다.** 1 MB 넘는 글은 다른 isolate 에서 만들어 복사 없이 받는다 (`EditorDocument.prepareLines`).
- **백업이 글 전체를 한 번에 만들었다.** 2만 줄씩 나눠 만들며 UI 에 차례를 넘긴다 (`EditorDocument.textInSlices`).
- 남은 것: 찾기는 문서를 찾기 isolate 로 복사하느라 10 MB 에서 35–43 ms 멈춘다 (M4). 저장은 글 전체를 UI 에서 만든다(10 MB 약 50 ms, 누를 때 한 번).
- 입력 프레임 p95 는 13–25 ms 다. 화면 주사율 60 Hz 기준 가끔 한 프레임을 넘긴다. 들여쓰기 안내선을 그린 뒤 조금 늘었다.

### 큰 파일에서 강조 켜고 입력 (M4 3단계, 2026-11-30)

포크 0.10.0+7 (줄 접근 색인 P5, 보이는 범위 강조 P2). 같은 도구, 10 MB, Skia (결정 19 뒤라 위 표와 그리기 방식이 다르다). 큰 파일도 이제 구문 강조를 켠다 — 2만 줄 넘는 문서는 보이는 줄 둘레 1,500줄만.

| 10 MB | 입력 호출 p95 | 입력 뒤 멈춤 p95 / 최대 | 입력 프레임 p95 |
|---|---|---|---|
| M1 뒤 (강조 끔) | 1.6 ms | 11 / 11 ms | 13–25 ms |
| **0.10.0+7 (강조 켬)** | 0.22 ms | 2.6 / 12.5 ms | 13 ms |

줄 접근만 따로 (포크 `test/line_access_test.dart` 와 같은 모양, 100만 줄): 2,000번 `codeLines[i]` 13.3 → 1.8 ms, `length` 20.5 → 0.4 ms.

### 시작 시간과 실행 중 파일 열기 (M0 3단계, 2026-11-29)

실제 앱(`flutter build macos --release`)을 직접 실행해 창이 화면에 뜰 때까지 (창은 첫 프레임 뒤에 보인다, Windows `startup.ps1` 과 같은 잣대). 세션 없음. 화면 기록 권한 없이 창 목록(소유 프로세스·크기)만 본다.

```bash
swift tool/perf/startup_macos.swift "build/macos/Build/Products/Release/Daylight Notebook.app" 6 3
```

| | 실행 → 창 | 3초 뒤 RSS |
|---|---|---|
| 첫 실행 (콜드) | 520 ms | 147 MB |
| 이어서 5회 | 227–235 ms (중앙 230 ms) | 147–148 MB |

M3 뒤 다시 (2026-11-29, `db9b1e3`, 뷰어 일곱 개·`flutter_svg` 를 더한 뒤, Skia — 결정 19). 앱 68.7 MB (M0 59 MB).

| | 실행 → 창 | 3초 뒤 RSS |
|---|---|---|
| 첫 실행 (새로 빌드한 바이너리) | 742 ms | 128 MB |
| 이어서 5회 | 230–259 ms (중앙 240 ms) | 128 MB |

뷰어는 등록만 하고 처음 그릴 때 준비하므로 시작 시간은 그대로다 (M3 완료 조건). 빈 창 메모리는 Skia 로 바꾼 뒤의 125 MB 에서 3 MB 늘었다.

실행 중일 때 `open -a` (Finder 가 보내는 것과 같은 요청)로 파일을 열어 그 문서의 첫 프레임까지. 성능 도구의 `open=` 모드가 실제 앱과 같은 열기 채널(`AppDelegate` → `OpenRequests`)을 쓴다.

```bash
flutter build macos --release -t tool/perf/app_perf_main.dart
tool/perf/open_request_macos.sh "build/macos/Build/Products/Release/Daylight Notebook.app" 5
```

| 파일 | 요청 → 표시 (5회) |
|---|---|
| 1 MB | 79–103 ms |
| 10 MB | 422–477 ms |

- 시작 0.23 s(콜드 0.52 s), 실행 중 1 MB 열기 0.09 s 로 예산(1 s, 0.2 s) 안이다.
- **빈 창 메모리 147 MB 는 예산 150 MB 에 바짝 붙었다** (Windows M0 87 MB). 아래에서 원인을 봤다.

#### 빈 창 메모리는 어디에 쓰나 (2026-11-29)

RSS 는 공유되는 읽기 전용 쪽(코드 `__TEXT` 16 MB, 글꼴 등 매핑 파일 18 MB)까지 센다. macOS 가 앱에 매기는 메모리(활동 모니터의 "메모리", `footprint`)는 104 MB 다. 5초 뒤, `footprint`·`vmmap`:

| | RSS | footprint | 그리기 버퍼 (IOSurface) | Malloc Large | Malloc Small | Untagged (Dart 힙 등) |
|---|---|---|---|---|---|---|
| 빈 Flutter 앱 (`flutter create`, 창 800×632) | 121 MB | 65 MB | 15 MB | 4 MB | 20 MB | 5 MB |
| Daylight Notebook (Impeller, 기본, 창 1200×720) | 147 MB | 104 MB | 25 MB | **20 MB (모두 비어 있음)** | 17 MB | 12 MB |
| Daylight Notebook (**Skia**, `FLTEnableImpeller=false`) | **127 MB** | **67 MB** | 13 MB | 0 | 16 MB | 12 MB |

- macOS 의 Flutter 는 빈 앱도 RSS 121 MB 다. Windows 에서 정한 예산 150 MB 는 macOS 에서 처음부터 여유가 적다.
- 그리기 버퍼 +10 MB 는 창이 커서다 (넓이 1.7배).
- **Malloc Large 20 MB 는 Impeller 의 글리프 아틀라스다.** `MallocStackLogging` 으로 보면 엔진의 그리기 쪽이 16,809,984 바이트를 `calloc` 했다 — 4096×4096 한 채널(16,777,216) 크기. 빈 앱은 4 MB(2048² 단계). 여러 크기의 한글과 아이콘 글꼴 때문에 아틀라스가 한 단계 커졌고, GPU 로 올린 뒤 풀어도 macOS 할당기가 페이지를 쥐고 있어 그대로 센다. 앱 코드로 줄일 수 없다.
- Dart 힙 +7 MB 는 코드·번역·편집기가 커서다. 시작 화면에서 강조 언어표를 미리 만들지는 않는다.
- Skia 로 바꾸면 그 아틀라스가 없어져 footprint 104 → 67 MB, RSS 147 → 127 MB. 시작 시간(중앙 229 ms 대 234 ms), 10 MB 열기·입력·커서·찾기는 같다:

  | 10 MB (성능 도구, 같은 때) | Impeller | Skia |
  |---|---|---|
  | 열기 → 첫 프레임 | 176 ms | 161 ms |
  | 입력 프레임 p95 / 최대 멈춤 | 14.3 / 10.3 ms | 14.8 / 9.5 ms |
  | 커서 이동 프레임 p95 | 14.3 ms | 15.1 ms |
  | 찾기 (흔한 말) | 179 ms | 163 ms |
  | RSS 빈 창 / 연 뒤 / 끝 | 154 / 212 / 249 MB | 142 / 206 / 246 MB |

  **결정 (PLAN 결정 19): macOS 도 Skia 로 바꿨다.** 실제 앱 빈 창 RSS 125 MB, footprint 66 MB. Windows 는 이미 Skia 다 (시작 1.8 s → 0.5 s). 걱정거리: 글자를 그리는 엔진이 달라 모양이 조금 다를 수 있고(눈으로 확인 필요), Flutter 가 macOS 의 Skia 를 없애면 이 설정은 무시되고 Impeller 로 돌아간다 (그때 다시 잰다).

### 시작 때 세션 복원 (M1 2단계)

`DN_PERF="restore=<none|typical|heavy>"` — 앞 실행을 흉내 내 세션·백업을 만든 뒤 `SessionKeeper.restore` 부터 첫 프레임(지금 탭의 편집기 포함)까지 잰다. 디스크 캐시가 데워진 상태, 3회 같은 값.

| 시나리오 | 복원 | 복원 → 첫 프레임 |
|---|---|---|
| 세션 없음 | 0.2 ms | 6 ms |
| 탭 10개 (저장된 20–200 KB 8개, 저장 안 한 50 KB 2개) | 12 ms | 22 ms |
| 위 + 10 MB 파일(지금 탭) + 저장 안 한 1 MB | 140 ms | 155 ms |

보통 세션은 시작을 20 ms 안쪽으로 늘린다. 10 MB 파일이 있으면 그 파일을 읽고 줄 목록을 만드는 시간(열기와 같다)이 더해진다. 시작 예산(1 s) 안이다.
탭이 아주 많거나 큰 파일이 여럿이면 지금 탭만 먼저 읽고 나머지는 나중에 읽는 방법이 있다 — 필요해지면 한다.

## Windows, 초대형 보기와 폴더 찾기 (2026-11-30)

색인·찾기 isolate 가 파일을 읽는 동안에만 열고 읽기 사이에서만 멈추게 바꿨다 (`f9b4e69`: 4 MB 마다 다시 열기, 폴더 찾기는 10 ms 마다 이벤트 루프에 돌아감). 바꾸기 전(`4c09dec`)과 뒤를 AOT 로 컴파일해 번갈아 쟀다.

환경: M0 과 다른 PC — Core Ultra 7 155H, 32 GB, Intel Arc, SSD, Windows 11, Flutter 3.47.8. 다른 앱이 떠 있어 한가한 상태가 아니었다. 시험 파일은 막 만들어 디스크 캐시가 데워진 상태. **화면 없이 코어만** 쟀다.

`tool/perf/huge_bench.dart`, 5회 중앙값:

| | 전 101 MB | 뒤 101 MB | 전 1,025 MB | 뒤 1,025 MB |
|---|---|---|---|---|
| 첫 화면 | 2 ms | 2 ms | 2 ms | 2 ms |
| 색인 끝 | 0.26초 | 0.23초 | 2.4초 | 2.5초 |
| 찾기: 끝 가까이 하나뿐인 말 | 0.94초 | 0.86초 | 9.4초 | 9.8초 |
| 찾기: 흔한 정규식, 끝까지 | 1.04초 | 0.93초 | 8.6초 | 8.5초 |

`tool/perf/folder_search_bench.dart`, Flutter `packages/` (82 MB), 중앙값:

| 찾을 말 | 전 | 뒤 |
|---|---|---|
| `Widget` (파일 1,605개에서 10만 개에 닿아 멈춤, 7회) | 1.18초 (첫 결과 5 ms) | 1.20초 (첫 결과 5 ms) |
| 없는 말 (파일 4,027개 끝까지, 5회) | 2.07초 | 2.03초 |

- 전후 차이는 실행마다의 흔들림(1 GB 찾기는 7.4–12.4초) 안이다.
- 첫 화면은 §2 의 3초 예산 안이다. 1 GB 를 끝까지 찾는 속도는 macOS(3.6초)보다 느리다 — 두 기계가 다르고, 바꾸기 전에도 같았다.

## Windows, 편집기 위젯만 (M0)

**상태: Windows 에서 측정함 (2026-11-28~29, PC 가 한가할 때). macOS·Linux 는 재지 않음.**

원시 값: [perf-windows.jsonl](perf-windows.jsonl)

## 환경

| 항목 | 값 |
|---|---|
| CPU / 메모리 | Ryzen 7 3700X / 32 GB |
| GPU / 화면 | RTX 3070 / 100 Hz (Parsec 가상 어댑터 있음) |
| 저장 장치 | 시험 파일·빌드 비교본 C: (Samsung 990 PRO), 프로젝트 D: (HDD) |
| OS | Windows 11, Defender 켜짐 |
| Flutter | 3.47.5, release 빌드 |

디스크 캐시가 데워진 상태다. 재부팅 직후의 첫 실행은 재지 않았다.

## 실행 → 창이 보이기까지

창은 첫 프레임 뒤에 보인다. 데우기 1회를 버리고 잰 10회의 중앙값.

| 빌드 | 시간 | Working set | Private |
|---|---|---|---|
| **앱 골격, Skia** | **0.49 s** (0.47–0.59) | 87 MB | 113 MB |
| 앱 골격, Impeller | 1.78 s (1.74–1.84) | 109 MB | 187 MB |
| 빈 `flutter create` 앱, Skia | 0.47 s | 76 MB | 98 MB |
| 빈 `flutter create` 앱, Impeller | 1.74 s | 94 MB | 148 MB |

D: 의 빌드 폴더에서 바로 실행해도 같았다 (0.46–0.50 s, 5회).

- 차이 약 1.3초는 앱 코드가 아니라 Impeller 의 엔진 시작이다 (빈 앱에서도 같다).
- 그래서 `windows/runner/main.cpp` 에서 Impeller 를 끈다. **Flutter 를 올릴 때마다 다시 잰다.** Skia 선택지가 없어지면 시작 예산을 다시 본다.
- 이 PC 한 대의 결과다. 그래픽 카드·드라이버가 다르면 다를 수 있다.
- macOS 는 설정을 바꾸지 않았다. Mac 에서 따로 잰다.

## 편집기 위젯

`re_editor` 포크 위젯 하나만 잰다. 문서 계층·탭·상태 줄은 아직 없다. 시험 파일은 Dart 모양의 글(한글 주석 섞음), 줄 바꿈 끔. `full` = 구문 강조 + 접기 분석, `plain` = 둘 다 끔.

### 열기

시간 = 읽기 + UTF-8 해석 + 컨트롤러 생성 + 첫 프레임. 컨트롤러 생성은 UI 스레드를 막는다.

| 크기 | 모드 | 줄 수 | 열기 | 그중 컨트롤러 | 연 뒤 최대 멈춤 |
|---|---|---|---|---|---|
| 1 MB | full | 3만 | 0.09 s | 64 ms | 5 ms |
| 2 MB | full | 6만 | 0.15 s | 126 ms | 11 ms |
| 5 MB | full | 15만 | 0.35 s | 315 ms | 159 ms |
| 10 MB | full | 30만 | 0.67 s | 624 ms | 333 ms |
| 50 MB | full | 150만 | 3.16 s | 2982 ms | 831 ms |
| 1 MB | plain | 3만 | 0.08 s | 64 ms | 7 ms |
| 5 MB | plain | 15만 | 0.34 s | 315 ms | 26 ms |
| 10 MB | plain | 30만 | 0.66 s | 620 ms | 26 ms |
| 10 MB | plain, 줄 바꿈 | 30만 | 0.66 s | 617 ms | 27 ms |
| 50 MB | plain | 150만 | 3.18 s | 3003 ms | 402 ms |
| 100 MB | plain | 300만 | **6.32 s** | 5970 ms | 939 ms |

### 입력과 커서 (문서 가운데에서 20회)

`호출` 은 편집 함수가 UI 스레드를 잡는 시간, `프레임` 은 다음 프레임이 끝날 때까지(수직 동기 대기 포함), `멈춤` 은 뒤이은 350 ms 동안 UI 가 가장 길게 멈춘 시간.

| 크기 | 모드 | 호출 p50 / p95 | 프레임 p95 | 입력 뒤 최대 멈춤 | 커서 뒤 최대 멈춤 |
|---|---|---|---|---|---|
| 1 MB | full | 2.0 / 3.8 ms | 17 ms | 10 ms | 34 ms |
| 2 MB | full | 5.0 / 8.1 ms | 26 ms | 17 ms | 16 ms |
| 5 MB | full | 4.3 / 11 ms | 39 ms | 194 ms | 205 ms |
| 10 MB | full | 7.2 / **25** ms | 81 ms | 373 ms | 377 ms |
| 50 MB | full | 30 / 46 ms | 58 ms | **4.9 s** | **4.1 s** |
| 1 MB | plain | 1.1 / 1.6 ms | 13 ms | 5 ms | 4 ms |
| 5 MB | plain | 4.3 / 7.1 ms | 59 ms | 43 ms | 22 ms |
| 10 MB | plain | 6.5 / **22** ms | 35 ms | 56 ms | 45 ms |
| 10 MB | plain, 줄 바꿈 | 6.3 / 8.1 ms | 20 ms | 62 ms | 48 ms |
| 50 MB | plain | 26 / 30 ms | 49 ms | 30 ms | 9 ms |
| 100 MB | plain | 56 / 60 ms | 81 ms | 60 ms | 17 ms |

- 표본이 20개라 p95 는 최댓값과 같다. 10 MB 의 p95 는 조건과 실행에 따라 8–34 ms 로 흔들렸다 (8 ms 는 줄 바꿈을 켠 경우). 통과로 보기에는 이르다.
- `full` 은 4 MB 를 넘으면 강조가 꺼진다. 5 MB 이상에서 길게 멈추는 것은 접기 분석과 문서 전체 복사다 (PLAN §3.2 P2·P3).

### "수정됨" 판정

| 크기 | `controller.text` 비교 (p50) | `codeLines.equals` |
|---|---|---|
| 1 MB | 10 ms | 0.01 ms |
| 10 MB | 50 ms | 0.08 ms |
| 50 MB | 307 ms | 0.4 ms |
| 100 MB | 443 ms | 0.8 ms |

Taskbench 방식(P1)은 쓰지 않는다.

### 찾기

| 크기 | 드문 말 (11곳) | 흔한 말 |
|---|---|---|
| 1 MB | 12–21 ms | 1.3–1.6 s (6,786곳) |
| 2 MB | 48 ms | 6.0 s (13,552곳) |
| 5 MB | 79–98 ms | **32 s** (33,714곳) |
| 10 MB | 0.21 s | 60 s 초과 |
| 50 MB | 1.4 s (멈춤 0.4 s) | 60 s 초과 |
| 100 MB | 2.7 s (멈춤 0.9 s) | 60 s 초과 |

흔한 말은 크기 두 배에 시간이 네 배 넘게 는다. P4(일치 수 × 줄 수)가 맞다. 크기 등급과 관계없이 고쳐야 한다.

### 메모리 (RSS, 열기 / 편집 뒤 / 끝)

| 크기 | full | plain |
|---|---|---|
| 1 MB | 115 / 148 / 154 MB | 93 / 92 / 100 MB |
| 10 MB | 232 / 418 / 280 MB | 141 / 139 / 174 MB |
| 50 MB | 392 / 785 / 1014 MB | 314 / 322 / 515 MB |
| 100 MB | — | 523 / 535 / 905 MB |

### 한 줄이 매우 긴 파일 (plain)

| 크기 | 제한 | 첫 프레임 | 입력 프레임 p50 | 편집 뒤 메모리 |
|---|---|---|---|---|
| 1 MB | 없음 | 0.42 s | 0.40 s | 3.4 GB |
| 5 MB | 없음 | 2.0 s | 2.25 s | **16 GB** |
| 1 MB | `maxLengthSingleLineRendering` 10,000 | 0.06 s | 68 ms | 166 MB |
| 5 MB | 같음 | 0.26 s | 19 ms (p95 290 ms) | 251 MB |

그리기 제한은 반드시 필요하지만, 그것만으로는 긴 줄의 편집이 부드럽지 않다.

## 결론

| 예산 (PLAN §2) | 실측 | 판정 |
|---|---|---|
| 실행 → 입력 가능 1.0 s | 0.49 s (골격, Skia) | 통과 |
| 1 MB 열기 0.2 s | 0.09 s | 통과 (위젯만) |
| 10 MB 열기 1 s | 0.67 s | 통과 (위젯만). UI 가 0.6 s 멈춤 |
| 10 MB 입력 p95 16 ms | 22–25 ms | **미달** |
| 100 MB 첫 화면 3 s | 6.3 s | **미달** |
| 1 GB 첫 화면 3 s | 재지 않음 (M4 의 별도 보기) | — |
| 빈 창 메모리 150 MB | 87 MB | 통과 |
| 설치 파일 40 MB | 재지 않음 (release 폴더 40.1 MB, 압축 전) | — |

- 지금 엔진으로 모든 기능을 켤 수 있는 크기는 **약 2 MB** 다.
- 강조·접기를 끄면 약 50 MB 까지 쓸 만하다 (입력 30 ms).
- 100 MB 이상을 편집 위젯에 넣지 않는다.
- 고칠 순서: 긴 줄 보호 → 찾기(P4) → 접기·강조 건너뛰기(P2·P3) → 컨트롤러를 isolate 에서 만들기 → 입력 경로.

## 다시 재는 방법

```powershell
flutter build windows --release
pwsh tool/spikes/perf/startup.ps1 -Exe build/windows/x64/runner/Release/daylight_notebook.exe
flutter build windows --release -t tool/spikes/perf/perf_main.dart
pwsh tool/spikes/perf/run.ps1
flutter build windows --release
```

PC 가 한가할 때 재고, 시험 창을 가리지 않는다. 전체 15개 시나리오는 약 14분 걸리고, 긴 줄 5 MB 시나리오는 메모리를 17 GB 까지 쓴다.

### 초대형 글 보기 (M4 1단계, 2026-11-29)

```bash
dart run tool/perf/huge_bench.dart /tmp/huge_100mb.log /tmp/huge_1gb.log   # 없으면 로그 모양 파일을 만든다
```

화면 없이 같은 코어(`huge_text.dart`)로: 앞 64 KB 로 인코딩 정하기 → 첫 쪽(256줄) 읽기 = 첫 화면에 필요한 일, 그리고 줄 색인 끝까지. macOS (M 시리즈), 파일을 막 만들어 디스크 캐시가 데워진 상태.

| 파일 | 줄 | 첫 화면 | 색인 끝 | 색인 메모리 |
|---|---|---|---|---|
| 101 MB | 140만 | 17 ms | 0.20초 (503 MB/s) | 342 KB |
| 1,025 MB | 1,426만 | 3 ms | 1.96초 (522 MB/s) | 3.4 MB |

첫 화면은 파일 크기와 상관없다 (앞부분만 읽는다). 편집기로 열 때 100 MB 가 6.3초였던 것(M0)이 §2 의 3초 예산 안으로 들어왔다. 찬 캐시(재부팅 뒤)와 Windows 는 다시 잰다.

찾기 (Q-07, 같은 1 GB 파일, `huge_bench.dart`): 끝 가까이 하나뿐인 말 — 끝까지 3.56초 (약 300 MB/s, 해석·줄 나누기 포함). 흔한 정규식 — 첫 일치 0.11초, 10만 개까지 3.56초. 화면은 다른 isolate 라 멈추지 않는다.

