import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/l10n/app_localizations.dart';

/// Safely renders a local receipt image file with optional pinch-to-zoom full
/// screen preview and graceful fallback when the backing file is missing.
class ReceiptImageView extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final file = File(imagePath);
    if (!file.existsSync()) {
      return _MissingImagePlaceholder(
        height: height,
        label: l10n?.receiptImageUnavailable ?? 'Receipt image unavailable',
      );
    }

    final image = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.file(
        file,
        height: height,
        width: double.infinity,
        fit: fit,
        errorBuilder: (_, _, _) => _MissingImagePlaceholder(
          height: height,
          label: l10n?.receiptImageUnavailable ?? 'Receipt image unavailable',
        ),
      ),
    );

    if (!enableZoom) return image;

    return GestureDetector(
      onTap: () => _openFullScreen(context, file),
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
          child: Image.file(file),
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
