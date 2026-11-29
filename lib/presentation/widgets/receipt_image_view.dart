import 'dart:io';

import 'package:flutter/material.dart';

/// Safely renders a local receipt image file with graceful fallback when the
/// file is missing or unreadable.
class ReceiptImageView extends StatelessWidget {
  const ReceiptImageView({
    required this.imagePath,
    this.height = 240,
    this.fit = BoxFit.cover,
    super.key,
  });

  final String imagePath;
  final double height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final file = File(imagePath);
    if (!file.existsSync()) {
      return _MissingImagePlaceholder(height: height);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.file(
        file,
        height: height,
        width: double.infinity,
        fit: fit,
        errorBuilder: (_, _, _) => _MissingImagePlaceholder(height: height),
      ),
    );
  }
}

class _MissingImagePlaceholder extends StatelessWidget {
  const _MissingImagePlaceholder({required this.height});

  final double height;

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
          Text(
            'Receipt image unavailable',
            style: TextStyle(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
