// Сутності хмарного профілю, налаштувань, нагадувань і фотографій.
enum ReminderType { expiring, expired, lowStock }

class ReminderSettings {
  const ReminderSettings({this.expiration = true, this.lowStock = true});
  final bool expiration;
  final bool lowStock;
}

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.name,
    required this.email,
    this.photoUrl,
    this.photoStoragePath,
    this.createdAt,
    this.updatedAt,
    this.settings = const ReminderSettings(),
  });
  final String uid;
  final String name;
  final String email;
  final String? photoUrl;
  final String? photoStoragePath;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final ReminderSettings settings;
}

class Reminder {
  const Reminder({
    required this.stockItemId,
    required this.type,
    required this.scheduledAt,
    this.status = 'active',
    this.createdAt,
    this.updatedAt,
  });
  final String stockItemId;
  final ReminderType type;
  final DateTime scheduledAt;
  final String status;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  String get id => '${stockItemId}_${type.name}';
}

class MediaFile {
  const MediaFile({
    required this.id,
    required this.fileName,
    required this.contentType,
    required this.size,
    required this.downloadUrl,
    required this.storagePath,
    required this.entityType,
    required this.entityId,
    this.uploadedAt,
    this.pendingDelete = false,
  });
  final String id;
  final String fileName;
  final String contentType;
  final int size;
  final String downloadUrl;
  final String storagePath;
  final String entityType;
  final String entityId;
  final DateTime? uploadedAt;
  final bool pendingDelete;
}
