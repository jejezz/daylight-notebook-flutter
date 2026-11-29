// 명령 팔레트·빠른 파일 전환의 흐린 맞춤 (FEATURES.md S-08). Flutter 에 의존하지 않는다.
//
// 찾을 말의 글자가 대상에 차례로 들어 있으면 맞는다 ("srt" → "Sort Lines"). 대소문자는 가리지 않는다.
// 한글: 찾을 말의 자음 하나(ㅈ)는 그 자음으로 시작하는 음절(정)에 맞는다 — "ㅈㄹ" → "정렬".
// 점수는 이어진 글자, 낱말 처음, 대상 처음, 짧은 대상에 더 준다. 높을수록 잘 맞는다.

class FuzzyMatch {
  const FuzzyMatch(this.score, this.positions);

  final int score;

  /// 맞은 대상 글자의 위치 (UTF-16), 칠하기에 쓴다.
  final List<int> positions;
}

/// [query] 가 [target] 에 맞으면 점수와 위치, 아니면 null. 빈 [query] 는 모두 맞는다 (점수 0).
FuzzyMatch? fuzzyMatch(String query, String target) {
  final q = query.replaceAll(' ', '').toLowerCase();
  if (q.isEmpty) return const FuzzyMatch(0, []);
  final t = target.toLowerCase();
  final positions = <int>[];
  var score = 0, ti = 0, previous = -2;
  for (var qi = 0; qi < q.length; qi++) {
    final qc = q.codeUnitAt(qi);
    var found = -1;
    for (; ti < t.length; ti++) {
      if (_same(qc, t.codeUnitAt(ti))) {
        found = ti;
        ti++;
        break;
      }
    }
    if (found < 0) return null;
    score += 1;
    if (found == previous + 1) score += 5; // 이어진 글자
    if (found == 0) {
      score += 8; // 대상 처음
    } else if (_wordStart(target, found)) {
      score += 6; // 낱말 처음 (공백·구분자 뒤, 소문자 뒤 대문자)
    }
    positions.add(found);
    previous = found;
  }
  score -= (target.length - q.length) ~/ 8; // 짧은 대상을 조금 앞으로
  return FuzzyMatch(score, positions);
}

/// [query] 를 여러 이름(번역된 이름, 영어 이름, id 등) 가운데 가장 잘 맞는 것으로 맞춘다. [targets] 의 첫 것의 위치만 칠하기에 쓴다.
FuzzyMatch? fuzzyMatchAny(String query, List<String> targets) {
  FuzzyMatch? best;
  for (final (i, t) in targets.indexed) {
    final m = fuzzyMatch(query, t);
    if (m == null) continue;
    final adjusted = i == 0 ? m : FuzzyMatch(m.score - 1, const []);
    if (best == null || adjusted.score > best.score) best = adjusted;
  }
  return best;
}

bool _same(int q, int t) {
  if (q == t) return true;
  // 한글 자음(호환 자모 ㄱ–ㅎ)은 그 초성의 음절에 맞는다.
  final initial = _initialOfJamo(q);
  if (initial >= 0 && t >= 0xAC00 && t <= 0xD7A3) return (t - 0xAC00) ~/ 588 == initial;
  return false;
}

/// 호환 자모 자음 → 초성 순번 (가=0 …). 자음이 아니면 -1.
int _initialOfJamo(int u) {
  const initials = [
    0x3131, 0x3132, 0x3134, 0x3137, 0x3138, 0x3139, 0x3141, 0x3142, 0x3143, 0x3145, //
    0x3146, 0x3147, 0x3148, 0x3149, 0x314A, 0x314B, 0x314C, 0x314D, 0x314E,
  ];
  return initials.indexOf(u);
}

bool _wordStart(String s, int i) {
  final prev = s.codeUnitAt(i - 1);
  final cur = s.codeUnitAt(i);
  const separators = [0x20, 0x2E, 0x5F, 0x2D, 0x2F, 0x5C, 0x28, 0x3A]; // 공백 . _ - / \ ( :
  if (separators.contains(prev)) return true;
  final prevLower = prev >= 0x61 && prev <= 0x7A, curUpper = cur >= 0x41 && cur <= 0x5A;
  return prevLower && curUpper;
}
