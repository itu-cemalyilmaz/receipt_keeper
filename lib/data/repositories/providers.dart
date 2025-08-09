import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'receipt_repository.dart';

final receiptRepoProvider = Provider<ReceiptRepository>((_) => ReceiptRepository());
