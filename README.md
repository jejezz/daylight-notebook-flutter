# Daylight Notebook

가볍고 빠른 크로스플랫폼(Windows / macOS / Linux) 텍스트·코드 편집기.

**아직 계획 단계이며 실행할 수 있는 코드는 없다.**

- [기능 목록](FEATURES.md)
- [구현 계획](PLAN.md)

## 프레임워크

[application-release-templates](https://github.com/jejezz/application-release-templates)의 기준은 데스크톱 전용 앱에
Avalonia 를 권하지만, 이 앱은 예외로 **Flutter** 를 쓴다. Daylight 앱들이 함께 쓰는 Flutter 에디터
[daylight-editor-flutter](https://github.com/jejezz/daylight-editor-flutter)와 형제 앱의 편집기 코드를 재사용하기 위해서다
([PLAN.md §1](PLAN.md#1-정체성과-기반)).
