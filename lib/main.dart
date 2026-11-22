
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      home: const CeciliaWelcomeScreen(),
    );
  }
}

class CeciliaWelcomeScreen extends StatelessWidget {
  const CeciliaWelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final supabase = Supabase.instance.client;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Cecilia School Manager',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 105,
                  height: 105,
                  decoration: BoxDecoration(
                    color: const Color(0xFF145A3A),
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: const Icon(
                    Icons.school_rounded,
                    color: Colors.white,
                    size: 60,
                  ),
                ),
                const SizedBox(height: 25),
                const Text(
                  'CECILIA',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 4,
                    color: Color(0xFF145A3A),
                  ),
                ),
                const Text(
                  'SCHOOL MANAGER',
                  style: TextStyle(
                    fontSize: 13,
                    letterSpacing: 3,
                    color: Color(0xFFD6A43B),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'La gestion scolaire intelligente,'
                  '\nconçue pour l’Afrique.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.5,
                    color: Color(0xFF555555),
                  ),
                ),
                const SizedBox(height: 35),
                Card(
                  elevation: 0,
                  color: Colors.white,
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.cloud_done_rounded,
                          color: Color(0xFF145A3A),
                          size: 30,
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Client Supabase initialisé',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Prêt pour la configuration '
                                'de l’authentification.',
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.check_circle,
                          color: Colors.green,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 25),
                const Text(
                  'CECILIA SCHOOL MANAGER • VERSION 1.0',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10,
                    letterSpacing: 1,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

