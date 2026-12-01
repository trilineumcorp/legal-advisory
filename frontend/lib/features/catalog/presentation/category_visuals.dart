import 'package:flutter/material.dart';

/// Icon for a category. Categories are configured by admins, so this only
/// matches common words in the slug and falls back to a generic icon; it
/// never decides which categories exist.
IconData categoryIcon(String slug) {
  final s = slug.toLowerCase();
  bool has(List<String> words) => words.any(s.contains);
  if (has(['family', 'divorce', 'marriage', 'custody', 'matrimon'])) {
    return Icons.family_restroom_rounded;
  }
  if (has(['property', 'real-estate', 'land', 'tenan', 'rent'])) return Icons.home_work_outlined;
  if (has(['criminal', 'bail', 'police'])) return Icons.gavel_rounded;
  if (has(['corporate', 'company', 'business', 'startup', 'commercial'])) {
    return Icons.business_center_outlined;
  }
  if (has(['tax', 'gst'])) return Icons.receipt_long_outlined;
  if (has(['labour', 'labor', 'employ', 'workplace'])) return Icons.badge_outlined;
  if (has(['consumer'])) return Icons.shopping_bag_outlined;
  if (has(['cyber', 'it-', 'technology', 'data'])) return Icons.shield_outlined;
  if (has(['immigration', 'visa', 'passport'])) return Icons.flight_takeoff_rounded;
  if (has(['intellectual', 'trademark', 'patent', 'copyright', 'ip-'])) {
    return Icons.lightbulb_outline_rounded;
  }
  if (has(['document', 'notary', 'agreement', 'contract', 'drafting'])) {
    return Icons.description_outlined;
  }
  if (has(['civil', 'dispute', 'recovery', 'cheque'])) return Icons.balance_rounded;
  if (has(['will', 'succession', 'inherit', 'estate'])) return Icons.history_edu_outlined;
  if (has(['bank', 'finance', 'insolvency', 'loan'])) return Icons.account_balance_outlined;
  if (has(['motor', 'accident', 'insurance'])) return Icons.car_crash_outlined;
  if (has(['medical', 'health'])) return Icons.medical_services_outlined;
  return Icons.balance_outlined;
}
