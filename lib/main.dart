
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://rhxzbsydsxmbzsoshirh.supabase.co',
    publishableKey: 'sb_publishable_w-wLEIZYCUudVqKN-pMI1Q_cmjS4Tdv',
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
      home: const SessionGate(),
    );
  }
}

class SessionGate extends StatelessWidget {
  const SessionGate({super.key});

  @override
  Widget build(BuildContext context) {
    final supabase = Supabase.instance.client;

    return StreamBuilder<AuthState>(
      stream: supabase.auth.onAuthStateChange,
      builder: (context, snapshot) {
        final session =
            snapshot.data?.session ?? supabase.auth.currentSession;

        if (session == null) {
          return const LoginScreen();
        }

        return AccountVerificationScreen(
          email: session.user.email ?? '',
        );
      },
    );
  }
}

class AccountVerificationScreen extends StatelessWidget {
  final String email;

  const AccountVerificationScreen({
    super.key,
    required this.email,
  });

  Future<void> _signOut(BuildContext context) async {
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (error) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur de déconnexion : $error'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cecilia School Manager'),
        actions: [
          IconButton(
            tooltip: 'Déconnexion',
            onPressed: () => _signOut(context),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 450),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.verified_user_outlined,
                  color: Color(0xFF145A3A),
                  size: 65,
                ),
                const SizedBox(height: 20),
                const Text(
                  'Session Supabase active',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF145A3A),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  email,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 25),
                const Text(
                  'Votre session est ouverte. '
                  'La vérification du profil utilisateur, '
                  'de l’établissement et des permissions '
                  'reste nécessaire avant l’accès au tableau de bord.',
                  textAlign: TextAlign.center,
                  style: TextStyle(height: 1.6),
                ),
                const SizedBox(height: 25),
                const CircularProgressIndicator(
                  color: Color(0xFF145A3A),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Vérification du compte à venir',
                  style: TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 25),
                OutlinedButton.icon(
                  onPressed: () => _signOut(context),
                  icon: const Icon(Icons.logout),
                  label: const Text('Se déconnecter'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
