
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'services/auth_service.dart';
import 'pages/local_management_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://rhxzbsydsxmbzsoshirh.supabase.co',
    publishableKey:
        'sb_publishable_w-wLEIZYCUudVqKN-pMI1Q_cmjS4Tdv',
  );

  runApp(const CeciliaSchoolManager());
}

class CeciliaSchoolManager extends StatelessWidget {
  const CeciliaSchoolManager({super.key});

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF145A3A);
    const gold = Color(0xFFD6A43B);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Cecilia School Manager',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: green,
          primary: green,
          secondary: gold,
        ),
        scaffoldBackgroundColor: const Color(0xFFF8F7F1),
        appBarTheme: const AppBarTheme(
          backgroundColor: green,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
      ),
      home: SchoolHomePage(
        data: const {
          'school': {
            'name': 'Établissement de démonstration',
            'city': 'Ville de démonstration',
            'school_code': 'DEMO-001',
          },
          'user': {
            'first_name': 'Administrateur',
          },
          'role': 'Administrateur principal',
        },
      ),
    );
  }
}

// --------------------------------------------------
// SESSION GATE
// --------------------------------------------------

class SessionGate extends StatelessWidget {
  const SessionGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: AuthService.instance.authStateChanges,
      builder: (context, snapshot) {
        final user = AuthService.instance.currentUser;

        if (snapshot.data?.event == AuthChangeEvent.passwordRecovery) {
          return const ResetPasswordPage();
        }

        if (user == null) {
          return const LoginPage();
        }

        return AccountGate(
          key: ValueKey(user.id),
        );
      },
    );
  }
}

// --------------------------------------------------
// VERIFICATION DU COMPTE
// --------------------------------------------------

class AccountGate extends StatefulWidget {
  const AccountGate({super.key});

  @override
  State<AccountGate> createState() => _AccountGateState();
}

class _AccountGateState extends State<AccountGate> {
  late Future<Map<String, dynamic>?> _future;

  @override
  void initState() {
    super.initState();
    _future = AuthService.instance.loadMySchoolContext();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingPage();
        }

        if (snapshot.hasError) {
          return ErrorPage(
            message: snapshot.error.toString(),
            onRetry: () {
              setState(() {
                _future =
                    AuthService.instance.loadMySchoolContext();
              });
            },
          );
        }

        final data = snapshot.data;

        if (data == null) {
          return const IncompleteAccountPage();
        }

        return SchoolHomePage(data: data);
      },
    );
  }
}

class LoadingPage extends StatelessWidget {
  const LoadingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(
              color: Color(0xFF145A3A),
            ),
            SizedBox(height: 20),
            Text('Vérification de votre établissement...'),
          ],
        ),
      ),
    );
  }
}

class ErrorPage extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const ErrorPage({
    super.key,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(25),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                color: Colors.red,
                size: 55,
              ),
              const SizedBox(height: 15),
              const Text(
                'Vérification impossible',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: onRetry,
                child: const Text('Réessayer'),
              ),
              TextButton(
                onPressed: () =>
                    AuthService.instance.signOut(),
                child: const Text('Se déconnecter'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class IncompleteAccountPage extends StatelessWidget {
  const IncompleteAccountPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cecilia School Manager'),
        actions: [
          IconButton(
            onPressed: () => AuthService.instance.signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: const Center(
        child: Padding(
          padding: EdgeInsets.all(25),
          child: Text(
            'Votre compte existe, mais aucun établissement '
            'actif ne lui est encore associé.\n\n'
            'Veuillez terminer votre inscription ou contacter '
            'l’administrateur de votre établissement.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 17, height: 1.6),
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------
// CONNEXION
// --------------------------------------------------

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _loading = false;
  bool _hidden = true;

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);

    try {
      await AuthService.instance.signIn(
        email: _email.text,
        password: _password.text,
      );
    } catch (e) {
      if (mounted) {
        _message('Connexion impossible : $e');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value)),
    );
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF145A3A);
    const gold = Color(0xFFD6A43B);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(25),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 25),
                    const Icon(
                      Icons.school_rounded,
                      size: 85,
                      color: green,
                    ),
                    const SizedBox(height: 15),
                    const Text(
                      'CECILIA',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 31,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 4,
                        color: green,
                      ),
                    ),
                    const Text(
                      'SCHOOL MANAGER',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: gold,
                        letterSpacing: 3,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 45),
                    const Text(
                      'Bienvenue !',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: green,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Connectez-vous à votre espace de gestion scolaire.',
                    ),
                    const SizedBox(height: 25),
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Adresse e-mail',
                        prefixIcon: Icon(Icons.email_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) =>
                          v == null || !v.contains('@')
                              ? 'Adresse e-mail invalide'
                              : null,
                    ),
                    const SizedBox(height: 18),
                    TextFormField(
                      controller: _password,
                      obscureText: _hidden,
                      decoration: InputDecoration(
                        labelText: 'Mot de passe',
                        prefixIcon: const Icon(Icons.lock_outline),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          onPressed: () =>
                              setState(() => _hidden = !_hidden),
                          icon: Icon(
                            _hidden
                                ? Icons.visibility
                                : Icons.visibility_off,
                          ),
                        ),
                      ),
                      validator: (v) =>
                          v == null || v.isEmpty
                              ? 'Mot de passe obligatoire'
                              : null,
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const PasswordControlPreviewPage(),
                          ),
                        ),
                        icon: const Icon(Icons.password_rounded, size: 18),
                        label: const Text('Aperçu du contrôle de mot de passe'),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _loading ? null : () async {
                          final email = _email.text.trim();
                          if (email.isEmpty || !email.contains('@')) {
                            _message('Saisissez d’abord votre adresse e-mail.');
                            return;
                          }
                          setState(() => _loading = true);
                          try {
                            await AuthService.instance.sendPasswordRecoveryEmail(email);
                            if (mounted) {
                              _message('Si cette adresse est enregistrée, un e-mail de récupération vient d’être envoyé.');
                            }
                          } catch (e) {
                            if (mounted) _message('Envoi impossible : $e');
                          } finally {
                            if (mounted) setState(() => _loading = false);
                          }
                        },
                        child: const Text('Mot de passe oublié ?'),
                      ),
                    ),
                    const SizedBox(height: 25),
                    SizedBox(
                      height: 55,
                      child: FilledButton(
                        onPressed: _loading ? null : _login,
                        child: _loading
                            ? const CircularProgressIndicator(
                                color: Colors.white,
                              )
                            : const Text(
                                'Se connecter',
                                style: TextStyle(fontSize: 17),
                              ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Center(
                      child: Text('Nouvel établissement ?'),
                    ),
                    Center(
                      child: TextButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  const RegistrationPage(),
                            ),
                          );
                        },
                        child: const Text(
                          'Créer un compte',
                          style: TextStyle(
                            color: green,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 25),
                    const Text(
                      'Accès réservé aux utilisateurs autorisés.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------
// REINITIALISATION DU MOT DE PASSE
// --------------------------------------------------

class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key});

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _loading = false;

  Future<void> _savePassword() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await AuthService.instance.updatePassword(_password.text);
      await AuthService.instance.signOut();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mot de passe modifié. Vous pouvez vous connecter.')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Modification impossible : $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nouveau mot de passe')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.lock_reset_rounded, size: 64, color: Color(0xFF145A3A)),
                  const SizedBox(height: 18),
                  const Text('Créer un nouveau mot de passe', textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: _password,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Nouveau mot de passe', border: OutlineInputBorder()),
                    validator: (value) => value == null || value.length < 8 ? '8 caractères minimum.' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _confirmation,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Confirmer le mot de passe', border: OutlineInputBorder()),
                    validator: (value) => value != _password.text ? 'Les mots de passe ne correspondent pas.' : null,
                  ),
                  const SizedBox(height: 22),
                  FilledButton(
                    onPressed: _loading ? null : _savePassword,
                    child: _loading ? const CircularProgressIndicator(color: Colors.white) : const Text('Enregistrer le nouveau mot de passe'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------
// INSCRIPTION ET CREATION D'UN ETABLISSEMENT
// --------------------------------------------------

class RegistrationPage extends StatefulWidget {
  const RegistrationPage({super.key});

  @override
  State<RegistrationPage> createState() =>
      _RegistrationPageState();
}

class _RegistrationPageState extends State<RegistrationPage> {
  final _formKey = GlobalKey<FormState>();

  final _first = TextEditingController();
  final _last = TextEditingController();
  final _phone = TextEditingController();
  final _school = TextEditingController();
  final _city = TextEditingController();
  final _address = TextEditingController();
  final _schoolPhone = TextEditingController();
  final _schoolEmail = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _loading = false;
  bool _hidden = true;

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);

    try {
      final result =
          await AuthService.instance.registerSchoolOwner(
        firstName: _first.text,
        lastName: _last.text,
        phone: _phone.text,
        schoolName: _school.text,
        city: _city.text,
        address: _address.text,
        schoolPhone: _schoolPhone.text,
        schoolEmail: _schoolEmail.text,
        email: _email.text,
        password: _password.text,
      );

      if (!mounted) return;

      if (result == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Compte créé. Confirmez votre adresse e-mail, '
              'puis connectez-vous pour terminer l’inscription.',
            ),
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Inscription impossible : $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    bool required = true,
    TextInputType? type,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        keyboardType: type,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        validator: (value) {
          if (required && (value == null || value.trim().isEmpty)) {
            return 'Ce champ est obligatoire';
          }
          return null;
        },
      ),
    );
  }

  @override
  void dispose() {
    for (final c in [
      _first, _last, _phone, _school, _city,
      _address, _schoolPhone, _schoolEmail,
      _email, _password,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Créer un établissement')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(22),
            children: [
              const Text(
                'Inscription de votre établissement',
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF145A3A),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Vous deviendrez le premier administrateur '
                'principal de votre établissement.',
              ),
              const SizedBox(height: 25),
              const Text(
                'INFORMATIONS DU RESPONSABLE',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 14),
              _field('Prénom', _first),
              _field('Nom', _last),
              _field('Téléphone', _phone, required: false),
              const SizedBox(height: 12),
              const Text(
                'INFORMATIONS DE L’ÉTABLISSEMENT',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 14),
              _field('Nom de l’établissement', _school),
              _field('Ville', _city),
              _field('Adresse', _address, required: false),
              _field('Téléphone de l’établissement',
                  _schoolPhone, required: false),
              _field('E-mail de l’établissement',
                  _schoolEmail, required: false,
                  type: TextInputType.emailAddress),
              const SizedBox(height: 12),
              const Text(
                'IDENTIFIANTS DE CONNEXION',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 14),
              _field(
                'Adresse e-mail du compte',
                _email,
                type: TextInputType.emailAddress,
              ),
              TextFormField(
                controller: _password,
                obscureText: _hidden,
                decoration: InputDecoration(
                  labelText: 'Mot de passe (8 caractères minimum)',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _hidden = !_hidden),
                    icon: Icon(_hidden
                        ? Icons.visibility
                        : Icons.visibility_off),
                  ),
                ),
                validator: (v) =>
                    v == null || v.length < 8
                        ? '8 caractères minimum'
                        : null,
              ),
              const SizedBox(height: 25),
              SizedBox(
                height: 54,
                child: FilledButton(
                  onPressed: _loading ? null : _register,
                  child: _loading
                      ? const CircularProgressIndicator(
                          color: Colors.white,
                        )
                      : const Text('Créer mon établissement'),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------
// TABLEAU DE BORD
// --------------------------------------------------


Widget _moduleCard(BuildContext context, IconData icon, String title, String subtitle, String table) {
  return Card(child: ListTile(
    leading: Icon(icon, color: const Color(0xFF145A3A)),
    title: Text(title), subtitle: Text(subtitle), trailing: const Icon(Icons.chevron_right),
    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LocalManagementPage(title: title, table: table))),
  ));
}

class SchoolHomePage extends StatelessWidget {
  final Map<String, dynamic> data;

  const SchoolHomePage({
    super.key,
    required this.data,
  });

  @override
  Widget build(BuildContext context) {
    final school =
        data['school'] as Map<String, dynamic>;

    final user =
        data['user'] as Map<String, dynamic>;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cecilia School Manager'),
        actions: [
          IconButton(
            tooltip: 'Déconnexion',
            onPressed: () async {
              await AuthService.instance.signOut();
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(22),
        children: [
          const Icon(
            Icons.school_rounded,
            size: 65,
            color: Color(0xFF145A3A),
          ),
          const SizedBox(height: 20),
          Text(
            'Bienvenue ${user['first_name']} !',
            style: const TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.bold,
              color: Color(0xFF145A3A),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            school['name']?.toString() ?? '',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Ville : ${school['city'] ?? 'Non renseignée'}',
          ),
          Text(
            'Code : ${school['school_code'] ?? ''}',
          ),
          const SizedBox(height: 20),
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.admin_panel_settings,
                color: Color(0xFF145A3A),
              ),
              title: const Text('Votre rôle'),
              subtitle: Text(
                data['role']?.toString() ?? '',
              ),
            ),
          ),
          const SizedBox(height: 25),
          const Text(
            'Tableau de bord',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 15),
          _moduleCard(context, Icons.class_, 'Gestion des classes', 'Créer, modifier et supprimer les classes', 'classes'),
          _moduleCard(context, Icons.people_alt, 'Gestion des élèves', 'Dossiers des élèves et matricules', 'students'),
          _moduleCard(context, Icons.school, 'Gestion des enseignants', 'Coordonnées et spécialités', 'teachers'),
          _moduleCard(context, Icons.menu_book, 'Gestion des matières', 'Matières et coefficients', 'subjects'),
          _moduleCard(context, Icons.groups, 'Gestion du personnel', 'Employés et fonctions', 'staff'),
          const Card(child: ListTile(leading: Icon(Icons.settings), title: Text('Rôles et permissions'), subtitle: Text('Module en préparation'))),
        ],
      ),
    );
  }
}



// --------------------------------------------------
// APERCU ISOLE - CONTROLE DU MOT DE PASSE
// Interface autonome : aucune connexion Supabase.
// Le branchement à l'authentification sera fait à la fin.
// --------------------------------------------------

class PasswordControlPreviewPage extends StatefulWidget {
  const PasswordControlPreviewPage({super.key});

  @override
  State<PasswordControlPreviewPage> createState() =>
      _PasswordControlPreviewPageState();
}

class _PasswordControlPreviewPageState
    extends State<PasswordControlPreviewPage> {
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _showPassword = false;
  bool _showConfirmation = false;

  bool get _hasLength => _password.text.length >= 8;
  bool get _hasUpper => RegExp(r'[A-Z]').hasMatch(_password.text);
  bool get _hasLower => RegExp(r'[a-z]').hasMatch(_password.text);
  bool get _hasNumber => RegExp(r'[0-9]').hasMatch(_password.text);
  bool get _hasSymbol => RegExp(r'[^A-Za-z0-9]').hasMatch(_password.text);
  int get _score => [_hasLength, _hasUpper, _hasLower, _hasNumber, _hasSymbol]
      .where((item) => item).length;

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Widget _rule(String label, bool passed) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(passed ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 18, color: passed ? const Color(0xFF145A3A) : Colors.grey),
          const SizedBox(width: 9),
          Text(label, style: TextStyle(
            color: passed ? const Color(0xFF145A3A) : Colors.black54,
            fontSize: 13,
          )),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF145A3A);
    const gold = Color(0xFFD6A43B);
    final matches = _password.text.isNotEmpty &&
        _password.text == _confirmation.text;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Contrôle du mot de passe'),
        backgroundColor: green,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: green.withOpacity(.09),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: const Icon(Icons.shield_outlined, size: 42, color: green),
                  ),
                  const SizedBox(height: 22),
                  const Text('Sécurisez votre compte',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: green)),
                  const SizedBox(height: 8),
                  const Text(
                    'Créez un mot de passe robuste pour protéger les informations de votre établissement.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.black54, height: 1.5)),
                  const SizedBox(height: 28),
                  TextField(
                    controller: _password,
                    obscureText: !_showPassword,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Nouveau mot de passe',
                      hintText: 'Saisissez votre mot de passe',
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      suffixIcon: IconButton(
                        onPressed: () => setState(() => _showPassword = !_showPassword),
                        icon: Icon(_showPassword ? Icons.visibility_off : Icons.visibility),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Card(
                    elevation: 0,
                    color: const Color(0xFFF2F4F0),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Robustesse du mot de passe',
                                style: TextStyle(fontWeight: FontWeight.w600)),
                              Text(_score <= 2 ? 'Faible' : _score <= 4 ? 'Moyen' : 'Fort',
                                style: const TextStyle(fontWeight: FontWeight.bold, color: green)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: _score / 5,
                              minHeight: 8,
                              backgroundColor: Colors.black12,
                              color: _score <= 2 ? Colors.orange : green,
                            ),
                          ),
                          const SizedBox(height: 10),
                          _rule('8 caractères minimum', _hasLength),
                          _rule('Une lettre majuscule', _hasUpper),
                          _rule('Une lettre minuscule', _hasLower),
                          _rule('Au moins un chiffre', _hasNumber),
                          _rule('Un caractère spécial', _hasSymbol),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _confirmation,
                    obscureText: !_showConfirmation,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Confirmer le mot de passe',
                      prefixIcon: const Icon(Icons.lock_reset_outlined),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      suffixIcon: IconButton(
                        onPressed: () => setState(() => _showConfirmation = !_showConfirmation),
                        icon: Icon(_showConfirmation ? Icons.visibility_off : Icons.visibility),
                      ),
                    ),
                  ),
                  if (_confirmation.text.isNotEmpty) ...[
                    const SizedBox(height: 9),
                    Row(children: [
                      Icon(matches ? Icons.check_circle : Icons.error_outline,
                        size: 17, color: matches ? green : Colors.deepOrange),
                      const SizedBox(width: 7),
                      Text(matches ? 'Les mots de passe correspondent'
                        : 'Les mots de passe ne correspondent pas',
                        style: TextStyle(fontSize: 12, color: matches ? green : Colors.deepOrange)),
                    ]),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 54,
                    child: FilledButton.icon(
                      onPressed: null,
                      icon: const Icon(Icons.lock),
                      label: const Text('Enregistrer le mot de passe'),
                      style: FilledButton.styleFrom(
                        backgroundColor: green,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'APERÇU UNIQUEMENT • Aucune modification de compte n’est effectuée.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Retour'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
