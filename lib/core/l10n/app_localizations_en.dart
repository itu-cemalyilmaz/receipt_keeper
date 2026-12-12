// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Receipt Keeper';

  @override
  String get myReceipts => 'My Receipts';

  @override
  String get addReceipt => 'Add Receipt';

  @override
  String get newReceipt => 'New Receipt';

  @override
  String get editReceipt => 'Edit Receipt';

  @override
  String get receiptDetail => 'Receipt Details';

  @override
  String get settings => 'Settings';

  @override
  String get searchHint => 'Search product, store, serial, notes...';

  @override
  String get noReceiptsYet =>
      'No receipts yet. Tap + to add your first receipt.';

  @override
  String get noMatchingReceipts => 'No receipts match your search or filters.';

  @override
  String get clearFilters => 'Clear filters';

  @override
  String get filterAll => 'All';

  @override
  String get filterActive => 'Active';

  @override
  String get filterExpiringSoon => 'Expiring ≤30d';

  @override
  String get filterExpired => 'Expired';

  @override
  String get allCategories => 'All categories';

  @override
  String get sortExpiryAsc => 'Expiry date (nearest)';

  @override
  String get sortPurchaseDesc => 'Purchase date (newest)';

  @override
  String get sortAmountDesc => 'Amount (highest)';

  @override
  String get sortTitleAsc => 'Name (A–Z)';

  @override
  String get summaryActive => 'Active';

  @override
  String get summaryExpiring => 'Expiring';

  @override
  String get summaryExpired => 'Expired';

  @override
  String get summaryProtected => 'Protected value';

  @override
  String get statusExpired => 'EXPIRED';

  @override
  String get statusWarrantyExpired => 'WARRANTY EXPIRED';

  @override
  String get statusExpiresToday => 'TODAY';

  @override
  String get statusExpiresTodayLong => 'EXPIRES TODAY';

  @override
  String statusDaysRemaining(int days) {
    return 'D-$days';
  }

  @override
  String statusExpiringSoonBadge(int days) {
    return 'D-$days (EXPIRING SOON)';
  }

  @override
  String get purchasedLabel => 'Purchased';

  @override
  String get productNameLabel => 'Product name';

  @override
  String get productNameRequired => 'Product name is required';

  @override
  String get storeNameLabel => 'Store / Merchant (optional)';

  @override
  String get categoryLabel => 'Category';

  @override
  String get purchaseDateLabel => 'Purchase date';

  @override
  String get selectPurchaseDate => 'Select purchase date';

  @override
  String get purchaseDateRequired => 'Please select a purchase date';

  @override
  String get warrantyPeriodLabel => 'Warranty period';

  @override
  String warrantyMonthsValue(int months) {
    return '$months months';
  }

  @override
  String get expiryDateLabel => 'Expiry date';

  @override
  String get amountLabel => 'Amount (optional)';

  @override
  String get invalidAmountError => 'Enter a valid non-negative number';

  @override
  String get currencyLabel => 'Currency';

  @override
  String get serialNumberLabel => 'Serial / Invoice No. (optional)';

  @override
  String get notesLabel => 'Notes (optional)';

  @override
  String get attachPhoto => 'Attach receipt photo';

  @override
  String get changePhoto => 'Change receipt photo';

  @override
  String get removePhoto => 'Remove photo';

  @override
  String get takePhoto => 'Take photo with camera';

  @override
  String get chooseFromGallery => 'Choose from gallery';

  @override
  String get saveReceipt => 'Save Receipt';

  @override
  String get updateReceipt => 'Update Receipt';

  @override
  String get completeRequiredFields => 'Please complete all required fields.';

  @override
  String get receiptNotFound => 'Receipt not found.';

  @override
  String get receiptImageUnavailable => 'Receipt image unavailable';

  @override
  String get tapToZoom => 'Tap image to zoom';

  @override
  String get deleteReceiptTitle => 'Delete receipt?';

  @override
  String deleteReceiptMessage(String title) {
    return 'This permanently removes \"$title\", its stored photo, and scheduled reminders.';
  }

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get edit => 'Edit';

  @override
  String get receiptDeleted => 'Receipt deleted.';

  @override
  String get categoryElectronics => 'Electronics';

  @override
  String get categoryAppliances => 'Appliances';

  @override
  String get categoryFurniture => 'Furniture';

  @override
  String get categoryClothing => 'Clothing';

  @override
  String get categoryAutomotive => 'Automotive';

  @override
  String get categoryOther => 'Other';

  @override
  String get appearanceSection => 'Appearance';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get languageSection => 'Language';

  @override
  String get languageSystem => 'System default';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageTurkish => 'Türkçe';

  @override
  String get remindersSection => 'Warranty Reminders';

  @override
  String get remindersSubtitle =>
      'Choose how many days before expiry to notify you.';

  @override
  String daysBefore(int days) {
    return '${days}d before';
  }

  @override
  String failedToLoadReceipts(String error) {
    return 'Failed to load receipts: $error';
  }

  @override
  String failedToSaveReceipt(String error) {
    return 'Failed to save receipt: $error';
  }

  @override
  String get scanReceiptOcr => 'Scan Receipt (On-Device OCR)';

  @override
  String get scanningReceipt => 'Scanning receipt...';

  @override
  String get ocrResultsTitle => 'On-Device OCR Extraction';

  @override
  String get ocrNoFieldsFound =>
      'No structured fields detected. Raw text was saved for search.';

  @override
  String ocrScanFailed(String error) {
    return 'OCR scan failed: $error';
  }

  @override
  String get ocrRawTextLabel => 'Extracted receipt text';

  @override
  String ocrFieldsPrefilled(int count, int ms) {
    return 'Extracted $count fields on-device ($ms ms).';
  }

  @override
  String get dataBackupSection => 'Backup & Data Integrity';

  @override
  String get exportBackup => 'Export verified backup (.zip)';

  @override
  String get exportBackupSubtitle =>
      'Exports all receipts & photos with SHA-256 checksums.';

  @override
  String get restoreBackup => 'Restore from backup (.zip)';

  @override
  String get restoreBackupSubtitle =>
      'Verifies SHA-256 checksums before importing records.';

  @override
  String get cleanupOrphanPhotos => 'Clean up unused photos';

  @override
  String cleanupOrphanPhotosResult(int count) {
    return 'Removed $count unused photo file(s).';
  }

  @override
  String get backupConflictTitle => 'Restore conflict policy';

  @override
  String get backupConflictSkip => 'Skip existing receipts';

  @override
  String get backupConflictOverwrite => 'Overwrite existing receipts';

  @override
  String backupImportSuccess(int imported, int overwritten, int skipped) {
    return 'Restored $imported new, $overwritten updated, $skipped skipped.';
  }

  @override
  String backupOperationFailed(String error) {
    return 'Backup operation failed: $error';
  }

  @override
  String get share => 'Share';

  @override
  String get splashTagline => 'Offline receipt vault & warranty guard';

  @override
  String get splashPrivacyBadge => '100% On-Device · Zero Cloud';

  @override
  String get attachmentsLabel => 'Documents & attachments';

  @override
  String get attachPdfInvoice => 'Attach e-Archive PDF';

  @override
  String get addExtraPhoto => 'Add extra photo';

  @override
  String get pdfDocumentLabel => 'PDF Document';

  @override
  String get removeAttachment => 'Remove attachment';

  @override
  String get enhanceReceiptPhoto => 'Crop / Rotate / Enhance';

  @override
  String get scanEditorTitle => 'Prepare Receipt Scan';

  @override
  String get rotateLeft => 'Rotate left';

  @override
  String get rotateRight => 'Rotate right';

  @override
  String get enhanceContrast => 'High-contrast scan';

  @override
  String get cropMargins => 'Auto-trim margins';

  @override
  String get applyEdits => 'Apply';

  @override
  String get processingImage => 'Processing image...';

  @override
  String get shareAsPdf => 'Share warranty PDF';

  @override
  String get shareSummaryAndPhoto => 'Share summary & photo';

  @override
  String get exportBackupModeTitle => 'Choose backup format';

  @override
  String get exportStandardZip => 'Standard verified (.zip)';

  @override
  String get exportEncryptedZip => 'Password-encrypted (AES-256)';

  @override
  String get backupPasswordTitle => 'Set backup password';

  @override
  String get backupPasswordHint => 'Password (min 6 characters)';

  @override
  String get backupPasswordConfirmHint => 'Confirm password';

  @override
  String get backupPasswordMismatch => 'Passwords do not match';

  @override
  String get backupPasswordMinLength => 'Use at least 6 characters';

  @override
  String get enterBackupPasswordTitle => 'Enter backup password';

  @override
  String get continueAction => 'Continue';
}
