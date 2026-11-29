import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../application/providers/core_providers.dart';
import '../../domain/entities/receipt.dart';
import '../widgets/receipt_image_view.dart';

class AddReceiptPage extends ConsumerStatefulWidget {
  const AddReceiptPage({super.key});

  @override
  ConsumerState<AddReceiptPage> createState() => _AddReceiptPageState();
}

class _AddReceiptPageState extends ConsumerState<AddReceiptPage> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _notesController = TextEditingController();

  DateTime? _purchaseDate;
  bool _showDateError = false;
  int _warrantyMonths = 24;
  String? _selectedImagePath;
  bool _isSaving = false;

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('New Receipt')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Product name',
                  border: OutlineInputBorder(),
                ),
                textInputAction: TextInputAction.next,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Product name is required'
                    : null,
              ),
              const SizedBox(height: 16),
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
                      ? 'Select purchase date'
                      : 'Purchase date: ${DateFormat.yMMMd().format(_purchaseDate!)}',
                ),
                subtitle: _showDateError
                    ? Text(
                        'Please select a purchase date',
                        style: TextStyle(color: colorScheme.error),
                      )
                    : null,
                trailing: const Icon(Icons.calendar_month),
                onTap: _pickPurchaseDate,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Text('Warranty (months):'),
                  Expanded(
                    child: Slider(
                      min: 1,
                      max: 60,
                      divisions: 59,
                      value: _warrantyMonths.toDouble(),
                      label: '$_warrantyMonths',
                      onChanged: (value) =>
                          setState(() => _warrantyMonths = value.toInt()),
                    ),
                  ),
                  SizedBox(
                    width: 40,
                    child: Text('$_warrantyMonths', textAlign: TextAlign.end),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesController,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 16),
              if (_selectedImagePath != null) ...[
                ReceiptImageView(imagePath: _selectedImagePath!, height: 180),
                const SizedBox(height: 8),
              ],
              OutlinedButton.icon(
                icon: const Icon(Icons.image_outlined),
                label: Text(
                  _selectedImagePath == null
                      ? 'Attach receipt photo'
                      : 'Change receipt photo',
                ),
                onPressed: _isSaving ? null : _pickImage,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _isSaving ? null : _save,
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save Receipt'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickPurchaseDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year - 10),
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

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked != null) {
      setState(() => _selectedImagePath = picked.path);
    }
  }

  Future<void> _save() async {
    final isFormValid = _formKey.currentState?.validate() ?? false;
    if (_purchaseDate == null) {
      setState(() => _showDateError = true);
    }
    if (!isFormValid || _purchaseDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please complete all required fields.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final receiptId = const Uuid().v4();
      String? storedImagePath;
      if (_selectedImagePath != null) {
        storedImagePath = await ref
            .read(imageStorageProvider)
            .persistImage(
              sourcePath: _selectedImagePath!,
              receiptId: receiptId,
            );
      }

      final notesText = _notesController.text.trim();
      final receipt = Receipt(
        id: receiptId,
        title: _titleController.text.trim(),
        purchaseDate: _purchaseDate!,
        warrantyMonths: _warrantyMonths,
        imagePath: storedImagePath,
        notes: notesText.isEmpty ? null : notesText,
      );

      await ref.read(receiptRepositoryProvider).save(receipt);

      try {
        await ref
            .read(notificationSchedulerProvider)
            .scheduleExpiryReminders(receipt);
      } catch (_) {
        // Persistence succeeds even if OS notification scheduling is unavailable.
      }

      if (mounted) context.pop();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save receipt: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
