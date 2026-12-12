import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/l10n/app_localizations.dart';

/// Safely renders a local receipt image file with display-scaled bitmap
/// decoding (`cacheHeight`), optional pinch-to-zoom full-screen preview, and
/// graceful fallback when the backing file is missing.
class ReceiptImageView extends StatefulWidget {
  const ReceiptImageView({
    required this.imagePath,
    this.height = 240,
    this.fit = BoxFit.cover,
    this.enableZoom = false,
    super.key,
  });

  final String imagePath;
  final double height;
  final BoxFit fit;
  final bool enableZoom;

  @override
  State<ReceiptImageView> createState() => _ReceiptImageViewState();
}

class _ReceiptImageViewState extends State<ReceiptImageView> {
  late File _file;
  late bool _fileExists;

  @override
  void initState() {
    super.initState();
    _syncFile();
  }

  @override
  void didUpdateWidget(covariant ReceiptImageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imagePath != widget.imagePath) {
      _syncFile();
    }
  }

  void _syncFile() {
    _file = File(widget.imagePath);
    // Checked once per path change rather than on every build/scroll frame.
    _fileExists = _file.existsSync();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final unavailableLabel =
        l10n?.receiptImageUnavailable ?? 'Receipt image unavailable';

    if (!_fileExists) {
      return _MissingImagePlaceholder(
        height: widget.height,
        label: unavailableLabel,
      );
    }

    final dpr = MediaQuery.devicePixelRatioOf(context);
    final decodedHeight = (widget.height * dpr).round().clamp(120, 1200);

    final image = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.file(
        _file,
        height: widget.height,
        width: double.infinity,
        fit: widget.fit,
        cacheHeight: decodedHeight,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _MissingImagePlaceholder(
          height: widget.height,
          label: unavailableLabel,
        ),
      ),
    );

    if (!widget.enableZoom) return image;

    return GestureDetector(
      onTap: () => _openFullScreen(context, _file),
      child: Stack(
        alignment: Alignment.bottomRight,
        children: [
          image,
          Padding(
            padding: const EdgeInsets.all(8),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.zoom_in, size: 16, color: Colors.white),
                    const SizedBox(width: 4),
                    Text(
                      l10n?.tapToZoom ?? 'Tap image to zoom',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openFullScreen(BuildContext context, File file) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _FullScreenReceiptViewer(file: file),
      ),
    );
  }
}

class _FullScreenReceiptViewer extends StatelessWidget {
  const _FullScreenReceiptViewer({required this.file});

  final File file;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final maxCacheWidth = (size.width * dpr * 2).round().clamp(800, 2400);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.5,
          maxScale: 5.0,
          child: Image.file(
            file,
            cacheWidth: maxCacheWidth,
            filterQuality: FilterQuality.medium,
          ),
        ),
      ),
    );
  }
}

class _MissingImagePlaceholder extends StatelessWidget {
  const _MissingImagePlaceholder({required this.height, required this.label});

  final double height;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.broken_image_outlined,
            size: 40,
            color: colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 8),
          Text(label, style: TextStyle(color: colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}
