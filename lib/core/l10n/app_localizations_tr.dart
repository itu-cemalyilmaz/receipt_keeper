// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get appTitle => 'Receipt Keeper';

  @override
  String get myReceipts => 'Faturalarım';

  @override
  String get addReceipt => 'Fatura Ekle';

  @override
  String get newReceipt => 'Yeni Fatura';

  @override
  String get editReceipt => 'Faturayı Düzenle';

  @override
  String get receiptDetail => 'Fatura Detayı';

  @override
  String get settings => 'Ayarlar';

  @override
  String get searchHint => 'Ürün, mağaza, seri no veya not ara...';

  @override
  String get noReceiptsYet =>
      'Henüz kayıt yok. İlk faturanızı eklemek için + düğmesine dokunun.';

  @override
  String get noMatchingReceipts =>
      'Arama veya filtrelere uyan fatura bulunamadı.';

  @override
  String get clearFilters => 'Filtreleri temizle';

  @override
  String get filterAll => 'Tümü';

  @override
  String get filterActive => 'Aktif';

  @override
  String get filterExpiringSoon => 'Yaklaşan ≤30g';

  @override
  String get filterExpired => 'Süresi Dolan';

  @override
  String get allCategories => 'Tüm kategoriler';

  @override
  String get sortExpiryAsc => 'Bitiş tarihi (en yakın)';

  @override
  String get sortPurchaseDesc => 'Satın alma (en yeni)';

  @override
  String get sortAmountDesc => 'Tutar (en yüksek)';

  @override
  String get sortTitleAsc => 'Ad (A–Z)';

  @override
  String get summaryActive => 'Aktif';

  @override
  String get summaryExpiring => 'Yaklaşan';

  @override
  String get summaryExpired => 'Biten';

  @override
  String get summaryProtected => 'Garantili tutar';

  @override
  String get statusExpired => 'SÜRE DOLDU';

  @override
  String get statusWarrantyExpired => 'GARANTİ SÜRESİ DOLDU';

  @override
  String get statusExpiresToday => 'BUGÜN';

  @override
  String get statusExpiresTodayLong => 'BUGÜN SONA ERİYOR';

  @override
  String statusDaysRemaining(int days) {
    return 'D-$days';
  }

  @override
  String statusExpiringSoonBadge(int days) {
    return 'D-$days (YAKLAŞIYOR)';
  }

  @override
  String get purchasedLabel => 'Satın alma';

  @override
  String get productNameLabel => 'Ürün adı';

  @override
  String get productNameRequired => 'Ürün adı zorunludur';

  @override
  String get storeNameLabel => 'Mağaza / Satıcı (isteğe bağlı)';

  @override
  String get categoryLabel => 'Kategori';

  @override
  String get purchaseDateLabel => 'Satın alma tarihi';

  @override
  String get selectPurchaseDate => 'Satın alma tarihi seç';

  @override
  String get purchaseDateRequired => 'Lütfen satın alma tarihi seçin';

  @override
  String get warrantyPeriodLabel => 'Garanti süresi';

  @override
  String warrantyMonthsValue(int months) {
    return '$months ay';
  }

  @override
  String get expiryDateLabel => 'Bitiş tarihi';

  @override
  String get amountLabel => 'Tutar (isteğe bağlı)';

  @override
  String get invalidAmountError => 'Geçerli ve negatif olmayan bir sayı girin';

  @override
  String get currencyLabel => 'Para birimi';

  @override
  String get serialNumberLabel => 'Seri / Fatura No (isteğe bağlı)';

  @override
  String get notesLabel => 'Notlar (isteğe bağlı)';

  @override
  String get attachPhoto => 'Fatura fotoğrafı ekle';

  @override
  String get changePhoto => 'Fotoğrafı değiştir';

  @override
  String get removePhoto => 'Fotoğrafı kaldır';

  @override
  String get takePhoto => 'Kamerayla fotoğraf çek';

  @override
  String get chooseFromGallery => 'Galeriden seç';

  @override
  String get saveReceipt => 'Faturayı Kaydet';

  @override
  String get updateReceipt => 'Faturayı Güncelle';

  @override
  String get completeRequiredFields => 'Lütfen tüm zorunlu alanları doldurun.';

  @override
  String get receiptNotFound => 'Kayıt bulunamadı.';

  @override
  String get receiptImageUnavailable => 'Fatura fotoğrafı görüntülenemiyor';

  @override
  String get tapToZoom => 'Yakınlaştırmak için görsele dokunun';

  @override
  String get deleteReceiptTitle => 'Fatura silinsin mi?';

  @override
  String deleteReceiptMessage(String title) {
    return '\"$title\" kaydı, fotoğrafı ve planlanan bildirimleri kalıcı olarak silinecek.';
  }

  @override
  String get cancel => 'Vazgeç';

  @override
  String get delete => 'Sil';

  @override
  String get edit => 'Düzenle';

  @override
  String get receiptDeleted => 'Fatura silindi.';

  @override
  String get categoryElectronics => 'Elektronik';

  @override
  String get categoryAppliances => 'Beyaz Eşya';

  @override
  String get categoryFurniture => 'Mobilya';

  @override
  String get categoryClothing => 'Giyim';

  @override
  String get categoryAutomotive => 'Otomotiv';

  @override
  String get categoryOther => 'Diğer';

  @override
  String get appearanceSection => 'Görünüm';

  @override
  String get themeSystem => 'Sistem';

  @override
  String get themeLight => 'Açık';

  @override
  String get themeDark => 'Koyu';

  @override
  String get languageSection => 'Dil';

  @override
  String get languageSystem => 'Sistem varsayılanı';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageTurkish => 'Türkçe';

  @override
  String get remindersSection => 'Garanti Hatırlatmaları';

  @override
  String get remindersSubtitle =>
      'Garanti bitiminden kaç gün önce bildirim almak istediğinizi seçin.';

  @override
  String daysBefore(int days) {
    return '$days gün önce';
  }

  @override
  String failedToLoadReceipts(String error) {
    return 'Faturalar yüklenemedi: $error';
  }

  @override
  String failedToSaveReceipt(String error) {
    return 'Fatura kaydedilemedi: $error';
  }

  @override
  String get scanReceiptOcr => 'Faturayı Tara (Cihaz İçi OCR)';

  @override
  String get scanningReceipt => 'Fatura taranıyor...';

  @override
  String get ocrResultsTitle => 'Cihaz İçi OCR Çıkarımı';

  @override
  String get ocrNoFieldsFound =>
      'Yapılandırılmış alan tespit edilemedi. Ham metin arama için kaydedildi.';

  @override
  String ocrScanFailed(String error) {
    return 'OCR taraması başarısız oldu: $error';
  }

  @override
  String get ocrRawTextLabel => 'Çıkarılan fatura metni';

  @override
  String ocrFieldsPrefilled(int count, int ms) {
    return 'Cihaz içinde $count alan çıkarıldı ($ms ms).';
  }

  @override
  String get dataBackupSection => 'Yedekleme ve Veri Bütünlüğü';

  @override
  String get exportBackup => 'Doğrulanmış yedek dışa aktar (.zip)';

  @override
  String get exportBackupSubtitle =>
      'Tüm fatura ve fotoğrafları SHA-256 özetleriyle dışa aktarır.';

  @override
  String get restoreBackup => 'Yedekten geri yükle (.zip)';

  @override
  String get restoreBackupSubtitle =>
      'İçe aktarmadan önce SHA-256 dosya bütünlüğünü doğrular.';

  @override
  String get cleanupOrphanPhotos => 'Kullanılmayan fotoğrafları temizle';

  @override
  String cleanupOrphanPhotosResult(int count) {
    return '$count adet kullanılmayan fotoğraf temizlendi.';
  }

  @override
  String get backupConflictTitle => 'Çakışma politikası';

  @override
  String get backupConflictSkip => 'Mevcut kayıtları koru (atla)';

  @override
  String get backupConflictOverwrite => 'Mevcut kayıtların üzerine yaz';

  @override
  String backupImportSuccess(int imported, int overwritten, int skipped) {
    return '$imported yeni eklendi, $overwritten güncellendi, $skipped atlandı.';
  }

  @override
  String backupOperationFailed(String error) {
    return 'Yedekleme işlemi başarısız: $error';
  }

  @override
  String get share => 'Paylaş';

  @override
  String get splashTagline => 'Çevrimdışı fatura kasası ve garanti takibi';

  @override
  String get splashPrivacyBadge => '%100 Cihaz İçi · Bulutsuz';

  @override
  String get attachmentsLabel => 'Belgeler ve ekler';

  @override
  String get attachPdfInvoice => 'e-Arşiv PDF ekle';

  @override
  String get addExtraPhoto => 'Ek fotoğraf ekle';

  @override
  String get pdfDocumentLabel => 'PDF Belgesi';

  @override
  String get removeAttachment => 'Eki kaldır';

  @override
  String get enhanceReceiptPhoto => 'Kırp / Döndür / Netleştir';

  @override
  String get scanEditorTitle => 'Fiş Taramasını Hazırla';

  @override
  String get rotateLeft => 'Sola döndür';

  @override
  String get rotateRight => 'Sağa döndür';

  @override
  String get enhanceContrast => 'Yüksek kontrast tarama';

  @override
  String get cropMargins => 'Kenarları kırp';

  @override
  String get applyEdits => 'Uygula';

  @override
  String get processingImage => 'Görsel işleniyor...';

  @override
  String get shareAsPdf => 'PDF garanti belgesi paylaş';

  @override
  String get shareSummaryAndPhoto => 'Özet ve fotoğraf paylaş';

  @override
  String get exportBackupModeTitle => 'Yedekleme biçimini seçin';

  @override
  String get exportStandardZip => 'Standart doğrulanmış (.zip)';

  @override
  String get exportEncryptedZip => 'Parola ile şifreli (AES-256)';

  @override
  String get backupPasswordTitle => 'Yedek parolası belirle';

  @override
  String get backupPasswordHint => 'Parola (en az 6 karakter)';

  @override
  String get backupPasswordConfirmHint => 'Parolayı doğrula';

  @override
  String get backupPasswordMismatch => 'Parolalar eşleşmiyor';

  @override
  String get backupPasswordMinLength => 'En az 6 karakter girin';

  @override
  String get enterBackupPasswordTitle => 'Yedek parolasını girin';

  @override
  String get continueAction => 'Devam Et';
}
