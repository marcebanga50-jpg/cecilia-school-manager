import 'package:material_ui/material_ui.dart';
import '../database/database_helper.dart';

class LocalManagementPage extends StatefulWidget {
  final String title;
  final String table;
  const LocalManagementPage({super.key, required this.title, required this.table});

  @override
  State<LocalManagementPage> createState() => _LocalManagementPageState();
}

class _LocalManagementPageState extends State<LocalManagementPage> {
  final db = DatabaseHelper.instance;
  List<Map<String, Object?>> rows = [];
  bool loading = true;
  String search = '';

  static const Map<String, List<(String, String, bool)>> fields = {
    'classes': [('class_name', 'Nom de la classe', false), ('level', 'Niveau', false), ('academic_year', 'Année scolaire', false), ('room', 'Salle', false)],
    'students': [('matricule', 'Matricule', false), ('first_name', 'Prénom', false), ('last_name', 'Nom', false), ('gender', 'Sexe', false), ('birth_date', 'Date de naissance (AAAA-MM-JJ)', false), ('parent_name', 'Nom du parent', false), ('parent_phone', 'Téléphone du parent', false), ('address', 'Adresse', false), ('enrollment_date', 'Date d’inscription (AAAA-MM-JJ)', false), ('status', 'Statut', false)],
    'subjects': [('subject_name', 'Nom de la matière', false), ('coefficient', 'Coefficient', true)],
    'teachers': [('first_name', 'Prénom', false), ('last_name', 'Nom', false), ('gender', 'Sexe', false), ('phone', 'Téléphone', false), ('email', 'E-mail', false), ('specialty', 'Spécialité', false), ('address', 'Adresse', false)],
    'staff': [('first_name', 'Prénom', false), ('last_name', 'Nom', false), ('position', 'Fonction', false), ('phone', 'Téléphone', false), ('email', 'E-mail', false), ('salary', 'Salaire', true), ('status', 'Statut', false)],
  };

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    setState(() => loading = true);
    try {
      final result = await db.getAll(widget.table, orderBy: 'id DESC');
      if (mounted) setState(() { rows = result; loading = false; });
    } catch (e) {
      if (mounted) setState(() => loading = false);
      message('Erreur de lecture : $e');
    }
  }

  void message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> edit([Map<String, Object?>? row]) async {
    final definitions = fields[widget.table]!;
    final controllers = <String, TextEditingController>{};
    for (final f in definitions) { controllers[f.$1] = TextEditingController(text: row?[f.$1]?.toString() ?? ''); }
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(row == null ? 'Nouvel enregistrement' : 'Modifier'),
        content: SizedBox(width: 460, child: Form(
          key: formKey,
          child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: definitions.map((f) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextFormField(
              controller: controllers[f.$1],
              keyboardType: f.$3 ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
              decoration: InputDecoration(labelText: f.$2, border: const OutlineInputBorder()),
              validator: (v) => (f.$1 == 'matricule' || f.$1 == 'first_name' || f.$1 == 'last_name' || f.$1 == 'class_name') && (v == null || v.trim().isEmpty) ? 'Champ obligatoire' : null,
            ),
          )).toList())),
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Annuler')),
          FilledButton(onPressed: () { if (formKey.currentState!.validate()) Navigator.pop(dialogContext, true); }, child: const Text('Enregistrer')),
        ],
      ),
    );
    if (saved == true) {
      try {
        final values = <String, Object?>{};
        for (final f in definitions) {
          final raw = controllers[f.$1]!.text.trim();
          values[f.$1] = f.$3 ? (double.tryParse(raw) ?? 0) : (raw.isEmpty ? null : raw);
        }
        if (row == null) { await db.insert(widget.table, values); }
        else { await db.update(widget.table, values, where: 'id = ?', whereArgs: [row['id']]); }
        message('Enregistrement sauvegardé sur cet appareil.');
        await load();
      } catch (e) { message('Échec de sauvegarde : $e'); }
    }
    for (final c in controllers.values) { c.dispose(); }
  }

  Future<void> remove(Map<String, Object?> row) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Confirmer la suppression'),
      content: const Text('Cette suppression est définitive. Continuer ?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
      ],
    ));
    if (ok == true) {
      try {
        await db.delete(widget.table, where: 'id = ?', whereArgs: [row['id']]);
        message('Enregistrement supprimé.');
        await load();
      } catch (e) { message('Suppression impossible : $e'); }
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = rows.where((r) => r.values.any((v) => (v ?? '').toString().toLowerCase().contains(search.toLowerCase()))).toList();
    return Scaffold(
      appBar: AppBar(title: Text(widget.title), actions: [IconButton(tooltip: 'Actualiser', onPressed: load, icon: const Icon(Icons.refresh))]),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => edit(), icon: const Icon(Icons.add), label: const Text('Ajouter')),
      body: Column(children: [
        Padding(padding: const EdgeInsets.all(16), child: TextField(
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'Rechercher', border: OutlineInputBorder()),
          onChanged: (v) => setState(() => search = v),
        )),
        Expanded(child: loading ? const Center(child: CircularProgressIndicator()) : visible.isEmpty
          ? const Center(child: Text('Aucun enregistrement. Appuyez sur Ajouter pour commencer.'))
          : ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 80),
            itemCount: visible.length,
            itemBuilder: (context, index) {
              final r = visible[index];
              final title = widget.table == 'classes' ? (r['class_name'] ?? 'Classe').toString() : widget.table == 'subjects' ? (r['subject_name'] ?? 'Matière').toString() : '${r['first_name'] ?? ''} ${r['last_name'] ?? ''}'.trim();
              final subtitle = widget.table == 'classes' ? '${r['level'] ?? ''} • ${r['academic_year'] ?? ''}' : widget.table == 'subjects' ? 'Coefficient : ${r['coefficient'] ?? 1}' : '${r['matricule'] ?? r['position'] ?? r['specialty'] ?? r['phone'] ?? ''}';
              return Card(child: ListTile(
                leading: CircleAvatar(child: Text(title.isEmpty ? '?' : title[0].toUpperCase())),
                title: Text(title.isEmpty ? 'Sans nom' : title),
                subtitle: Text(subtitle),
                onTap: () => edit(r),
                trailing: PopupMenuButton<String>(
                  onSelected: (v) => v == 'edit' ? edit(r) : remove(r),
                  itemBuilder: (_) => const [PopupMenuItem(value: 'edit', child: Text('Modifier')), PopupMenuItem(value: 'delete', child: Text('Supprimer'))],
                ),
              ));
            },
          )),
      ]),
    );
  }
}
