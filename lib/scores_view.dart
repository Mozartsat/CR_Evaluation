import 'package:flutter/material.dart';
import 'employee_repository.dart';

// --- DONNÉES DES CRITÈRES (Inchangées) ---
const List<Map<String, dynamic>> _kCriteria = [
  {
    'title': 'Ponctualité',
    'emoji': '⏰',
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
    'emoji': '👔',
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
    'emoji': '😊',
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
    'emoji': '📋',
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
    'title': 'Esprit d\'initiative',
    'emoji': '💡',
    'options': [
      {'text': 'Vol mal préparé', 'emoji': '😞', 'score': 0.0},
      {'text': 'Agent décevant', 'emoji': '😞', 'score': 0.0},
      {'text': 'Rêveur', 'emoji': '😴', 'score': 0.5},
      {'text': 'Aucune initiative', 'emoji': '😐', 'score': 1.0},
      {'text': 'Aucune implication', 'emoji': '😐', 'score': 1.0},
      {'text': 'vol bien préparé', 'emoji': '😊', 'score': 2.5},
      {'text': 'bonne anticipation', 'emoji': '😊', 'score': 2.5},
      {'text': 'Prise d\'initiatives', 'emoji': '😄', 'score': 3.5},
      {'text': 'Impliqué', 'emoji': '😄', 'score': 3.5},
      {'text': 'Proactif', 'emoji': '😄', 'score': 3.5},
      {'text': 'Très impliqué', 'emoji': '😃', 'score': 4.5},
      {'text': 'Bcp de propositions', 'emoji': '😃', 'score': 4.5},
      {'text': 'Excellente anticipation', 'emoji': '😍', 'score': 4.5},
    ],
  },
];

enum RankBadge { none, nominated, best }

// --- WIDGET CARTE AVEC ANIMATION RESSORT (CORRIGÉ) ---
class _AnimatedRankingCard extends StatefulWidget {
  final int rank;
  final Map<String, dynamic> emp;
  // Score affiché sur la carte = score de la PÉRIODE SÉLECTIONNÉE (mois ou
  // "Tous"), même base que le badge, pour éviter tout décalage entre ce qui
  // est affiché et ce qui détermine le badge.
  final double displayScore;
  final VoidCallback onTap;
  final RankBadge badge;
  // "du mois" ou "toutes périodes" selon le sélecteur.
  final String periodLabel;
  // Ex : "10/26 j." (jours évalués / quota mensuel) ou null si non pertinent.
  final String? joursLabel;

  const _AnimatedRankingCard({
    required this.rank,
    required this.emp,
    required this.displayScore,
    required this.onTap,
    required this.badge,
    this.periodLabel = "du mois",
    this.joursLabel,
  });

  @override
  State<_AnimatedRankingCard> createState() => _AnimatedRankingCardState();
}

class _AnimatedRankingCardState extends State<_AnimatedRankingCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );

    // Animation Choc + Ressort (inchangée car vous l'aimiez)
    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 0.92),
        weight: 20,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.92, end: 1.0)
            .chain(CurveTween(curve: Curves.elasticOut)),
        weight: 80,
      ),
    ]).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _triggerAnimation() {
    _controller.reset();
    _controller.forward();
  }

  @override
  Widget build(BuildContext context) {
    final isBest = widget.badge == RankBadge.best;
    final isNominated = widget.badge == RankBadge.nominated;
    final accentColor = isBest
        ? Colors.amber
        : isNominated
            ? Colors.lightBlueAccent
            : Colors.transparent;

    return GestureDetector(
      onTap: () {
        _triggerAnimation(); // L'animation s'active pour TOUS
        widget.onTap();
      },
      child: AnimatedBuilder(
        animation: _scaleAnimation,
        builder: (context, child) {
          return Transform.scale(
            scale: _scaleAnimation.value,
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isBest
                    ? Colors.amber.withOpacity(0.15)
                    : isNominated
                        ? Colors.lightBlueAccent.withOpacity(0.12)
                        : Colors.white.withOpacity(0.02),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: isBest || isNominated ? accentColor : Colors.transparent,
                  width: 2,
                ),
                boxShadow: (isBest || isNominated)
                    ? [
                        BoxShadow(
                          color: accentColor.withOpacity(0.1),
                          blurRadius: 8,
                          spreadRadius: 1,
                        )
                      ]
                    : null,
              ),
              child: child,
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isBest || isNominated)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: accentColor.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: accentColor, width: 1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isBest ? Icons.emoji_events : Icons.star_outline,
                        size: 12,
                        color: accentColor,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        isBest ? "Meilleur Agent ${widget.periodLabel}" : "Nominé ${widget.periodLabel}",
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: accentColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Row(
              children: [
                // CERCLE DU RANG
                CircleAvatar(
                  radius: 14,
                  backgroundColor: isBest ? Colors.amber : Colors.white10,
                  child: Text(
                    "${widget.rank}",
                    style: TextStyle(
                      color: isBest ? Colors.black : Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 15),
                // INFO AGENT
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "${widget.emp['nom']} ${widget.emp['prenom']}",
                        style: TextStyle(
                          color: isBest
                              ? Colors.amber
                              : isNominated
                                  ? Colors.lightBlueAccent
                                  : (widget.displayScore > 0 ? Colors.white : Colors.white38),
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        "${widget.emp['fonction']} • ${widget.emp['ville']}",
                        style: const TextStyle(color: Colors.white54, fontSize: 10),
                      ),
                      if (widget.displayScore <= 0) ...[
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.06),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.remove_circle_outline, size: 10, color: Colors.white38),
                              SizedBox(width: 3),
                              Text("Pas de note", style: TextStyle(color: Colors.white38, fontSize: 9, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 15),
                // SCORE DE LA PÉRIODE SÉLECTIONNÉE (même base que le badge).
                // Un agent sans note est distingué visuellement (— en gris)
                // plutôt que d'afficher "0.0 pts", pour ne pas le confondre
                // avec un agent réellement mal noté.
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.displayScore > 0 ? "${widget.displayScore.toStringAsFixed(1)} pts" : "—",
                      style: TextStyle(
                          color: isBest
                            ? Colors.amber
                            : isNominated
                                ? Colors.lightBlueAccent
                                : (widget.displayScore > 0 ? Colors.white : Colors.white38),
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    if (widget.joursLabel != null) ...[
                      const SizedBox(height: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          // Même orange que le titre "CLASSEMENT GLOBAL",
                          // pour rester bien distinct du violet (score) et
                          // de l'ambre/bleu des badges Meilleur/Nominé.
                          color: const Color(0xFFFF8C00).withOpacity(0.15),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFFFF8C00).withOpacity(0.6)),
                        ),
                        child: Text(
                          widget.joursLabel!,
                          style: const TextStyle(
                            color: Color(0xFFFF8C00),
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// --- VUE PRINCIPALE ---
class ScoreView extends StatefulWidget {
  final List<Map<String, dynamic>> employees;
  final List<Map<String, dynamic>> allCityEmployees;
  // Optionnels : s'ils sont fournis, la vue se recharge elle-même depuis
  // Supabase à l'ouverture (et via le bouton actualiser), pour ne jamais
  // afficher des évaluations déjà supprimées/modifiées ailleurs (ex :
  // suppression d'une session dans "Déblocage évaluations").
  final String? ville;
  final String? service;

  const ScoreView({
    super.key,
    required this.employees,
    required this.allCityEmployees,
    this.ville,
    this.service,
  });

  @override
  State<ScoreView> createState() => _ScoreViewState();
}

class _ScoreViewState extends State<ScoreView> {
  OverlayEntry? _overlayEntry;
  String _searchQuery = ''; // ← AJOUTER
  final _searchCtrl = TextEditingController(); // ← AJOUTER

  // Copies locales mutables : initialisées avec ce que le parent a fourni,
  // puis rafraîchies depuis Supabase si widget.ville est renseigné — afin
  // que les suppressions/modifications faites ailleurs (ex : suppression
  // d'une session dans "Déblocage évaluations") soient bien reflétées ici,
  // au lieu de rester sur les données potentiellement obsolètes reçues à
  // la construction du widget.
  late List<Map<String, dynamic>> _employees = widget.employees;
  late List<Map<String, dynamic>> _allCityEmployees = widget.allCityEmployees;
  bool _isRefreshing = false;
  // Quota manuel éventuel (écran "Déblocage évaluations") — prend le pas
  // sur le calcul automatique s'il est défini. null = pas de surcharge.
  int? _quotaManuel;

  @override
  void initState() {
    super.initState();
    if (widget.ville != null) _refreshFromRepository();
    _chargerQuotaManuel();
    // Rafraîchissement instantané : dès que le repository change (action de
    // CE rep ou de quelqu'un d'autre : sup, DEX, admin...), on se
    // reconstruit tout de suite. Pas de nouvel appel réseau ici (on
    // re-filtre juste depuis le cache déjà à jour) pour éviter toute
    // boucle avec _refreshFromRepository, qui appelle déjà init().
    EmployeeRepository.instance.addListener(_onRepositoryChanged);
  }

  /// Synchronise l'état local quand le PARENT reconstruit ce widget avec un
  /// service/ville/liste différents (ex : clic sur un autre chip de service
  /// côté admin), tout en réutilisant le même State Flutter (pas de nouvelle
  /// Key). Sans ceci, `_employees`/`_allCityEmployees` restaient figés sur
  /// leur toute première valeur (celle du premier service chargé), puisque
  /// `late ... = widget.employees` ne s'exécute qu'une seule fois à la
  /// création du State — d'où le blocage sur "Passage" quel que soit le
  /// chip cliqué ensuite.
  @override
  void didUpdateWidget(covariant ScoreView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool contextChanged =
        oldWidget.ville != widget.ville || oldWidget.service != widget.service;

    if (widget.ville != null && contextChanged) {
      // Nouveau service/ville : on retire directement du repository avec
      // le nouveau widget.service, pour rester cohérent avec
      // _onRepositoryChanged qui fait déjà exactement ça.
      _refreshFromRepository();
    } else if (oldWidget.employees != widget.employees ||
        oldWidget.allCityEmployees != widget.allCityEmployees) {
      // Le parent a fourni de nouvelles listes (même sans ville/service
      // géré ici) : on les répercute simplement.
      setState(() {
        _employees = widget.employees;
        _allCityEmployees = widget.allCityEmployees;
      });
    }
  }

  Future<void> _chargerQuotaManuel() async {
    try {
      final q = await EmployeeRepository.instance.getMaxJoursEvaluation();
      if (mounted) setState(() => _quotaManuel = q);
    } catch (_) {
      // Silencieux : reste sur le calcul automatique.
    }
  }

  void _onRepositoryChanged() {
    if (!mounted) return;
    if (widget.ville != null) {
      setState(() {
        _employees = EmployeeRepository.instance.getByCityService(
          widget.ville!,
          widget.service ?? '',
        );
        _allCityEmployees = EmployeeRepository.instance.employees
            .where((e) => e['ville'] == widget.ville)
            .toList();
      });
    } else {
      setState(() {});
    }
  }

  /// Recharge les agents (et leurs évaluations imbriquées) depuis Supabase,
  /// puis réapplique le filtre ville/service local. Nécessaire car cette
  /// vue reçoit des listes déjà filtrées au moment de la navigation, qui ne
  /// se mettent pas à jour toutes seules si une évaluation est supprimée
  /// ou modifiée ailleurs pendant que l'utilisateur reste sur cet écran.
  Future<void> _refreshFromRepository() async {
    if (widget.ville == null) return;
    setState(() => _isRefreshing = true);
    try {
      await EmployeeRepository.instance.init();
      if (!mounted) return;
      setState(() {
        _employees = EmployeeRepository.instance.getByCityService(
          widget.ville!,
          widget.service ?? '',
        );
        _allCityEmployees = EmployeeRepository.instance.employees
            .where((e) => e['ville'] == widget.ville)
            .toList();
      });
    } catch (_) {
      // Silencieux : on garde l'affichage précédent si le rechargement échoue.
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  // Mois / année actuellement affichés dans les deux panneaux.
  // Par défaut : mois et année en cours. On reste sur l'année en cours
  // (navigation possible uniquement de Janvier à Décembre de cette année).
  int _selectedMonth = DateTime.now().month;
  final int _selectedYear = DateTime.now().year;
  // "Tous" : classement basé sur le cumul de toutes les évaluations
  // (mêmes principe que le sélecteur de director_view.dart).
  bool _showAllMonths = false;

  static const List<String> _kMonthNames = [
    'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
    'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre',
  ];

  /// Dates distinctes (date_evaluation) d'un agent pour la période affichée :
  /// le mois sélectionné, ou le cumul complet si "Tous" est actif.
  Set<String> _distinctEvalDatesForPeriod(Map<String, dynamic> emp) {
    final evaluations = emp['evaluations'] as List? ?? [];
    final dates = <String>{};
    for (final ev in evaluations) {
      final rawDate = (ev['date_evaluation'] ?? '').toString();
      if (rawDate.isEmpty) continue;
      if (_showAllMonths) {
        dates.add(rawDate);
        continue;
      }
      final parsed = DateTime.tryParse(rawDate);
      if (parsed != null && parsed.year == _selectedYear && parsed.month == _selectedMonth) {
        dates.add(rawDate);
      }
    }
    return dates;
  }

  /// Libellé "jours évalués" affiché sous le score de chaque agent, ex :
  /// "18/23 j." (mois précis, quota manuel s'il est défini, sinon
  /// AUTOMATIQUE = jours du mois - 8 jours de repos) ou "24 j. (cumul)" en
  /// vue "Tous".
  String? _joursLabelForSelectedPeriod(Map<String, dynamic> emp) {
    final dates = _distinctEvalDatesForPeriod(emp);
    if (_showAllMonths) {
      if (dates.isEmpty) return null;
      return "${dates.length} j. (cumul)";
    }
    final quota = _quotaManuel ??
        EmployeeRepository.instance.quotaJoursEvaluationPourMois(_selectedYear, _selectedMonth);
    if (dates.isEmpty && quota <= 0) return null;
    return "${dates.length}/$quota j.";
  }

  double _calculateTotalScore(Map<String, dynamic> emp) {
    final evaluations = emp['evaluations'] as List? ?? [];
    if (evaluations.isEmpty) return 0.0;
    return evaluations.fold(0.0, (sum, eval) => sum + (eval['score'] ?? 0.0));
  }

  /// Score de la période actuellement sélectionnée pour cet agent : cumul
  /// total si "Tous" est actif, sinon score du mois/année sélectionné.
  double _scoreForSelectedPeriod(Map<String, dynamic> emp) {
    return _showAllMonths
        ? _calculateTotalScore(emp)
        : _calculateScoreForMonth(emp, _selectedMonth, _selectedYear);
  }

  /// Liste des évaluations d'un agent qui tombent dans le mois/année donné.
  /// Basé sur `date_evaluation` (la date choisie par le sup — potentiellement
  /// antidatée/rétrogradée) et NON `created_at` (l'horodatage réel
  /// d'enregistrement), pour qu'une évaluation rétrogradée soit bien
  /// comptabilisée sur le mois qu'elle concerne réellement.
  List<dynamic> _evaluationsForMonth(
    Map<String, dynamic> emp,
    int month,
    int year,
  ) {
    final evaluations = emp['evaluations'] as List? ?? [];
    if (evaluations.isEmpty) return const [];
    return evaluations.where((eval) {
      final rawDate = eval['date_evaluation'] as String? ?? '';
      if (rawDate.isEmpty) return false;
      final evalDate = DateTime.tryParse(rawDate);
      if (evalDate == null) return false;
      return evalDate.year == year && evalDate.month == month;
    }).toList();
  }

  /// Score combiné des évaluations d'un agent pour un mois/année donné.
  double _calculateScoreForMonth(
    Map<String, dynamic> emp,
    int month,
    int year,
  ) {
    final monthEvaluations = _evaluationsForMonth(emp, month, year);
    if (monthEvaluations.isEmpty) return 0.0;
    return monthEvaluations.fold(
      0.0,
      (sum, eval) => sum + ((eval['score'] ?? 0.0) as num).toDouble(),
    );
  }

  /// Libellé du 1er champ de contexte selon le service de l'agent (même
  /// mapping que _fieldsConfig côté evaluation_personnel_view.dart).
  String _label1ForService(String? service) {
    final s = (service ?? '').toLowerCase();
    if (s.contains('piste')) return "Chef d'équipe";
    if (s.contains('grg')) return "Agents";
    if (s.contains('fret')) return "Chef d'équipe";
    if (s.contains('ops')) return "Agent";
    return "GDV";
  }

  IconData _icon1ForService(String? service) {
    final s = (service ?? '').toLowerCase();
    if (s.contains('piste') || s.contains('grg') || s.contains('fret')) {
      return Icons.groups_outlined;
    }
    if (s.contains('ops')) return Icons.person_outline;
    return Icons.badge_outlined;
  }

  /// Les colonnes `gdv` / `poste` / `numero_vol` peuvent contenir plusieurs
  /// valeurs jointes par ", " (une session peut avoir plusieurs GDV/Agents,
  /// chacun avec son propre poste et son propre vol — voir
  /// evaluation_personnel_view.dart / _SessionEntry). On les redécoupe ici
  /// pour les réafficher ligne par ligne.
  List<String> _splitCombined(String s) =>
      s.isEmpty ? [] : s.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  void _showOverlay(
    BuildContext context,
    Offset position,
    Map<String, dynamic> evaluation, [
    String? service,
  ]) {
  _hideOverlay();

  // Hauteur estimée du popup, agrandie dynamiquement selon le nombre de
  // lignes GDV/poste/vol (une session peut en avoir plusieurs), pour que
  // le popup reste bien positionné à l'écran même quand il grandit.
  final gdvCount = _splitCombined((evaluation['gdv'] ?? '').toString()).length;
  final posteCount = _splitCombined((evaluation['poste'] ?? '').toString()).length;
  final volCount = _splitCombined((evaluation['numero_vol'] ?? '').toString()).length;
  final rowCount = [gdvCount, posteCount, volCount].reduce((a, b) => a > b ? a : b);
  final itemsCount = (evaluation['items_evalues'] as List? ?? []).length;

  final infoBlockHeight = rowCount == 0 ? 0.0 : 36.0 + rowCount * 26.0;
  final criteriaBlockHeight = itemsCount == 0 ? 40.0 : (itemsCount * 34.0).clamp(0.0, 280.0);
  final popupHeight = 120.0 + infoBlockHeight + criteriaBlockHeight;
  const popupWidth = 420.0;
  final screenHeight = MediaQuery.of(context).size.height;
  final screenWidth = MediaQuery.of(context).size.width;

  // Si le popup dépasse en bas → l'afficher AU DESSUS du curseur
  double top = position.dy + 10;
  if (top + popupHeight > screenHeight) {
    top = (position.dy - popupHeight - 10).clamp(10.0, screenHeight);
  }

  // Si le popup dépasse à droite → le décaler à gauche
  double left = position.dx + 10;
  if (left + popupWidth > screenWidth) {
    left = screenWidth - popupWidth - 10;
  }

  _overlayEntry = OverlayEntry(
    builder: (context) => Positioned(
      left: left,
      top: top,
      child: Material(
        color: Colors.transparent,
        child: _buildModernPopup(evaluation, service),
      ),
    ),
  );
  Overlay.of(context).insert(_overlayEntry!);
}
  void _hideOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  /// Petite pastille d'info utilisée dans le bandeau GDV / Poste / N° de vol
  /// du popup "Détails de l'évaluation".
  Widget _popupInfoChip(IconData icon, String label, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: Colors.purpleAccent),
        const SizedBox(width: 5),
        Text("$label : ", style: const TextStyle(color: Colors.white54, fontSize: 11)),
        Text(
          value,
          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _buildModernPopup(Map<String, dynamic> evaluation, [String? service]) {
  final items = evaluation['items_evalues'] as List? ?? [];
  final gdvList = _splitCombined((evaluation['gdv'] ?? '').toString());
  final posteList = _splitCombined((evaluation['poste'] ?? '').toString());
  final volList = _splitCombined((evaluation['numero_vol'] ?? '').toString());
  final rowCount = [gdvList.length, posteList.length, volList.length]
      .reduce((a, b) => a > b ? a : b);
  final hasVolInfo = rowCount > 0;
  final label1 = _label1ForService(service);
  final icon1 = _icon1ForService(service);

  return Container(
    width: 420,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFF16122D).withOpacity(0.97),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.purpleAccent.withOpacity(0.5)),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.4),
          blurRadius: 20,
          spreadRadius: 5,
        )
      ],
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(children: [
          Icon(Icons.assignment_turned_in_outlined, color: Colors.purpleAccent, size: 18),
          SizedBox(width: 8),
          Text(
            "Détails de l'évaluation",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
          ),
        ]),
        // Bandeau GDV / Poste / N° de vol : une ligne par GDV/Agent/Chef
        // d'équipe de la session, chacun avec SON poste et SON vol — pour
        // que le rep ait toutes les infos en un coup d'œil, sans avoir à
        // ouvrir un autre écran, même quand la session compte plusieurs GDV.
        if (hasVolInfo) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.04),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (int i = 0; i < rowCount; i++)
                  Padding(
                    padding: EdgeInsets.only(bottom: i == rowCount - 1 ? 0 : 6),
                    child: Wrap(
                      spacing: 16,
                      runSpacing: 4,
                      children: [
                        if (i < gdvList.length)
                          _popupInfoChip(icon1, rowCount > 1 ? "$label1 ${i + 1}" : label1, gdvList[i]),
                        if (i < posteList.length)
                          _popupInfoChip(Icons.meeting_room_outlined, "Poste", posteList[i]),
                        if (i < volList.length)
                          _popupInfoChip(Icons.flight, "Vol", volList[i]),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        const Divider(color: Colors.white10, height: 20),
        if (items.isEmpty)
          const Text("Aucun détail enregistré.", style: TextStyle(color: Colors.white54))
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 280),
            // Pas de Scrollbar ici : à l'intérieur d'un OverlayEntry (popup au
            // survol), un Scrollbar sans ScrollController explicite ne trouve
            // pas de position à laquelle s'attacher et provoque des erreurs
            // de rendu (gel de l'interface au clic). Le défilement à la
            // molette/au glissement reste pleinement fonctionnel sans lui.
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index] as Map<String, dynamic>;
                final critere = item['critere'] ?? '—';
                final choix = item['choix'] ?? '—';
                final score = (item['score'] ?? 0.0) as num;

                // Couleur selon le score
                Color scoreColor;
                if (score >= 3.0) {
                  scoreColor = Colors.greenAccent;
                } else if (score >= 1.5) scoreColor = Colors.orangeAccent;
                else scoreColor = Colors.redAccent;

                // Emoji du critère
                final emoji = _kCriteria.firstWhere(
                  (c) => c['title'] == critere,
                  orElse: () => {'emoji': '📋'},
                )['emoji'];

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "$emoji $critere : ",
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          choix,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w500,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: scoreColor.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          score.toStringAsFixed(1),
                          style: TextStyle(
                            color: scoreColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    ),
  );
}
  @override
  void dispose() {
    EmployeeRepository.instance.removeListener(_onRepositoryChanged);
    _hideOverlay();
     _searchCtrl.dispose(); // ← AJOUTER
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_employees.isEmpty) {
      return Center(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Text(
            'Aucun agent disponible pour cette ville / service.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 16),
          ),
        ),
      );
    }
    
    // ← AJOUTER juste avant return Scaffold
final filteredEmployees = _employees.where((emp) {
  if (_searchQuery.isEmpty) return true;
  final q = _searchQuery.toLowerCase();
  return (emp['nom'] ?? '').toLowerCase().contains(q) ||
      (emp['prenom'] ?? '').toLowerCase().contains(q);
}).toList();

   // Liste alphabétique (nom puis prénom) pour le panneau "Historique des évaluations"
final alphabeticalEmployees = List<Map<String, dynamic>>.from(filteredEmployees)
  ..sort((a, b) {
    final nomCompare = (a['nom'] ?? '').toString().toLowerCase()
        .compareTo((b['nom'] ?? '').toString().toLowerCase());
    if (nomCompare != 0) return nomCompare;
    return (a['prenom'] ?? '').toString().toLowerCase()
        .compareTo((b['prenom'] ?? '').toString().toLowerCase());
  });

   List<Map<String, dynamic>> rankedList = List.from(filteredEmployees); // ← utiliser filteredEmployees
// Le classement reste trié par meilleure note, calculée sur la période
// sélectionnée (mois précis, ou cumul si "Tous").
rankedList.sort(
  (a, b) => _scoreForSelectedPeriod(b).compareTo(_scoreForSelectedPeriod(a)),
);

// Meilleur score de la période sélectionnée par service, dans la même
// ville (tous services confondus) — sert uniquement à repérer le "Nominé"
// de chaque service. Le "Meilleur Agent du mois" toutes villes confondues
// reste une prérogative du DEX (director_view.dart) : côté reps, l'agent
// en tête n'est jamais présenté autrement qu'en "Nominé du mois", même
// quand sa note est la plus haute de tous les services.
final Map<String, double> bestScoreByService = {};
for (final emp in _allCityEmployees) {
  final svc = emp['service'] ?? '';
  final periodScore = _scoreForSelectedPeriod(emp);
  if (periodScore <= 0) continue;
  if (!bestScoreByService.containsKey(svc) || periodScore > bestScoreByService[svc]!) {
    bestScoreByService[svc] = periodScore;
  }
}

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildMonthSelector(),
            Expanded(
              child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: Container(
                padding: const EdgeInsets.only(right: 25),
                decoration: const BoxDecoration(
                  border: Border(
                    right: BorderSide(color: Colors.white10, width: 1),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader("HISTORIQUE DES ÉVALUATIONS", Icons.history),
const SizedBox(height: 12),
// ← AJOUTER LA BARRE DE RECHERCHE
SizedBox(
  height: 36,
  child: TextField(
    controller: _searchCtrl,
    onChanged: (v) => setState(() => _searchQuery = v),
    style: const TextStyle(color: Colors.white, fontSize: 12),
    decoration: InputDecoration(
      hintText: 'Rechercher par nom ou prénom…',
      hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
      prefixIcon: const Icon(Icons.search, color: Colors.white24, size: 16),
      suffixIcon: _searchQuery.isNotEmpty
          ? GestureDetector(
              onTap: () => setState(() {
                _searchQuery = '';
                _searchCtrl.clear();
              }),
              child: const Icon(Icons.close, color: Colors.white24, size: 14),
            )
          : null,
      filled: true,
      fillColor: Colors.white.withOpacity(0.05),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(vertical: 8),
    ),
  ),
),
const SizedBox(height: 14),
Expanded(
  child: filteredEmployees.isEmpty
      ? Center(
          child: Text(
            'Aucun résultat pour "$_searchQuery"',
            style: const TextStyle(color: Colors.white38, fontSize: 13),
          ),
        )
      : ListView.builder(
          itemCount: alphabeticalEmployees.length, // ← tri alphabétique nom/prénom
          itemBuilder: (context, index) {
            final emp = alphabeticalEmployees[index]; // ← tri alphabétique nom/prénom
                          return _buildEmployeeEvaluationHistory(emp);
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Container(
                padding: const EdgeInsets.only(left: 35),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader("CLASSEMENT GLOBAL", Icons.leaderboard),
                    const SizedBox(height: 25),
                    Expanded(
                      child: ListView.builder(
                        itemCount: rankedList.length,
                        itemBuilder: (context, index) {
                          final emp = rankedList[index];
                          final empPeriodScore = _scoreForSelectedPeriod(emp);
                          final empService = emp['service'] ?? '';
                          final bestOfEmpService = bestScoreByService[empService];
                          final isBestOfService = empPeriodScore > 0 &&
                              bestOfEmpService != null &&
                              empPeriodScore == bestOfEmpService;

                          // Toujours "Nominé", jamais "Meilleur Agent" ici
                          // — cette distinction reste au DEX.
                          final badge = isBestOfService ? RankBadge.nominated : RankBadge.none;

                          return _AnimatedRankingCard(
                            rank: index + 1,
                            emp: emp,
                            displayScore: empPeriodScore,
                            badge: badge,
                            periodLabel: _showAllMonths ? "(toutes périodes)" : "du mois",
                            joursLabel: _joursLabelForSelectedPeriod(emp),
                            onTap: () {
                              print("Clic sur : ${emp['nom']}");
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthSelector() {
    final isCurrentMonth = _selectedMonth == DateTime.now().month &&
        _selectedYear == DateTime.now().year;

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          const Icon(Icons.calendar_month, color: Colors.purpleAccent, size: 18),
          const SizedBox(width: 10),
          const Text(
            "Période affichée :",
            style: TextStyle(color: Colors.white54, fontSize: 12),
          ),
          const SizedBox(width: 8),
          // Chip "Tous" : cumul de toutes les évaluations (même principe
          // que le sélecteur de mois de director_view.dart).
          ChoiceChip(
            label: const Text("Tous"),
            selected: _showAllMonths,
            onSelected: (_) => setState(() => _showAllMonths = true),
            backgroundColor: const Color(0xFF16122D),
            selectedColor: Colors.amber.withOpacity(0.18),
            labelStyle: TextStyle(
              color: _showAllMonths ? Colors.amber : Colors.white54,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: _showAllMonths ? Colors.amber : Colors.white12),
            ),
          ),
          const SizedBox(width: 8),
          Opacity(
            opacity: _showAllMonths ? 0.4 : 1.0,
            child: IgnorePointer(
              ignoring: _showAllMonths,
              child: IconButton(
                icon: const Icon(Icons.chevron_left, color: Colors.white54, size: 20),
                tooltip: 'Mois précédent',
                onPressed: _selectedMonth > 1
                    ? () => setState(() {
                          _selectedMonth--;
                          _showAllMonths = false;
                        })
                    : null,
              ),
            ),
          ),
          Opacity(
            opacity: _showAllMonths ? 0.4 : 1.0,
            child: IgnorePointer(
              ignoring: _showAllMonths,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.purpleAccent.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.purpleAccent.withOpacity(0.3)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _selectedMonth,
                    dropdownColor: const Color(0xFF16122D),
                    style: const TextStyle(
                      color: Colors.purpleAccent,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                    iconEnabledColor: Colors.purpleAccent,
                    items: List.generate(12, (i) => i + 1)
                        .map(
                          (m) => DropdownMenuItem(
                            value: m,
                            child: Text("${_kMonthNames[m - 1]} $_selectedYear"),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setState(() {
                          _selectedMonth = v;
                          _showAllMonths = false;
                        });
                      }
                    },
                  ),
                ),
              ),
            ),
          ),
          Opacity(
            opacity: _showAllMonths ? 0.4 : 1.0,
            child: IgnorePointer(
              ignoring: _showAllMonths,
              child: IconButton(
                icon: const Icon(Icons.chevron_right, color: Colors.white54, size: 20),
                tooltip: 'Mois suivant',
                onPressed: _selectedMonth < 12
                    ? () => setState(() {
                          _selectedMonth++;
                          _showAllMonths = false;
                        })
                    : null,
              ),
            ),
          ),
          const Spacer(),
          if (widget.ville != null)
            IconButton(
              onPressed: _isRefreshing ? null : _refreshFromRepository,
              tooltip: "Actualiser (récupère les dernières suppressions/modifications)",
              icon: _isRefreshing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.purpleAccent),
                    )
                  : const Icon(Icons.refresh, color: Colors.purpleAccent, size: 18),
            ),
          if (!isCurrentMonth || _showAllMonths)
            TextButton.icon(
              onPressed: () => setState(() {
                _selectedMonth = DateTime.now().month;
                _showAllMonths = false;
              }),
              icon: const Icon(Icons.today, size: 14, color: Colors.orangeAccent),
              label: const Text(
                "Revenir au mois actuel",
                style: TextStyle(color: Colors.orangeAccent, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFFFF8C00), size: 18),
        const SizedBox(width: 12),
        Text(

          title,
          style: const TextStyle(
            color: Color(0xFFFF8C00),
            fontWeight: FontWeight.bold,
            fontSize: 13,
            letterSpacing: 1.5,
          ),
        ),
      ],
    );
  }

  /// Libellés de choix "Ponctualité" comptabilisés comme un retard (même
  /// liste que director_dashboard_view.dart / suivi_retards_view.dart).
  static const Set<String> _kChoixRetard = {
    'h+7 à 15mn',
    'au dela de 15mn',
    'au delà de 15mn',
    'au-delà de 15mn',
  };

  /// Minutes de retard enregistrées sur l'item "Ponctualité" de cette
  /// évaluation, ou null si l'agent n'était pas en retard ce jour-là (ou si
  /// la durée n'a pas été renseignée). Basé sur `item['retard_minutes']`,
  /// le même champ que celui utilisé par le Relevé des retards à
  /// l'embauche (suivi_retards_view.dart), pour rester cohérent.
  int? _retardMinutesFromEval(Map<String, dynamic> eval) {
    final items = eval['items_evalues'] as List? ?? [];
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

  Widget _buildEmployeeEvaluationHistory(Map<String, dynamic> emp) {
    // Uniquement les évaluations du mois/année sélectionné.
    final evaluations = _evaluationsForMonth(emp, _selectedMonth, _selectedYear);
    final monthScore = _calculateScoreForMonth(emp, _selectedMonth, _selectedYear);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.02),
        borderRadius: BorderRadius.circular(15),
      ),
      child: ExpansionTile(
        iconColor: Colors.purpleAccent,
        collapsedIconColor: Colors.white24,
        title: Row(
          children: [
            CircleAvatar(
              radius: 15,
              backgroundColor: Colors.purpleAccent.withOpacity(0.2),
              child: Text(
                emp['nom'][0],
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                "${emp['nom']} ${emp['prenom']}",
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Text(
              "${monthScore.toStringAsFixed(1)} pts",
              style: const TextStyle(
                color: Colors.purpleAccent,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        subtitle: Text(
          "${emp['fonction']} • ${emp['ville']} • ${emp['service']}",
          style: const TextStyle(color: Colors.white38, fontSize: 11),
        ),
        children: evaluations.isEmpty
            ? [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    "Aucune évaluation enregistrée pour ${_kMonthNames[_selectedMonth - 1]} $_selectedYear",
                    style: const TextStyle(color: Colors.white54),
                  ),
                ),
              ]
            : [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(
                        label: Text('Date', style: TextStyle(color: Colors.white)),
                      ),
                      DataColumn(
                        label: Text('Évaluateur', style: TextStyle(color: Colors.white)),
                      ),
                      DataColumn(
                        label: Text('Score', style: TextStyle(color: Colors.white)),
                      ),
                      DataColumn(
                        label: Text('Retard', style: TextStyle(color: Colors.white)),
                      ),
                    ],
                    rows: evaluations.map((eval) {
         // Date affichée = date_evaluation (celle choisie par le sup,
         // potentiellement antidatée/rétrogradée), pas created_at (horodatage
         // réel d'enregistrement en base).
  final rawDate = eval['date_evaluation'] ?? '';
  final parts = rawDate.isNotEmpty ? rawDate.substring(0, 10).split('-') : [];
  final formattedDate = parts.length == 3
      ? '${parts[2]}/${parts[1]}/${parts[0]}'
      : '—';
  final retardMinutes = _retardMinutesFromEval(eval as Map<String, dynamic>);

  return DataRow(
    cells: [
      DataCell(
        Text(
          formattedDate, // ✅ AVANT : eval['date'] ?? ''
          style: const TextStyle(color: Colors.white70),
        ),
      ),
      DataCell(
        Text(
          eval['evaluateur'] ?? '—', // ✅ AVANT : eval['evaluator'] ?? ''
          style: const TextStyle(color: Colors.white70),
        ),
      ),
                          DataCell(
                            Builder(
                              builder: (BuildContext cellContext) {
                                return MouseRegion(
                                  cursor: SystemMouseCursors.click,
                                  onEnter: (event) {
                                    final RenderBox box = cellContext.findRenderObject() as RenderBox;
                                    final offset = box.localToGlobal(Offset.zero);
                                    _showOverlay(context, offset, eval, emp['service']?.toString());
                                  },
                                  onExit: (event) {
                                    _hideOverlay();
                                  },
                                  child: Text(
                                    (eval['score'] ?? 0.0).toStringAsFixed(1),
                                    style: const TextStyle(
                                      color: Colors.purpleAccent,
                                      fontWeight: FontWeight.bold,
                                      decoration: TextDecoration.underline,
                                      decorationColor: Colors.purpleAccent,
                                    ),
                                  ),
                                );
                              }
                            ),
                          ),
                          DataCell(
                            retardMinutes == null
                                ? const Text('—', style: TextStyle(color: Colors.white24))
                                : Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.redAccent.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: Colors.redAccent.withOpacity(0.4)),
                                    ),
                                    child: Text(
                                      "retard : $retardMinutes min",
                                      style: const TextStyle(
                                        color: Colors.redAccent,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ],
      ),
    );
  }
}