# 시험: 인코딩 (CP949)

**상태: Windows 에서 확인함 (2026-11-29).** 코드: `tool/spikes/encoding/`

```powershell
python tool/spikes/encoding/gen_data.py
cd tool/spikes/encoding
dart pub get
dart compile exe bin/bench.dart -o build/bench.exe
./build/bench.exe
```

## 변환기 비교

기준 글자는 CPython `cp949` 의 2바이트 글자 17,048개.

| | 자체 변환표 | `cp949_codec` 1.0.2 | `charset` 2.0.1 `eucKr` | Win32 949 (FFI) |
|---|---|---|---|---|
| 해석 오류 | 0 | 0 | **17,048** | 0 |
| 인코딩 오류 | 0 | 0 | **12,672** | 0 |
| 표현 못 하는 글자 | 예외 | 예외 | **조용히 버림** | 예외 |
| 깨진 바이트 | 예외 | 예외 | **조용히 버리거나 바꿈** | 예외 |
| 10 MB 해석 | 48 ms | 173 ms | 139 ms | 62 ms |
| 10 MB 인코딩 | 76 ms | 183 ms | 174 ms | 132 ms |

- 시간은 5회 중 가장 빠른 값이고 결과 비교 시간을 포함한다. 자체 변환표만 재면 해석 43 ms, 인코딩 13 ms.
- `charset` 은 시험 코드 문제가 아닌지 따로 확인했다. `eucKr.decode([B0 A1 C7 D1])` 이 `가한` 이 아닌 글자를 내고, `eucKr.encode('가한')` 은 빈 목록이다. **쓰지 않는다.** 저장하면 글이 사라진다.
- Windows API 는 CPython 표에 없는 188개를 더 해석한다. 사용자 정의 영역(앞 바이트 `C9`, `FE` 각 94개)을 사설 영역 U+E000~ 로 옮기는 것이다. 글자가 서로 다른 경우는 없었다.
- `charset_converter`(OS API 플러그인)와 `encoding_rs`(Rust FFI)는 시험하지 않았다.

## 감지

판별 순서: BOM → BOM 없는 UTF-16 → 바이너리 → UTF-8 → CP949 (해석 결과의 한글 비율).

| 방법 | 결과 |
|---|---|
| 자체 (`lib/detect.dart`) | 시험 표본 17/17. 그중 확신이 낮다고 표시한 것 10개 |
| `charset` 의 감지 | CP949 표본 4개를 모두 `gbk` 로 봄. UTF-8 은 답이 없음 |

**표본은 이 시험을 위해 직접 만든 짧은 글이라, 실제 파일에서의 정확도를 말해 주지 않는다.** M1 에서 실제 CP949·일본어·중국어 파일로 넓힌다. 감지가 틀려도 원본 바이트를 보존하고 사용자가 바꿀 수 있어야 한다.

## 결정

- **자체 변환표를 쓴다.** 정확하고, 가장 빠르고, 의존성과 플랫폼 차이가 없다. 표는 약 48 KB.
- M1 에서 `lib/core/document/` 로 옮기면서
  - Windows 와 같게 사용자 정의 영역 188개를 더한다 (지금은 해석 실패 → 읽기 전용이 된다).
  - 표 생성 스크립트도 함께 옮긴다.
  - 감지 표본을 늘린다.
- 저장 전에 표현할 수 없는 글자를 검사해 알린다 (`cp949Encode` 의 `failedAt`).

옮김 (2026-11-29): 변환표·감지는 `lib/core/document/` (`cp949.dart`, `text_codec.dart`), 생성기는 `tool/encoding/gen_cp949_table.py`. 이 폴더의 시험 도구는 비교용으로 남긴다.
