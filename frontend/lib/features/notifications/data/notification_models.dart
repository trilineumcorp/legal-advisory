import 'package:freezed_annotation/freezed_annotation.dart';

part 'notification_models.freezed.dart';
part 'notification_models.g.dart';

/// A notification in the inbox (`Notification`). The text is deliberately
/// generic; details are in the screen it opens.
@freezed
abstract class AppNotification with _$AppNotification {
  const factory AppNotification({
    required String id,
    required String type,
    required String title,
    @Default('') String body,
    @Default(<String, String>{}) Map<String, String> data,
    DateTime? readAt,
    required DateTime createdAt,
  }) = _AppNotification;

  const AppNotification._();

  factory AppNotification.fromJson(Map<String, dynamic> json) => _$AppNotificationFromJson(json);

  bool get isRead => readAt != null;
}

/// Whether a category of notification may send push.
@freezed
abstract class CategoryPreference with _$CategoryPreference {
  const factory CategoryPreference({required String category, required bool push}) =
      _CategoryPreference;

  factory CategoryPreference.fromJson(Map<String, dynamic> json) =>
      _$CategoryPreferenceFromJson(json);
}
