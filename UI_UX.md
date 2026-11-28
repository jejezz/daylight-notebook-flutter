# Daylight Notebook UI/UX

공통 규칙은 [application-release-templates `conventions/ui-ux.md`](https://github.com/jejezz/application-release-templates/blob/main/conventions/ui-ux.md). 여기에는 **다른 점만** 적는다.

## 시작 화면 (문서가 없을 때)

공통 규칙의 빈 상태는 "주 행동 버튼 하나"지만, 이 앱은 행동 셋을 둔다 (2026-11-29 결정).

| 행동 | 모양 | 단축키 (macOS / Windows·Linux) |
|---|---|---|
| 열기 | 주 행동 (FilledButton) | ⌘O / Ctrl+O |
| 새 파일 | 보조 (OutlinedButton) | ⌘N / Ctrl+N |
| 클립보드에서 가져오기 | 보조 (OutlinedButton) | ⌘⇧V / Ctrl+Shift+V |

- 클립보드에서 가져오기: 클립보드 글로 이름 없는 새 문서를 만든다. 아직 저장되지 않았으므로 처음부터 "수정됨"이다. 클립보드가 비었으면 알리고 시작 화면에 머문다.
- 문서가 열려 있을 때는 같은 셋이 앱 바의 아이콘 버튼으로 남는다.

## 추가 단축키

| 기능 | macOS | Windows·Linux |
|---|---|---|
| 저장 | ⌘S | Ctrl+S |
| 다른 이름으로 저장 | ⌘⇧S | Ctrl+Shift+S |
| 탭 닫기 | ⌘W | Ctrl+W |

## 탭

- 수정한 탭은 이름 앞에 `●`, 이름 없는 문서는 기울임꼴.
- 수정한 탭을 닫으면 저장 / 저장 안 함 / 취소를 묻는다. 기본 포커스는 취소.
