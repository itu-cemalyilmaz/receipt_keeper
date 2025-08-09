import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';
import '../models/receipt.dart';

Future<void> initHive() async {
  final dir = await getApplicationDocumentsDirectory();
  await Hive.initFlutter(dir.path);

  // Model adapter'ını kaydet
  Hive.registerAdapter(ReceiptAdapter());

  // Kutuyu aç
  await Hive.openBox<Receipt>('receipts');
}
