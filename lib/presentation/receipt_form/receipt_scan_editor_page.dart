import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/providers/core_providers.dart';
import '../../core/l10n/app_localizations.dart';

/// Interactive receipt scan preprocessor allowing 90-degree rotation,
/// auto-margin trimming, and high-contrast thermal document enhancement before
/// running on-device OCR.
class ReceiptScanEditorPage extends ConsumerStatefulWidget {
  const ReceiptScanEditorPage({required this.sourcePath, super.key});

  final String sourcePath;

  @override
  ConsumerState<ReceiptScanEditorPage> createState() =>
      _ReceiptScanEditorPageState();
}

class _ReceiptScanEditorPageState extends ConsumerState<ReceiptScanEditorPage> {
  static const List<double> _highContrastGrayscaleMatrix = <double>[
    0.45,
    0.88,
    0.11,
    0,
    -55,
    0.45,
    0.88,
    0.11,
    0,
    -55,
    0.45,
    0.88,
    0.11,
    0,
    -55,
    0,
    0,
    0,
    1,
    0,
  ];

  int _quarterTurns = 0;
  bool _enhanceContrast = false;
  bool _trimMargins = false;
  bool _isProcessing = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final file = File(widget.sourcePath);

    Widget preview = Image.file(
      file,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => const Icon(
        Icons.broken_image_outlined,
        size: 64,
        color: Colors.white54,
      ),
    );

    if (_enhanceContrast) {
      preview = ColorFiltered(
        colorFilter: const ColorFilter.matrix(_highContrastGrayscaleMatrix),
        child: preview,
      );
    }

    preview = RotatedBox(quarterTurns: _quarterTurns, child: preview);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(l10n.scanEditorTitle),
        actions: [
          TextButton(
            onPressed: _isProcessing ? null : _apply,
            child: _isProcessing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    l10n.applyEdits,
                    style: const TextStyle(
                      color: Colors.tealAccent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(_trimMargins ? 28 : 12),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: _trimMargins
                        ? Border.all(color: Colors.tealAccent, width: 2)
                        : null,
                  ),
                  child: preview,
                ),
              ),
            ),
          ),
          Container(
            color: const Color(0xFF14181A),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _ToolButton(
                        icon: Icons.rotate_left,
                        label: l10n.rotateLeft,
                        onTap: _isProcessing
                            ? null
                            : () => setState(
                                () => _quarterTurns = (_quarterTurns + 3) % 4,
                              ),
                      ),
                      _ToolButton(
                        icon: Icons.rotate_right,
                        label: l10n.rotateRight,
                        onTap: _isProcessing
                            ? null
                            : () => setState(
                                () => _quarterTurns = (_quarterTurns + 1) % 4,
                              ),
                      ),
                      _ToolButton(
                        icon: Icons.crop,
                        label: l10n.cropMargins,
                        selected: _trimMargins,
                        onTap: _isProcessing
                            ? null
                            : () =>
                                  setState(() => _trimMargins = !_trimMargins),
                      ),
                      _ToolButton(
                        icon: Icons.contrast,
                        label: l10n.enhanceContrast,
                        selected: _enhanceContrast,
                        onTap: _isProcessing
                            ? null
                            : () => setState(
                                () => _enhanceContrast = !_enhanceContrast,
                              ),
                      ),
                    ],
                  ),
                  if (_isProcessing) ...[
                    const SizedBox(height: 12),
                    Text(
                      l10n.processingImage,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _apply() async {
    setState(() => _isProcessing = true);
    try {
      final processedPath = await ref
          .read(receiptImageProcessorProvider)
          .processImage(
            sourcePath: widget.sourcePath,
            quarterTurns: _quarterTurns,
            trimMargins: _trimMargins,
            enhanceForOcr: _enhanceContrast,
          );
      if (mounted) {
        Navigator.of(context).pop<String>(processedPath);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.tealAccent : Colors.white;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(color: color, fontSize: 11),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
