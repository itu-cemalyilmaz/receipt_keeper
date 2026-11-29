import 'package:hive_ce_flutter/hive_flutter.dart';

import 'receipt_hive_model.dart';

const String receiptsBoxName = 'receipts';
const String appMetaBoxName = 'app_meta';
const String appSettingsBoxName = 'app_settings';
const String schemaVersionKey = 'schema_version';
const int currentSchemaVersion = 2;

/// Opened Hive boxes produced by [initHive].
class HiveBootstrapResult {
  const HiveBootstrapResult({
    required this.receiptsBox,
    required this.settingsBox,
    required this.metaBox,
  });

  final Box<ReceiptHiveModel> receiptsBox;
  final Box<dynamic> settingsBox;
  final Box<dynamic> metaBox;
}

/// Bootstraps Hive CE, registers adapters idempotently, updates schema
/// metadata, and opens application boxes.
Future<HiveBootstrapResult> initHive({String? testDirectoryPath}) async {
  if (testDirectoryPath != null) {
    Hive.init(testDirectoryPath);
  } else {
    await Hive.initFlutter();
  }

  if (!Hive.isAdapterRegistered(0)) {
    Hive.registerAdapter(ReceiptHiveModelAdapter());
  }

  final metaBox = await Hive.openBox<dynamic>(appMetaBoxName);
  final storedVersion = metaBox.get(schemaVersionKey) as int? ?? 0;
  if (storedVersion < currentSchemaVersion) {
    await metaBox.put(schemaVersionKey, currentSchemaVersion);
  }

  final settingsBox = await Hive.openBox<dynamic>(appSettingsBoxName);
  final receiptsBox = await Hive.openBox<ReceiptHiveModel>(receiptsBoxName);

  return HiveBootstrapResult(
    receiptsBox: receiptsBox,
    settingsBox: settingsBox,
    metaBox: metaBox,
  );
}
