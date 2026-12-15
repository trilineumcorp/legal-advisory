import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/preferences.dart';

/// Cities offered by "Choose your location"; any other city can be typed.
const popularCities = [
  'Mumbai',
  'Delhi',
  'Bengaluru',
  'Hyderabad',
  'Chennai',
  'Kolkata',
  'Pune',
  'Ahmedabad',
  'Jaipur',
  'Lucknow',
  'Chandigarh',
  'Kochi',
];

/// The city chosen on the client home, or null for anywhere. Searches started
/// from home and the recommended lawyers use it. Kept on this device.
class HomeCityController extends Notifier<String?> {
  static const _key = 'home.city.v1';

  @override
  String? build() => ref.watch(sharedPreferencesProvider).getString(_key);

  /// Chooses [city], or clears the choice when it is null or blank.
  Future<void> set(String? city) async {
    final value = city?.trim();
    final prefs = ref.read(sharedPreferencesProvider);
    if (value == null || value.isEmpty) {
      state = null;
      await prefs.remove(_key);
    } else {
      state = value;
      await prefs.setString(_key, value);
    }
  }
}

final homeCityProvider = NotifierProvider<HomeCityController, String?>(HomeCityController.new);
