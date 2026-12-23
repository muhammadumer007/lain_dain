import 'customer.dart';

enum EntryDirection {
  /// Shop gave item to customer — customer must return/exchange (Hum mangty hain / Lena Hai)
  given,

  /// Customer gave item to shop — shop owes/must return/exchange (Wo mangta hai / Dena Hai)
  taken,
}

enum EntryType {
  /// Wapasi — item will be returned
  returnItem,

  /// Tabdeel — item will be exchanged
  exchange,
}

extension EntryDirectionX on EntryDirection {
  String get apiValue => this == EntryDirection.given ? 'given' : 'taken';

  String get shortLabel => this == EntryDirection.given ? 'Diya' : 'Liya';

  String get badgeLabel =>
      this == EntryDirection.given ? 'Diya • Lena' : 'Liya • Dena';

  String get fullLabel => this == EntryDirection.given
      ? 'Diya (Hum Mangty Hain)'
      : 'Liya (Wo Mangta Hai)';

  static EntryDirection fromApi(String raw) {
    final value = raw.trim().toLowerCase();
    if (value == 'taken' ||
        value == 'liya' ||
        value == 'borrowed' ||
        value == 'dena' ||
        value == 'payable' ||
        value == 'in') {
      return EntryDirection.taken;
    }
    // Default unknown or seed values (like 'direction 1') to 'given' so items stay visible.
    return EntryDirection.given;
  }
}

extension EntryTypeX on EntryType {
  String get apiValue => this == EntryType.exchange ? 'exchange' : 'return';

  String get shortLabel => this == EntryType.exchange ? 'Exchange' : 'Return';

  String get urduLabel => this == EntryType.exchange ? 'Tabdeel' : 'Wapasi';

  String get fullLabel =>
      this == EntryType.exchange ? 'Exchange (Tabdeel)' : 'Return (Wapasi)';

  static EntryType fromApi(String raw) {
    final value = raw.trim().toLowerCase();
    if (value == 'exchange' || value == 'tabdeel' || value == 'replace') {
      return EntryType.exchange;
    }
    return EntryType.returnItem;
  }
}

class LedgerTransaction {
  const LedgerTransaction({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.glassModel,
    required this.description,
    required this.quantity,
    required this.direction,
    required this.type,
    required this.givenAt,
    this.deadline,
    required this.returned,
    this.returnedAt,
    required this.createdBy,
    this.rawDirection,
    this.rawType,
  });

  final String id;
  final String customerId;
  final String customerName;
  final String glassModel;
  final String description;
  final int quantity;
  final EntryDirection direction;
  final EntryType type;
  final DateTime givenAt;
  final DateTime? deadline;
  final bool returned;
  final DateTime? returnedAt;
  final String createdBy;
  final String? rawDirection;
  final String? rawType;

  bool get isOverdue {
    if (returned || deadline == null) return false;
    return DateTime.now().isAfter(deadline!);
  }

  bool isDueSoon(Duration leadWindow) {
    if (returned || deadline == null) return false;
    final now = DateTime.now();
    if (now.isAfter(deadline!)) return false;
    return deadline!.difference(now) <= leadWindow;
  }

  bool isPendingReminder(Duration leadWindow) =>
      isOverdue || isDueSoon(leadWindow);

  bool get hasSeedDirection {
    final raw = (rawDirection ?? '').trim().toLowerCase();
    return raw.isNotEmpty &&
        raw != 'given' &&
        raw != 'taken' &&
        raw != 'diya' &&
        raw != 'liya' &&
        raw != 'lena' &&
        raw != 'dena';
  }

  bool get hasSeedType {
    final raw = (rawType ?? '').trim().toLowerCase();
    return raw.isNotEmpty &&
        raw != 'return' &&
        raw != 'exchange' &&
        raw != 'wapasi' &&
        raw != 'tabdeel';
  }

  factory LedgerTransaction.fromJson(Map<String, dynamic> json) {
    final rawDir = (json['direction'] ?? '').toString();
    final rawTyp = (json['type'] ?? '').toString();
    final rawQty = json['quantity'];
    int parsedQty = 1;
    if (rawQty is int) {
      parsedQty = rawQty;
    } else if (rawQty is num) {
      parsedQty = rawQty.round();
    } else if (rawQty is String) {
      parsedQty = int.tryParse(rawQty) ?? 1;
    }

    final rawReturned = json['returned'];
    final isReturned = rawReturned == true ||
        rawReturned.toString().trim().toLowerCase() == 'true';

    return LedgerTransaction(
      id: (json['id'] ?? '').toString(),
      customerId: (json['customerId'] ?? '').toString(),
      customerName: (json['customerName'] ?? '').toString(),
      glassModel: (json['glassModel'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      quantity: parsedQty < 1 ? 1 : parsedQty,
      direction: EntryDirectionX.fromApi(rawDir),
      type: EntryTypeX.fromApi(rawTyp),
      givenAt: parseFlexDateTime(json['givenAt']) ?? DateTime.now(),
      deadline: parseFlexDateTime(json['deadline']),
      returned: isReturned,
      returnedAt: isReturned ? parseFlexDateTime(json['returnedAt']) : null,
      createdBy: (json['createdBy'] ?? '').toString(),
      rawDirection: rawDir,
      rawType: rawTyp,
    );
  }

  Map<String, dynamic> toJson({bool includeId = false}) {
    final map = <String, dynamic>{
      'customerId': customerId,
      'customerName': customerName.trim(),
      'glassModel': glassModel.trim(),
      'description': description.trim(),
      'quantity': quantity,
      'direction': direction.apiValue,
      'type': type.apiValue,
      'givenAt': toUnixSeconds(givenAt),
      'deadline': toUnixSeconds(deadline),
      'returned': returned,
      'returnedAt': returned ? toUnixSeconds(returnedAt ?? DateTime.now()) : 0,
      'createdBy': createdBy.trim().isEmpty ? 'Shop Staff' : createdBy.trim(),
    };
    if (includeId && id.isNotEmpty) {
      map['id'] = id;
    }
    return map;
  }

  LedgerTransaction copyWith({
    String? id,
    String? customerId,
    String? customerName,
    String? glassModel,
    String? description,
    int? quantity,
    EntryDirection? direction,
    EntryType? type,
    DateTime? givenAt,
    DateTime? deadline,
    bool clearDeadline = false,
    bool? returned,
    DateTime? returnedAt,
    bool clearReturnedAt = false,
    String? createdBy,
  }) {
    return LedgerTransaction(
      id: id ?? this.id,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      glassModel: glassModel ?? this.glassModel,
      description: description ?? this.description,
      quantity: quantity ?? this.quantity,
      direction: direction ?? this.direction,
      type: type ?? this.type,
      givenAt: givenAt ?? this.givenAt,
      deadline: clearDeadline ? null : (deadline ?? this.deadline),
      returned: returned ?? this.returned,
      returnedAt: clearReturnedAt ? null : (returnedAt ?? this.returnedAt),
      createdBy: createdBy ?? this.createdBy,
    );
  }
}

class CustomerBalance {
  const CustomerBalance({
    required this.givenPendingQty,
    required this.takenPendingQty,
    required this.activeCount,
    required this.returnedCount,
    required this.overdueCount,
    required this.exchangePendingCount,
  });

  /// Pieces we gave customer that are still pending (Hum mangty hain / Lena Hai)
  final int givenPendingQty;

  /// Pieces customer gave us that are still pending (Wo mangta hai / Dena Hai)
  final int takenPendingQty;

  final int activeCount;
  final int returnedCount;
  final int overdueCount;
  final int exchangePendingCount;

  /// Positive = customer owes us; Negative = we owe customer; 0 = balanced.
  int get netQty => givenPendingQty - takenPendingQty;

  bool get isSettled => activeCount == 0;

  static const empty = CustomerBalance(
    givenPendingQty: 0,
    takenPendingQty: 0,
    activeCount: 0,
    returnedCount: 0,
    overdueCount: 0,
    exchangePendingCount: 0,
  );
}
