// 초대형 글 문서의 읽기 정보 (W-09): 인코딩(앞부분으로 정했고 바꿀 수 있다)과 BOM 길이.

import 'package:flutter/foundation.dart';

import '../core/document/text_format.dart';

class HugeFile extends ChangeNotifier {
  HugeFile(this._encoding, {this.bomLength = 0, this.confident = true});

  TextEncoding _encoding;
  final int bomLength;

  /// false 면 앞부분만 보고 추측했다.
  final bool confident;

  TextEncoding get encoding => _encoding;

  set encoding(TextEncoding e) {
    if (e == _encoding) return;
    _encoding = e;
    notifyListeners();
  }
}
