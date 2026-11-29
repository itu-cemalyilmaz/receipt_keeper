/// Contract for persisting, querying, and garbage-collecting receipt image
/// assets in application-managed storage.
abstract interface class ImageStorage {
  /// Copies an image from [sourcePath] (e.g., an OS image-picker temp cache)
  /// into durable app-managed storage and returns the permanent path.
  Future<String> persistImage({
    required String sourcePath,
    required String receiptId,
  });

  /// Deletes a previously managed image file if it exists.
  Future<void> deleteImage(String? storedPath);

  /// Returns whether a stored file currently exists on disk.
  Future<bool> exists(String? storedPath);

  /// Removes any files inside the managed `receipt_images/` directory that are
  /// not referenced in [activeImagePaths] and returns the number removed.
  Future<int> purgeOrphanedImages(Set<String> activeImagePaths);
}
