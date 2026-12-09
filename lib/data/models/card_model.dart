import 'package:hive/hive.dart';

part 'card_model.g.dart';

@HiveType(typeId: 0)
class CardModel {
  static const Object _unset = Object();

  @HiveField(0)
  final int? id;

  @HiveField(1)
  final String cardNumber;

  @HiveField(2)
  final String foundAt;

  @HiveField(3)
  final bool isUsed;

  @HiveField(4)
  final String loginUrl;

  @HiveField(5)
  final String notes;

  @HiveField(6)
  final int priorityOrder;

  @HiveField(7)
  final bool? isAvailable;

  @HiveField(8)
  final String autoNotes;

  @HiveField(9)
  final String wifiName;

  @HiveField(10)
  final bool isCurrentlyConnected;

  CardModel({
    this.id,
    required this.cardNumber,
    required this.loginUrl,
    required this.foundAt,
    this.isUsed = false,
    this.notes = '',
    this.priorityOrder = 0,
    this.isAvailable,
    this.autoNotes = '',
    this.wifiName = '',
    this.isCurrentlyConnected = false,
  });

  CardModel copyWith({
    int? id,
    String? cardNumber,
    String? loginUrl,
    String? foundAt,
    bool? isUsed,
    String? notes,
    int? priorityOrder,
    Object? isAvailable = _unset,
    String? autoNotes,
    String? wifiName,
    bool? isCurrentlyConnected,
  }) {
    return CardModel(
      id: id ?? this.id,
      cardNumber: cardNumber ?? this.cardNumber,
      loginUrl: loginUrl ?? this.loginUrl,
      foundAt: foundAt ?? this.foundAt,
      isUsed: isUsed ?? this.isUsed,
      notes: notes ?? this.notes,
      priorityOrder: priorityOrder ?? this.priorityOrder,
      isAvailable: identical(isAvailable, _unset)
          ? this.isAvailable
          : isAvailable as bool?,
      autoNotes: autoNotes ?? this.autoNotes,
      wifiName: wifiName ?? this.wifiName,
      isCurrentlyConnected: isCurrentlyConnected ?? this.isCurrentlyConnected,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'card_number': cardNumber,
      'login_url': loginUrl,
      'found_at': foundAt,
      'is_used': isUsed ? 1 : 0,
      'notes': notes,
      'priority_order': priorityOrder,
      'is_available': isAvailable == null ? null : (isAvailable! ? 1 : 0),
      'auto_notes': autoNotes,
      'wifi_name': wifiName,
      'is_currently_connected': isCurrentlyConnected ? 1 : 0,
    };
  }

  factory CardModel.fromMap(Map<String, dynamic> map) {
    final rawAvailable = map['is_available'];
    bool? parsedAvailable;
    if (rawAvailable is bool) {
      parsedAvailable = rawAvailable;
    } else if (rawAvailable is num) {
      parsedAvailable = rawAvailable == 1;
    }

    return CardModel(
      id: map['id'] as int?,
      cardNumber: map['card_number'] as String? ?? '',
      loginUrl: map['login_url'] as String? ?? '',
      foundAt: map['found_at'] as String? ?? '',
      isUsed: (map['is_used'] as int? ?? 0) == 1,
      notes: map['notes'] as String? ?? '',
      priorityOrder: (map['priority_order'] as num?)?.toInt() ?? 0,
      isAvailable: parsedAvailable,
      autoNotes: map['auto_notes'] as String? ?? '',
      wifiName: map['wifi_name'] as String? ?? '',
      isCurrentlyConnected: (map['is_currently_connected'] as int? ?? 0) == 1 ||
          map['is_currently_connected'] == true,
    );
  }
}
