import 'dart:convert';
import 'package:flutter/material.dart';
import 'employee_repository.dart';
import 'auth_manager.dart';

class SuiviRetardsView extends StatefulWidget {
  final List<String> villes;

  const SuiviRetardsView({super.key, required this.villes});

  @override
  State<SuiviRetardsView> createState() => _SuiviRetardsViewState();
}

class _SuiviRetardsViewState extends State<SuiviRetardsView> {
  int _selectedMonth = DateTime.now().month;
  final int _selectedYear = DateTime.now().year;
  bool _showAllMonths = false;
  String? _agentDeplieId;
  String _searchQuery = '';
  final _searchCtrl = TextEditingController();
  final _monthScrollCtrl = ScrollController();
  final _listScrollCtrl = ScrollController();

  final List<String> _servicesDisponibles = ['Tous', 'passage', 'ops', 'piste', 'fret', 'garage'];
  String _filtreServiceSelectionne = 'Tous';

  bool _isFullAccess = false;
  Set<String> _allowedServices = {};

  static const List<String> _kMonthNames = [
    'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
    'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre',
  ];

 @override
  void initState() {
    super.initState();
    EmployeeRepository.instance.addListener(_onRepositoryChanged);

    final role = AuthManager.currentUserRole.toLowerCase().trim();
    _isFullAccess = role == 'admin' || role == 'dex';

    // Récupération sécurisée des services autorisés
    final rawServices = AuthManager.currentUserServices;
    _allowedServices = rawServices.map((s) => s.toString().toLowerCase().trim()).toSet();

    if (!_isFullAccess) {
      final premierAutorise = _servicesDisponibles
          .where((s) => s != 'Tous' && _allowedServices.contains(s.toLowerCase()))
          .toList();
      _filtreServiceSelectionne = premierAutorise.isNotEmpty
          ? premierAutorise.first
          : (_allowedServices.isNotEmpty ? _allowedServices.first : 'passage');
    } else {
      _filtreServiceSelectionne = 'Tous';
    }
  }

  @override
  void dispose() {
    EmployeeRepository.instance.removeListener(_onRepositoryChanged);
    _searchCtrl.dispose();
    _monthScrollCtrl.dispose();
    _listScrollCtrl.dispose();
    super.dispose();
  }

  void _onRepositoryChanged() {
    if (mounted) setState(() {});
  }

  List<Map<String, dynamic>> get _agents {
    try {
      return EmployeeRepository.instance.employees
          .where((e) => widget.villes.isEmpty || widget.villes.contains((e['ville'] ?? '').toString().toUpperCase()))
          .toList();
    } catch (_) {
      return [];
    }
  }

  List<Map<String, dynamic>> _retardsDe(Map<String, dynamic> agent) {
    dynamic rawEvals = agent['evaluations'];
    List evals = [];

    if (rawEvals is List) {
      evals = rawEvals;
    } else if (rawEvals is String && rawEvals.isNotEmpty) {
      try {
        evals = jsonDecode(rawEvals) as List;
      } catch (_) {}
    }

    final List<Map<String, dynamic>> retards = [];
    for (final e in evals) {
      if (e is! Map) continue;

      dynamic rawItems = e['items_evalues'];
      List items = [];
      if (rawItems is List) {
        items = rawItems;
      } else if (rawItems is String && rawItems.isNotEmpty) {
        try {
          items = jsonDecode(rawItems) as List;
        } catch (_) {}
      }

      final item = items.firstWhere(
        (it) => it is Map && it['critere']?.toString().toLowerCase() == 'ponctualité' && it['retard_minutes'] != null,
        orElse: () => null,
      );
      if (item == null) continue;

      // Parsing robuste des minutes (supporte int, double, String)
      int minutes = 0;
      final rawMinutes = item['retard_minutes'];
      if (rawMinutes is num) {
        minutes = rawMinutes.toInt();
      } else if (rawMinutes != null) {
        minutes = int.tryParse(rawMinutes.toString()) ?? 0;
      }

      if (minutes <= 0) continue;

      final rawDate = (e['date_evaluation'] ?? '').toString();
      final date = DateTime.tryParse(rawDate);
      if (date == null) continue;
      if (!_showAllMonths && (date.year != _selectedYear || date.month != _selectedMonth)) continue;

      retards.add({
        'date': rawDate,
        'minutes': minutes,
        'evaluateur': (e['evaluateur'] ?? '').toString(),
        'choix': (item['choix'] ?? '').toString(),
      });
    }

    retards.sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
    return retards;
  }

  String _formatMinutes(int total) {
    final h = total ~/ 60;
    final m = total % 60;
    return "${h.toString().padLeft(2, '0')}h:${m.toString().padLeft(2, '0')}mn";
  }

  String _formatDateFr(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    return "${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}";
  }

  Color _getServiceColor(String service) {
    switch (service.toLowerCase().trim()) {
      case 'passage': return Colors.lightBlueAccent;
      case 'ops': return Colors.purpleAccent;
      case 'piste': return Colors.orangeAccent;
      case 'fret': return Colors.tealAccent;
      case 'garage': return Colors.blueGrey;
      default: return Colors.redAccent;
    }
  }

  @override
  Widget build(BuildContext context) {
    final String filtreEffectif = (!_isFullAccess && !_allowedServices.contains(_filtreServiceSelectionne.toLowerCase()))
        ? (_allowedServices.isNotEmpty ? _allowedServices.first : 'passage')
        : _filtreServiceSelectionne;

    final agentsAvecRetard = <Map<String, dynamic>>[];

    for (final a in _agents) {
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase().trim();
        final nomComplet = "${a['nom'] ?? ''} ${a['prenom'] ?? ''}".toLowerCase();
        if (!nomComplet.contains(q)) continue;
      }

      final String serviceAgent = (a['service'] ?? 'Passage').toString().trim();
      final String serviceAgentLower = serviceAgent.toLowerCase();

      if (!_isFullAccess) {
        if (!_allowedServices.contains(serviceAgentLower)) continue;
        if (filtreEffectif.toLowerCase() != serviceAgentLower) continue;
      } else if (filtreEffectif != 'Tous' && serviceAgentLower != filtreEffectif.toLowerCase()) {
        continue;
      }

      final retards = _retardsDe(a);
      if (retards.isEmpty) continue;

      final total = retards.fold<int>(0, (sum, r) => sum + (r['minutes'] as int? ?? 0));
      agentsAvecRetard.add({
        'agent': a,
        'retards': retards,
        'total': total,
        'service': serviceAgent,
      });
    }

    // Tri sécurisé multicritère
    agentsAvecRetard.sort((a, b) {
      final String svcA = (a['service'] ?? '').toString();
      final String svcB = (b['service'] ?? '').toString();
      int cmp = svcA.compareTo(svcB);
      if (cmp != 0) return cmp;

      final int totalA = a['total'] as int? ?? 0;
      final int totalB = b['total'] as int? ?? 0;
      return totalB.compareTo(totalA);
    });

    final totalGeneral = agentsAvecRetard.fold<int>(0, (sum, d) => sum + (d['total'] as int? ?? 0));

    return Theme(
      data: Theme.of(context).copyWith(
        scrollbarTheme: ScrollbarThemeData(
          thumbColor: WidgetStateProperty.all(const Color(0xFFDC2626).withOpacity(0.55)),
          trackColor: WidgetStateProperty.all(const Color(0xFFFEE2E2)),
          trackBorderColor: WidgetStateProperty.all(const Color(0xFFFCA5A5)),
          radius: const Radius.circular(8),
          thickness: WidgetStateProperty.all(8),
        ),
      ),
      child: Container(
        color: const Color(0xFFF8FAFC),
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildMonthSelector(),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10.0),
              child: Divider(color: Color(0xFFE2E8F0), height: 1, thickness: 1),
            ),
            _buildServiceFilterSelector(),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Container(
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.03),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.black12),
                    ),
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _searchQuery = v),
                      style: const TextStyle(color: Color(0xFF1E293B), fontSize: 13),
                      decoration: const InputDecoration(
                        hintText: 'Rechercher un agent…',
                        hintStyle: TextStyle(color: Colors.black38, fontSize: 13),
                        prefixIcon: Icon(Icons.search, color: Colors.black38, size: 18),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(vertical: 9),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFCA5A5)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.schedule, size: 14, color: Color(0xFFDC2626)),
                      const SizedBox(width: 6),
                      Text(
                        "Cumul général : ${_formatMinutes(totalGeneral)}",
                        style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: agentsAvecRetard.isEmpty
                    ? const Center(
                        key: ValueKey('empty_state'),
                        child: Text("Aucun retard enregistré sur cette période.", style: TextStyle(color: Colors.black45)),
                      )
                    : Scrollbar(
                        controller: _listScrollCtrl,
                        thumbVisibility: true,
                        trackVisibility: true,
                        child: ListView.separated(
                          controller: _listScrollCtrl,
                          itemCount: agentsAvecRetard.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, index) => _buildAgentTile(agentsAvecRetard[index]),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildServiceFilterSelector() {
    return SizedBox(
      height: 34,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _servicesDisponibles.length,
        itemBuilder: (context, index) {
          final service = _servicesDisponibles[index];
          final bool isEnabled = _isFullAccess || _allowedServices.contains(service.toLowerCase());
          final isSelected = _filtreServiceSelectionne.toLowerCase() == service.toLowerCase() && isEnabled;

          final Color bgColor = isSelected
              ? const Color(0xFF0F172A)
              : (isEnabled ? Colors.white : const Color(0xFFE2E8F0));
          final Color textColor = isSelected
              ? Colors.white
              : (isEnabled ? const Color(0xFF475569) : const Color(0xFF64748B));
          final Color borderColor = isSelected
              ? Colors.transparent
              : (isEnabled ? const Color(0xFFE2E8F0) : const Color(0xFFCBD5E1));

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: Text(service.toUpperCase()),
              selected: isSelected,
              selectedColor: bgColor,
              backgroundColor: bgColor,
              disabledColor: bgColor,
              checkmarkColor: Colors.white,
              showCheckmark: isSelected,
              labelStyle: TextStyle(
                color: textColor,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: borderColor),
              ),
              onSelected: isEnabled
                  ? (_) {
                      setState(() {
                        _filtreServiceSelectionne = service;
                      });
                    }
                  : null,
            ),
          );
        },
      ),
    );
  }

  Widget _buildAgentTile(Map<String, dynamic> data) {
    final agent = data['agent'] as Map<String, dynamic>;
    final retards = data['retards'] as List<Map<String, dynamic>>;
    final total = data['total'] as int? ?? 0;
    final id = (agent['id'] ?? '').toString();
    final deplie = _agentDeplieId == id;

    final String service = (data['service'] ?? 'Passage').toString();
    final Color colorSvc = _getServiceColor(service);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 4),
          )
        ],
        border: Border.all(color: deplie ? const Color(0xFFE2E8F0) : Colors.transparent),
      ),
      child: Column(
        children: [
          ListTile(
            onTap: () => setState(() => _agentDeplieId = deplie ? null : id),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: Container(
              width: 3,
              height: 32,
              decoration: BoxDecoration(
                color: colorSvc,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            title: Text(
              "${(agent['nom'] ?? '').toString().toUpperCase()} ${agent['prenom'] ?? ''}",
              style: const TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold, fontSize: 14),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4.0),
              child: Text(
                service.toUpperCase(),
                style: TextStyle(color: colorSvc, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5),
              ),
            ),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: total > 30 ? const Color(0xFFFEF2F2) : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                "$total min",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: total > 30 ? const Color(0xFFDC2626) : const Color(0xFF475569),
                ),
              ),
            ),
          ),
          if (deplie)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(color: Color(0xFFF1F5F9), height: 1),
                  const SizedBox(height: 10),
                  ...retards.map((r) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(_formatDateFr((r['date'] ?? '').toString()), style: const TextStyle(color: Color(0xFF64748B), fontSize: 12)),
                            Text(
                              "+${r['minutes'] ?? 0} min",
                              style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      )),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMonthSelector() {
    Widget chip({required String label, required bool isSelected, required VoidCallback onTap}) {
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: isSelected,
          onSelected: (_) => onTap(),
          backgroundColor: const Color(0xFFF1F5F9),
          selectedColor: const Color(0xFFFEF2F2),
          labelStyle: TextStyle(
            color: isSelected ? const Color(0xFFDC2626) : const Color(0xFF475569),
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: isSelected ? const Color(0xFFFCA5A5) : const Color(0xFFE2E8F0),
              width: 1,
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: 46,
      child: Scrollbar(
        controller: _monthScrollCtrl,
        thumbVisibility: true,
        trackVisibility: true,
        child: ListView(
          controller: _monthScrollCtrl,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(bottom: 8),
          children: [
            chip(label: "Tous les mois", isSelected: _showAllMonths, onTap: () => setState(() => _showAllMonths = true)),
            ...List.generate(12, (i) => i + 1).map((m) => chip(
                  label: "${_kMonthNames[m - 1]} $_selectedYear",
                  isSelected: !_showAllMonths && m == _selectedMonth,
                  onTap: () => setState(() {
                    _selectedMonth = m;
                    _showAllMonths = false;
                  }),
                )),
          ],
        ),
      ),
    );
  }
}