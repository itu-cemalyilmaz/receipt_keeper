import 'package:hive_ce_flutter/hive_flutter.dart';

import 'receipt_hive_model.dart';

const String receiptsBoxName = 'receipts';
const String appMetaBoxName = 'app_meta';
const String schemaVersionKey = 'schema_version';
const int currentSchemaVersion = 1;

/// Bootstraps Hive CE, registers adapters idempotently, and opens application
/// boxes.
///
/// Pass [testDirectoryPath] in unit/repository tests to initialize Hive inside
/// an isolated temporary folder without Flutter platform channels.
Future<Box<ReceiptHiveModel>> initHive({String? testDirectoryPath}) async {
  if (testDirectoryPath != null) {
    Hive.init(testDirectoryPath);
  } else {
    await Hive.initFlutter();
  }

  if (!Hive.isAdapterRegistered(0)) {
    Hive.registerAdapter(ReceiptHiveModelAdapter());
  }

  final metaBox = await Hive.openBox<dynamic>(appMetaBoxName);
  if (!metaBox.containsKey(schemaVersionKey)) {
    await metaBox.put(schemaVersionKey, currentSchemaVersion);
  }

  return Hive.openBox<ReceiptHiveModel>(receiptsBoxName);
}
