// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'notification_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_AppNotification _$AppNotificationFromJson(Map<String, dynamic> json) =>
    $checkedCreate(
      '_AppNotification',
      json,
      ($checkedConvert) {
        final val = _AppNotification(
          id: $checkedConvert('id', (v) => v as String),
          type: $checkedConvert('type', (v) => v as String),
          title: $checkedConvert('title', (v) => v as String),
          body: $checkedConvert('body', (v) => v as String? ?? ''),
          data: $checkedConvert(
            'data',
            (v) =>
                (v as Map<String, dynamic>?)?.map(
                  (k, e) => MapEntry(k, e as String),
                ) ??
                const <String, String>{},
          ),
          readAt: $checkedConvert(
            'read_at',
            (v) => v == null ? null : DateTime.parse(v as String),
          ),
          createdAt: $checkedConvert(
            'created_at',
            (v) => DateTime.parse(v as String),
          ),
        );
        return val;
      },
      fieldKeyMap: const {'readAt': 'read_at', 'createdAt': 'created_at'},
    );

Map<String, dynamic> _$AppNotificationToJson(_AppNotification instance) =>
    <String, dynamic>{
      'id': instance.id,
      'type': instance.type,
      'title': instance.title,
      'body': instance.body,
      'data': instance.data,
      'read_at': instance.readAt?.toIso8601String(),
      'created_at': instance.createdAt.toIso8601String(),
    };

_CategoryPreference _$CategoryPreferenceFromJson(Map<String, dynamic> json) =>
    $checkedCreate('_CategoryPreference', json, ($checkedConvert) {
      final val = _CategoryPreference(
        category: $checkedConvert('category', (v) => v as String),
        push: $checkedConvert('push', (v) => v as bool),
      );
      return val;
    });

Map<String, dynamic> _$CategoryPreferenceToJson(_CategoryPreference instance) =>
    <String, dynamic>{'category': instance.category, 'push': instance.push};
