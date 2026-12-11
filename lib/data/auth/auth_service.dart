import 'package:supabase_flutter/supabase_flutter.dart';

/// The signed-in player, as the app sees them.
class AppUser {
  const AppUser({required this.id, required this.email, required this.nickname});

  /// Supabase's user id (a uuid). Used to keep each account's data separate.
  final String id;
  final String email;
  final String nickname;
}

/// The answer from a sign-up or log-in attempt.
class AuthResult {
  const AuthResult.ok(this.user) : error = null, needsEmailConfirmation = false;
  const AuthResult.failed(String this.error) : user = null, needsEmailConfirmation = false;

  /// Sign-up worked, but Supabase wants the player to click a link in their
  /// email before they can log in.
  const AuthResult.confirmEmail() : user = null, error = null, needsEmailConfirmation = true;

  final AppUser? user;
  final String? error;
  final bool needsEmailConfirmation;

  bool get isOk => user != null;
}

/// Sign up, log in and log out. Screens only talk to this interface, so the
/// app (and its tests) work the same whether or not Supabase is set up.
abstract class AuthService {
  /// False when no Supabase URL/key was given at build time: only guest play works.
  bool get isConfigured;

  /// The signed-in player, or null for guests.
  AppUser? get currentUser;

  Future<AuthResult> signUp({required String email, required String password, required String nickname});
  Future<AuthResult> signIn({required String email, required String password});
  Future<void> signOut();

  /// Emails a "reset your password" link. Returns an error message, or null if sent.
  Future<String?> sendPasswordReset(String email);

  /// Deletes the signed-in account and everything stored with it online
  /// (Google Play requires apps with accounts to offer this).
  /// Returns an error message, or null when the account is gone.
  Future<String?> deleteAccount();
}

/// Used when Supabase isn't configured: every account action politely fails.
class OfflineAuthService implements AuthService {
  const OfflineAuthService();

  static const _message = 'Online accounts are not set up in this build. Play as a guest instead.';

  @override
  bool get isConfigured => false;

  @override
  AppUser? get currentUser => null;

  @override
  Future<AuthResult> signIn({required String email, required String password}) async =>
      const AuthResult.failed(_message);

  @override
  Future<AuthResult> signUp({required String email, required String password, required String nickname}) async =>
      const AuthResult.failed(_message);

  @override
  Future<void> signOut() async {}

  @override
  Future<String?> sendPasswordReset(String email) async => _message;

  @override
  Future<String?> deleteAccount() async => _message;
}

/// The real thing: email + password accounts stored by Supabase Auth.
///
/// The nickname is saved in the user's metadata. A database trigger
/// (see `supabase/schema.sql`) copies it into the `profiles` table.
class SupabaseAuthService implements AuthService {
  SupabaseAuthService(this._client);

  final SupabaseClient _client;

  @override
  bool get isConfigured => true;

  @override
  AppUser? get currentUser => _toAppUser(_client.auth.currentUser);

  static AppUser? _toAppUser(User? u) {
    if (u == null) return null;
    final nick = u.userMetadata?['nickname'];
    final email = u.email ?? '';
    return AppUser(id: u.id, email: email, nickname: nick is String && nick.isNotEmpty ? nick : email.split('@').first);
  }

  @override
  Future<AuthResult> signUp({required String email, required String password, required String nickname}) async {
    try {
      final res = await _client.auth.signUp(email: email, password: password, data: {'nickname': nickname});
      // No session means the project requires email confirmation first.
      if (res.session == null) return const AuthResult.confirmEmail();
      return AuthResult.ok(_toAppUser(res.user)!);
    } on AuthException catch (e) {
      return AuthResult.failed(e.message);
    } catch (_) {
      return const AuthResult.failed('Could not reach the server. Check your internet and try again.');
    }
  }

  @override
  Future<AuthResult> signIn({required String email, required String password}) async {
    try {
      final res = await _client.auth.signInWithPassword(email: email, password: password);
      final user = _toAppUser(res.user);
      return user == null ? const AuthResult.failed('Log in failed.') : AuthResult.ok(user);
    } on AuthException catch (e) {
      return AuthResult.failed(e.message);
    } catch (_) {
      return const AuthResult.failed('Could not reach the server. Check your internet and try again.');
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } catch (_) {
      // Signing out locally still happens even if the server can't be reached.
    }
  }

  @override
  Future<String?> sendPasswordReset(String email) async {
    try {
      await _client.auth.resetPasswordForEmail(email);
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (_) {
      return 'Could not reach the server.';
    }
  }

  /// Calls the `delete_my_account` database function (see `supabase/schema.sql`).
  /// It deletes the login; the profile and game history go with it
  /// ("on delete cascade"). Then we sign out on this phone.
  @override
  Future<String?> deleteAccount() async {
    try {
      await _client.rpc('delete_my_account');
    } on PostgrestException catch (e) {
      return 'Could not delete the account: ${e.message}';
    } catch (_) {
      return 'Could not reach the server. Check your internet and try again.';
    }
    await signOut();
    return null;
  }
}
