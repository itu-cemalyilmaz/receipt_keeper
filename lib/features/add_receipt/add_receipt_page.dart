import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../../data/models/receipt.dart';
import '../../data/repositories/providers.dart';
import '../../services/notification_service.dart';

class AddReceiptPage extends ConsumerStatefulWidget {
  const AddReceiptPage({super.key});
  @override
  ConsumerState<AddReceiptPage> createState() => _AddReceiptPageState();
}

class _AddReceiptPageState extends ConsumerState<AddReceiptPage> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  DateTime? _purchaseDate;
  int _months = 24;
  File? _image;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Yeni Fatura')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                controller: _titleCtrl,
                decoration: const InputDecoration(labelText: 'Ürün adı'),
                validator: (v) => v == null || v.isEmpty ? 'Zorunlu' : null,
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_purchaseDate == null
                    ? 'Satın alma tarihi seç'
                    : 'Tarih: ${_purchaseDate!.toLocal().toString().split(' ').first}'),
                trailing: const Icon(Icons.calendar_month),
                onTap: () async {
                  final now = DateTime.now();
                  final picked = await showDatePicker(
                    context: context,
                    firstDate: DateTime(now.year - 5),
                    lastDate: now,
                    initialDate: now,
                  );
                  if (picked != null) setState(() => _purchaseDate = picked);
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Text('Garanti (ay):'),
                  Expanded(
                    child: Slider(
                      min: 1,
                      max: 60,
                      divisions: 59,
                      value: _months.toDouble(),
                      label: _months.toString(),
                      onChanged: (v) => setState(() => _months = v.toInt()),
                    ),
                  ),
                  SizedBox(width: 40, child: Text('$_months')),
                ],
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.image),
                label: Text(_image == null ? 'Fotoğraf ekle' : 'Fotoğraf seçildi'),
                onPressed: () async {
                  final picker = ImagePicker();
                  final x = await picker.pickImage(source: ImageSource.gallery);
                  if (x != null) setState(() => _image = File(x.path));
                },
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _save,
                child: const Text('Kaydet'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _purchaseDate == null) return;

    final r = Receipt()
      ..id = const Uuid().v4()
      ..title = _titleCtrl.text.trim()
      ..purchaseDate = _purchaseDate!
      ..warrantyMonths = _months
      ..imagePath = _image?.path;

    await ref.read(receiptRepoProvider).add(r);
    await NotificationService().scheduleExpiry(r);
    if (mounted) context.pop();
  }
}
