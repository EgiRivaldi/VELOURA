class NotificationModel {
  final String idNotification;
  final String idUser;
  final String title;
  final String message;
  final bool isRead;
  final DateTime createdAt;
  final String? relatedOrderId;
  final String? type; // 'order_created', 'payment_pending', 'payment_verified', 'payment_rejected', 'order_ready', 'order_completed', 'order_cancelled', 'order_expired'

  const NotificationModel({
    required this.idNotification,
    required this.idUser,
    required this.title,
    required this.message,
    this.isRead = false,
    required this.createdAt,
    this.relatedOrderId,
    this.type,
  });

  NotificationModel copyWith({
    String? idNotification,
    String? idUser,
    String? title,
    String? message,
    bool? isRead,
    DateTime? createdAt,
    String? relatedOrderId,
    String? type,
  }) {
    return NotificationModel(
      idNotification: idNotification ?? this.idNotification,
      idUser: idUser ?? this.idUser,
      title: title ?? this.title,
      message: message ?? this.message,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
      relatedOrderId: relatedOrderId ?? this.relatedOrderId,
      type: type ?? this.type,
    );
  }

  String get timeAgo {
    final diff = DateTime.now().difference(createdAt);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} menit yang lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam yang lalu';
    if (diff.inDays < 7) return '${diff.inDays} hari yang lalu';
    return '${createdAt.day}/${createdAt.month}/${createdAt.year}';
  }

  Map<String, dynamic> toMap() {
    return {
      'id_notification': idNotification,
      'id_user': idUser,
      'title': title,
      'message': message,
      'is_read': isRead ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
    };
  }

  Map<String, dynamic> toDemoMap() {
    return {
      ...toMap(),
      'related_order_id': relatedOrderId,
      'type': type,
    };
  }

  factory NotificationModel.fromMap(Map<String, dynamic> map) {
    return NotificationModel(
      idNotification: map['id_notification']?.toString() ?? '',
      idUser: map['id_user']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      message: map['message']?.toString() ?? '',
      isRead: map['is_read'] == 1 || map['is_read'] == true,
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      relatedOrderId: map['related_order_id']?.toString(),
      type: map['type']?.toString(),
    );
  }
}

