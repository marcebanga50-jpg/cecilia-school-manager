import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const CeciliaSchoolManager());
}

class CeciliaSchoolManager extends StatelessWidget {
  const CeciliaSchoolManager({super.key});

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF12345A);
    const blue = Color(0xFF1769AA);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Cecilia School Manager',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF4F7FB),
        colorScheme: ColorScheme.fromSeed(seedColor: blue),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: navy,
          elevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF8FAFC),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFE1E8F0)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFE1E8F0)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: blue, width: 1.5),
          ),
        ),
      ),
      home: const SchoolDashboard(),
    );
  }
}

class Student {
  final String matricule;
  String nom;
  String prenom;
  String sexe;
  String dateNaissance;
  String classe;
  String nomParent;
  String telephoneParent;
  String adresse;
  DateTime dateInscription;

  Student({
    required this.matricule,
    required this.nom,
    required this.prenom,
    required this.sexe,
    required this.dateNaissance,
    required this.classe,
    required this.nomParent,
    required this.telephoneParent,
    required this.adresse,
    required this.dateInscription,
  });
}

class SchoolDashboard extends StatefulWidget {
  const SchoolDashboard({super.key});

  @override
  State<SchoolDashboard> createState() => _SchoolDashboardState();
}

class _SchoolDashboardState extends State<SchoolDashboard> {
  int selectedIndex = 0;
  int nextStudentNumber = 1;
  final List<Student> students = [];

  final List<String> menuItems = const [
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

  final List<IconData> menuIcons = const [
    Icons.dashboard_rounded,
    Icons.school_rounded,
    Icons.people_alt_rounded,
    Icons.meeting_room_rounded,
    Icons.fact_check_rounded,
    Icons.menu_book_rounded,
    Icons.payments_rounded,
    Icons.groups_rounded,
    Icons.bar_chart_rounded,
    Icons.settings_rounded,
  ];

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _openStudentForm({Student? student}) {
    final formKey = GlobalKey<FormState>();
    final nomController = TextEditingController(text: student?.nom ?? '');
    final prenomController = TextEditingController(text: student?.prenom ?? '');
    final naissanceController =
        TextEditingController(text: student?.dateNaissance ?? '');
    final parentController =
        TextEditingController(text: student?.nomParent ?? '');
    final telephoneController =
        TextEditingController(text: student?.telephoneParent ?? '');
    final adresseController =
        TextEditingController(text: student?.adresse ?? '');

    String sexe = student?.sexe ?? 'Masculin';
    String classe = student?.classe ?? 'Sil';
    const classes = [
      'Petite section',
      'Moyenne section',
      'Grande section',
      'Sil',
      'CP',
      'CE1',
      'CE2',
      'CM1',
      'CM2',
      '6e',
      '5e',
      '4e',
      '3e',
      '2nde',
      '1ère',
      'Terminale',
    ];

    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refreshDialog) => AlertDialog(
          title: Text(student == null ? 'Inscrire un élève' : 'Modifier la fiche'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _formField(nomController, 'Nom de famille'),
                    _formField(prenomController, 'Prénom'),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: sexe,
                      decoration: const InputDecoration(labelText: 'Sexe'),
                      items: const ['Masculin', 'Féminin']
                          .map((value) => DropdownMenuItem(
                                value: value,
                                child: Text(value),
                              ))
                          .toList(),
                      onChanged: (value) {
                        if (value != null) refreshDialog(() => sexe = value);
                      },
                    ),
                    const SizedBox(height: 12),
                    _formField(
                      naissanceController,
                      'Date de naissance',
                      hint: 'JJ/MM/AAAA',
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: classe,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Classe'),
                      items: classes
                          .map((value) => DropdownMenuItem(
                                value: value,
                                child: Text(value),
                              ))
                          .toList(),
                      onChanged: (value) {
                        if (value != null) refreshDialog(() => classe = value);
                      },
                    ),
                    _formField(parentController, 'Nom du parent / tuteur'),
                    _formField(
                      telephoneController,
                      'Téléphone du parent',
                      keyboardType: TextInputType.phone,
                    ),
                    _formField(
                      adresseController,
                      'Adresse / quartier',
                      requiredField: false,
                    ),
                    if (student != null) ...[
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Matricule : ${student.matricule}',
                          style: const TextStyle(
                            color: Color(0xFF1769AA),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            FilledButton.icon(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                setState(() {
                  if (student == null) {
                    students.add(
                      Student(
                        matricule: _createMatricule(),
                        nom: nomController.text.trim(),
                        prenom: prenomController.text.trim(),
                        sexe: sexe,
                        dateNaissance: naissanceController.text.trim(),
                        classe: classe,
                        nomParent: parentController.text.trim(),
                        telephoneParent: telephoneController.text.trim(),
                        adresse: adresseController.text.trim(),
                        dateInscription: DateTime.now(),
                      ),
                    );
                  } else {
                    student
                      ..nom = nomController.text.trim()
                      ..prenom = prenomController.text.trim()
                      ..sexe = sexe
                      ..dateNaissance = naissanceController.text.trim()
                      ..classe = classe
                      ..nomParent = parentController.text.trim()
                      ..telephoneParent = telephoneController.text.trim()
                      ..adresse = adresseController.text.trim();
                  }
                });
                Navigator.pop(dialogContext);
                _showMessage(student == null
                    ? 'Élève inscrit avec succès.'
                    : 'Fiche de l’élève mise à jour.');
              },
              icon: const Icon(Icons.save_outlined),
              label: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    ).then((_) {
      nomController.dispose();
      prenomController.dispose();
      naissanceController.dispose();
      parentController.dispose();
      telephoneController.dispose();
      adresseController.dispose();
    });
  }

  String _createMatricule() {
    final year = DateTime.now().year;
    final number = nextStudentNumber.toString().padLeft(4, '0');
    nextStudentNumber++;
    return 'CEC-$year-$number';
  }

  Widget _formField(
    TextEditingController controller,
    String label, {
    String? hint,
    TextInputType? keyboardType,
    bool requiredField = true,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        decoration: InputDecoration(labelText: label, hintText: hint),
        validator: (value) {
          if (requiredField && (value == null || value.trim().isEmpty)) {
            return 'Ce champ est obligatoire';
          }
          return null;
        },
      ),
    );
  }

  void _confirmDelete(Student student) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Supprimer cet élève ?'),
        content: Text(
          'Voulez-vous vraiment supprimer la fiche de ${student.prenom} ${student.nom} ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              setState(() => students.remove(student));
              Navigator.pop(dialogContext);
              _showMessage('Fiche supprimée.');
            },
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
  }

  void _showStudentDetails(Student student) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${student.prenom} ${student.nom}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _detailLine('Matricule', student.matricule),
              _detailLine('Sexe', student.sexe),
              _detailLine('Naissance', student.dateNaissance),
              _detailLine('Classe', student.classe),
              _detailLine('Parent / tuteur', student.nomParent),
              _detailLine('Téléphone', student.telephoneParent),
              _detailLine(
                'Adresse',
                student.adresse.isEmpty ? 'Non renseignée' : student.adresse,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Fermer'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _openStudentForm(student: student);
            },
            child: const Text('Modifier'),
          ),
        ],
      ),
    );
  }

  Widget _detailLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 125,
            child: Text(
              label,
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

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
                    Expanded(child: _buildContent()),
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: desktop
              ? null
              : NavigationBar(
                  selectedIndex: selectedIndex == 1 ? 1 : 0,
                  onDestinationSelected: (index) {
                    setState(() => selectedIndex = index == 1 ? 1 : 0);
                  },
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.dashboard_outlined),
                      selectedIcon: Icon(Icons.dashboard_rounded),
                      label: 'Accueil',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.school_outlined),
                      selectedIcon: Icon(Icons.school_rounded),
                      label: 'Élèves',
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
          const SizedBox(height: 32),
          const Icon(Icons.school_rounded, size: 46, color: Colors.white),
          const SizedBox(height: 10),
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
            style: TextStyle(color: Colors.white70, fontSize: 11, letterSpacing: 2),
          ),
          const SizedBox(height: 28),
          Expanded(
            child: ListView.builder(
              itemCount: menuItems.length,
              itemBuilder: (context, index) {
                final active = selectedIndex == index;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                  child: ListTile(
                    selected: active,
                    selectedTileColor: const Color(0xFF2469A6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    leading: Icon(menuIcons[index], color: Colors.white),
                    title: Text(
                      menuItems[index],
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                    ),
                    onTap: () => setState(() => selectedIndex = index),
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
              style: TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 17),
      color: Colors.white,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Cecilia School Manager',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF12345A),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  menuItems[selectedIndex],
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => _showMessage('Aucune nouvelle notification.'),
            icon: const Icon(Icons.notifications_none_rounded),
          ),
          const SizedBox(width: 8),
          const CircleAvatar(
            backgroundColor: Color(0xFFE3EFFB),
            child: Icon(Icons.person, color: Color(0xFF1769AA)),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (selectedIndex == 0) return _buildDashboard();
    if (selectedIndex == 1) return _buildStudentsPage();
    return _buildComingSoon();
  }

  Widget _buildDashboard() {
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
          const SizedBox(height: 24),
          _buildStatistics(),
          const SizedBox(height: 28),
          const Text(
            'Gestion de l’établissement',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 15),
          _buildQuickActions(),
          const SizedBox(height: 26),
          _buildAcademicCard(),
          const SizedBox(height: 22),
          const Center(
            child: Text(
              'CECILIA SCHOOL MANAGER • VERSION 1.1',
              style: TextStyle(fontSize: 10, color: Colors.grey, letterSpacing: 1),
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
        return GridView.count(
          crossAxisCount: columns,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.55,
          children: [
            _statCard('Élèves', '${students.length}', Icons.school_rounded, Colors.blue),
            _statCard('Enseignants', '0', Icons.people_rounded, Colors.green),
            _statCard('Classes', '0', Icons.meeting_room_rounded, Colors.orange),
            _statCard('Paiements', '0 FCFA', Icons.payments_rounded, Colors.purple),
          ],
        );
      },
    );
  }

  Widget _statCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.035), blurRadius: 10),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, color: color, size: 25),
          Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          Text(title, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    final actions = [
      ('Inscrire un élève', Icons.person_add_alt_1_rounded, 1),
      ('Consulter les élèves', Icons.list_alt_rounded, 1),
      ('Gestion des enseignants', Icons.people_alt_rounded, 2),
      ('Gestion des paiements', Icons.account_balance_wallet_rounded, 6),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: actions.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 2.0,
      ),
      itemBuilder: (context, index) {
        final action = actions[index];
        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => selectedIndex = action.$3),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE5EAF1)),
              ),
              child: Row(
                children: [
                  Icon(action.$2, color: const Color(0xFF1769AA)),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      action.$1,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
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
          colors: [Color(0xFF1769AA), Color(0xFF12345A)],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.calendar_month_rounded, color: Colors.white, size: 30),
          SizedBox(height: 12),
          Text(
            'Année scolaire 2026 - 2027',
            style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 8),
          Text(
            'Bienvenue sur votre plateforme de gestion scolaire.',
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildStudentsPage() {
    return StudentsPage(
      students: students,
      onAdd: () => _openStudentForm(),
      onEdit: (student) => _openStudentForm(student: student),
      onDelete: _confirmDelete,
      onDetails: _showStudentDetails,
    );
  }

  Widget _buildComingSoon() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.construction_rounded, size: 65, color: Color(0xFF1769AA)),
            const SizedBox(height: 15),
            Text(
              menuItems[selectedIndex],
              style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Ce module sera développé dans une prochaine étape.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}

class StudentsPage extends StatefulWidget {
  final List<Student> students;
  final VoidCallback onAdd;
  final ValueChanged<Student> onEdit;
  final ValueChanged<Student> onDelete;
  final ValueChanged<Student> onDetails;

  const StudentsPage({
    super.key,
    required this.students,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    required this.onDetails,
  });

  @override
  State<StudentsPage> createState() => _StudentsPageState();
}

class _StudentsPageState extends State<StudentsPage> {
  final TextEditingController searchController = TextEditingController();
  String selectedClass = 'Toutes les classes';

  static const List<String> classFilters = [
    'Toutes les classes',
    'Petite section',
    'Moyenne section',
    'Grande section',
    'Sil',
    'CP',
    'CE1',
    'CE2',
    'CM1',
    'CM2',
    '6e',
    '5e',
    '4e',
    '3e',
    '2nde',
    '1ère',
    'Terminale',
  ];

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = searchController.text.trim().toLowerCase();
    final filtered = widget.students.where((student) {
      final matchesSearch = query.isEmpty ||
          student.nom.toLowerCase().contains(query) ||
          student.prenom.toLowerCase().contains(query) ||
          student.matricule.toLowerCase().contains(query) ||
          student.telephoneParent.toLowerCase().contains(query);
      final matchesClass = selectedClass == 'Toutes les classes' ||
          student.classe == selectedClass;
      return matchesSearch && matchesClass;
    }).toList();

    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Gestion des élèves',
                      style: TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF12345A),
                      ),
                    ),
                    SizedBox(height: 5),
                    Text('Inscription, recherche et suivi des élèves',
                        style: TextStyle(color: Colors.grey, fontSize: 12)),
                  ],
                ),
              ),
              if (MediaQuery.of(context).size.width >= 520)
                FilledButton.icon(
                  onPressed: widget.onAdd,
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Nouvel élève'),
                ),
            ],
          ),
          if (MediaQuery.of(context).size.width < 520) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: widget.onAdd,
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('Inscrire un nouvel élève'),
              ),
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'Rechercher un nom, matricule ou téléphone',
                    prefixIcon: Icon(Icons.search),
                    contentPadding: EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: MediaQuery.of(context).size.width < 520 ? 125 : 180,
                child: DropdownButtonFormField<String>(
                  initialValue: selectedClass,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Classe'),
                  items: classFilters
                      .map((value) => DropdownMenuItem(
                            value: value,
                            child: Text(value, overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (value) {
                    if (value != null) setState(() => selectedClass = value);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Text(
                '${filtered.length} élève(s)',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () {
                  searchController.clear();
                  setState(() => selectedClass = 'Toutes les classes');
                },
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Réinitialiser'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: filtered.isEmpty
                ? _emptyState(query.isNotEmpty || selectedClass != 'Toutes les classes')
                : ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final student = filtered[index];
                      return Card(
                        color: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                          side: const BorderSide(color: Color(0xFFE7ECF2)),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          leading: CircleAvatar(
                            backgroundColor: const Color(0xFFE3EFFB),
                            child: Text(
                              student.prenom.isEmpty ? '?' : student.prenom[0].toUpperCase(),
                              style: const TextStyle(
                                color: Color(0xFF1769AA),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(
                            '${student.nom.toUpperCase()} ${student.prenom}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          subtitle: Text(
                            '${student.matricule} • ${student.classe}\nParent : ${student.nomParent}',
                            style: const TextStyle(fontSize: 11, height: 1.5),
                          ),
                          isThreeLine: true,
                          onTap: () => widget.onDetails(student),
                          trailing: PopupMenuButton<String>(
                            onSelected: (value) {
                              if (value == 'details') widget.onDetails(student);
                              if (value == 'edit') widget.onEdit(student);
                              if (value == 'delete') widget.onDelete(student);
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem(value: 'details', child: Text('Voir la fiche')),
                              PopupMenuItem(value: 'edit', child: Text('Modifier')),
                              PopupMenuItem(value: 'delete', child: Text('Supprimer')),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(bool noResults) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            noResults ? Icons.search_off_rounded : Icons.school_outlined,
            size: 62,
            color: Colors.blueGrey.shade200,
          ),
          const SizedBox(height: 12),
          Text(
            noResults ? 'Aucun résultat trouvé' : 'Aucun élève enregistré',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(
            noResults
                ? 'Essayez un autre nom, matricule ou une autre classe.'
                : 'Inscrivez votre premier élève pour commencer.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
