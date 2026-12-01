/// Reference lists used to label codes the API returns and to build filter
/// choices. These are standards (ISO 3166-2:IN, ISO 639), not business data.
library;

/// States and union territories by ISO 3166-2:IN code (current codes).
const indianStates = <String, String>{
  'IN-AN': 'Andaman and Nicobar Islands',
  'IN-AP': 'Andhra Pradesh',
  'IN-AR': 'Arunachal Pradesh',
  'IN-AS': 'Assam',
  'IN-BR': 'Bihar',
  'IN-CH': 'Chandigarh',
  'IN-CG': 'Chhattisgarh',
  'IN-DH': 'Dadra and Nagar Haveli and Daman and Diu',
  'IN-DL': 'Delhi',
  'IN-GA': 'Goa',
  'IN-GJ': 'Gujarat',
  'IN-HR': 'Haryana',
  'IN-HP': 'Himachal Pradesh',
  'IN-JK': 'Jammu and Kashmir',
  'IN-JH': 'Jharkhand',
  'IN-KA': 'Karnataka',
  'IN-KL': 'Kerala',
  'IN-LA': 'Ladakh',
  'IN-LD': 'Lakshadweep',
  'IN-MP': 'Madhya Pradesh',
  'IN-MH': 'Maharashtra',
  'IN-MN': 'Manipur',
  'IN-ML': 'Meghalaya',
  'IN-MZ': 'Mizoram',
  'IN-NL': 'Nagaland',
  'IN-OD': 'Odisha',
  'IN-PY': 'Puducherry',
  'IN-PB': 'Punjab',
  'IN-RJ': 'Rajasthan',
  'IN-SK': 'Sikkim',
  'IN-TN': 'Tamil Nadu',
  'IN-TS': 'Telangana',
  'IN-TR': 'Tripura',
  'IN-UP': 'Uttar Pradesh',
  'IN-UK': 'Uttarakhand',
  'IN-WB': 'West Bengal',
};

/// Codes replaced in the 2023 revision of ISO 3166-2:IN, still accepted for display.
const _formerStateCodes = <String, String>{
  'IN-CT': 'IN-CG',
  'IN-OR': 'IN-OD',
  'IN-TG': 'IN-TS',
  'IN-UT': 'IN-UK',
  'IN-DD': 'IN-DH',
  'IN-DN': 'IN-DH',
};

/// Display name of a state code; free-text states are returned unchanged.
String stateName(String? code) {
  if (code == null || code.isEmpty) return '';
  final canonical = _formerStateCodes[code] ?? code;
  return indianStates[canonical] ?? code;
}

/// Languages commonly used for consultations in India, by ISO 639 code.
const consultationLanguages = <String, String>{
  'en': 'English',
  'hi': 'Hindi',
  'bn': 'Bengali',
  'mr': 'Marathi',
  'te': 'Telugu',
  'ta': 'Tamil',
  'gu': 'Gujarati',
  'ur': 'Urdu',
  'kn': 'Kannada',
  'or': 'Odia',
  'ml': 'Malayalam',
  'pa': 'Punjabi',
  'as': 'Assamese',
  'mai': 'Maithili',
  'sa': 'Sanskrit',
  'kok': 'Konkani',
  'ne': 'Nepali',
  'sd': 'Sindhi',
  'ks': 'Kashmiri',
  'mni': 'Manipuri',
  'doi': 'Dogri',
  'sat': 'Santali',
};

/// Display name of a language code (falls back to the code in capitals).
String languageName(String code) => consultationLanguages[code] ?? code.toUpperCase();

/// State Bar Councils of India, as accepted by the API (`bar_council_state`).
const barCouncils = <String, String>{
  'ANDHRA_PRADESH': 'Andhra Pradesh',
  'ASSAM_NAGALAND_MIZORAM_ARUNACHAL_PRADESH_SIKKIM':
      'Assam, Nagaland, Mizoram, Arunachal Pradesh & Sikkim',
  'BIHAR': 'Bihar',
  'CHHATTISGARH': 'Chhattisgarh',
  'DELHI': 'Delhi',
  'GUJARAT': 'Gujarat',
  'HIMACHAL_PRADESH': 'Himachal Pradesh',
  'JAMMU_KASHMIR_LADAKH': 'Jammu & Kashmir and Ladakh',
  'JHARKHAND': 'Jharkhand',
  'KARNATAKA': 'Karnataka',
  'KERALA': 'Kerala',
  'MADHYA_PRADESH': 'Madhya Pradesh',
  'MAHARASHTRA_GOA': 'Maharashtra & Goa',
  'MANIPUR': 'Manipur',
  'MEGHALAYA': 'Meghalaya',
  'ODISHA': 'Odisha',
  'PUNJAB_HARYANA': 'Punjab & Haryana',
  'RAJASTHAN': 'Rajasthan',
  'TAMIL_NADU_PUDUCHERRY': 'Tamil Nadu & Puducherry',
  'TELANGANA': 'Telangana',
  'TRIPURA': 'Tripura',
  'UTTAR_PRADESH': 'Uttar Pradesh',
  'UTTARAKHAND': 'Uttarakhand',
  'WEST_BENGAL': 'West Bengal',
};
