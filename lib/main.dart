
import 'package:flutter/material.dart';

void main() {
  runApp(const CeciliaSchoolManager());
}

class CeciliaSchoolManager extends StatelessWidget {
  const CeciliaSchoolManager({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Cecilia School Manager',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF5F7FB),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1769AA),
        ),
        fontFamily: 'Roboto',
      ),
      home: const SchoolDashboard(),
    );
  }
}

class SchoolDashboard extends StatefulWidget {
  const SchoolDashboard({super.key});

  @override
  State<SchoolDashboard> createState() => _SchoolDashboardState();
}

class _SchoolDashboardState extends State<SchoolDashboard> {
  int selectedIndex = 0;

  final List<String> menuItems = [
    'Tableau de bord',
    'Élèves',
    'Enseignants',
    'Classes',
    'Présences',
    'Notes et examens',
    'Paiements',
    'Personnel',
    'Rapports',
    'Paramètres',
  ];

  final List<IconData> menuIcons = [
    Icons.dashboard_rounded,
    Icons.school_rounded,
    Icons.person_rounded,
    Icons.meeting_room_rounded,
    Icons.fact_check_rounded,
    Icons.menu_book_rounded,
    Icons.payments_rounded,
    Icons.groups_rounded,
    Icons.bar_chart_rounded,
    Icons.settings_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 850;

        return Scaffold(
          body: Row(
            children: [
              if (desktop) _buildSidebar(),
              Expanded(
                child: Column(
                  children: [
                    _buildHeader(),
                    Expanded(
                      child: _buildContent(),
                    ),
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: desktop
              ? null
              : NavigationBar(
                  selectedIndex: selectedIndex > 3 ? 0 : selectedIndex,
                  onDestinationSelected: (index) {
                    setState(() => selectedIndex = index);
                  },
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.dashboard_outlined),
                      label: 'Accueil',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.school_outlined),
                      label: 'Élèves',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.people_outline),
                      label: 'Personnel',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.more_horiz),
                      label: 'Autres',
                    ),
                  ],
                ),
        );
      },
    );
  }

  Widget _buildSidebar() {
    return Container(
      width: 245,
      color: const Color(0xFF12345A),
      child: Column(
        children: [
          const SizedBox(height: 35),
          const Icon(
            Icons.school_rounded,
            size: 48,
            color: Colors.white,
          ),
          const SizedBox(height: 12),
          const Text(
            'CECILIA',
            style: TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
            ),
          ),
          const Text(
            'SCHOOL MANAGER',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 11,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 35),
          Expanded(
            child: ListView.builder(
              itemCount: menuItems.length,
              itemBuilder: (context, index) {
                final active = selectedIndex == index;

                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 3,
                  ),
                  child: ListTile(
                    selected: active,
                    selectedTileColor: const Color(0xFF2469A6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    leading: Icon(
                      menuIcons[index],
                      color: Colors.white,
                    ),
                    title: Text(
                      menuItems[index],
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                      ),
                    ),
                    onTap: () {
                      setState(() => selectedIndex = index);
                    },
                  ),
                );
              },
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(18),
            child: Text(
              'Une gestion scolaire plus intelligente',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white70,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 22,
        vertical: 17,
      ),
      color: Colors.white,
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cecilia School Manager',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF12345A),
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Gestion intelligente de votre établissement',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.notifications_none_rounded, size: 25),
          const SizedBox(width: 16),
          CircleAvatar(
            backgroundColor: const Color(0xFFE3EFFB),
            child: const Icon(
              Icons.person,
              color: Color(0xFF1769AA),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (selectedIndex != 0) {
      return Center(
        child: Text(
          menuItems[selectedIndex],
          style: const TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Bonjour, Administrateur 👋',
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.bold,
              color: Color(0xFF12345A),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Bienvenue dans votre espace de gestion scolaire.',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 25),
          _buildStatistics(),
          const SizedBox(height: 28),
          const Text(
            'Gestion de l’établissement',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 15),
          _buildQuickActions(),
          const SizedBox(height: 28),
          _buildAcademicCard(),
          const SizedBox(height: 25),
          const Center(
            child: Text(
              'CECILIA SCHOOL MANAGER • VERSION 1.0',
              style: TextStyle(
                fontSize: 10,
                color: Colors.grey,
                letterSpacing: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatistics() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth > 650 ? 4 : 2;

        final stats = [
          _statCard('Élèves', '0', Icons.school, Colors.blue),
          _statCard('Enseignants', '0', Icons.people, Colors.green),
          _statCard('Classes', '0', Icons.meeting_room, Colors.orange),
          _statCard('Paiements', '0 FCFA', Icons.payments, Colors.purple),
        ];

        return GridView.count(
          crossAxisCount: columns,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.45,
          children: stats,
        );
      },
    );
  }

  Widget _statCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, color: color, size: 25),
          Text(
            value,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    final actions = [
      ['Inscrire un élève', Icons.person_add_alt_1],
      ['Ajouter un enseignant', Icons.person_add],
      ['Créer une classe', Icons.add_home_work],
      ['Enregistrer un paiement', Icons.account_balance_wallet],
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: actions.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 2.1,
      ),
      itemBuilder: (context, index) {
        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '${actions[index][0]} : module à développer',
                ),
              ),
            );
          },
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE5EAF1)),
            ),
            child: Row(
              children: [
                Icon(
                  actions[index][1] as IconData,
                  color: const Color(0xFF1769AA),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    actions[index][0] as String,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAcademicCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF1769AA),
            Color(0xFF12345A),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.calendar_month, color: Colors.white, size: 30),
          SizedBox(height: 12),
          Text(
            'Année scolaire 2026 - 2027',
            style: TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Bienvenue sur votre plateforme de gestion scolaire.',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

