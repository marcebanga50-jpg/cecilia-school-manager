
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  AuthService._();

  static final AuthService instance = AuthService._();

  final SupabaseClient _supabase = Supabase.instance.client;

  // Utilisateur actuellement connecté
  User? get currentUser => _supabase.auth.currentUser;

  // Vérifier si une session existe
  bool get isAuthenticated => currentUser != null;

  // Écouter les changements de connexion
  Stream<AuthState> get authStateChanges =>
      _supabase.auth.onAuthStateChange;

  // Connexion avec adresse e-mail et mot de passe
  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    if (email.trim().isEmpty || password.isEmpty) {
      throw const AuthException(
        'Veuillez renseigner votre adresse e-mail et votre mot de passe.',
      );
    }

    return await _supabase.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  // Déconnexion
  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }
}

