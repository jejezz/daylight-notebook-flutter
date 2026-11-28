// CP949 codec comparison and detection check (docs/spikes/encoding.md).
//
//   python tool/spikes/encoding/gen_data.py
//   cd tool/spikes/encoding
//   dart pub get
//   dart compile exe bin/bench.dart -o build/bench.exe
//   build/bench.exe
//
// On Windows the OS converter (code page 949) is the reference.

import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:charset/charset.dart' as charset;
import 'package:cp949_codec/cp949_codec.dart' as pkg949;
import 'package:encoding_spike/cp949_own.dart';
import 'package:encoding_spike/detect.dart';
import 'package:ffi/ffi.dart';

typedef _MbToWcC = Int32 Function(Uint32, Uint32, Pointer<Uint8>, Int32, Pointer<Uint16>, Int32);
typedef _MbToWc = int Function(int, int, Pointer<Uint8>, int, Pointer<Uint16>, int);
typedef _WcToMbC = Int32 Function(
    Uint32, Uint32, Pointer<Uint16>, Int32, Pointer<Uint8>, Int32, Pointer<Uint8>, Pointer<Int32>);
typedef _WcToMb = int Function(int, int, Pointer<Uint16>, int, Pointer<Uint8>, int, Pointer<Uint8>, Pointer<Int32>);

final _kernel = DynamicLibrary.open('kernel32.dll');
final _mbToWc = _kernel.lookupFunction<_MbToWcC, _MbToWc>('MultiByteToWideChar');
final _wcToMb = _kernel.lookupFunction<_WcToMbC, _WcToMb>('WideCharToMultiByte');

String? winDecode(Uint8List bytes) {
  if (bytes.isEmpty) return '';
  return using((arena) {
    final input = arena<Uint8>(bytes.length)..asTypedList(bytes.length).setAll(0, bytes);
    final output = arena<Uint16>(bytes.length);
    const errInvalidChars = 0x8;
    final n = _mbToWc(949, errInvalidChars, input, bytes.length, output, bytes.length);
    return n == 0 ? null : String.fromCharCodes(output.asTypedList(n));
  });
}

Uint8List? winEncode(String text) {
  if (text.isEmpty) return Uint8List(0);
  return using((arena) {
    final input = arena<Uint16>(text.length)..asTypedList(text.length).setAll(0, text.codeUnits);
    final output = arena<Uint8>(text.length * 2);
    final used = arena<Int32>();
    const noBestFit = 0x400;
    final n = _wcToMb(949, noBestFit, input, text.length, output, text.length * 2, nullptr, used);
    if (n == 0 || used.value != 0) return null;
    return Uint8List.fromList(output.asTypedList(n));
  });
}

class Codec {
  Codec(this.name, this.decode, this.encode);

  final String name;
  final String Function(Uint8List) decode;
  final List<int> Function(String) encode;
}

final codecs = [
  Codec('own table', (b) => cp949Decode(b) ?? (throw const FormatException('invalid')),
      (s) => cp949Encode(s).bytes ?? (throw const FormatException('unencodable'))),
  Codec('cp949_codec', (b) => pkg949.cp949.decode(b), (s) => pkg949.cp949.encode(s)),
  Codec('charset eucKr', (b) => charset.eucKr.decoder.convert(b), (s) => charset.eucKr.encoder.convert(s)),
  if (Platform.isWindows)
    Codec('Win32 949', (b) => winDecode(b) ?? (throw const FormatException('invalid')),
        (s) => winEncode(s) ?? (throw const FormatException('unencodable'))),
];

String attempt(Object? Function() action) {
  try {
    return '${action()}';
  } catch (e) {
    return 'throws ${e.runtimeType}';
  }
}

bool same(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

double bestMs(void Function() action) {
  var best = double.infinity;
  for (var i = 0; i < 5; i++) {
    final w = Stopwatch()..start();
    action();
    final ms = w.elapsedMicroseconds / 1000;
    if (ms < best) best = ms;
  }
  return best;
}

void main() {
  // 1. Every double-byte sequence, one character at a time.
  final valid = <(Uint8List, String)>[];
  var windowsOnly = 0, tableOnly = 0, different = 0;
  for (var lead = 0x81; lead <= 0xFE; lead++) {
    for (var trail = 0x41; trail <= 0xFE; trail++) {
      final bytes = Uint8List.fromList([lead, trail]);
      final own = cp949Decode(bytes);
      if (Platform.isWindows) {
        final win = winDecode(bytes);
        final winChar = win != null && win.length == 1 ? win : null;
        if (winChar != null && own == null) windowsOnly++;
        if (winChar == null && own != null) tableOnly++;
        if (winChar != null && own != null && winChar != own) different++;
      }
      if (own != null) valid.add((bytes, own));
    }
  }
  print('reference characters: ${valid.length}');
  if (Platform.isWindows) {
    print('table vs Windows: windows-only $windowsOnly, table-only $tableOnly, different $different');
  }
  print('');

  for (final codec in codecs) {
    var decodeBad = 0, encodeBad = 0, roundBad = 0;
    for (final (bytes, char) in valid) {
      if (attempt(() => codec.decode(bytes)) != char) decodeBad++;
      try {
        final encoded = codec.encode(char);
        // Duplicated characters may encode to their other position.
        if (!same(encoded, bytes) && attempt(() => codec.decode(Uint8List.fromList(encoded))) != char) encodeBad++;
        if (!same(encoded, bytes)) roundBad++;
      } catch (_) {
        encodeBad++;
        roundBad++;
      }
    }
    print('== ${codec.name}');
    print('   decode wrong: $decodeBad   encode wrong: $encodeBad   bytes not restored: $roundBad');
    print('   unencodable "가😀나" → ${attempt(() => codec.encode('가😀나'))}');
    print('   unencodable "a©한" (©) → ${attempt(() => codec.encode('a©한'))}');
    print('   invalid trail [81 20] → ${attempt(() => codec.decode(Uint8List.fromList([0x81, 0x20])).codeUnits)}');
    print('   lone lead at end [41 B0] → ${attempt(() => codec.decode(Uint8List.fromList([0x41, 0xB0])).codeUnits)}');
    print('   byte FF [FF] → ${attempt(() => codec.decode(Uint8List.fromList([0xFF])).codeUnits)}');
  }

  // 2. Throughput on about 10 MB of mixed text.
  final big = File('samples/big.cp949.bin').readAsBytesSync();
  final reference = cp949Decode(big)!;
  print('\n10 MB mixed Korean log (${big.length} bytes, ${reference.length} chars), best of 5');
  for (final codec in codecs) {
    var ok = true;
    final decodeMs = bestMs(() => ok = codec.decode(big) == reference);
    final encodeMs = bestMs(() => ok = same(codec.encode(reference), big) && ok);
    print('   ${codec.name.padRight(14)} decode ${decodeMs.toStringAsFixed(1)} ms   '
        'encode ${encodeMs.toStringAsFixed(1)} ms   identical: $ok  (includes comparison)');
  }
  print('   own table, no comparison: decode ${bestMs(() => cp949Decode(big)).toStringAsFixed(1)} ms, '
      'encode ${bestMs(() => cp949Encode(reference)).toStringAsFixed(1)} ms');

  // 3. Detection.
  print('\ndetection (expected ← file name)');
  final files = Directory('samples').listSync().whereType<File>().where((f) => f.path.endsWith('.txt')).toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  var ownRight = 0, pkgRight = 0;
  for (final file in files) {
    final parts = file.uri.pathSegments.last.split('.');
    final name = parts[0], expected = parts[1];
    final bytes = file.readAsBytesSync();
    final own = detectEncoding(bytes);
    final pkg = attempt(() => charset.Charset.detect(bytes)?.name);
    final ok = own.name == expected;
    if (ok) ownRight++;
    if (pkg == expected || (expected == 'cp949' && pkg == 'euc-kr')) pkgRight++;
    print('   ${name.padRight(14)} expected ${expected.padRight(13)} own ${own.name.padRight(13)}'
        '${own.confident ? '     ' : ' (?) '}${ok ? 'ok ' : 'NO '} charset: $pkg');
  }
  print('   own $ownRight/${files.length}, charset package $pkgRight/${files.length}');
}
