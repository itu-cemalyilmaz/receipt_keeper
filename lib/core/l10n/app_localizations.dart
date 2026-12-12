import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('tr'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Receipt Keeper'**
  String get appTitle;

  /// No description provided for @myReceipts.
  ///
  /// In en, this message translates to:
  /// **'My Receipts'**
  String get myReceipts;

  /// No description provided for @addReceipt.
  ///
  /// In en, this message translates to:
  /// **'Add Receipt'**
  String get addReceipt;

  /// No description provided for @newReceipt.
  ///
  /// In en, this message translates to:
  /// **'New Receipt'**
  String get newReceipt;

  /// No description provided for @editReceipt.
  ///
  /// In en, this message translates to:
  /// **'Edit Receipt'**
  String get editReceipt;

  /// No description provided for @receiptDetail.
  ///
  /// In en, this message translates to:
  /// **'Receipt Details'**
  String get receiptDetail;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search product, store, serial, notes...'**
  String get searchHint;

  /// No description provided for @noReceiptsYet.
  ///
  /// In en, this message translates to:
  /// **'No receipts yet. Tap + to add your first receipt.'**
  String get noReceiptsYet;

  /// No description provided for @noMatchingReceipts.
  ///
  /// In en, this message translates to:
  /// **'No receipts match your search or filters.'**
  String get noMatchingReceipts;

  /// No description provided for @clearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearFilters;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @filterActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get filterActive;

  /// No description provided for @filterExpiringSoon.
  ///
  /// In en, this message translates to:
  /// **'Expiring ≤30d'**
  String get filterExpiringSoon;

  /// No description provided for @filterExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get filterExpired;

  /// No description provided for @allCategories.
  ///
  /// In en, this message translates to:
  /// **'All categories'**
  String get allCategories;

  /// No description provided for @sortExpiryAsc.
  ///
  /// In en, this message translates to:
  /// **'Expiry date (nearest)'**
  String get sortExpiryAsc;

  /// No description provided for @sortPurchaseDesc.
  ///
  /// In en, this message translates to:
  /// **'Purchase date (newest)'**
  String get sortPurchaseDesc;

  /// No description provided for @sortAmountDesc.
  ///
  /// In en, this message translates to:
  /// **'Amount (highest)'**
  String get sortAmountDesc;

  /// No description provided for @sortTitleAsc.
  ///
  /// In en, this message translates to:
  /// **'Name (A–Z)'**
  String get sortTitleAsc;

  /// No description provided for @summaryActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get summaryActive;

  /// No description provided for @summaryExpiring.
  ///
  /// In en, this message translates to:
  /// **'Expiring'**
  String get summaryExpiring;

  /// No description provided for @summaryExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get summaryExpired;

  /// No description provided for @summaryProtected.
  ///
  /// In en, this message translates to:
  /// **'Protected value'**
  String get summaryProtected;

  /// No description provided for @statusExpired.
  ///
  /// In en, this message translates to:
  /// **'EXPIRED'**
  String get statusExpired;

  /// No description provided for @statusWarrantyExpired.
  ///
  /// In en, this message translates to:
  /// **'WARRANTY EXPIRED'**
  String get statusWarrantyExpired;

  /// No description provided for @statusExpiresToday.
  ///
  /// In en, this message translates to:
  /// **'TODAY'**
  String get statusExpiresToday;

  /// No description provided for @statusExpiresTodayLong.
  ///
  /// In en, this message translates to:
  /// **'EXPIRES TODAY'**
  String get statusExpiresTodayLong;

  /// No description provided for @statusDaysRemaining.
  ///
  /// In en, this message translates to:
  /// **'D-{days}'**
  String statusDaysRemaining(int days);

  /// No description provided for @statusExpiringSoonBadge.
  ///
  /// In en, this message translates to:
  /// **'D-{days} (EXPIRING SOON)'**
  String statusExpiringSoonBadge(int days);

  /// No description provided for @purchasedLabel.
  ///
  /// In en, this message translates to:
  /// **'Purchased'**
  String get purchasedLabel;

  /// No description provided for @productNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Product name'**
  String get productNameLabel;

  /// No description provided for @productNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Product name is required'**
  String get productNameRequired;

  /// No description provided for @storeNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Store / Merchant (optional)'**
  String get storeNameLabel;

  /// No description provided for @categoryLabel.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get categoryLabel;

  /// No description provided for @purchaseDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Purchase date'**
  String get purchaseDateLabel;

  /// No description provided for @selectPurchaseDate.
  ///
  /// In en, this message translates to:
  /// **'Select purchase date'**
  String get selectPurchaseDate;

  /// No description provided for @purchaseDateRequired.
  ///
  /// In en, this message translates to:
  /// **'Please select a purchase date'**
  String get purchaseDateRequired;

  /// No description provided for @warrantyPeriodLabel.
  ///
  /// In en, this message translates to:
  /// **'Warranty period'**
  String get warrantyPeriodLabel;

  /// No description provided for @warrantyMonthsValue.
  ///
  /// In en, this message translates to:
  /// **'{months} months'**
  String warrantyMonthsValue(int months);

  /// No description provided for @expiryDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Expiry date'**
  String get expiryDateLabel;

  /// No description provided for @amountLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount (optional)'**
  String get amountLabel;

  /// No description provided for @invalidAmountError.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid non-negative number'**
  String get invalidAmountError;

  /// No description provided for @currencyLabel.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get currencyLabel;

  /// No description provided for @serialNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Serial / Invoice No. (optional)'**
  String get serialNumberLabel;

  /// No description provided for @notesLabel.
  ///
  /// In en, this message translates to:
  /// **'Notes (optional)'**
  String get notesLabel;

  /// No description provided for @attachPhoto.
  ///
  /// In en, this message translates to:
  /// **'Attach receipt photo'**
  String get attachPhoto;

  /// No description provided for @changePhoto.
  ///
  /// In en, this message translates to:
  /// **'Change receipt photo'**
  String get changePhoto;

  /// No description provided for @removePhoto.
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get removePhoto;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo with camera'**
  String get takePhoto;

  /// No description provided for @chooseFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get chooseFromGallery;

  /// No description provided for @saveReceipt.
  ///
  /// In en, this message translates to:
  /// **'Save Receipt'**
  String get saveReceipt;

  /// No description provided for @updateReceipt.
  ///
  /// In en, this message translates to:
  /// **'Update Receipt'**
  String get updateReceipt;

  /// No description provided for @completeRequiredFields.
  ///
  /// In en, this message translates to:
  /// **'Please complete all required fields.'**
  String get completeRequiredFields;

  /// No description provided for @receiptNotFound.
  ///
  /// In en, this message translates to:
  /// **'Receipt not found.'**
  String get receiptNotFound;

  /// No description provided for @receiptImageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Receipt image unavailable'**
  String get receiptImageUnavailable;

  /// No description provided for @tapToZoom.
  ///
  /// In en, this message translates to:
  /// **'Tap image to zoom'**
  String get tapToZoom;

  /// No description provided for @deleteReceiptTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete receipt?'**
  String get deleteReceiptTitle;

  /// No description provided for @deleteReceiptMessage.
  ///
  /// In en, this message translates to:
  /// **'This permanently removes \"{title}\", its stored photo, and scheduled reminders.'**
  String deleteReceiptMessage(String title);

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @receiptDeleted.
  ///
  /// In en, this message translates to:
  /// **'Receipt deleted.'**
  String get receiptDeleted;

  /// No description provided for @categoryElectronics.
  ///
  /// In en, this message translates to:
  /// **'Electronics'**
  String get categoryElectronics;

  /// No description provided for @categoryAppliances.
  ///
  /// In en, this message translates to:
  /// **'Appliances'**
  String get categoryAppliances;

  /// No description provided for @categoryFurniture.
  ///
  /// In en, this message translates to:
  /// **'Furniture'**
  String get categoryFurniture;

  /// No description provided for @categoryClothing.
  ///
  /// In en, this message translates to:
  /// **'Clothing'**
  String get categoryClothing;

  /// No description provided for @categoryAutomotive.
  ///
  /// In en, this message translates to:
  /// **'Automotive'**
  String get categoryAutomotive;

  /// No description provided for @categoryOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get categoryOther;

  /// No description provided for @appearanceSection.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearanceSection;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @languageSection.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageSection;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get languageSystem;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageTurkish.
  ///
  /// In en, this message translates to:
  /// **'Türkçe'**
  String get languageTurkish;

  /// No description provided for @remindersSection.
  ///
  /// In en, this message translates to:
  /// **'Warranty Reminders'**
  String get remindersSection;

  /// No description provided for @remindersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose how many days before expiry to notify you.'**
  String get remindersSubtitle;

  /// No description provided for @daysBefore.
  ///
  /// In en, this message translates to:
  /// **'{days}d before'**
  String daysBefore(int days);

  /// No description provided for @failedToLoadReceipts.
  ///
  /// In en, this message translates to:
  /// **'Failed to load receipts: {error}'**
  String failedToLoadReceipts(String error);

  /// No description provided for @failedToSaveReceipt.
  ///
  /// In en, this message translates to:
  /// **'Failed to save receipt: {error}'**
  String failedToSaveReceipt(String error);

  /// No description provided for @scanReceiptOcr.
  ///
  /// In en, this message translates to:
  /// **'Scan Receipt (On-Device OCR)'**
  String get scanReceiptOcr;

  /// No description provided for @scanningReceipt.
  ///
  /// In en, this message translates to:
  /// **'Scanning receipt...'**
  String get scanningReceipt;

  /// No description provided for @ocrResultsTitle.
  ///
  /// In en, this message translates to:
  /// **'On-Device OCR Extraction'**
  String get ocrResultsTitle;

  /// No description provided for @ocrNoFieldsFound.
  ///
  /// In en, this message translates to:
  /// **'No structured fields detected. Raw text was saved for search.'**
  String get ocrNoFieldsFound;

  /// No description provided for @ocrScanFailed.
  ///
  /// In en, this message translates to:
  /// **'OCR scan failed: {error}'**
  String ocrScanFailed(String error);

  /// No description provided for @ocrRawTextLabel.
  ///
  /// In en, this message translates to:
  /// **'Extracted receipt text'**
  String get ocrRawTextLabel;

  /// No description provided for @ocrFieldsPrefilled.
  ///
  /// In en, this message translates to:
  /// **'Extracted {count} fields on-device ({ms} ms).'**
  String ocrFieldsPrefilled(int count, int ms);

  /// No description provided for @dataBackupSection.
  ///
  /// In en, this message translates to:
  /// **'Backup & Data Integrity'**
  String get dataBackupSection;

  /// No description provided for @exportBackup.
  ///
  /// In en, this message translates to:
  /// **'Export verified backup (.zip)'**
  String get exportBackup;

  /// No description provided for @exportBackupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Exports all receipts & photos with SHA-256 checksums.'**
  String get exportBackupSubtitle;

  /// No description provided for @restoreBackup.
  ///
  /// In en, this message translates to:
  /// **'Restore from backup (.zip)'**
  String get restoreBackup;

  /// No description provided for @restoreBackupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Verifies SHA-256 checksums before importing records.'**
  String get restoreBackupSubtitle;

  /// No description provided for @cleanupOrphanPhotos.
  ///
  /// In en, this message translates to:
  /// **'Clean up unused photos'**
  String get cleanupOrphanPhotos;

  /// No description provided for @cleanupOrphanPhotosResult.
  ///
  /// In en, this message translates to:
  /// **'Removed {count} unused photo file(s).'**
  String cleanupOrphanPhotosResult(int count);

  /// No description provided for @backupConflictTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore conflict policy'**
  String get backupConflictTitle;

  /// No description provided for @backupConflictSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip existing receipts'**
  String get backupConflictSkip;

  /// No description provided for @backupConflictOverwrite.
  ///
  /// In en, this message translates to:
  /// **'Overwrite existing receipts'**
  String get backupConflictOverwrite;

  /// No description provided for @backupImportSuccess.
  ///
  /// In en, this message translates to:
  /// **'Restored {imported} new, {overwritten} updated, {skipped} skipped.'**
  String backupImportSuccess(int imported, int overwritten, int skipped);

  /// No description provided for @backupOperationFailed.
  ///
  /// In en, this message translates to:
  /// **'Backup operation failed: {error}'**
  String backupOperationFailed(String error);

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @splashTagline.
  ///
  /// In en, this message translates to:
  /// **'Offline receipt vault & warranty guard'**
  String get splashTagline;

  /// No description provided for @splashPrivacyBadge.
  ///
  /// In en, this message translates to:
  /// **'100% On-Device · Zero Cloud'**
  String get splashPrivacyBadge;

  /// No description provided for @attachmentsLabel.
  ///
  /// In en, this message translates to:
  /// **'Documents & attachments'**
  String get attachmentsLabel;

  /// No description provided for @attachPdfInvoice.
  ///
  /// In en, this message translates to:
  /// **'Attach e-Archive PDF'**
  String get attachPdfInvoice;

  /// No description provided for @addExtraPhoto.
  ///
  /// In en, this message translates to:
  /// **'Add extra photo'**
  String get addExtraPhoto;

  /// No description provided for @pdfDocumentLabel.
  ///
  /// In en, this message translates to:
  /// **'PDF Document'**
  String get pdfDocumentLabel;

  /// No description provided for @removeAttachment.
  ///
  /// In en, this message translates to:
  /// **'Remove attachment'**
  String get removeAttachment;

  /// No description provided for @enhanceReceiptPhoto.
  ///
  /// In en, this message translates to:
  /// **'Crop / Rotate / Enhance'**
  String get enhanceReceiptPhoto;

  /// No description provided for @scanEditorTitle.
  ///
  /// In en, this message translates to:
  /// **'Prepare Receipt Scan'**
  String get scanEditorTitle;

  /// No description provided for @rotateLeft.
  ///
  /// In en, this message translates to:
  /// **'Rotate left'**
  String get rotateLeft;

  /// No description provided for @rotateRight.
  ///
  /// In en, this message translates to:
  /// **'Rotate right'**
  String get rotateRight;

  /// No description provided for @enhanceContrast.
  ///
  /// In en, this message translates to:
  /// **'High-contrast scan'**
  String get enhanceContrast;

  /// No description provided for @cropMargins.
  ///
  /// In en, this message translates to:
  /// **'Auto-trim margins'**
  String get cropMargins;

  /// No description provided for @applyEdits.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get applyEdits;

  /// No description provided for @processingImage.
  ///
  /// In en, this message translates to:
  /// **'Processing image...'**
  String get processingImage;

  /// No description provided for @shareAsPdf.
  ///
  /// In en, this message translates to:
  /// **'Share warranty PDF'**
  String get shareAsPdf;

  /// No description provided for @shareSummaryAndPhoto.
  ///
  /// In en, this message translates to:
  /// **'Share summary & photo'**
  String get shareSummaryAndPhoto;

  /// No description provided for @exportBackupModeTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose backup format'**
  String get exportBackupModeTitle;

  /// No description provided for @exportStandardZip.
  ///
  /// In en, this message translates to:
  /// **'Standard verified (.zip)'**
  String get exportStandardZip;

  /// No description provided for @exportEncryptedZip.
  ///
  /// In en, this message translates to:
  /// **'Password-encrypted (AES-256)'**
  String get exportEncryptedZip;

  /// No description provided for @backupPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Set backup password'**
  String get backupPasswordTitle;

  /// No description provided for @backupPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Password (min 6 characters)'**
  String get backupPasswordHint;

  /// No description provided for @backupPasswordConfirmHint.
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get backupPasswordConfirmHint;

  /// No description provided for @backupPasswordMismatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get backupPasswordMismatch;

  /// No description provided for @backupPasswordMinLength.
  ///
  /// In en, this message translates to:
  /// **'Use at least 6 characters'**
  String get backupPasswordMinLength;

  /// No description provided for @enterBackupPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter backup password'**
  String get enterBackupPasswordTitle;

  /// No description provided for @continueAction.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueAction;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'tr':
      return AppLocalizationsTr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
