import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/profile_models.dart';
import '../data/profile_repository.dart';

/// The signed-in user's account with its ETag.
final meProvider = FutureProvider.autoDispose<VersionedMe>(
  (ref) => ref.watch(profileRepositoryProvider).me(),
);

/// Devices signed in to the account.
final sessionsProvider = FutureProvider.autoDispose<List<DeviceSession>>(
  (ref) => ref.watch(profileRepositoryProvider).sessions(),
);
