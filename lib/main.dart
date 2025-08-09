import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:receipt_keeper/app.dart';
import 'package:receipt_keeper/data/local/hive_init.dart';
import 'package:receipt_keeper/services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initHive();                       // Hive ve kutuyu aç
  await NotificationService().init();     // Bildirimleri başlat
  runApp(const ProviderScope(child: ReceiptKeeperApp()));
}
