// 그림 보기 (FEATURES.md W-02): PNG·JPEG·GIF(움직임 포함)·WebP·BMP. 파일을 읽어 그리고, 디스크에서 바뀌면 다시 읽는다.
// 정보 줄: 종류, 픽셀 크기, 파일 크기, 배율.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/document/image_kind.dart';
import '../l10n/app_localizations.dart';
import 'zoom_canvas.dart';

class ImageView extends StatefulWidget {
  const ImageView({super.key, required this.path, required this.kind, this.modified});

  final String path;
  final ImageKind kind;

  /// 디스크의 시각. 바뀌면 다시 읽는다.
  final DateTime? modified;

  @override
  State<ImageView> createState() => _ImageViewState();
}

class _ImageViewState extends State<ImageView> {
  Uint8List? _bytes;
  Object? _error;
  Size? _size;
  ImageStream? _stream;
  late final _listener = ImageStreamListener(
    (info, _) {
      if (mounted) setState(() => _size = Size(info.image.width.toDouble(), info.image.height.toDouble()));
    },
    onError: (e, _) {
      if (mounted) setState(() => _error = e);
    },
  );

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ImageView old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path || old.modified != widget.modified) _load();
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final bytes = await File(widget.path).readAsBytes();
      if (!mounted) return;
      _stream?.removeListener(_listener);
      final stream = MemoryImage(bytes).resolve(ImageConfiguration.empty)..addListener(_listener);
      setState(() {
        _bytes = bytes;
        _error = null;
        _stream = stream;
      });
    } on FileSystemException catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  static String _fileSize(int bytes) => bytes < 1024
      ? '$bytes B'
      : bytes < 1024 * 1024
      ? '${(bytes / 1024).toStringAsFixed(1)} KB'
      : '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bytes = _bytes;
    if (_error != null) return Center(child: Text(l10n.imageUnreadable));
    if (bytes == null) return const SizedBox.expand();
    final size = _size;
    return ZoomCanvas(
      naturalSize: size,
      info: [
        widget.kind.label,
        if (size != null) '${size.width.round()} × ${size.height.round()}',
        _fileSize(bytes.length),
      ],
      child: Image.memory(
        bytes,
        key: ValueKey('image:${widget.path}:${widget.modified}'),
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => Padding(padding: const EdgeInsets.all(24), child: Text(l10n.imageUnreadable)),
      ),
    );
  }
}
