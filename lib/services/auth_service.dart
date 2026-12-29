
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  AuthService._();

  static final AuthService instance = AuthService._();

  final SupabaseClient _db = Supabase.instance.client;

  User? get currentUser => _db.auth.currentUser;

  bool get isAuthenticated => currentUser != null;

  Stream<AuthState> get authStateChanges =>
      _db.auth.onAuthStateChange;

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    if (email.trim().isEmpty || password.isEmpty) {
      throw const AuthException(
        'Veuillez renseigner votre adresse e-mail et votre mot de passe.',
      );
    }

    await _db.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  /// Envoie un e-mail de récupération et revient sur l'origine Web courante.
  Future<void> sendPasswordRecoveryEmail(String email) async {
    final normalizedEmail = email.trim();
    if (normalizedEmail.isEmpty || !normalizedEmail.contains('@')) {
      throw const AuthException('Veuillez saisir une adresse e-mail valide.');
    }
    await _db.auth.resetPasswordForEmail(
      normalizedEmail,
      redirectTo: kIsWeb ? Uri.base.origin : 'io.supabase.flutter://reset-callback/',
    );
  }

  /// Met à jour le mot de passe après validation du lien de récupération.
  Future<void> updatePassword(String password) async {
    if (password.length < 8) {
      throw const AuthException('Le mot de passe doit contenir au moins 8 caractères.');
    }
    await _db.auth.updateUser(UserAttributes(password: password));
  }

  Future<Map<String, dynamic>?> loadMySchoolContext() async {
    final user = currentUser;
    if (user == null) return null;

    // Termine une inscription interrompue par la confirmation email.
    final metadata = user.userMetadata ?? {};

    if (metadata['school_name'] != null) {
      final existing = await _db.rpc('get_my_school_context');

      if (existing == null) {
        return await _completeRegistration(metadata);
      }

      return Map<String, dynamic>.from(existing as Map);
    }

    final result = await _db.rpc('get_my_school_context');

    if (result == null) return null;

    return Map<String, dynamic>.from(result as Map);
  }

  Future<Map<String, dynamic>?> registerSchoolOwner({
    required String firstName,
    required String lastName,
    required String phone,
    required String schoolName,
    required String city,
    required String address,
    required String schoolPhone,
    required String schoolEmail,
    required String email,
    required String password,
  }) async {
    final values = {
      'first_name': firstName.trim(),
      'last_name': lastName.trim(),
      'phone': phone.trim(),
      'school_name': schoolName.trim(),
      'city': city.trim(),
      'address': address.trim(),
      'school_phone': schoolPhone.trim(),
      'school_email': schoolEmail.trim(),
    };

    if (values['first_name']!.isEmpty ||
        values['last_name']!.isEmpty ||
        values['school_name']!.isEmpty ||
        email.trim().isEmpty ||
        password.length < 8) {
      throw const AuthException(
        'Veuillez compléter les champs obligatoires. '
        'Le mot de passe doit contenir au moins 8 caractères.',
      );
    }

    final response = await _db.auth.signUp(
      email: email.trim(),
      password: password,
      data: values,
    );

    if (response.session == null) {
      // L'adresse doit être confirmée avant de terminer
      // la création de l'établissement.
      return null;
    }

    return await _completeRegistration(values);
  }

  Future<Map<String, dynamic>> _completeRegistration(
    Map<String, dynamic> values,
  ) async {
    final result = await _db.rpc(
      'register_school_owner',
      params: {
        'p_first_name': values['first_name'],
        'p_last_name': values['last_name'],
        'p_phone': values['phone'],
        'p_school_name': values['school_name'],
        'p_city': values['city'],
        'p_address': values['address'],
        'p_school_phone': values['school_phone'],
        'p_school_email': values['school_email'],
      },
    );

    if (result == null) {
      throw Exception(
        'La création du profil et de l’établissement a échoué.',
      );
    }

    return Map<String, dynamic>.from(result as Map);
  }

  Future<void> signOut() async {
    await _db.auth.signOut();
  }
}
