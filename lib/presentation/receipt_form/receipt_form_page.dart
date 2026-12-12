import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../application/ocr/receipt_ocr_pipeline.dart';
import '../../application/receipt_form/receipt_actions_service.dart';
import '../../application/receipt_list/receipt_list_providers.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/utils/formatters.dart';
import '../../domain/entities/parsed_receipt.dart';
import '../../domain/entities/receipt.dart';
import '../../domain/entities/receipt_category.dart';
import '../widgets/category_l10n.dart';
import '../widgets/receipt_image_view.dart';
import 'receipt_scan_editor_page.dart';

/// Unified Add and Edit form with on-device spatial OCR scanning, scan
/// crop/rotate/contrast preprocessing, and multi-document (photo + e-Archive
/// PDF) attachments.
class ReceiptFormPage extends ConsumerStatefulWidget {
  const ReceiptFormPage({this.receiptId, super.key});

  final String? receiptId;

  bool get isEditing => receiptId != null;

  @override
  ConsumerState<ReceiptFormPage> createState() => _ReceiptFormPageState();
}

class _ReceiptFormPageState extends ConsumerState<ReceiptFormPage> {
  static const List<int> _warrantyPresets = [6, 12, 24, 36];

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _storeController = TextEditingController();
  final _amountController = TextEditingController();
  final _serialController = TextEditingController();
  final _notesController = TextEditingController();

  Receipt? _existingReceipt;
  DateTime? _purchaseDate;
  bool _showDateError = false;
  int _warrantyMonths = 24;
  ReceiptCategory _category = ReceiptCategory.other;
  String _currency = 'TRY';
  String? _selectedImagePath;
  final List<String> _attachmentPaths = [];
  String? _extractedOcrText;
  ParsedReceipt? _lastParsedReceipt;
  bool _removeExistingImage = false;
  bool _isScanning = false;
  bool _isSaving = false;
  bool _initialized = false;

  @override
  void dispose() {
    _titleController.dispose();
    _storeController.dispose();
    _amountController.dispose();
    _serialController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _hydrateIfEditing() {
    if (_initialized) return;
    _initialized = true;

    if (!widget.isEditing) return;
    final receipt = ref.read(receiptByIdProvider(widget.receiptId!));
    if (receipt == null) return;

    _existingReceipt = receipt;
    _titleController.text = receipt.title;
    _storeController.text = receipt.storeName ?? '';
    _amountController.text = receipt.amount?.toStringAsFixed(2) ?? '';
    _serialController.text = receipt.serialNumber ?? '';
    _notesController.text = receipt.notes ?? '';
    _purchaseDate = receipt.purchaseDate;
    _warrantyMonths = receipt.warrantyMonths.clamp(1, 60);
    _category = receipt.category;
    _currency = supportedCurrencies.contains(receipt.currency)
        ? receipt.currency
        : 'TRY';
    _selectedImagePath = receipt.imagePath;
    _attachmentPaths
      ..clear()
      ..addAll(receipt.attachmentPaths);
    _extractedOcrText = receipt.extractedOcrText;
  }

  @override
  Widget build(BuildContext context) {
    _hydrateIfEditing();
    final l10n = AppLocalizations.of(context)!;
    final localeName = Localizations.localeOf(context).toLanguageTag();
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? l10n.editReceipt : l10n.newReceipt),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              if (_selectedImagePath != null) ...[
                ReceiptImageView(imagePath: _selectedImagePath!, height: 180),
                const SizedBox(height: 8),
              ],
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.add_a_photo_outlined),
                      label: Text(
                        _selectedImagePath == null
                            ? l10n.attachPhoto
                            : l10n.changePhoto,
                      ),
                      onPressed: (_isSaving || _isScanning)
                          ? null
                          : () => _showImageSourceSheet(isPrimary: true),
                    ),
                  ),
                  if (_selectedImagePath != null) ...[
                    const SizedBox(width: 8),
                    IconButton.outlined(
                      tooltip: l10n.removePhoto,
                      onPressed: (_isSaving || _isScanning)
                          ? null
                          : () => setState(() {
                              _selectedImagePath = null;
                              _lastParsedReceipt = null;
                              _removeExistingImage = true;
                            }),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ],
              ),
              if (_selectedImagePath != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.crop_rotate),
                        label: Text(l10n.enhanceReceiptPhoto),
                        onPressed: (_isSaving || _isScanning)
                            ? null
                            : _openScanEditor,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.tonalIcon(
                        icon: _isScanning
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.document_scanner_outlined),
                        label: Text(
                          _isScanning
                              ? l10n.scanningReceipt
                              : l10n.scanReceiptOcr,
                        ),
                        onPressed: (_isSaving || _isScanning)
                            ? null
                            : _scanCurrentImage,
                      ),
                    ),
                  ],
                ),
              ],
              if (_lastParsedReceipt != null) ...[
                const SizedBox(height: 12),
                _OcrSummaryCard(
                  parsed: _lastParsedReceipt!,
                  localeName: localeName,
                ),
              ],
              const SizedBox(height: 16),
              TextFormField(
                controller: _titleController,
                decoration: InputDecoration(labelText: l10n.productNameLabel),
                textInputAction: TextInputAction.next,
                validator: (value) => value == null || value.trim().isEmpty
                    ? l10n.productNameRequired
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _storeController,
                decoration: InputDecoration(labelText: l10n.storeNameLabel),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<ReceiptCategory>(
                initialValue: _category,
                decoration: InputDecoration(labelText: l10n.categoryLabel),
                items: [
                  for (final category in ReceiptCategory.values)
                    DropdownMenuItem(
                      value: category,
                      child: Row(
                        children: [
                          Icon(category.icon, size: 18),
                          const SizedBox(width: 8),
                          Text(category.localizedLabel(l10n)),
                        ],
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _category = value);
                },
              ),
              const SizedBox(height: 14),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(
                    color: _showDateError
                        ? colorScheme.error
                        : colorScheme.outline,
                  ),
                ),
                title: Text(
                  _purchaseDate == null
                      ? l10n.selectPurchaseDate
                      : '${l10n.purchaseDateLabel}: ${AppFormatters.formatDate(_purchaseDate!, localeName)}',
                ),
                subtitle: _showDateError
                    ? Text(
                        l10n.purchaseDateRequired,
                        style: TextStyle(color: colorScheme.error),
                      )
                    : null,
                trailing: const Icon(Icons.calendar_month),
                onTap: _pickPurchaseDate,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Text('${l10n.warrantyPeriodLabel}:'),
                  const Spacer(),
                  Text(
                    l10n.warrantyMonthsValue(_warrantyMonths),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              Slider(
                min: 1,
                max: 60,
                divisions: 59,
                value: _warrantyMonths.toDouble(),
                label: '$_warrantyMonths',
                onChanged: (value) =>
                    setState(() => _warrantyMonths = value.toInt()),
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final preset in _warrantyPresets)
                    ChoiceChip(
                      label: Text(l10n.warrantyMonthsValue(preset)),
                      selected: _warrantyMonths == preset,
                      onSelected: (_) =>
                          setState(() => _warrantyMonths = preset),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _amountController,
                      decoration: InputDecoration(labelText: l10n.amountLabel),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      validator: (value) {
                        final trimmed = value?.trim() ?? '';
                        if (trimmed.isEmpty) return null;
                        final parsed = _parseAmount(trimmed);
                        if (parsed == null || parsed < 0) {
                          return l10n.invalidAmountError;
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _currency,
                      decoration: InputDecoration(
                        labelText: l10n.currencyLabel,
                      ),
                      items: [
                        for (final code in supportedCurrencies)
                          DropdownMenuItem(value: code, child: Text(code)),
                      ],
                      onChanged: (value) {
                        if (value != null) setState(() => _currency = value);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _serialController,
                decoration: InputDecoration(labelText: l10n.serialNumberLabel),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _notesController,
                decoration: InputDecoration(labelText: l10n.notesLabel),
                maxLines: 3,
              ),
              const SizedBox(height: 16),
              Text(
                l10n.attachmentsLabel,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                    label: Text(l10n.attachPdfInvoice),
                    onPressed: (_isSaving || _isScanning) ? null : _pickPdfFile,
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.collections_outlined, size: 18),
                    label: Text(l10n.addExtraPhoto),
                    onPressed: (_isSaving || _isScanning)
                        ? null
                        : () => _showImageSourceSheet(isPrimary: false),
                  ),
                ],
              ),
              if (_attachmentPaths.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (var i = 0; i < _attachmentPaths.length; i++)
                      InputChip(
                        avatar: Icon(
                          _isPdf(_attachmentPaths[i])
                              ? Icons.picture_as_pdf_outlined
                              : Icons.image_outlined,
                          size: 16,
                        ),
                        label: Text(
                          p.basename(_attachmentPaths[i]),
                          overflow: TextOverflow.ellipsis,
                        ),
                        deleteButtonTooltipMessage: l10n.removeAttachment,
                        onDeleted: (_isSaving || _isScanning)
                            ? null
                            : () =>
                                  setState(() => _attachmentPaths.removeAt(i)),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: (_isSaving || _isScanning) ? null : _save,
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        widget.isEditing
                            ? l10n.updateReceipt
                            : l10n.saveReceipt,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _isPdf(String path) => p.extension(path).toLowerCase() == '.pdf';

  double? _parseAmount(String input) {
    final normalized = input.replaceAll(' ', '').replaceAll(',', '.');
    return double.tryParse(normalized);
  }

  Future<void> _pickPurchaseDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year - 15),
      lastDate: now,
      initialDate: _purchaseDate ?? now,
    );
    if (picked != null) {
      setState(() {
        _purchaseDate = picked;
        _showDateError = false;
      });
    }
  }

  Future<void> _showImageSourceSheet({required bool isPrimary}) async {
    final l10n = AppLocalizations.of(context)!;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: Text(l10n.takePhoto),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(l10n.chooseFromGallery),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 82,
    );
    if (picked != null && mounted) {
      setState(() {
        if (isPrimary) {
          _selectedImagePath = picked.path;
          _removeExistingImage = false;
          _lastParsedReceipt = null;
        } else {
          _attachmentPaths.add(picked.path);
        }
      });
    }
  }

  Future<void> _pickPdfFile() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      allowMultiple: true,
    );
    if (picked == null || !mounted) return;
    final paths = picked.files
        .map((f) => f.path)
        .whereType<String>()
        .where((path) => path.isNotEmpty)
        .toList();
    if (paths.isNotEmpty) {
      setState(() => _attachmentPaths.addAll(paths));
    }
  }

  Future<void> _openScanEditor() async {
    final currentPath = _selectedImagePath;
    if (currentPath == null) return;

    final processedPath = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => ReceiptScanEditorPage(sourcePath: currentPath),
      ),
    );
    if (processedPath != null && processedPath != currentPath && mounted) {
      setState(() {
        _selectedImagePath = processedPath;
        _removeExistingImage = false;
        _lastParsedReceipt = null;
      });
    }
  }

  Future<void> _scanCurrentImage() async {
    final imagePath = _selectedImagePath;
    if (imagePath == null) return;
    final l10n = AppLocalizations.of(context)!;

    setState(() => _isScanning = true);
    try {
      final parsed = await ref
          .read(receiptOcrPipelineProvider)
          .scanAndParse(imagePath);

      if (!mounted) return;

      var extractedCount = 0;
      setState(() {
        _lastParsedReceipt = parsed;
        if (parsed.reconstructedText.isNotEmpty) {
          _extractedOcrText = parsed.reconstructedText;
        }
        if (parsed.storeName != null) {
          if (_storeController.text.trim().isEmpty) {
            _storeController.text = parsed.storeName!.value;
          }
          extractedCount++;
        }
        if (parsed.purchaseDate != null) {
          _purchaseDate ??= parsed.purchaseDate!.value;
          _showDateError = false;
          extractedCount++;
        }
        if (parsed.amount != null) {
          if (_amountController.text.trim().isEmpty) {
            _amountController.text = parsed.amount!.value.toStringAsFixed(2);
          }
          if (parsed.currency != null &&
              supportedCurrencies.contains(parsed.currency!.value)) {
            _currency = parsed.currency!.value;
          }
          extractedCount++;
        }
        if (parsed.warrantyMonths != null) {
          _warrantyMonths = parsed.warrantyMonths!.value.clamp(1, 60);
          extractedCount++;
        }
        if (parsed.serialNumber != null) {
          if (_serialController.text.trim().isEmpty) {
            _serialController.text = parsed.serialNumber!.value;
          }
          extractedCount++;
        }
      });

      final message = extractedCount > 0
          ? l10n.ocrFieldsPrefilled(
              extractedCount,
              parsed.parseDuration.inMilliseconds,
            )
          : l10n.ocrNoFieldsFound;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.ocrScanFailed(error.toString()))),
        );
      }
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    final isFormValid = _formKey.currentState?.validate() ?? false;
    if (_purchaseDate == null) {
      setState(() => _showDateError = true);
    }
    if (!isFormValid || _purchaseDate == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.completeRequiredFields)));
      return;
    }

    setState(() => _isSaving = true);
    try {
      final receiptId = _existingReceipt?.id ?? const Uuid().v4();
      final store = _storeController.text.trim();
      final serial = _serialController.text.trim();
      final notes = _notesController.text.trim();
      final amountText = _amountController.text.trim();
      final amount = amountText.isEmpty ? null : _parseAmount(amountText);

      final draft = Receipt(
        id: receiptId,
        title: _titleController.text.trim(),
        purchaseDate: _purchaseDate!,
        warrantyMonths: _warrantyMonths,
        imagePath: _existingReceipt?.imagePath,
        attachmentPaths: _existingReceipt?.attachmentPaths ?? const [],
        notes: notes.isEmpty ? null : notes,
        storeName: store.isEmpty ? null : store,
        category: _category,
        amount: amount,
        currency: _currency,
        serialNumber: serial.isEmpty ? null : serial,
        extractedOcrText: _extractedOcrText,
        createdAt: _existingReceipt?.createdAt,
      );

      final leadDays = ref.read(activeReminderLeadDaysProvider);
      await ref
          .read(receiptActionsProvider)
          .saveReceipt(
            receipt: draft,
            previousReceipt: _existingReceipt,
            pendingImageSourcePath: _selectedImagePath,
            removeExistingImage: _removeExistingImage,
            pendingAttachmentPaths: List<String>.from(_attachmentPaths),
            reminderLeadDays: leadDays,
          );

      if (mounted) context.pop();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.failedToSaveReceipt(error.toString()))),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

class _OcrSummaryCard extends StatelessWidget {
  const _OcrSummaryCard({required this.parsed, required this.localeName});

  final ParsedReceipt parsed;
  final String localeName;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final chips = <Widget>[
      if (parsed.storeName != null)
        _ConfidenceChip(
          label: parsed.storeName!.value,
          confidence: parsed.storeName!.confidence,
        ),
      if (parsed.purchaseDate != null)
        _ConfidenceChip(
          label: AppFormatters.formatDate(
            parsed.purchaseDate!.value,
            localeName,
          ),
          confidence: parsed.purchaseDate!.confidence,
        ),
      if (parsed.amount != null)
        _ConfidenceChip(
          label:
              '${parsed.amount!.value.toStringAsFixed(2)} ${parsed.currency?.value ?? 'TRY'}',
          confidence: parsed.amount!.confidence,
        ),
      if (parsed.warrantyMonths != null)
        _ConfidenceChip(
          label: l10n.warrantyMonthsValue(parsed.warrantyMonths!.value),
          confidence: parsed.warrantyMonths!.confidence,
        ),
      if (parsed.serialNumber != null)
        _ConfidenceChip(
          label: parsed.serialNumber!.value,
          confidence: parsed.serialNumber!.confidence,
        ),
    ];

    return Card(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.document_scanner_outlined, size: 18),
                const SizedBox(width: 6),
                Text(
                  l10n.ocrResultsTitle,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ],
            ),
            if (chips.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: chips),
            ],
            if (parsed.reconstructedText.isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(
                  l10n.ocrRawTextLabel,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SelectableText(
                      parsed.reconstructedText,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(fontFamily: 'monospace'),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _ConfidenceChip extends StatelessWidget {
  const _ConfidenceChip({required this.label, required this.confidence});

  final String label;
  final double confidence;

  @override
  Widget build(BuildContext context) {
    final pct = (confidence * 100).round();
    return Chip(
      visualDensity: VisualDensity.compact,
      label: Text('$label · $pct%'),
    );
  }
}
