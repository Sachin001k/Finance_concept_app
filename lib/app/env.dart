/// Settings passed in when the app is built, not stored in the code.
///
/// Run with: `flutter run --dart-define-from-file=env.json`
/// (`env.json` is git-ignored; copy `env.example.json` and fill it in).
/// The VS Code launch configurations already pass this flag.
class Env {
  const Env._();

  /// e.g. https://abcd1234.supabase.co  (Supabase → Project Settings → API)
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  /// The project's public "anon" key. It is safe inside the app because the
  /// database's row-level security rules decide what each user may read/write.
  static const String supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get hasSupabase => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
