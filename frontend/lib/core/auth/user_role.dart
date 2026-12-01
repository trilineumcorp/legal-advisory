import 'package:json_annotation/json_annotation.dart';

/// Roles defined by the backend. The backend is the only source of truth for
/// a user's roles; the app uses them for routing, never for authorization.
@JsonEnum(fieldRename: FieldRename.screamingSnake)
enum UserRole {
  client,
  lawyer,
  admin,
  superAdmin,
  support,
  @JsonValue('UNKNOWN')
  unknown;

  bool get isStaff => this == admin || this == superAdmin || this == support;
}

/// Which mobile experience a signed-in user gets.
enum AppExperience {
  client,
  lawyer,

  /// Staff accounts use the web admin console, not the mobile app.
  staffUnsupported,

  /// Roles the app does not recognise (e.g. an older app build).
  unsupported;

  /// Resolves the experience from the roles returned by `GET /api/v1/me`.
  /// A lawyer role wins over client; any staff role blocks the mobile app.
  static AppExperience fromRoles(Iterable<UserRole> roles) {
    final set = roles.toSet();
    if (set.any((r) => r.isStaff)) return staffUnsupported;
    if (set.contains(UserRole.lawyer)) return lawyer;
    if (set.contains(UserRole.client)) return client;
    return unsupported;
  }
}
