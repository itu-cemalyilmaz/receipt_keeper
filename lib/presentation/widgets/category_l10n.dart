import 'package:flutter/material.dart';

import '../../core/l10n/app_localizations.dart';
import '../../domain/entities/receipt_category.dart';

extension ReceiptCategoryPresentation on ReceiptCategory {
  String localizedLabel(AppLocalizations l10n) => switch (this) {
    ReceiptCategory.electronics => l10n.categoryElectronics,
    ReceiptCategory.appliances => l10n.categoryAppliances,
    ReceiptCategory.furniture => l10n.categoryFurniture,
    ReceiptCategory.clothing => l10n.categoryClothing,
    ReceiptCategory.automotive => l10n.categoryAutomotive,
    ReceiptCategory.other => l10n.categoryOther,
  };

  IconData get icon => switch (this) {
    ReceiptCategory.electronics => Icons.devices_outlined,
    ReceiptCategory.appliances => Icons.kitchen_outlined,
    ReceiptCategory.furniture => Icons.chair_outlined,
    ReceiptCategory.clothing => Icons.checkroom_outlined,
    ReceiptCategory.automotive => Icons.directions_car_outlined,
    ReceiptCategory.other => Icons.receipt_long_outlined,
  };
}
