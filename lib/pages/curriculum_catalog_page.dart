import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CurriculumCatalogPage extends StatefulWidget {
  const CurriculumCatalogPage({super.key});

  @override
  State<CurriculumCatalogPage> createState() => _CurriculumCatalogPageState();
}

class _CurriculumCatalogPageState extends State<CurriculumCatalogPage> {
  final SupabaseClient _catalogClient = SupabaseClient(
    'https://rkvqehpztpdkbggydpjn.supabase.co',
    'sb_publishable_XBdnppn8Oowye30kEFNpjA_t_Spe629',
  );
  late Future<List<Map<String, dynamic>>> _future;
  String _subsystem = 'Tous';
  String _order = 'Tous';
  String _className = 'Toutes';
  String _search = '';

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final all = <Map<String, dynamic>>[];
    var start = 0;
    const pageSize = 1000;
    while (true) {
      final rows = await _catalogClient
          .from('curriculum_programs')
          .select('id, subsystem, education_order, level_name, class_name, '
              'stream_name, specialty_name, subject_name, language_code, '
              'authority_name, source_title, verification_status')
          .order('education_order')
          .order('subsystem')
          .order('class_name')
          .order('stream_name')
          .order('subject_name')
          .range(start, start + pageSize - 1);
      final page = List<Map<String, dynamic>>.from(rows);
      all.addAll(page);
      if (page.length < pageSize) break;
      start += pageSize;
    }
    return all;
  }

  String _labelOrder(String value) {
    switch (value) {
      case 'nursery':
        return 'Maternelle';
      case 'primary':
        return 'Primaire';
      case 'secondary_general':
        return 'Secondaire général';
      case 'secondary_technical':
        return 'Secondaire technique';
      case 'vocational':
        return 'Formation professionnelle';
      default:
        return value;
    }
  }

  String _labelSubsystem(String value) =>
      value == 'francophone' ? 'Francophone' : 'Anglophone';

  void _reload() {
    setState(() => _future = _load());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Catalogue scolaire camerounais'),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off, size: 48),
                    const SizedBox(height: 12),
                    const Text(
                      'Chargement du catalogue impossible',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(snapshot.error.toString(),
                        textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _reload,
                      child: const Text('Réessayer'),
                    ),
                  ],
                ),
              ),
            );
          }

          final all = snapshot.data ?? <Map<String, dynamic>>[];
          final orders = <String>{};
          final subsystems = <String>{};
          final classes = <String>{};
          for (final row in all) {
            orders.add(row['education_order']?.toString() ?? '');
            subsystems.add(row['subsystem']?.toString() ?? '');
          }

          var filtered = all.where((row) {
            final order = row['education_order']?.toString() ?? '';
            final subsystem = row['subsystem']?.toString() ?? '';
            final className = row['class_name']?.toString() ?? '';
            if (_order != 'Tous' && order != _order) return false;
            if (_subsystem != 'Tous' && subsystem != _subsystem) return false;
            if (_className != 'Toutes' && className != _className) return false;
            final query = _search.trim().toLowerCase();
            if (query.isNotEmpty) {
              final searchable = [
                row['class_name'],
                row['stream_name'],
                row['specialty_name'],
                row['subject_name'],
              ].join(' ').toLowerCase();
              if (!searchable.contains(query)) return false;
            }
            return true;
          }).toList();

          classes.addAll(all
              .where((row) => _order == 'Tous' ||
                  row['education_order']?.toString() == _order)
              .where((row) => _subsystem == 'Tous' ||
                  row['subsystem']?.toString() == _subsystem)
              .map((row) => row['class_name']?.toString() ?? '')
              .where((value) => value.isNotEmpty));

          final groups = <String, List<Map<String, dynamic>>>{};
          for (final row in filtered) {
            final key = [
              row['education_order'] ?? '',
              row['subsystem'] ?? '',
              row['class_name'] ?? '',
              row['stream_name'] ?? '',
              row['specialty_name'] ?? '',
            ].join('|');
            groups.putIfAbsent(key, () => []).add(row);
          }

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Column(
                  children: [
                    TextField(
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        labelText: 'Rechercher une classe, filière ou matière',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (value) => setState(() => _search = value),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _subsystem,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Sous-système',
                              border: OutlineInputBorder(),
                              contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 12),
                            ),
                            items: [
                              const DropdownMenuItem(
                                  value: 'Tous', child: Text('Tous')),
                              ...subsystems.where((e) => e.isNotEmpty).map(
                                    (e) => DropdownMenuItem(
                                      value: e,
                                      child: Text(_labelSubsystem(e)),
                                    ),
                                  ),
                            ],
                            onChanged: (value) => setState(() {
                              _subsystem = value ?? 'Tous';
                              _className = 'Toutes';
                            }),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _order,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Enseignement',
                              border: OutlineInputBorder(),
                              contentPadding: EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 12),
                            ),
                            items: [
                              const DropdownMenuItem(
                                  value: 'Tous', child: Text('Tous')),
                              ...orders.where((e) => e.isNotEmpty).map(
                                    (e) => DropdownMenuItem(
                                      value: e,
                                      child: Text(_labelOrder(e)),
                                    ),
                                  ),
                            ],
                            onChanged: (value) => setState(() {
                              _order = value ?? 'Tous';
                              _className = 'Toutes';
                            }),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: _className,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Classe / niveau',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        const DropdownMenuItem(
                            value: 'Toutes', child: Text('Toutes les classes')),
                        ...classes.map((e) => DropdownMenuItem(
                              value: e,
                              child: Text(e),
                            )),
                      ],
                      onChanged: (value) =>
                          setState(() => _className = value ?? 'Toutes'),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Row(
                  children: [
                    Text(
                      '${filtered.length} matières affichées',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => setState(() {
                        _subsystem = 'Tous';
                        _order = 'Tous';
                        _className = 'Toutes';
                        _search = '';
                      }),
                      child: const Text('Effacer les filtres'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: groups.isEmpty
                    ? const Center(
                        child: Text('Aucune matière ne correspond aux filtres.'))
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
                        children: groups.entries.map((entry) {
                          final rows = entry.value;
                          final first = rows.first;
                          final stream = first['stream_name']?.toString() ?? '';
                          final specialty =
                              first['specialty_name']?.toString() ?? '';
                          final status = first['verification_status']
                                  ?.toString() ??
                              'draft';
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${first['class_name']}',
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    '${_labelOrder(first['education_order'].toString())} • '
                                    '${_labelSubsystem(first['subsystem'].toString())}'
                                    '${stream.isNotEmpty ? ' • $stream' : ''}',
                                    style: TextStyle(
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                  if (specialty.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text('Spécialité : $specialty'),
                                  ],
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: rows
                                        .map((row) => Chip(
                                              label: Text(
                                                row['subject_name'].toString(),
                                              ),
                                              visualDensity:
                                                  VisualDensity.compact,
                                            ))
                                        .toList(),
                                  ),
                                  const SizedBox(height: 6),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      status == 'approved'
                                          ? 'Programme approuvé'
                                          : status == 'verified'
                                              ? 'Vérifié'
                                              : 'En attente de vérification',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: status == 'approved'
                                            ? Colors.green.shade700
                                            : Colors.orange.shade800,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
