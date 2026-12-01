/// Catalogue models: legal categories and the services lawyers can offer.
///
/// Categories and services are configured by admins on the server and are
/// always loaded from the API (`GET /categories`, `GET /services`). The app
/// never hardcodes them.
library;

/// How a consultation takes place. Unknown values from a newer server map to
/// [unknown] so an old app keeps working.
enum ConsultationMode {
  video('VIDEO'),
  audio('AUDIO'),
  chat('CHAT'),
  inPerson('IN_PERSON'),
  unknown('');

  const ConsultationMode(this.wire);

  /// Value used by the API.
  final String wire;

  static ConsultationMode parse(Object? value) =>
      values.firstWhere((m) => m != unknown && m.wire == value, orElse: () => unknown);

  /// Display name.
  String get label => switch (this) {
    video => 'Video',
    audio => 'Audio',
    chat => 'Chat',
    inPerson => 'In person',
    unknown => 'Other',
  };
}

/// JSON converters for generated models.
ConsultationMode modeFromJson(Object? value) => ConsultationMode.parse(value);
String modeToJson(ConsultationMode mode) => mode.wire;

/// Known modes only; values from a newer server are dropped.
List<ConsultationMode> modesFromJson(Object? value) => [
  for (final m in (value as List? ?? const []))
    if (ConsultationMode.parse(m) != ConsultationMode.unknown) ConsultationMode.parse(m),
];
List<String> modesToJson(List<ConsultationMode> modes) => [for (final m in modes) m.wire];

/// An amount in the smallest currency unit (paise). Amounts are calculated
/// by the server; the app only displays them.
class Money {
  const Money({required this.amount, required this.currency});

  factory Money.fromJson(Map<String, dynamic> json) => Money(
    amount: _int(json['amount']),
    currency: _string(json['currency'], fallback: 'INR'),
  );

  final int amount;
  final String currency;

  Map<String, dynamic> toJson() => {'amount': amount, 'currency': currency};

  /// Display form with Indian digit grouping, e.g. ₹1,25,000 or ₹299.50.
  String get formatted {
    final rupees = amount ~/ 100;
    final paise = amount % 100;
    final symbol = currency == 'INR' ? '₹' : '$currency ';
    final whole = _indianGrouping(rupees);
    return paise == 0 ? '$symbol$whole' : '$symbol$whole.${paise.toString().padLeft(2, '0')}';
  }

  @override
  bool operator ==(Object other) =>
      other is Money && other.amount == amount && other.currency == currency;

  @override
  int get hashCode => Object.hash(amount, currency);
}

String _indianGrouping(int n) {
  final s = n.toString();
  if (s.length <= 3) return s;
  final last3 = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final groups = <String>[];
  while (rest.length > 2) {
    groups.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) groups.insert(0, rest);
  return '${groups.join(',')},$last3';
}

/// A legal category. Top-level categories may have [children].
class Category {
  const Category({
    required this.id,
    required this.slug,
    required this.name,
    this.description,
    this.children = const [],
  });

  factory Category.fromJson(Map<String, dynamic> json) => Category(
    id: _string(json['id']),
    slug: _string(json['slug']),
    name: _string(json['name']),
    description: json['description'] as String?,
    children: [
      for (final c in (json['children'] as List? ?? const []))
        if (c is Map<String, dynamic>) Category.fromJson(c),
    ],
  );

  final String id;
  final String slug;
  final String name;
  final String? description;
  final List<Category> children;
}

/// A service lawyers can offer within a category, with the allowed
/// consultation types, durations and fee range.
class LegalService {
  const LegalService({
    required this.id,
    required this.categoryId,
    required this.slug,
    required this.name,
    required this.allowedModes,
    required this.allowedDurations,
    required this.minPrice,
    required this.maxPrice,
    this.description,
  });

  factory LegalService.fromJson(Map<String, dynamic> json) => LegalService(
    id: _string(json['id']),
    categoryId: _string(json['category_id']),
    slug: _string(json['slug']),
    name: _string(json['name']),
    description: json['description'] as String?,
    allowedModes: [
      for (final m in (json['allowed_modes'] as List? ?? const []))
        if (ConsultationMode.parse(m) != ConsultationMode.unknown) ConsultationMode.parse(m),
    ],
    allowedDurations: [for (final d in (json['allowed_durations'] as List? ?? const [])) _int(d)],
    minPrice: Money.fromJson(json['min_price'] as Map<String, dynamic>),
    maxPrice: Money.fromJson(json['max_price'] as Map<String, dynamic>),
  );

  final String id;
  final String categoryId;
  final String slug;
  final String name;
  final String? description;
  final List<ConsultationMode> allowedModes;
  final List<int> allowedDurations;
  final Money minPrice;
  final Money maxPrice;
}

String _string(Object? v, {String? fallback}) {
  if (v is String) return v;
  if (fallback != null) return fallback;
  throw const FormatException('expected a string');
}

int _int(Object? v) {
  if (v is int) return v;
  if (v is num && v == v.roundToDouble()) return v.toInt();
  throw const FormatException('expected an integer');
}
