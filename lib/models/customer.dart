DateTime? parseFlexDateTime(dynamic raw) {
  if (raw == null) return null;
  if (raw is int) {
    if (raw <= 0) return null;
    // Heuristic: seconds are < 10^12, milliseconds are >= 10^12.
    final ms = raw > 100000000000 ? raw : raw * 1000;
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }
  if (raw is double) {
    final value = raw.round();
    if (value <= 0) return null;
    final ms = value > 100000000000 ? value : value * 1000;
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }
  if (raw is String) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final asInt = int.tryParse(trimmed);
    if (asInt != null) return parseFlexDateTime(asInt);
    return DateTime.tryParse(trimmed);
  }
  return null;
}

int toUnixSeconds(DateTime? dt) {
  if (dt == null) return 0;
  return dt.millisecondsSinceEpoch ~/ 1000;
}

class Customer {
  const Customer({
    required this.id,
    required this.name,
    required this.phone,
    required this.shopName,
    required this.notes,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String phone;
  final String shopName;
  final String notes;
  final DateTime createdAt;

  String get displayName => name.trim().isNotEmpty ? name.trim() : 'Unnamed';

  String get initials {
    final parts = displayName
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return (parts.first[0] + parts[1][0]).toUpperCase();
  }

  factory Customer.fromJson(Map<String, dynamic> json) {
    return Customer(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      shopName: (json['shopName'] ?? '').toString(),
      notes: (json['notes'] ?? '').toString(),
      createdAt: parseFlexDateTime(json['createdAt']) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson({bool includeId = false}) {
    final map = <String, dynamic>{
      'name': name.trim(),
      'phone': phone.trim(),
      'shopName': shopName.trim(),
      'notes': notes.trim(),
      'createdAt': toUnixSeconds(createdAt),
    };
    if (includeId && id.isNotEmpty) {
      map['id'] = id;
    }
    return map;
  }

  Customer copyWith({
    String? id,
    String? name,
    String? phone,
    String? shopName,
    String? notes,
    DateTime? createdAt,
  }) {
    return Customer(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      shopName: shopName ?? this.shopName,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
