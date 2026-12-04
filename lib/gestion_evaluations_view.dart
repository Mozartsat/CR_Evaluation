import 'package:flutter/material.dart';
import 'employee_repository.dart';

// --- DONNÉES DES CRITÈRES (mêmes options que score_view.dart /
// evaluation_personnel_view.dart) — nécessaires pour reconstruire un
// éditeur d'évaluation cohérent avec ce qui a été saisi à l'origine.
const List<Map<String, dynamic>> _kCriteria = [
  {
    'title': 'Ponctualité',
    'options': [
      {'text': 'H+7 à 15mn', 'emoji': '😴', 'score': 0.0},
      {'text': 'retardataire briefing', 'emoji': '😴', 'score': 0.0},
      {'text': 'absent briefing', 'emoji': '😴', 'score': 0.0},
      {'text': 'MEP non respectée', 'emoji': '😴', 'score': 0.0},
      {'text': 'H-1 à 6mn', 'emoji': '😐', 'score': 1.5},
      {'text': 'H-2 à 15mn', 'emoji': '😊', 'score': 2.5},
      {'text': 'H-15 à -30mn', 'emoji': '😃', 'score': 3.0},
    ],
  },
  {
    'title': 'Tenue de travail',
    'options': [
      {'text': 'Sale', 'emoji': '😖', 'score': 0.0},
      {'text': 'Mal propre', 'emoji': '😕', 'score': 1.0},
      {'text': 'code vestimentaire non respecté', 'emoji': '😕', 'score': 1.0},
      {'text': 'non port cravate', 'emoji': '😐', 'score': 2.0},
      {'text': 'non port foulard', 'emoji': '😐', 'score': 2.0},
      {'text': 'Propre', 'emoji': '😊', 'score': 3.0},
      {'text': 'Très propre', 'emoji': '😃', 'score': 3.5},
    ],
  },
  {
    'title': 'Comportement',
    'options': [
      {'text': 'Indiscipliné', 'emoji': '😠', 'score': 0.0},
      {'text': 'accro téléphone', 'emoji': '📱😠', 'score': 0.0},
      {'text': 'nerveux', 'emoji': '😤', 'score': 0.0},
      {'text': 'désertion poste', 'emoji': '😠', 'score': 0.0},
      {'text': 'Répartition non respectée', 'emoji': '😕', 'score': 0.5},
      {'text': 'Boudeur', 'emoji': '😒', 'score': 0.5},
      {'text': 'Poli', 'emoji': '😊', 'score': 2.0},
      {'text': 'respectueux', 'emoji': '😊', 'score': 2.0},
      {'text': 'Dynamique', 'emoji': '😄', 'score': 3.5},
      {'text': 'Motivé', 'emoji': '😄', 'score': 3.5},
      {'text': 'Déterminé', 'emoji': '😄', 'score': 3.5},
      {'text': 'très regardant', 'emoji': '😄', 'score': 3.5},
      {'text': 'Irreprochable', 'emoji': '😇', 'score': 4.5},
    ],
  },
  {
    'title': 'Maîtrise de poste',
    'options': [
      {'text': 'Dossier mal fait', 'emoji': '😞', 'score': 0.5},
      {'text': 'vol non finalisé', 'emoji': '😞', 'score': 0.5},
      {'text': 'non respect consignes', 'emoji': '😞', 'score': 0.5},
      {'text': 'non respect procédures', 'emoji': '😞', 'score': 0.5},
      {'text': 'très lent', 'emoji': '😞', 'score': 0.5},
      {'text': 'non maîtrise DCS', 'emoji': '😕', 'score': 1.0},
      {'text': 'Méthodique', 'emoji': '😐', 'score': 1.0},
      {'text': 'respect consignes', 'emoji': '😊', 'score': 3.0},
      {'text': 'respect procédures', 'emoji': '😊', 'score': 3.0},
      {'text': 'maîtrise DCS', 'emoji': '😊', 'score': 3.0},
      {'text': 'Maîtrise procédures', 'emoji': '😊', 'score': 3.0},
      {'text': 'Dur à la tâche', 'emoji': '😄', 'score': 3.5},
      {'text': 'Compétent', 'emoji': '😃', 'score': 4.5},
      {'text': 'Excellent', 'emoji': '😍', 'score': 4.5},
    ],
  },
  {
    'title': "Esprit d'initiative",
    'options': [
      {'text': 'Vol mal préparé', 'emoji': '😞', 'score': 0.0},
      {'text': 'Agent décevant', 'emoji': '😞', 'score': 0.0},
      {'text': 'Rêveur', 'emoji': '😴', 'score': 0.5},
      {'text': 'Aucune initiative', 'emoji': '😐', 'score': 1.0},
      {'text': 'Aucune implication', 'emoji': '😐', 'score': 1.0},
      {'text': 'vol bien préparé', 'emoji': '😊', 'score': 2.5},
      {'text': 'bonne anticipation', 'emoji': '😊', 'score': 2.5},
      {'text': "Prise d'initiatives", 'emoji': '😄', 'score': 3.5},
      {'text': 'Impliqué', 'emoji': '😄', 'score': 3.5},
      {'text': 'Proactif', 'emoji': '😄', 'score': 3.5},
      {'text': 'Très impliqué', 'emoji': '😃', 'score': 4.5},
      {'text': 'Bcp de propositions', 'emoji': '😃', 'score': 4.5},
      {'text': 'Excellente anticipation', 'emoji': '😍', 'score': 4.5},
    ],
  },
];

/// Libellés de choix "Ponctualité" comptabilisés comme un retard (même
/// liste que director_dashboard_view.dart / score_view.dart).
const Set<String> _kChoixRetard = {
  'h+7 à 15mn',
  'au dela de 15mn',
  'au delà de 15mn',
  'au-delà de 15mn',
};

const List<String> _kServices = ['Passage', 'Ops', 'Piste', 'Fret', 'Garage'];

const List<String> _kMonthNames = [
  'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
  'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre',
];

class GestionEvaluationsView extends StatefulWidget {
  const GestionEvaluationsView({super.key});

  @override
  State<GestionEvaluationsView> createState() => _GestionEvaluationsViewState();
}

class _GestionEvaluationsViewState extends State<GestionEvaluationsView> {
  String _selectedVille = 'PNR';
  // Ensembles vides = "Tous" (aucun filtre appliqué sur ce critère).
  final Set<int> _selectedMonths = {};
  final Set<String> _selectedServices = {};
  DateTime? _selectedDate;

  bool _isLoading = false;
  String? _error;
  List<Map<String, dynamic>> _evaluations = [];

  @override
  void initState() {
    super.initState();
    _charger();
  }

  /// Récupère TOUTES les évaluations de la ville sélectionnée depuis
  /// Supabase (un seul aller-retour réseau) ; les filtres mois/jour/service
  /// sont ensuite appliqués localement dans [_filtrees], pour permettre des
  /// sélections multiples fluides sans re-requêter à chaque clic de chip.
  Future<void> _charger() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final rows = await EmployeeRepository.instance.rechercherEvaluations(
        ville: _selectedVille,
      );
      if (!mounted) return;
      setState(() => _evaluations = rows);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = "$e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// La jointure `agents!inner(...)` de rechercherEvaluations peut revenir
  /// sous forme de Map ou de List à un élément selon la version du client
  /// Supabase — même précaution que rechercherSessionsEvaluation côté
  /// repository.
  Map<String, dynamic>? _agentOf(Map<String, dynamic> row) {
    final raw = row['agents'];
    if (raw is List && raw.isNotEmpty) return Map<String, dynamic>.from(raw.first as Map);
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return null;
  }

  int? _retardMinutesFromRow(Map<String, dynamic> row) {
    final items = row['items_evalues'] as List? ?? [];
    final item = items.firstWhere(
      (it) => it['critere']?.toString().toLowerCase() == 'ponctualité',
      orElse: () => null,
    );
    if (item == null) return null;
    final choix = item['choix']?.toString().trim().toLowerCase() ?? '';
    if (!_kChoixRetard.contains(choix)) return null;
    final minutes = item['retard_minutes'];
    if (minutes == null) return null;
    return (minutes as num).toInt();
  }

  List<Map<String, dynamic>> get _filtrees {
    final list = _evaluations.where((row) {
      final agent = _agentOf(row);
      final service = (agent?['service'] ?? '').toString();
      if (_selectedServices.isNotEmpty && !_selectedServices.contains(service)) {
        return false;
      }
      final rawDate = (row['date_evaluation'] ?? '').toString();
      final date = DateTime.tryParse(rawDate);
      if (_selectedDate != null) {
        if (date == null ||
            date.year != _selectedDate!.year ||
            date.month != _selectedDate!.month ||
            date.day != _selectedDate!.day) {
          return false;
        }
      } else if (_selectedMonths.isNotEmpty) {
        if (date == null || !_selectedMonths.contains(date.month)) return false;
      }
      return true;
    }).toList();
    list.sort((a, b) =>
        (b['date_evaluation'] ?? '').toString().compareTo((a['date_evaluation'] ?? '').toString()));
    return list;
  }

  String _formatDate(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    return "${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}";
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFiltres(),
        const SizedBox(height: 16),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator(color: Colors.purpleAccent))
              : _error != null
                  ? Center(
                      child: Text('Erreur : $_error', style: const TextStyle(color: Colors.redAccent)),
                    )
                  : _buildListe(),
        ),
      ],
    );
  }

  Widget _buildFiltres() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.location_city, size: 16, color: Colors.purpleAccent),
              const SizedBox(width: 8),
              const Text("Ville :", style: TextStyle(color: Colors.white54, fontSize: 12)),
              const SizedBox(width: 10),
              ...['PNR', 'BZV'].map((v) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(v),
                      selected: _selectedVille == v,
                      onSelected: (_) {
                        setState(() => _selectedVille = v);
                        _charger();
                      },
                      backgroundColor: const Color(0xFF16122D),
                      selectedColor: Colors.purpleAccent.withOpacity(0.25),
                      labelStyle: TextStyle(
                        color: _selectedVille == v ? Colors.purpleAccent : Colors.white54,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: BorderSide(color: _selectedVille == v ? Colors.purpleAccent : Colors.white12),
                      ),
                    ),
                  )),
              const Spacer(),
              Text(
                "${_filtrees.length} évaluation${_filtrees.length > 1 ? 's' : ''}",
                style: const TextStyle(color: Colors.white38, fontSize: 12),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: _charger,
                icon: const Icon(Icons.refresh, color: Colors.purpleAccent, size: 18),
                tooltip: "Actualiser",
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text("Mois :", style: TextStyle(color: Colors.white54, fontSize: 12)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _filterChip(
                      label: "Tous",
                      selected: _selectedMonths.isEmpty,
                      onTap: () => setState(() => _selectedMonths.clear()),
                    ),
                    ...List.generate(12, (i) => i + 1).map((m) => _filterChip(
                          label: _kMonthNames[m - 1],
                          selected: _selectedMonths.contains(m),
                          onTap: () => setState(() {
                            if (_selectedMonths.contains(m)) {
                              _selectedMonths.remove(m);
                            } else {
                              _selectedMonths.add(m);
                            }
                          }),
                        )),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text("Services :", style: TextStyle(color: Colors.white54, fontSize: 12)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _filterChip(
                      label: "Tous",
                      selected: _selectedServices.isEmpty,
                      onTap: () => setState(() => _selectedServices.clear()),
                    ),
                    ..._kServices.map((s) => _filterChip(
                          label: s,
                          selected: _selectedServices.contains(s),
                          onTap: () => setState(() {
                            if (_selectedServices.contains(s)) {
                              _selectedServices.remove(s);
                            } else {
                              _selectedServices.add(s);
                            }
                          }),
                        )),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.event, size: 16, color: Colors.purpleAccent),
              const SizedBox(width: 8),
              const Text("Jour précis :", style: TextStyle(color: Colors.white54, fontSize: 12)),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: _selectedDate ?? DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now().add(const Duration(days: 3650)),
                    builder: (context, child) => Theme(
                      data: Theme.of(context).copyWith(
                        colorScheme: const ColorScheme.dark(
                          primary: Colors.purpleAccent,
                          onPrimary: Colors.white,
                          surface: Color(0xFF16122D),
                          onSurface: Colors.white,
                        ),
                      ),
                      child: child!,
                    ),
                  );
                  if (date != null) setState(() => _selectedDate = date);
                },
                icon: const Icon(Icons.calendar_today, size: 14, color: Colors.purpleAccent),
                label: Text(
                  _selectedDate == null
                      ? "Choisir une date"
                      : "${_selectedDate!.day.toString().padLeft(2, '0')}/${_selectedDate!.month.toString().padLeft(2, '0')}/${_selectedDate!.year}",
                  style: const TextStyle(color: Colors.purpleAccent, fontSize: 12),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.purpleAccent),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              if (_selectedDate != null) ...[
                const SizedBox(width: 6),
                IconButton(
                  onPressed: () => setState(() => _selectedDate = null),
                  icon: const Icon(Icons.close, size: 16, color: Colors.white38),
                  tooltip: "Retirer le filtre jour",
                ),
              ],
              if (_selectedDate != null) ...[
                const SizedBox(width: 4),
                const Text(
                  "(prioritaire sur le filtre mois)",
                  style: TextStyle(color: Colors.white24, fontSize: 11),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _filterChip({required String label, required bool selected, required VoidCallback onTap}) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      backgroundColor: const Color(0xFF16122D),
      selectedColor: Colors.purpleAccent.withOpacity(0.25),
      checkmarkColor: Colors.purpleAccent,
      labelStyle: TextStyle(
        color: selected ? Colors.purpleAccent : Colors.white54,
        fontSize: 11,
        fontWeight: FontWeight.bold,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: selected ? Colors.purpleAccent : Colors.white12),
      ),
    );
  }

  Widget _buildListe() {
    final rows = _filtrees;
    if (rows.isEmpty) {
      return const Center(
        child: Text("Aucune évaluation pour ces filtres.", style: TextStyle(color: Colors.white38)),
      );
    }
    return ListView.separated(
      itemCount: rows.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) => _buildEvaluationTile(rows[index]),
    );
  }

  Widget _buildEvaluationTile(Map<String, dynamic> row) {
    final agent = _agentOf(row);
    final nom = "${agent?['nom'] ?? ''} ${agent?['prenom'] ?? ''}".trim();
    final service = (agent?['service'] ?? '—').toString();
    final score = (row['score'] as num?)?.toDouble() ?? 0.0;
    final retard = _retardMinutesFromRow(row);
    final dateStr = _formatDate((row['date_evaluation'] ?? '').toString());
    final evaluateur = (row['evaluateur'] ?? '—').toString();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF16122D),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: Colors.purpleAccent.withOpacity(0.15),
            child: Text(
              nom.isNotEmpty ? nom[0].toUpperCase() : '?',
              style: const TextStyle(color: Colors.purpleAccent, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nom.isEmpty ? '—' : nom,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 2),
                Text(
                  "$service • $dateStr • Éval. par $evaluateur",
                  style: const TextStyle(color: Colors.white38, fontSize: 11),
                ),
              ],
            ),
          ),
          if (retard != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.redAccent.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.redAccent.withOpacity(0.4)),
              ),
              child: Text(
                "retard : $retard min",
                style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 11),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Text(
            score.toStringAsFixed(1),
            style: const TextStyle(color: Colors.purpleAccent, fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(width: 10),
          IconButton(
            onPressed: () => _ouvrirEditionEvaluation(row),
            icon: const Icon(Icons.edit_outlined, size: 17, color: Colors.white54),
            tooltip: "Amender",
            constraints: const BoxConstraints(),
            padding: const EdgeInsets.all(6),
          ),
          IconButton(
            onPressed: () => _supprimerEvaluation(row),
            icon: const Icon(Icons.delete_outline, size: 17, color: Colors.redAccent),
            tooltip: "Supprimer",
            constraints: const BoxConstraints(),
            padding: const EdgeInsets.all(6),
          ),
        ],
      ),
    );
  }

  /// Ouvre l'éditeur d'évaluation : un dropdown par critère (pré-rempli sur
  /// le choix existant), un champ "retard en minutes" pour Ponctualité
  /// quand le choix sélectionné est un des libellés de retard, et un score
  /// total recalculé en direct. Aucune vérification de délai 48h ici : en
  /// tant qu'admin, cet écran outrepasse volontairement ce verrou (déjà
  /// réservé à l'écran "Déblocage évaluations" pour les reps/DEX).
  void _ouvrirEditionEvaluation(Map<String, dynamic> row) {
    final agent = _agentOf(row);
    final evaluationId = row['id'].toString();
    final existingItems = (row['items_evalues'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();

    final Map<String, String> selections = {};
    final Map<String, TextEditingController> retardCtrls = {};
    for (final c in _kCriteria) {
      final title = c['title'] as String;
      final existing = existingItems.firstWhere(
        (it) => (it['critere']?.toString() ?? '') == title,
        orElse: () => {},
      );
      final options = c['options'] as List;
      final choixExistant = existing['choix']?.toString();
      final valide = options.any((o) => o['text'] == choixExistant);
      selections[title] = valide ? choixExistant! : (options.first['text'] as String);
      if (title == 'Ponctualité') {
        retardCtrls[title] = TextEditingController(
          text: existing['retard_minutes']?.toString() ?? '',
        );
      }
    }

    bool enCours = false;
    String? erreur;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          double scoreCalcule() {
            double total = 0;
            for (final c in _kCriteria) {
              final title = c['title'] as String;
              final options = c['options'] as List;
              final opt = options.firstWhere((o) => o['text'] == selections[title]);
              total += (opt['score'] as num).toDouble();
            }
            return total;
          }

          Future<void> valider() async {
            setModalState(() {
              enCours = true;
              erreur = null;
            });
            try {
              final items = _kCriteria.map((c) {
                final title = c['title'] as String;
                final options = c['options'] as List;
                final opt = options.firstWhere((o) => o['text'] == selections[title]);
                final map = <String, dynamic>{
                  'critere': title,
                  'choix': selections[title],
                  'score': opt['score'],
                };
                if (title == 'Ponctualité') {
                  final txt = retardCtrls[title]!.text.trim();
                  final minutes = int.tryParse(txt);
                  if (minutes != null) map['retard_minutes'] = minutes;
                }
                return map;
              }).toList();

              await EmployeeRepository.instance.modifierEvaluation(
                evaluationId: evaluationId,
                scoreTotal: scoreCalcule(),
                items: items,
              );
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              _charger();
            } catch (e) {
              setModalState(() {
                enCours = false;
                erreur = "$e";
              });
            }
          }

          return AlertDialog(
            backgroundColor: const Color(0xFF16122D),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text(
              "Amender — ${agent?['nom'] ?? ''} ${agent?['prenom'] ?? ''}",
              style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
            ),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final c in _kCriteria) ...[
                      Text(c['title'] as String, style: const TextStyle(color: Colors.white54, fontSize: 11)),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: selections[c['title']],
                            isExpanded: true,
                            dropdownColor: const Color(0xFF16122D),
                            style: const TextStyle(color: Colors.white, fontSize: 13),
                            items: (c['options'] as List)
                                .map((o) => DropdownMenuItem<String>(
                                      value: o['text'] as String,
                                      child: Text("${o['emoji']} ${o['text']} (${o['score']})"),
                                    ))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setModalState(() => selections[c['title'] as String] = v);
                              }
                            },
                          ),
                        ),
                      ),
                      if (c['title'] == 'Ponctualité' &&
                          _kChoixRetard.contains(selections['Ponctualité']!.toLowerCase())) ...[
                        const SizedBox(height: 8),
                        TextField(
                          controller: retardCtrls['Ponctualité'],
                          keyboardType: TextInputType.number,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            labelText: "Retard (minutes)",
                            labelStyle: const TextStyle(color: Colors.white54),
                            filled: true,
                            fillColor: Colors.white.withOpacity(0.05),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                    ],
                    Text(
                      "Nouveau score total : ${scoreCalcule().toStringAsFixed(1)}",
                      style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    if (erreur != null) ...[
                      const SizedBox(height: 10),
                      Text(erreur!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: enCours ? null : () => Navigator.pop(ctx),
                child: const Text("Annuler", style: TextStyle(color: Colors.white70)),
              ),
              ElevatedButton(
                onPressed: enCours ? null : valider,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.purpleAccent),
                child: enCours
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text("ENREGISTRER"),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _supprimerEvaluation(Map<String, dynamic> row) async {
    final agent = _agentOf(row);
    final confirme = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16122D),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Supprimer cette évaluation ?", style: TextStyle(color: Colors.white, fontSize: 15)),
        content: Text(
          "${agent?['nom'] ?? ''} ${agent?['prenom'] ?? ''} — ${_formatDate((row['date_evaluation'] ?? '').toString())}\n"
          "Cette action est définitive.",
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Annuler", style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text("Supprimer"),
          ),
        ],
      ),
    );
    if (confirme != true) return;
    try {
      await EmployeeRepository.instance.supprimerEvaluation(evaluationId: row['id'].toString());
      _charger();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur : $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }
}