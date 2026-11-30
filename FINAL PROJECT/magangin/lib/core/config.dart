class AppConfig {
  AppConfig._();

  // true = menggunakan data Mock
  // false = menggunakan Supabase
  static const bool useMock = false;

  static const String appName = 'Magangin';

  // Supabase configuration
  static const String supabaseUrl = 'https://ospwxhxtphavutyypgzz.supabase.co';
  static const String supabaseAnonKey = 'sb_publishable_5SSOwrFh1lYw1mS2x8dt9A_AQeMeBds';
}
