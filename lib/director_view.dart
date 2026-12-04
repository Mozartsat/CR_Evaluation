// lib/director_view.dart
import 'package:flutter/material.dart';
import 'employee_repository.dart';
import 'evaluation_unlock_view.dart';
import 'auth_manager.dart';
import 'login_screen.dart';
import 'change_password_dialog.dart';
import 'suivi_retards_view.dart';
import 'screens/conges/gestion_conges_screen.dart';
import 'services/conges_cache_service.dart';
import 'screens/module_selector_screen.dart';

class DirectorDashboardView extends StatefulWidget {
  final String targetCity;
  final VoidCallback? onBackToAdmin;
  final VoidCallback? onBackToModules;

  const DirectorDashboardView({
    super.key,
    required this.targetCity,
    this.onBackToAdmin,
    this.onBackToModules,
  });

  @override
  State<DirectorDashboardView> createState() => _DirectorDashboardViewState();
}

class _DirectorDashboardViewState extends State<DirectorDashboardView> {
  List<Map<String, dynamic>> _allAgents = [];
  bool _isLoading = true;
  String _selectedService = 'Tous';

  // Navigation des modules
  bool _showDeblocageEvaluations = false;
  bool _showSuiviRetards = false;
  bool _showConges = false;
  String _selectedCongesSubTab = 'Paramètres';
  bool _congesExpanded = true;

  // Garde GestionCongesView monté dès la première ouverture pour 0 ms au changement de menu
  bool _congesMounted = false;
  final GlobalKey<GestionCongesViewState> _congesKeyDex = GlobalKey<GestionCongesViewState>();

  String? _selectedMonthKey;
  bool _monthExplicitlySelected = false;
  bool _agentsRisqueExpanded = false;
  final _sidebarScrollCtrl = ScrollController();

  Map<String, dynamic>? _decisionForcee;
  String? _decisionMoisCleChargee;
  int? _quotaManuel;

  // ⚡ Cache des calculs lourds (recalculé uniquement quand _allAgents change, jamais dans build())
  List<String> _cachedMonthKeysDesc = [];
  final Map<String, Map<String, double>> _cachedMonthScoresByAgent = {};
  final Map<String, double> _cachedTotalScoreByAgent = {};
  final Map<String, Map<String, dynamic>> _cachedPonctualiteGlobalByAgent = {};
  Map<String, dynamic> _cachedPonctualiteGlobal = const {
    'totalPonctualite': 0,
    'totalRetards': 0,
    'tauxRetard': 0.0,
  };
  List<Map<String, dynamic>> _cachedAgentsAtRisk = [];

  static const List<String> _kMonthNamesShort = [
    'Jan', 'Fév', 'Mar', 'Avr', 'Mai', 'Juin',
    'Juil', 'Août', 'Sep', 'Oct', 'Nov', 'Déc',
  ];

  static const Set<String> _kChoixRetard = {
    'h+7 à 15mn',
    'au dela de 15mn',
    'au delà de 15mn',
    'au-delà de 15mn',
  };

  @override
  void initState() {
    super.initState();
    _loadData();
    _chargerQuotaManuel();
    EmployeeRepository.instance.addListener(_onRepositoryChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await AuthManager.refreshCurrentUser();
      if (mounted) setState(() {});
      if (AuthManager.canAccessModule('conges')) {
        CongesCacheService.instance.actualiserEnAttenteCount();
      }
    });
  }

  Future<void> _chargerQuotaManuel() async {
    try {
      final q = await EmployeeRepository.instance.getMaxJoursEvaluation();
      if (mounted) setState(() => _quotaManuel = q);
    } catch (_) {}
  }

  void _onRepositoryChanged() {
    if (!mounted) return;
    final all = EmployeeRepository.instance.employees
        .where((e) => e['ville'] == widget.targetCity)
        .toList();
    _recomputeStatsCache(all);
    setState(() {
      _allAgents = all;
    });
  }

  @override
  void dispose() {
    EmployeeRepository.instance.removeListener(_onRepositoryChanged);
    _sidebarScrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    await EmployeeRepository.instance.init();
    if (!mounted) return;

    final all = EmployeeRepository.instance.employees
        .where((e) => e['ville'] == widget.targetCity)
        .toList();
    _recomputeStatsCache(all);

    if (!mounted) return;
    setState(() {
      _allAgents = all;
      _isLoading = false;
    });
  }

  void _recomputeStatsCache(List<Map<String, dynamic>> agents) {
    _cachedMonthScoresByAgent.clear();
    _cachedTotalScoreByAgent.clear();
    _cachedPonctualiteGlobalByAgent.clear();

    final Set<String> allMonthKeys = {};
    int globalPonctualite = 0;
    int globalRetards = 0;
    final List<Map<String, dynamic>> atRisk = [];

    for (final agent in agents) {
      final id = agent['id'].toString();
      final evals = agent['evaluations'] as List? ?? [];
      final Map<String, double> monthTotals = {};
      double totalScore = 0.0;
      int totalPonc = 0;
      int totalRet = 0;
      final Map<String, int> retardsParTranche = {};

      for (final e in evals) {
        final score = double.tryParse(e['score']?.toString() ?? '0') ?? 0.0;
        totalScore += score;

        final rawDate = e['date_evaluation']?.toString() ?? '';
        if (rawDate.isNotEmpty) {
          final date = DateTime.tryParse(rawDate);
          if (date != null) {
            final key = '${date.year}-${date.month.toString().padLeft(2, '0')}';
            monthTotals[key] = (monthTotals[key] ?? 0) + score;
            allMonthKeys.add(key);
          }
        }

        final items = e['items_evalues'] as List? ?? [];
        for (final it in items) {
          if (it['critere']?.toString().toLowerCase() == 'ponctualité') {
            totalPonc++;
            final choix = it['choix']?.toString().trim() ?? '';
            if (_kChoixRetard.contains(choix.toLowerCase())) {
              totalRet++;
              retardsParTranche[choix] = (retardsParTranche[choix] ?? 0) + 1;
            }
            break;
          }
        }
      }

      _cachedMonthScoresByAgent[id] = monthTotals;
      _cachedTotalScoreByAgent[id] = totalScore;

      final double tauxRetard = totalPonc == 0 ? 0.0 : (totalRet / totalPonc) * 100;
      _cachedPonctualiteGlobalByAgent[id] = {
        'totalPonctualite': totalPonc,
        'totalRetards': totalRet,
        'tauxRetard': tauxRetard,
        'retardsParTranche': retardsParTranche,
      };

      globalPonctualite += totalPonc;
      globalRetards += totalRet;

      if (tauxRetard > 20 && monthTotals.length >= 3) {
        final keys = monthTotals.keys.toList()..sort();
        final last3 = keys.sublist(keys.length - 3);
        final m1 = monthTotals[last3[0]] ?? 0;
        final m2 = monthTotals[last3[1]] ?? 0;
        final m3 = monthTotals[last3[2]] ?? 0;
        if (m1 > m2 && m2 > m3) {
          atRisk.add(agent);
        }
      }
    }

    _cachedMonthKeysDesc = allMonthKeys.toList()..sort((a, b) => b.compareTo(a));
    _cachedPonctualiteGlobal = {
      'totalPonctualite': globalPonctualite,
      'totalRetards': globalRetards,
      'tauxRetard': globalPonctualite == 0 ? 0.0 : (globalRetards / globalPonctualite) * 100,
    };
    _cachedAgentsAtRisk = atRisk;
  }

  double _calculateScore(Map<String, dynamic> emp) {
    return _cachedTotalScoreByAgent[emp['id'].toString()] ?? 0.0;
  }

  Map<String, double> _scoresByMonth(Map<String, dynamic> agent) {
    return _cachedMonthScoresByAgent[agent['id'].toString()] ?? const {};
  }

  double _scoreForMonthAuto(Map<String, dynamic> agent, String? monthKey) {
    if (monthKey == null) return _calculateScore(agent);
    return _scoresByMonth(agent)[monthKey] ?? 0.0;
  }

  double _scoreForMonth(Map<String, dynamic> agent, String? monthKey) {
    final cle = monthKey ?? 'TOUS';
    if (_decisionForcee != null && _decisionMoisCleChargee == cle) {
      final agentIdForce = _decisionForcee!['agent_id']?.toString();
      if (agentIdForce == agent['id'].toString()) {
        final note = (_decisionForcee!['note_forcee'] as num?)?.toDouble();
        if (note != null) return note;
      }
    }
    return _scoreForMonthAuto(agent, monthKey);
  }

  Set<String> _distinctEvalDatesForPeriod(Map<String, dynamic> agent, String? monthKey) {
    final evals = agent['evaluations'] as List? ?? [];
    final dates = <String>{};
    for (final e in evals) {
      final rawDate = (e['date_evaluation'] ?? '').toString();
      if (rawDate.isEmpty) continue;
      if (monthKey == null) {
        dates.add(rawDate);
        continue;
      }
      if (rawDate.length >= 7 && rawDate.substring(0, 7) == monthKey) {
        dates.add(rawDate);
        continue;
      }
      final parsed = DateTime.tryParse(rawDate);
      if (parsed == null) continue;
      final key = '${parsed.year}-${parsed.month.toString().padLeft(2, '0')}';
      if (key == monthKey) dates.add(rawDate);
    }
    return dates;
  }

  String? _joursLabelForPeriod(Map<String, dynamic> agent, String? monthKey) {
    final dates = _distinctEvalDatesForPeriod(agent, monthKey);
    if (monthKey == null) {
      if (dates.isEmpty) return null;
      return "${dates.length} j. (cumul)";
    }
    final parts = monthKey.split('-');
    final quota = _quotaManuel ??
        (parts.length == 2
            ? EmployeeRepository.instance
                .quotaJoursEvaluationPourMois(int.parse(parts[0]), int.parse(parts[1]))
            : 0);
    if (dates.isEmpty && quota <= 0) return null;
    return "${dates.length}/$quota j.";
  }

  Widget _buildJoursBadge(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFFF8C00).withOpacity(0.15),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFFF8C00).withOpacity(0.6)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFFFF8C00),
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  List<Map<String, dynamic>> _topAgentsByServiceForMonth(String? monthKey) {
    const services = ['Passage', 'Ops', 'Piste', 'Fret', 'Garage'];
    final List<Map<String, dynamic>> toppers = [];
    for (final srv in services) {
      Map<String, dynamic>? best;
      double bestScore = -1;
      for (final a in _allAgents) {
        if (a['service'] != srv) continue;
        final sc = _scoreForMonth(a, monthKey);
        if (monthKey != null && sc <= 0) continue;
        if (best == null || sc > bestScore) {
          best = a;
          bestScore = sc;
        }
      }
      if (best != null) toppers.add(best);
    }
    return toppers;
  }

  bool _evalHasRetard(Map<String, dynamic> eval) {
    final items = eval['items_evalues'] as List? ?? [];
    final item = items.firstWhere(
      (it) => it['critere']?.toString().toLowerCase() == 'ponctualité',
      orElse: () => null,
    );
    if (item == null) return false;
    final choix = item['choix']?.toString().trim().toLowerCase() ?? '';
    return _kChoixRetard.contains(choix);
  }

  Map<String, dynamic> _ponctualiteStats(Map<String, dynamic> agent, [String? monthKey]) {
    if (monthKey == null) {
      return _cachedPonctualiteGlobalByAgent[agent['id'].toString()] ??
          const {
            'totalPonctualite': 0,
            'totalRetards': 0,
            'tauxRetard': 0.0,
            'retardsParTranche': <String, int>{},
          };
    }

    final evals = agent['evaluations'] as List? ?? [];
    int totalPonctualite = 0;
    int totalRetards = 0;
    final Map<String, int> retardsParTranche = {};

    for (final e in evals) {
      final rawDate = e['date_evaluation']?.toString() ?? '';
      if (rawDate.length >= 7 && rawDate.substring(0, 7) != monthKey) {
        final date = DateTime.tryParse(rawDate);
        if (date == null) continue;
        final key = '${date.year}-${date.month.toString().padLeft(2, '0')}';
        if (key != monthKey) continue;
      } else if (rawDate.length < 7) {
        continue;
      }
      final items = e['items_evalues'] as List? ?? [];
      final item = items.firstWhere(
        (it) => it['critere']?.toString().toLowerCase() == 'ponctualité',
        orElse: () => null,
      );
      if (item == null) continue;
      totalPonctualite++;
      final choix = item['choix']?.toString().trim() ?? '';
      if (_kChoixRetard.contains(choix.toLowerCase())) {
        totalRetards++;
        retardsParTranche[choix] = (retardsParTranche[choix] ?? 0) + 1;
      }
    }

    final tauxRetard =
        totalPonctualite == 0 ? 0.0 : (totalRetards / totalPonctualite) * 100;

    return {
      'totalPonctualite': totalPonctualite,
      'totalRetards': totalRetards,
      'tauxRetard': tauxRetard,
      'retardsParTranche': retardsParTranche,
    };
  }

  String _monthLabel(String key) {
    final parts = key.split('-');
    final year = parts[0];
    final month = int.parse(parts[1]);
    return "${_kMonthNamesShort[month - 1]} ${year.substring(2)}";
  }

  void _showAgentDetails(Map<String, dynamic> agent) {
    final List evals = agent['evaluations'] as List? ?? [];
    final monthTotals = _scoresByMonth(agent);
    final sortedMonthKeys = monthTotals.keys.toList()..sort((a, b) => b.compareTo(a));
    String? selectedMonthKey;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          final displayedEvals = selectedMonthKey == null
              ? evals
              : evals.where((e) {
                  final rawDate = e['date_evaluation']?.toString() ?? '';
                  final date = DateTime.tryParse(rawDate);
                  if (date == null) return false;
                  final key = '${date.year}-${date.month.toString().padLeft(2, '0')}';
                  return key == selectedMonthKey;
                }).toList();

          return Container(
            height: MediaQuery.of(context).size.height * 0.85,
            decoration: const BoxDecoration(
              color: Color(0xFF0F1021),
              borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
            ),
            padding: const EdgeInsets.all(30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 25),
                _buildAgentHeader(agent),
                const SizedBox(height: 25),
                if (sortedMonthKeys.isNotEmpty) ...[
                  const Text("NOTES PAR MOIS", style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 58,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _buildMonthChip(
                          label: "Tout",
                          score: null,
                          isSelected: selectedMonthKey == null,
                          onTap: () => setModalState(() => selectedMonthKey = null),
                        ),
                        ...sortedMonthKeys.map((key) => _buildMonthChip(
                              label: _monthLabel(key),
                              score: monthTotals[key],
                              isSelected: selectedMonthKey == key,
                              onTap: () => setModalState(() => selectedMonthKey = key),
                            )),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                ],
                Text(
                  selectedMonthKey == null
                      ? "DÉTAILS DES ITEMS ÉVALUÉS"
                      : "DÉTAILS — ${_monthLabel(selectedMonthKey!)}",
                  style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 15),
                Expanded(
                  child: displayedEvals.isEmpty
                      ? const Center(child: Text("Aucun item sélectionné", style: TextStyle(color: Colors.white24)))
                      : ListView.builder(
                          itemCount: displayedEvals.length,
                          itemBuilder: (context, index) => _buildInspectionListTile(displayedEvals[index]),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildMonthChip({
    required String label,
    double? score,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? Colors.amber.withOpacity(0.15) : Colors.white.withOpacity(0.04),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isSelected ? Colors.amber : Colors.white10),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? Colors.amber : Colors.white60,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (score != null)
                Text(
                  score.toStringAsFixed(1),
                  style: TextStyle(
                    color: isSelected ? Colors.amber : Colors.white38,
                    fontSize: 11,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAgentHeader(Map<String, dynamic> agent) {
    final String nom = agent['nom']?.toString() ?? "Nom";
    final String prenom = agent['prenom']?.toString() ?? "Inconnu";
    final double totalScore = _calculateScore(agent);
    final String? joursLabel = _joursLabelForPeriod(agent, null);

    return Row(
      children: [
        CircleAvatar(
          radius: 35,
          backgroundColor: Colors.amber.withOpacity(0.1),
          child: Text(
            nom.isNotEmpty ? nom[0].toUpperCase() : "?",
            style: const TextStyle(fontSize: 28, color: Colors.amber, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("$nom $prenom", style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
              Text(
                "${agent['service'] ?? 'Service'} • ${agent['fonction'] ?? 'Agent'}",
                style: const TextStyle(color: Colors.white60, fontSize: 14),
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text("$totalScore", style: const TextStyle(color: Colors.amber, fontSize: 32, fontWeight: FontWeight.bold)),
            const Text("POINTS TOTAL", style: TextStyle(color: Colors.white24, fontSize: 10, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (joursLabel != null) ...[
              _buildJoursBadge(joursLabel),
              const SizedBox(height: 8),
            ],
            _buildRetardBadge(_ponctualiteStats(agent)),
          ],
        ),
      ],
    );
  }

  Widget _buildInspectionListTile(Map<String, dynamic> eval) {
    final double scoreGlobal = double.tryParse(eval['score']?.toString() ?? '0') ?? 0.0;
    final bool hasRetard = _evalHasRetard(eval);
    final Color accent = hasRetard ? Colors.redAccent : Colors.amber;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: hasRetard ? Colors.redAccent.withOpacity(0.08) : const Color(0xFF16112F),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: hasRetard ? Colors.redAccent.withOpacity(0.4) : Colors.white.withOpacity(0.05)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: () => _showEvaluationDetailsDialog(eval),
          child: ListTile(
            leading: Icon(hasRetard ? Icons.schedule_outlined : Icons.assignment_outlined, color: accent, size: 20),
            title: Text(
              hasRetard ? "Détails de l'évaluation — retard signalé" : "Détails de l'évaluation",
              style: TextStyle(color: hasRetard ? Colors.redAccent : Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
            ),
            trailing: Text(
              "$scoreGlobal",
              style: TextStyle(color: accent, fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ),
    );
  }

  void _showEvaluationDetailsDialog(Map<String, dynamic> eval) {
    final List itemsDetails = eval['items_evalues'] as List? ?? [];
    final double scoreGlobal = double.tryParse(eval['score']?.toString() ?? '0') ?? 0.0;
    final String vacation = (eval['vacation'] as String?) ?? '';
    final String evaluateur = (eval['evaluateur'] as String?) ?? '';

    const criteres = [
      'Ponctualité',
      'Tenue de travail',
      'Comportement',
      'Maîtrise de poste',
      "Esprit d'initiative",
    ];

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16112F),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.assignment_outlined, color: Colors.amber, size: 20),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                "Détails de l'évaluation",
                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            Text(
              "$scoreGlobal",
              style: const TextStyle(color: Colors.amber, fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.04),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildInfoBlock(Icons.schedule, "Vacation", vacation.isEmpty ? '—' : vacation),
                    ),
                    Container(width: 1, height: 30, color: Colors.white10),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildInfoBlock(Icons.person_outline, "Évaluateur", evaluateur.isEmpty ? '—' : evaluateur),
                    ),
                  ],
                ),
              ),
              ...criteres.map((c) => _buildDetailRow(c, itemsDetails)),
            ],
          ),
        ),
        actions: [
          Center(
            child: ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.purpleAccent),
              child: const Text("Fermer"),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoBlock(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 14, color: Colors.white38),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: Colors.white38, fontSize: 10)),
              Text(
                value,
                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDetailRow(String categorie, List items) {
    final item = items.firstWhere(
      (e) => e['critere']?.toString().toLowerCase() == categorie.toLowerCase(),
      orElse: () => null,
    );
    final scoreValue = item?['score'];
    final scoreText = scoreValue == null
        ? "-"
        : (double.tryParse(scoreValue.toString())?.toStringAsFixed(1) ?? "-");

    final String choixText = item?['choix']?.toString() ?? "Non évalué";
    final bool isRetard = categorie.toLowerCase() == 'ponctualité' &&
        _kChoixRetard.contains(choixText.trim().toLowerCase());

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  categorie,
                  style: TextStyle(
                    color: isRetard ? Colors.redAccent : Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Row(
                  children: [
                    if (isRetard) ...[
                      const Icon(Icons.schedule_outlined, size: 12, color: Colors.redAccent),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      choixText,
                      style: TextStyle(
                        color: isRetard ? Colors.redAccent : Colors.white38,
                        fontSize: 11,
                        fontWeight: isRetard ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: isRetard ? Colors.redAccent.withOpacity(0.12) : Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              scoreText,
              style: TextStyle(
                color: isRetard ? Colors.redAccent : Colors.greenAccent,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool hasCongesAccess = AuthManager.canAccessModule('conges');
    final bool hasDeblocageAccess = AuthManager.canAccessModule('deblocage');
    final bool hasRetardsAccess = AuthManager.canAccessModule('retards');

    final bool activeConges = _showConges && hasCongesAccess;
    final bool activeDeblocage = _showDeblocageEvaluations && hasDeblocageAccess;
    final bool activeRetards = _showSuiviRetards && hasRetardsAccess;

    return Scaffold(
      backgroundColor: const Color(0xFF0A051D),
      body: Row(
        children: [
          _buildSidebar(),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(color: Colors.amber))
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      if (!activeConges && !activeDeblocage && !activeRetards)
                        _buildMainContent(),
                      if (activeDeblocage)
                        Padding(
                          padding: const EdgeInsets.all(40),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                "Déblocage évaluations",
                                style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                "Rechercher et débloquer une évaluation bloquée depuis plus de 48h",
                                style: TextStyle(color: Colors.white38, fontSize: 13),
                              ),
                              const SizedBox(height: 20),
                              Expanded(
                                child: EvaluationUnlockView(
                                  ville: widget.targetCity,
                                  allowServicePicker: true,
                                  debloquePar: "DEX ${widget.targetCity}",
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (activeRetards)
                        Padding(
                          padding: const EdgeInsets.all(40),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                "Relevé des retards à l'embauche",
                                style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                "Cumul du temps de retard par agent, détail par date",
                                style: TextStyle(color: Colors.white38, fontSize: 13),
                              ),
                              const SizedBox(height: 20),
                              Expanded(
                                child: SuiviRetardsView(villes: [widget.targetCity]),
                              ),
                            ],
                          ),
                        ),
                      // Garde GestionCongesView monté en mémoire avec Offstage dès qu'il a été ouvert 1 fois
                      if (_congesMounted && hasCongesAccess)
                        Offstage(
                          offstage: !activeConges,
                          child: GestionCongesView(
                            key: _congesKeyDex,
                            initialSubMenu: _selectedCongesSubTab,
                            onSubMenuChanged: (nouveauSub) {
                              if (_selectedCongesSubTab != nouveauSub && mounted) {
                                setState(() => _selectedCongesSubTab = nouveauSub);
                              }
                            },
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebar() {
    final bool hasCongesAccess = AuthManager.canAccessModule('conges');
    final bool hasDeblocageAccess = AuthManager.canAccessModule('deblocage');
    final bool hasRetardsAccess = AuthManager.canAccessModule('retards');

    return Container(
      width: 270,
      color: const Color(0xFF0F0A25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Scrollbar(
              controller: _sidebarScrollCtrl,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _sidebarScrollCtrl,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Row(children: [
                        if (widget.onBackToAdmin != null) ...[
                          IconButton(
                            onPressed: widget.onBackToAdmin,
                            icon: const Icon(Icons.arrow_back, color: Colors.white54, size: 18),
                            tooltip: "Retour à l'espace admin",
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                          const SizedBox(width: 8),
                        ],
                        const Icon(Icons.diamond, color: Colors.amber),
                        const SizedBox(width: 10),
                        Text("DIR. ${widget.targetCity}", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))
                      ]),
                    ),
                    _buildNavTile(
                      "Tableau de bord",
                      Icons.dashboard,
                      () => setState(() {
                        _selectedService = 'Tous';
                        _showDeblocageEvaluations = false;
                        _showSuiviRetards = false;
                        _showConges = false;
                      }),
                      active: _selectedService == 'Tous' && !_showDeblocageEvaluations && !_showSuiviRetards && !_showConges,
                    ),
                    const Padding(padding: EdgeInsets.symmetric(horizontal: 24, vertical: 15), child: Text("SERVICES", style: TextStyle(color: Colors.white24, fontSize: 11))),
                    ...['Passage', 'Ops', 'Piste', 'Fret', 'Garage'].map((s) => _buildServiceTile(s)),

                    const Padding(padding: EdgeInsets.symmetric(horizontal: 24, vertical: 15), child: Text("ADMINISTRATION", style: TextStyle(color: Colors.white24, fontSize: 11))),

                    _buildModuleTile(
                      label: "Déblocage évaluations",
                      icon: Icons.lock_open_outlined,
                      isAccessible: hasDeblocageAccess,
                      isActive: _showDeblocageEvaluations,
                      onTap: () => setState(() {
                        _showDeblocageEvaluations = true;
                        _showSuiviRetards = false;
                        _showConges = false;
                      }),
                    ),

                    _buildModuleTile(
                      label: "Relevé des retards à l'embauche",
                      icon: Icons.timer_outlined,
                      isAccessible: hasRetardsAccess,
                      isActive: _showSuiviRetards,
                      onTap: () => setState(() {
                        _showSuiviRetards = true;
                        _showDeblocageEvaluations = false;
                        _showConges = false;
                      }),
                    ),

                    const SizedBox(height: 10),

                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Opacity(
                        opacity: hasCongesAccess ? 1.0 : 0.45,
                        child: Container(
                          decoration: BoxDecoration(
                            color: _showConges ? const Color(0xFF16112F) : Colors.transparent,
                            borderRadius: BorderRadius.circular(14),
                            border: _showConges ? Border.all(color: const Color(0xFF9333EA).withOpacity(0.3)) : null,
                          ),
                          child: Column(
                            children: [
                              InkWell(
                                onTap: hasCongesAccess
                                    ? () {
                                        setState(() {
                                          _congesExpanded = !_congesExpanded;
                                          _showConges = true;
                                          _congesMounted = true;
                                          _showDeblocageEvaluations = false;
                                          _showSuiviRetards = false;
                                        });
                                        CongesCacheService.instance.actualiserEnAttenteCount();
                                      }
                                    : () {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text("🔒 Ce module est désactivé pour votre compte par l'administrateur."),
                                            backgroundColor: Color(0xFFEF4444),
                                            duration: Duration(seconds: 2),
                                          ),
                                        );
                                      },
                                borderRadius: BorderRadius.circular(14),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                  child: Row(
                                    children: [
                                      Icon(
                                        hasCongesAccess ? Icons.beach_access_rounded : Icons.lock_outline,
                                        color: hasCongesAccess ? const Color(0xFFC084FC) : Colors.white38,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 10),
                                      const Expanded(
                                        child: Text(
                                          "Gestion des congés",
                                          style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                      if (!hasCongesAccess)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.white10,
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: const Text('Inactif', style: TextStyle(color: Colors.white38, fontSize: 9)),
                                        )
                                      else
                                        ValueListenableBuilder<int>(
                                          valueListenable: CongesCacheService.instance.enAttenteDexCount,
                                          builder: (context, count, _) {
                                            if (count <= 0) return const SizedBox.shrink();
                                            return Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFF59E0B),
                                                borderRadius: BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                '$count',
                                                style: const TextStyle(color: Colors.black, fontSize: 10, fontWeight: FontWeight.bold),
                                              ),
                                            );
                                          },
                                        ),
                                      const SizedBox(width: 6),
                                      Icon(
                                        _congesExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                                        color: Colors.white54,
                                        size: 18,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (_congesExpanded && hasCongesAccess) ...[
                                _buildCongesSubMenuItem(
                                  icon: Icons.settings_outlined,
                                  title: "Congés : Paramètres",
                                  isSelected: _showConges && _selectedCongesSubTab.toLowerCase().contains('param'),
                                  onTap: () {
                                    _congesKeyDex.currentState?.changerSousMenu('Paramètres');
                                    setState(() {
                                      _showConges = true;
                                      _congesMounted = true;
                                      _selectedCongesSubTab = 'Paramètres';
                                      _showDeblocageEvaluations = false;
                                      _showSuiviRetards = false;
                                    });
                                  },
                                ),
                                _buildCongesSubMenuItem(
                                  icon: Icons.calendar_month_outlined,
                                  title: "Congés : Saisie congés",
                                  isSelected: _showConges && _selectedCongesSubTab.toLowerCase().contains('saisie'),
                                  onTap: () {
                                    _congesKeyDex.currentState?.changerSousMenu('Saisie congés');
                                    setState(() {
                                      _showConges = true;
                                      _congesMounted = true;
                                      _selectedCongesSubTab = 'Saisie congés';
                                      _showDeblocageEvaluations = false;
                                      _showSuiviRetards = false;
                                    });
                                  },
                                ),
                                ValueListenableBuilder<int>(
                                  valueListenable: CongesCacheService.instance.enAttenteDexCount,
                                  builder: (context, count, _) {
                                    return _buildCongesSubMenuItem(
                                      icon: Icons.people_outline_rounded,
                                      title: "Congés : Suivi congés",
                                      badgeText: count > 0 ? "$count en attente" : null,
                                      isSelected: _showConges && _selectedCongesSubTab.toLowerCase().contains('suivi'),
                                      onTap: () {
                                        _congesKeyDex.currentState?.changerSousMenu('Suivi congés');
                                        setState(() {
                                          _showConges = true;
                                          _congesMounted = true;
                                          _selectedCongesSubTab = 'Suivi congés';
                                          _showDeblocageEvaluations = false;
                                          _showSuiviRetards = false;
                                        });
                                        CongesCacheService.instance.actualiserEnAttenteCount();
                                      },
                                    );
                                  },
                                ),
                                const SizedBox(height: 6),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Divider(color: Colors.white12, height: 1),
          ),
          const SizedBox(height: 8),
          _buildNavTile(
            "Changer de module",
            Icons.apps_rounded,
            () {
              if (widget.onBackToModules != null) {
                widget.onBackToModules!();
              } else {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => const ModuleSelectorScreen()),
                );
              }
            },
            color: Colors.cyanAccent,
          ),
          _buildNavTile("Changer mon mot de passe", Icons.key_outlined, () => showChangePasswordDialog(context)),
          _buildNavTile("Déconnexion", Icons.logout, _confirmLogout, color: Colors.redAccent),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildModuleTile({
    required String label,
    required IconData icon,
    required bool isAccessible,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return Opacity(
      opacity: isAccessible ? 1.0 : 0.45,
      child: ListTile(
        onTap: isAccessible
            ? onTap
            : () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("🔒 Ce module est désactivé pour votre compte."),
                    backgroundColor: Color(0xFFEF4444),
                    duration: Duration(seconds: 2),
                  ),
                );
              },
        leading: Icon(
          isAccessible ? icon : Icons.lock_outline,
          color: isActive ? Colors.amber : (isAccessible ? Colors.white54 : Colors.white24),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: isActive ? Colors.amber : (isAccessible ? Colors.white : Colors.white54),
                  fontSize: 13,
                ),
              ),
            ),
            if (!isAccessible)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(6)),
                child: const Text('Inactif', style: TextStyle(color: Colors.white38, fontSize: 9)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCongesSubMenuItem({
    required IconData icon,
    required String title,
    required bool isSelected,
    String? badgeText,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF2A1B4E) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: isSelected ? Border.all(color: const Color(0xFF9333EA)) : null,
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: isSelected ? const Color(0xFFC084FC) : Colors.white60),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.white70,
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (badgeText != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B),
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFF59E0B).withOpacity(0.4),
                      blurRadius: 6,
                    ),
                  ],
                ),
                child: Text(
                  badgeText,
                  style: const TextStyle(
                    color: Colors.black,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16112F),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Déconnexion", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: const Text(
          "Voulez-vous vraiment vous déconnecter ?",
          style: TextStyle(color: Colors.white60),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Annuler", style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              Navigator.pop(ctx);
              AuthManager.logout();
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
            child: const Text("Se déconnecter"),
          ),
        ],
      ),
    );
  }

  void _chargerDecisionPourMois(String? effectiveMonthKey) {
    final cle = effectiveMonthKey ?? 'TOUS';
    if (_decisionMoisCleChargee == cle) return;
    _decisionMoisCleChargee = cle;
    EmployeeRepository.instance
        .getMeilleurAgentForce(ville: widget.targetCity, moisCle: cle)
        .then((d) {
      if (mounted) setState(() => _decisionForcee = d);
    });
  }

  Widget _buildMainContent() {
    final monthKeys = _cachedMonthKeysDesc;
    final String? effectiveMonthKey = _monthExplicitlySelected
        ? _selectedMonthKey
        : (monthKeys.isNotEmpty ? monthKeys.first : null);

    _chargerDecisionPourMois(effectiveMonthKey);

    final topAgentsByService = _topAgentsByServiceForMonth(effectiveMonthKey);

    final Map<String, dynamic>? topAgent = topAgentsByService.isEmpty
        ? null
        : topAgentsByService.reduce(
            (a, b) => _scoreForMonth(a, effectiveMonthKey) >= _scoreForMonth(b, effectiveMonthKey) ? a : b,
          );

    bool estDecisionForcee = false;
    double? noteOrigine;
    String? decidePar;
    final cleActive = effectiveMonthKey ?? 'TOUS';
    if (topAgent != null && _decisionForcee != null && _decisionMoisCleChargee == cleActive) {
      final agentIdForce = _decisionForcee!['agent_id']?.toString();
      if (agentIdForce == topAgent['id'].toString()) {
        estDecisionForcee = true;
        noteOrigine = _scoreForMonthAuto(topAgent, effectiveMonthKey);
        decidePar = _decisionForcee!['decide_par']?.toString();
      }
    }

    final displayList = _selectedService == 'Tous'
        ? topAgentsByService
            .where((a) => topAgent == null || a['service'] != topAgent['service'])
            .toList()
        : (_allAgents.where((e) => e['service'] == _selectedService).toList()
            ..sort((a, b) => _scoreForMonth(b, effectiveMonthKey).compareTo(_scoreForMonth(a, effectiveMonthKey))));

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () {
        if (_agentsRisqueExpanded) setState(() => _agentsRisqueExpanded = false);
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Image.asset(
                'assets/images/director.jpg',
                width: double.infinity,
                height: 180,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    width: double.infinity,
                    height: 180,
                    decoration: BoxDecoration(
                      color: const Color(0xFF16112F),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Center(
                      child: Icon(Icons.image_not_supported_outlined, color: Colors.white24, size: 32),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),
            const Text("Bonjour, Directeur", style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
            const Text("Analyse des performances mensuelles", style: TextStyle(color: Colors.white38)),
            const SizedBox(height: 28),
            _buildKpiRow(),
            const SizedBox(height: 40),
            if (monthKeys.isNotEmpty) ...[
              _buildMonthSelector(monthKeys, effectiveMonthKey),
              const SizedBox(height: 20),
            ],
            if (_selectedService == 'Tous' && topAgent != null)
              _buildHallOfFameSection(
                topAgent,
                effectiveMonthKey,
                estDecisionForcee: estDecisionForcee,
                noteOrigine: noteOrigine,
                decidePar: decidePar,
              ),
            const SizedBox(height: 40),
            if (_selectedService == 'Tous') ...[
              _buildAgentsRisqueSection(),
              const SizedBox(height: 40),
            ],
            Text(
              _selectedService == 'Tous' ? "NOMINÉS PAR SERVICE" : "ÉQUIPE : $_selectedService",
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final itemWidth = (constraints.maxWidth - 12) / 2;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: displayList
                      .map((agent) => SizedBox(width: itemWidth, child: _buildNomineeCard(agent, effectiveMonthKey)))
                      .toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthSelector(List<String> monthKeys, String? effectiveMonthKey) {
    final bool isAllSelected = _monthExplicitlySelected && _selectedMonthKey == null;

    Widget chip({required String label, required bool isSelected, required VoidCallback onTap}) {
      return Padding(
        padding: const EdgeInsets.only(right: 10),
        child: ChoiceChip(
          label: Text(label),
          selected: isSelected,
          onSelected: (_) => onTap(),
          backgroundColor: const Color(0xFF16112F),
          selectedColor: Colors.amber.withOpacity(0.18),
          labelStyle: TextStyle(
            color: isSelected ? Colors.amber : Colors.white54,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: isSelected ? Colors.amber : Colors.white12),
          ),
        ),
      );
    }

    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          chip(
            label: "Tous",
            isSelected: isAllSelected,
            onTap: () => setState(() {
              _selectedMonthKey = null;
              _monthExplicitlySelected = true;
            }),
          ),
          ...monthKeys.map((key) {
            final bool isSelected = !isAllSelected && key == effectiveMonthKey;
            return chip(
              label: _monthLabel(key),
              isSelected: isSelected,
              onTap: () => setState(() {
                _selectedMonthKey = key;
                _monthExplicitlySelected = true;
              }),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildKpiRow() {
    final totalAgents = _allAgents.length;
    final tauxRetard = _cachedPonctualiteGlobal['tauxRetard'] as double;
    final nbAgentsRisque = _cachedAgentsAtRisk.length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth - 14 * 2) / 3;
        final useWrap = cardWidth < 140;

        final cards = [
          _kpiCard("Agents actifs", "$totalAgents", Icons.groups_outlined),
          _kpiCard(
            "Taux de retard",
            "${tauxRetard.toStringAsFixed(1)}%",
            Icons.schedule_outlined,
            accentColor: tauxRetard >= 20
                ? Colors.redAccent
                : (tauxRetard >= 10 ? Colors.orangeAccent : Colors.greenAccent),
            tooltip: "Part des évaluations de ponctualité marquées \"H+7 à 15mn\" ou \"Au-delà de 15mn\".",
          ),
          _kpiCard(
            "Agents en risque",
            "$nbAgentsRisque",
            Icons.warning_amber_outlined,
            accentColor: nbAgentsRisque > 0 ? Colors.redAccent : Colors.greenAccent,
            tooltip: "Taux de retard > 20% ET score en baisse sur 2 mois consécutifs.",
          ),
        ];

        if (!useWrap) {
          return Row(
            children: [
              for (int i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: 14),
                Expanded(child: cards[i]),
              ],
            ],
          );
        }

        return Wrap(
          spacing: 14,
          runSpacing: 14,
          children: cards.map((c) => SizedBox(width: 160, child: c)).toList(),
        );
      },
    );
  }

  Widget _kpiCard(String label, String value, IconData icon, {Color? accentColor, String? tooltip}) {
    final color = accentColor ?? Colors.purpleAccent;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF16112F),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.04)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 18),
              if (tooltip != null) ...[
                const Spacer(),
                Tooltip(
                  message: tooltip,
                  triggerMode: TooltipTriggerMode.tap,
                  textStyle: const TextStyle(color: Colors.white, fontSize: 11),
                  decoration: BoxDecoration(
                    color: const Color(0xFF221A45),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: const Icon(Icons.info_outline, color: Colors.white38, size: 14),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              color: color == Colors.purpleAccent ? Colors.white : color,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: Colors.white38, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildHallOfFameSection(
    Map<String, dynamic> top,
    String? monthKey, {
    bool estDecisionForcee = false,
    double? noteOrigine,
    String? decidePar,
  }) {
    final retard = _ponctualiteStats(top, monthKey);
    final double score = _scoreForMonth(top, monthKey);
    final String? joursLabel = _joursLabelForPeriod(top, monthKey);
    final String periodLabel = monthKey == null ? "TOUTE PÉRIODE" : _monthLabel(monthKey).toUpperCase();
    return InkWell(
      onTap: () => _showAgentDetails(top),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(30),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [Colors.amber.withOpacity(0.15), Colors.transparent]),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.amber.withOpacity(0.4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.stars, color: Colors.amber, size: 50),
                const SizedBox(width: 25),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("${top['nom']} ${top['prenom']}", style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 2),
                      Text(
                        estDecisionForcee
                            ? "MEILLEUR AGENT — PAR DÉCISION COLLÉGIALE SOUVERAINE${decidePar != null && decidePar.isNotEmpty ? ' ($decidePar)' : ''}"
                            : "MEILLEUR AGENT — $periodLabel · CLIQUEZ POUR LES DÉTAILS",
                        style: TextStyle(
                          color: estDecisionForcee ? Colors.cyanAccent : Colors.amber,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text("Service : ${top['service'] ?? '—'}", style: const TextStyle(color: Colors.white60, fontSize: 12)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _buildRetardBadge(retard),
                          if (joursLabel != null) ...[
                            const SizedBox(width: 8),
                            _buildJoursBadge(joursLabel),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(score.toStringAsFixed(1), style: const TextStyle(color: Colors.amber, fontSize: 36, fontWeight: FontWeight.bold)),
                    if (estDecisionForcee && noteOrigine != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        "Note d'origine : ${noteOrigine.toStringAsFixed(1)}",
                        style: const TextStyle(color: Colors.white38, fontSize: 10),
                      ),
                      const Text(
                        "Nouvelle note (décision managériale)",
                        style: TextStyle(color: Colors.cyanAccent, fontSize: 9, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () => _ouvrirDialogueDecisionForcee(monthKey, top),
                  icon: Icon(
                    estDecisionForcee ? Icons.edit_outlined : Icons.gavel_outlined,
                    size: 14,
                    color: Colors.cyanAccent,
                  ),
                  label: Text(
                    estDecisionForcee ? "Modifier la décision" : "Forcer le meilleur agent du mois",
                    style: const TextStyle(color: Colors.cyanAccent, fontSize: 11),
                  ),
                ),
                if (estDecisionForcee) ...[
                  const SizedBox(width: 4),
                  TextButton.icon(
                    onPressed: () => _retirerDecisionForcee(monthKey),
                    icon: const Icon(Icons.undo, size: 14, color: Colors.white38),
                    label: const Text("Revenir au résultat automatique", style: TextStyle(color: Colors.white38, fontSize: 11)),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _ouvrirDialogueDecisionForcee(String? monthKey, Map<String, dynamic>? agentActuel) {
    final cle = monthKey ?? 'TOUS';
    String? agentSelectionneId = agentActuel?['id']?.toString();
    final noteCtrl = TextEditingController(
      text: _decisionForcee != null && _decisionMoisCleChargee == cle
          ? (_decisionForcee!['note_forcee']?.toString() ?? '')
          : '',
    );
    String? erreur;
    bool enCours = false;

    final agentsTries = List<Map<String, dynamic>>.from(_allAgents)
      ..sort((a, b) => "${a['nom']} ${a['prenom']}".compareTo("${b['nom']} ${b['prenom']}"));

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          Future<void> valider() async {
            final note = double.tryParse(noteCtrl.text.replaceAll(',', '.'));
            if (agentSelectionneId == null) {
              setModalState(() => erreur = "Sélectionnez un agent.");
              return;
            }
            if (note == null) {
              setModalState(() => erreur = "Note invalide.");
              return;
            }
            setModalState(() {
              enCours = true;
              erreur = null;
            });
            try {
              await EmployeeRepository.instance.definirMeilleurAgentForce(
                ville: widget.targetCity,
                moisCle: cle,
                agentId: agentSelectionneId!,
                noteForcee: note,
                decidePar: "DEX ${widget.targetCity}",
              );
              _decisionMoisCleChargee = null;
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
            } catch (e) {
              setModalState(() {
                enCours = false;
                erreur = "$e";
              });
            }
          }

          return AlertDialog(
            backgroundColor: const Color(0xFF16112F),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            icon: const Icon(Icons.gavel_outlined, color: Colors.cyanAccent, size: 36),
            title: const Text(
              "Forcer le Meilleur Agent du mois",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
            ),
            content: SizedBox(
              width: 380,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Cette décision outrepasse le calcul automatique et sera "
                    "affichée comme \"par Décision collégiale souveraine\".",
                    style: TextStyle(color: Colors.white54, fontSize: 11),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: agentSelectionneId,
                        isExpanded: true,
                        hint: const Text("Choisir un agent", style: TextStyle(color: Colors.white38, fontSize: 13)),
                        dropdownColor: const Color(0xFF16112F),
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        items: agentsTries
                            .map((a) => DropdownMenuItem(
                                  value: a['id'].toString(),
                                  child: Text("${a['nom']} ${a['prenom']} · ${a['service'] ?? ''}"),
                                ))
                            .toList(),
                        onChanged: (v) => setModalState(() => agentSelectionneId = v),
                      ),
                    ),
                  ),
                  if (agentSelectionneId != null) ...[
                    const SizedBox(height: 8),
                    Builder(builder: (context) {
                      final agent = _allAgents.firstWhere(
                        (a) => a['id'].toString() == agentSelectionneId,
                        orElse: () => {},
                      );
                      if (agent.isEmpty) return const SizedBox.shrink();
                      final origine = _scoreForMonthAuto(agent, monthKey);
                      return Text(
                        "Note d'origine : ${origine.toStringAsFixed(1)}",
                        style: const TextStyle(color: Colors.white38, fontSize: 11),
                      );
                    }),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: "Nouvelle note (décision managériale)",
                      labelStyle: const TextStyle(color: Colors.white54),
                      filled: true,
                      fillColor: Colors.white.withOpacity(0.05),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                    ),
                  ),
                  if (erreur != null) ...[
                    const SizedBox(height: 10),
                    Text(erreur!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: enCours ? null : () => Navigator.pop(ctx),
                child: const Text("Annuler", style: TextStyle(color: Colors.white70)),
              ),
              ElevatedButton(
                onPressed: enCours ? null : valider,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.cyanAccent),
                child: enCours
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                      )
                    : const Text("CONFIRMER", style: TextStyle(color: Colors.black)),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _retirerDecisionForcee(String? monthKey) async {
    final cle = monthKey ?? 'TOUS';
    final confirme = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16112F),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Revenir au résultat automatique ?", style: TextStyle(color: Colors.white, fontSize: 15)),
        content: const Text(
          "La décision forcée sera retirée et le Meilleur Agent du mois redeviendra celui calculé automatiquement.",
          style: TextStyle(color: Colors.white60, fontSize: 12),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Annuler", style: TextStyle(color: Colors.white54))),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text("Confirmer"),
          ),
        ],
      ),
    );
    if (confirme != true) return;
    try {
      await EmployeeRepository.instance.retirerMeilleurAgentForce(ville: widget.targetCity, moisCle: cle);
      _decisionMoisCleChargee = null;
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur : $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Widget _buildAgentsRisqueSection() {
    final agents = _cachedAgentsAtRisk;
    if (agents.isEmpty) return const SizedBox.shrink();

    return TapRegion(
      onTapOutside: (_) {
        if (_agentsRisqueExpanded) setState(() => _agentsRisqueExpanded = false);
      },
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.redAccent.withOpacity(0.06),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.redAccent.withOpacity(0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => setState(() => _agentsRisqueExpanded = !_agentsRisqueExpanded),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_outlined, color: Colors.redAccent, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text("AGENTS EN RISQUE (${agents.length})",
                        style: const TextStyle(color: Colors.redAccent, fontSize: 14, fontWeight: FontWeight.bold)),
                  ),
                  Icon(
                    _agentsRisqueExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                    color: Colors.redAccent,
                  ),
                ],
              ),
            ),
            if (_agentsRisqueExpanded) ...[
              const SizedBox(height: 4),
              const Text(
                "Taux de retard > 20% et score en baisse sur 2 mois consécutifs",
                style: TextStyle(color: Colors.white38, fontSize: 11),
              ),
              const SizedBox(height: 14),
              ...agents.map((agent) => _buildAgentRisqueTile(agent)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAgentRisqueTile(Map<String, dynamic> agent) {
    final retard = _ponctualiteStats(agent);
    final monthly = _scoresByMonth(agent);
    final keys = monthly.keys.toList()..sort();
    String tendance = '';
    if (keys.length >= 3) {
      final last3 = keys.sublist(keys.length - 3);
      final points = last3
          .map((k) => "${_monthLabel(k)} ${(monthly[k] ?? 0).toStringAsFixed(1)}")
          .join(" → ");
      tendance = points;
    }

    return InkWell(
      onTap: () => _showAgentDetails(agent),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF16112F),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("${agent['nom'] ?? ''} ${agent['prenom'] ?? ''}",
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                  Text("${agent['service'] ?? 'Non assigné'}",
                      style: const TextStyle(color: Colors.white38, fontSize: 11)),
                  if (tendance.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.trending_down, size: 12, color: Colors.redAccent),
                        const SizedBox(width: 4),
                        Text(tendance, style: const TextStyle(color: Colors.redAccent, fontSize: 10)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            _buildRetardBadge(retard),
          ],
        ),
      ),
    );
  }

  Widget _buildRetardBadge(Map<String, dynamic> retard) {
    final int total = retard['totalPonctualite'] as int;
    final int nb = retard['totalRetards'] as int;
    final double taux = retard['tauxRetard'] as double;
    if (total == 0) return const SizedBox.shrink();
    final Color color = taux >= 20
        ? Colors.redAccent
        : (taux >= 10 ? Colors.orangeAccent : Colors.greenAccent);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.schedule_outlined, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            "$nb retard${nb > 1 ? 's' : ''} / $total (${taux.toStringAsFixed(0)}%)",
            style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildNomineeCard(Map<String, dynamic> agent, String? monthKey) {
    final retard = _ponctualiteStats(agent, monthKey);
    final double score = _scoreForMonth(agent, monthKey);
    final bool hasScore = score > 0;
    final String? joursLabel = _joursLabelForPeriod(agent, monthKey);
    return InkWell(
      onTap: () => _showAgentDetails(agent),
      borderRadius: BorderRadius.circular(15),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFF16112F),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: hasScore ? Colors.white.withOpacity(0.02) : Colors.white.withOpacity(0.06)),
        ),
        child: Opacity(
          opacity: hasScore ? 1.0 : 0.55,
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: Colors.white10,
                child: Text(
                  (agent['nom'] != null && agent['nom'].toString().isNotEmpty)
                      ? agent['nom'][0].toUpperCase()
                      : "?",
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "${agent['nom'] ?? ''} ${agent['prenom'] ?? ''}",
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      "${agent['service'] ?? 'Non assigné'}",
                      style: const TextStyle(color: Colors.white38, fontSize: 12),
                    ),
                    if (!hasScore) ...[
                      const SizedBox(height: 6),
                      _buildNoScoreBadge(),
                    ] else if ((retard['totalPonctualite'] as int) > 0) ...[
                      const SizedBox(height: 6),
                      _buildRetardBadge(retard),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios, size: 12, color: Colors.white10),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    hasScore ? score.toStringAsFixed(1) : "—",
                    style: TextStyle(color: hasScore ? Colors.blueAccent : Colors.white38, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  if (joursLabel != null) ...[
                    const SizedBox(height: 4),
                    _buildJoursBadge(joursLabel),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNoScoreBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white24),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.remove_circle_outline, size: 12, color: Colors.white38),
          SizedBox(width: 4),
          Text("Pas de note", style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildServiceTile(String label) {
    final bool isActive =
        _selectedService == label && !_showDeblocageEvaluations && !_showSuiviRetards && !_showConges;
    return ListTile(
      onTap: () => setState(() {
        _selectedService = label;
        _showDeblocageEvaluations = false;
        _showSuiviRetards = false;
        _showConges = false;
      }),
      leading: Icon(Icons.folder_open, color: isActive ? Colors.amber : Colors.white24, size: 20),
      title: Text(label, style: TextStyle(color: isActive ? Colors.amber : Colors.white70, fontSize: 14)),
      selected: isActive,
    );
  }

  Widget _buildNavTile(String label, IconData icon, VoidCallback onTap, {bool active = false, Color? color}) {
    final Color resolvedColor = color ?? (active ? Colors.amber : Colors.white);
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: color ?? (active ? Colors.amber : Colors.white54)),
      title: Text(label, style: TextStyle(color: resolvedColor, fontSize: 14)),
    );
  }
}
