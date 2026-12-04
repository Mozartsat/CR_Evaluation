// lib/screens/conges/saisie_conges_view.dart
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../auth_manager.dart';
import '../../employee_repository.dart';
import '../../services/conges_cache_service.dart';
import '../../services/conges_calcul_service.dart';

class SaisieCongesView extends StatefulWidget {
  final VoidCallback? onDemandeCreee;
  final VoidCallback? onDemandeEnregistree;

  const SaisieCongesView({
    super.key,
    this.onDemandeCreee,
    this.onDemandeEnregistree,
  });

  @override
  State<SaisieCongesView> createState() => _SaisieCongesViewState();
}

class _SaisieCongesViewState extends State<SaisieCongesView> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  dynamic _selectedAgent;
  String _searchQuery = '';
  String _selectedTypeCode = 'CP';

  bool _isModeManuel = false;

  late DateTime _dateDepart;
  late DateTime _dateRetour;
  late DateTime _dateReprise;
  int _selectedDureeJours = 1;

  late CongesCalculResult _calculResult;
  int? _hoveredJour;

  final _telephoneCtrl = TextEditingController(text: '+242 06');
  final _lieuCtrl = TextEditingController(text: 'Pointe-Noire');
  final _interimCtrl = TextEditingController();
  final _motifCtrl = TextEditingController();

  final ScrollController _mainVerticalScrollController = ScrollController();
  final ScrollController _typesHorizontalScrollController = ScrollController();

  bool _isSaving = false;

  List<dynamic> _cachedAgentsFiltres = [];
  Map<String, int> _cachedDroitsAnciennete = {};
  List<Map<String, dynamic>> _demandesSupabase = [];

  String _filtreServiceSelectionne = 'ALL';
  String _filtreVilleSelectionnee = 'ALL';

  @override
  void initState() {
    super.initState();
    EmployeeRepository.instance.addListener(_onRepoChanged);
    CongesCacheService.instance.addListener(_onCacheChanged);

    CongesCacheService.instance.chargerTout();
    _chargerHistoriqueDemandes();

    final feries = CongesCacheService.instance.joursFeries;
    _dateDepart = CongesCalculService.trouverProchaineDateOuvrable(DateTime.now(), feries);
    _recalculer();

    _rafraichirAgentsFiltres();
    if (_cachedAgentsFiltres.isNotEmpty) {
      _selectedAgent = _cachedAgentsFiltres.first;
      _mettreAJourChampsAgent(_selectedAgent);
    }
  }

  @override
  void dispose() {
    EmployeeRepository.instance.removeListener(_onRepoChanged);
    CongesCacheService.instance.removeListener(_onCacheChanged);
    _mainVerticalScrollController.dispose();
    _typesHorizontalScrollController.dispose();
    _telephoneCtrl.dispose();
    _lieuCtrl.dispose();
    _interimCtrl.dispose();
    _motifCtrl.dispose();
    super.dispose();
  }

  void _onRepoChanged() {
    if (mounted) {
      _rafraichirAgentsFiltres();
      setState(() {});
    }
  }

  void _onCacheChanged() {
    if (mounted) {
      _chargerHistoriqueDemandes();
      _rafraichirAgentsFiltres();
      _recalculer();
      setState(() {});
    }
  }

  Future<void> _chargerHistoriqueDemandes() async {
    try {
      final res = await Supabase.instance.client.from('demandes_conges').select('*');
      if (mounted) {
        setState(() {
          _demandesSupabase = List<Map<String, dynamic>>.from(res);
        });
      }
    } catch (e) {
      debugPrint('Erreur chargement demandes: $e');
    }
  }

  void _recalculer() {
    final feries = CongesCacheService.instance.joursFeries;
    if (_isModeManuel) {
      _calculResult = CongesCalculService.calculerDepuisPeriode(
        dateDepart: _dateDepart,
        dateRetour: _dateRetour,
        feries: feries,
      );
      _selectedDureeJours = _calculResult.joursOuvres;
      _dateReprise = _calculResult.dateReprise;
    } else {
      _calculResult = CongesCalculService.calculerDepuisDuree(
        dateDepart: _dateDepart,
        nbJoursOuvres: _selectedDureeJours,
        feries: feries,
      );
      _dateRetour = _calculResult.dateRetour;
      _dateReprise = _calculResult.dateReprise;
    }
    if (mounted) setState(() {});
  }

  String _formatDate(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  void _mettreAJourChampsAgent(dynamic agent) {
    if (agent == null) return;
    final tel = _getAgentTelephone(agent);
    if (tel.isNotEmpty) _telephoneCtrl.text = tel;
    final ville = _getAgentVille(agent);
    _lieuCtrl.text = ville.toUpperCase() == 'BZV' ? 'Brazzaville' : 'Pointe-Noire';
  }

  void _rafraichirAgentsFiltres() {
    final role = AuthManager.currentUserRole.toLowerCase().trim();
    final userCity = AuthManager.currentUserCity.toUpperCase().trim();
    final userServices = AuthManager.currentUserServices.map((s) => s.toLowerCase().trim()).toSet();
    final bool isAdmin = role == 'admin' || role == 'superadmin';
    final bool isDex = role.contains('dex');
    final bool isRepOps = role.contains('repops');

    final list = EmployeeRepository.instance.employees.where((e) {
      final agentVille = _getAgentVille(e).toUpperCase().trim();
      final agentService = _getAgentService(e).toLowerCase().trim();

      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase().trim();
        final nomComplet = '${_getAgentNom(e)} ${_getAgentPrenom(e)}'.toLowerCase();
        final mat = _getAgentMatricule(e).toLowerCase();
        if (!nomComplet.contains(q) && !mat.contains(q)) return false;
      }

      // Filtres Admin
      if (isAdmin) {
        if (_filtreVilleSelectionnee != 'ALL' && agentVille != _filtreVilleSelectionnee) return false;
        if (_filtreServiceSelectionne != 'ALL' && !agentService.contains(_filtreServiceSelectionne.toLowerCase())) return false;
        return true;
      }

      // Filtres DEX
      if (isDex) {
        if (userCity.isNotEmpty && userCity != 'ALL' && agentVille != userCity) return false;
        if (_filtreServiceSelectionne != 'ALL' && !agentService.contains(_filtreServiceSelectionne.toLowerCase())) return false;
        return true;
      }

      // ⚡ FILTRES REPOPS (OPS & PISTE UNIQUEMENT)
      if (isRepOps) {
        if (userCity.isNotEmpty && userCity != 'ALL' && agentVille != userCity) return false;
        if (_filtreServiceSelectionne == 'Ops') {
          return agentService.contains('ops');
        } else if (_filtreServiceSelectionne == 'Piste') {
          return agentService.contains('piste');
        }
        // ALL : Seulement Ops et Piste
        return agentService.contains('ops') || agentService.contains('piste');
      }

      // Autres Responsables de service mono-service
      String targetCity = userCity;
      if (role.contains('pnr')) targetCity = 'PNR';
      if (role.contains('bzv')) targetCity = 'BZV';
      if (targetCity.isNotEmpty && targetCity != 'ALL' && agentVille != targetCity) return false;

      if (userServices.isNotEmpty) {
        return userServices.any((s) => agentService.contains(s) || s.contains(agentService));
      }

      return true;
    }).toList();

    list.sort((a, b) {
      final comp = _getAgentNom(a).toLowerCase().compareTo(_getAgentNom(b).toLowerCase());
      if (comp != 0) return comp;
      return _getAgentPrenom(a).toLowerCase().compareTo(_getAgentPrenom(b).toLowerCase());
    });

    _cachedAgentsFiltres = list;

    final Map<String, int> mapDroits = {};
    for (final a in list) {
      final id = _getAgentId(a);
      final calc = _calculerDroitsAnciennete(a);
      mapDroits[id] = calc['joursDroit'] as int;
    }
    _cachedDroitsAnciennete = mapDroits;

    // Si l'agent actuellement sélectionné ne fait plus partie du filtre, on bascule sur le premier
    if (_selectedAgent != null) {
      final idActuel = _getAgentId(_selectedAgent);
      final existe = list.any((a) => _getAgentId(a) == idActuel);
      if (!existe && list.isNotEmpty) {
        _selectedAgent = list.first;
        _mettreAJourChampsAgent(_selectedAgent);
      } else if (list.isEmpty) {
        _selectedAgent = null;
      }
    } else if (list.isNotEmpty) {
      _selectedAgent = list.first;
      _mettreAJourChampsAgent(_selectedAgent);
    }
  }

  String _getAgentId(dynamic a) {
    if (a == null) return '';
    try { return (a.id ?? '').toString(); } catch (_) {}
    try { return (a['id'] ?? '').toString(); } catch (_) {}
    return '';
  }

  String _getAgentNom(dynamic a) {
    if (a == null) return '';
    try { return (a.nom ?? '').toString(); } catch (_) {}
    try { return (a['nom'] ?? '').toString(); } catch (_) {}
    return '';
  }

  String _getAgentPrenom(dynamic a) {
    if (a == null) return '';
    try { return (a.prenom ?? '').toString(); } catch (_) {}
    try { return (a['prenom'] ?? '').toString(); } catch (_) {}
    return '';
  }

  String _getAgentMatricule(dynamic a) {
    if (a == null) return '';
    try { return (a.matricule ?? '').toString(); } catch (_) {}
    try { return (a['matricule'] ?? '').toString(); } catch (_) {}
    return '';
  }

  String _getAgentService(dynamic a) {
    if (a == null) return 'Passage';
    try { return (a.service ?? 'Passage').toString(); } catch (_) {}
    try { return (a['service'] ?? 'Passage').toString(); } catch (_) {}
    return 'Passage';
  }

  String _getAgentVille(dynamic a) {
    if (a == null) return 'PNR';
    try { return (a.ville ?? 'PNR').toString(); } catch (_) {}
    try { return (a['ville'] ?? 'PNR').toString(); } catch (_) {}
    return 'PNR';
  }

  String _getAgentTelephone(dynamic a) {
    if (a == null) return '';
    try { return (a.telephone ?? '').toString(); } catch (_) {}
    try { return (a['telephone'] ?? '').toString(); } catch (_) {}
    return '';
  }

  String _getAgentDateEmbauche(dynamic a) {
    if (a == null) return '';
    try {
      final d = a.dateEmbauche ?? a.date_embauche;
      if (d != null && d.toString().isNotEmpty) return d.toString();
    } catch (_) {}
    try {
      final d = a['date_embauche'] ?? a['dateEmbauche'];
      if (d != null && d.toString().isNotEmpty) return d.toString();
    } catch (_) {}
    return '';
  }

  Map<String, dynamic> _calculerDroitsAnciennete(dynamic agent) {
    final String dateStr = _getAgentDateEmbauche(agent);
    final DateTime? dateEmbauche = DateTime.tryParse(dateStr);
    return CongesCacheService.instance.getDroitsPourAgent(dateEmbauche);
  }

  String _getCodeTypeDemande(Map<String, dynamic> d) {
    final direct = (d['type_conge_code'] ?? d['type_conge'] ?? '').toString().toUpperCase().trim();
    if (direct.isNotEmpty) return direct;

    final typeId = (d['type_conge_id'] ?? '').toString().trim();
    if (typeId.isNotEmpty) {
      final types = CongesCacheService.instance.typesConges;
      for (final t in types) {
        if (t['id']?.toString() == typeId) {
          final c = (t['code'] ?? '').toString().toUpperCase().trim();
          if (c.isNotEmpty) return c;
        }
      }
    }

    final comm = (d['commentaire'] ?? '').toString().toUpperCase();
    final match = RegExp(r'TYPE:\s*([A-Z_]+)').firstMatch(comm);
    if (match != null) return match.group(1)!;

    for (final t in _typesCongesAffiches) {
      final c = (t['code'] ?? '').toString().toUpperCase();
      if (comm.contains(c)) return c;
    }

    return 'CP';
  }

  int _calculerNombrePrisesExistantes(String agentId, String typeCode) {
    if (_demandesSupabase.isEmpty) return 0;
    return _demandesSupabase.where((d) {
      final aId = (d['agent_id'] ?? '').toString();
      final statut = (d['statut'] ?? '').toString().toLowerCase();
      if (aId != agentId || statut.contains('refus')) return false;

      final code = _getCodeTypeDemande(d);
      return code == typeCode.toUpperCase();
    }).length;
  }

  int _calculerJoursDejaPris(String agentId, String typeCode, bool isCongeAnnuel) {
    if (_demandesSupabase.isEmpty) {
      if (isCongeAnnuel) return CongesCacheService.instance.soldesPris[agentId] ?? 0;
      return 0;
    }

    return _demandesSupabase.where((d) {
      final aId = (d['agent_id'] ?? '').toString();
      final statut = (d['statut'] ?? '').toString().toLowerCase();
      if (aId != agentId || statut.contains('refus')) return false;

      final code = _getCodeTypeDemande(d);

      if (isCongeAnnuel) {
        return code == 'CP' || code.contains('ANNUEL');
      } else {
        return code == typeCode.toUpperCase();
      }
    }).fold(0, (sum, d) {
      final j = d['jours_ouvres'] ?? d['duree'] ?? d['duree_jours'] ?? d['jours_nets'] ?? 0;
      return sum + (j is int ? j : int.tryParse(j.toString()) ?? 0);
    });
  }

  Future<DateTime?> _choisirDateOuvrable({
    required BuildContext context,
    required DateTime initialDate,
    required DateTime firstDate,
    required DateTime lastDate,
    required String nomChamp,
  }) async {
    final feries = CongesCacheService.instance.joursFeries;
    final dateInit = CongesCalculService.estOuvrable(initialDate, feries)
        ? initialDate
        : CongesCalculService.trouverProchaineDateOuvrable(initialDate, feries);

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: dateInit,
      firstDate: firstDate,
      lastDate: lastDate,
      selectableDayPredicate: (DateTime day) => CongesCalculService.estOuvrable(day, feries),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: Color(0xFF9333EA),
              onPrimary: Colors.white,
              surface: Color(0xFF16122D),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked == null) return null;

    if (!CongesCalculService.estOuvrable(picked, feries)) {
      final next = CongesCalculService.trouverProchaineDateOuvrable(picked, feries);
      final motif = picked.weekday == DateTime.sunday ? 'un Dimanche' : 'un jour férié chômé';
      if (mounted) {
        await showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: const Color(0xFF16122D),
            title: Row(
              children: const [
                Icon(Icons.warning_amber_rounded, color: Color(0xFFF59E0B)),
                SizedBox(width: 8),
                Text('Date non ouvrable', style: TextStyle(color: Colors.white, fontSize: 16)),
              ],
            ),
            content: Text(
              'Le ${_formatDate(picked)} est $motif.\n'
              'Sélection bloquée : la date pour "$nomChamp" a été ajustée au prochain jour ouvrable : ${_formatDate(next)}.',
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK', style: TextStyle(color: Color(0xFFC084FC))),
              ),
            ],
          ),
        );
      }
      return next;
    }
    return picked;
  }

  List<Map<String, dynamic>> get _typesCongesAffiches {
    final rawTypes = CongesCacheService.instance.typesConges;
    if (rawTypes.isNotEmpty) return rawTypes;
    return [
      {'code': 'CP', 'nom': 'Congé Payé Annuel', 'deductible': true, 'max': 'Déductible', 'quota': 30},
      {'code': 'DEM', 'nom': 'Déménagement', 'deductible': false, 'max': '3 jours max', 'quota': 3},
      {'code': 'CONV_PERS', 'nom': 'Convenance Personnelle', 'deductible': false, 'max': '27 jours max', 'quota': 27},
      {'code': 'CSS', 'nom': 'Congé Sans Solde', 'deductible': false, 'max': '03 jours max', 'quota': 3},
      {'code': 'MAL', 'nom': 'Congé Maladie / Accident', 'deductible': false, 'max': '25 jours max', 'quota': 25},
      {'code': 'EVT_FAM', 'nom': 'Événement Familial', 'deductible': false, 'max': '8 jours max', 'quota': 8},
      {'code': 'MAT_PAT', 'nom': 'Maternité / Paternité', 'deductible': false, 'max': '34 jours max', 'quota': 34},
      {'code': 'NAI', 'nom': 'Naissance Enfant', 'deductible': false, 'max': '9 jours max', 'quota': 9},
    ];
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final agents = _cachedAgentsFiltres;
    final bool isCongeAnnuel = _selectedTypeCode == 'CP';
    final types = _typesCongesAffiches;
    final typeActuel = types.firstWhere((t) => t['code'] == _selectedTypeCode, orElse: () => types.first);
    final int quotaType = typeActuel['quota'] ?? 30;

    final role = AuthManager.currentUserRole.toLowerCase().trim();
    final bool isAdmin = role == 'admin' || role == 'superadmin';
    final bool isDex = role.contains('dex');
    final bool isRepOps = role.contains('repops');

    // ⚡ OPTIONS DE SERVICES ADAPTÉES STRICTEMENT AU RÔLE
    List<String> optionsServices = [];
    if (isRepOps) {
      optionsServices = ['ALL', 'Ops', 'Piste'];
    } else if (isDex || isAdmin) {
      optionsServices = ['ALL', 'Passage', 'Fret', 'Ops', 'Piste', 'Garage'];
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── LISTE AGENTS GAUCHE (FIGURE 1) ──
        Container(
          width: 300,
          margin: const EdgeInsets.only(right: 16),
          decoration: BoxDecoration(
            color: const Color(0xFF16122D),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white10),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'LISTE DES AGENTS (${agents.length})',
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      tooltip: 'Rafraîchir les données',
                      icon: const Icon(Icons.refresh, size: 16, color: Colors.white38),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                      onPressed: () async {
                        await _chargerHistoriqueDemandes();
                        _rafraichirAgentsFiltres();
                        _recalculer();
                        setState(() {});
                      },
                    ),
                  ],
                ),
              ),

              // ⚡ DROPDOWN SERVICE EXACTEMENT COMME SUR LA CAPTURE 1
              if (optionsServices.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: Row(
                    children: [
                      const Text('Service : ', style: TextStyle(color: Colors.white54, fontSize: 11)),
                      Expanded(
                        child: Container(
                          height: 30,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F0A25),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.white12),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: optionsServices.contains(_filtreServiceSelectionne) ? _filtreServiceSelectionne : 'ALL',
                              dropdownColor: const Color(0xFF16122D),
                              style: const TextStyle(color: Color(0xFFC084FC), fontSize: 11.5, fontWeight: FontWeight.bold),
                              items: optionsServices.map((s) {
                                return DropdownMenuItem(
                                  value: s,
                                  child: Text(s == 'ALL' ? 'Tous' : s),
                                );
                              }).toList(),
                              onChanged: (v) {
                                setState(() {
                                  _filtreServiceSelectionne = v ?? 'ALL';
                                  _rafraichirAgentsFiltres();
                                  _recalculer();
                                });
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              // FILTRE VILLE POUR ADMIN
              if (isAdmin)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                  child: Row(
                    children: [
                      const Text('Ville : ', style: TextStyle(color: Colors.white54, fontSize: 10.5)),
                      Expanded(
                        child: Container(
                          height: 28,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(color: const Color(0xFF0F0A25), borderRadius: BorderRadius.circular(8)),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _filtreVilleSelectionnee,
                              dropdownColor: const Color(0xFF16122D),
                              style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 11, fontWeight: FontWeight.bold),
                              items: const [
                                DropdownMenuItem(value: 'ALL', child: Text('Toutes')),
                                DropdownMenuItem(value: 'PNR', child: Text('PNR')),
                                DropdownMenuItem(value: 'BZV', child: Text('BZV')),
                              ],
                              onChanged: (v) {
                                setState(() {
                                  _filtreVilleSelectionnee = v ?? 'ALL';
                                  _rafraichirAgentsFiltres();
                                });
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Container(
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F0A25),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: TextField(
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                    onChanged: (v) {
                      _searchQuery = v;
                      _rafraichirAgentsFiltres();
                      setState(() {});
                    },
                    decoration: const InputDecoration(
                      hintText: 'Rechercher nom, prénom...',
                      hintStyle: TextStyle(color: Colors.white24, fontSize: 11),
                      prefixIcon: Icon(Icons.search, size: 16, color: Colors.white24),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: 8),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.separated(
                  itemCount: agents.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 4),
                  itemBuilder: (context, idx) {
                    final a = agents[idx];
                    final aId = _getAgentId(a);
                    final isSel = _selectedAgent != null && _getAgentId(_selectedAgent) == aId;

                    int soldeAffiche = 0;
                    if (isCongeAnnuel) {
                      final totalDroit = _cachedDroitsAnciennete[aId] ?? 26;
                      final int dejaPris = _calculerJoursDejaPris(aId, 'CP', true);
                      soldeAffiche = totalDroit - dejaPris;
                    } else {
                      final int dejaPris = _calculerJoursDejaPris(aId, _selectedTypeCode, false);
                      soldeAffiche = quotaType - dejaPris;
                    }
                    if (soldeAffiche < 0) soldeAffiche = 0;

                    final nom = _getAgentNom(a);
                    final prenom = _getAgentPrenom(a);
                    final initial = nom.isNotEmpty ? nom[0] : 'A';

                    return InkWell(
                      onTap: () {
                        setState(() {
                          _selectedAgent = a;
                          _mettreAJourChampsAgent(a);
                          _recalculer();
                        });
                      },
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: isSel ? const Color(0xFF9333EA).withOpacity(0.25) : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSel ? const Color(0xFF9333EA) : Colors.white.withOpacity(0.04),
                          ),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 16,
                              backgroundColor: isSel ? const Color(0xFF9333EA) : Colors.white10,
                              child: Text(initial, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('$nom $prenom', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12), overflow: TextOverflow.ellipsis),
                                  Text('${_getAgentService(a)} • ${_getAgentVille(a)}', style: const TextStyle(color: Colors.white38, fontSize: 10)),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text('$soldeAffiche j.', style: TextStyle(color: soldeAffiche > 0 ? Colors.greenAccent : Colors.white38, fontWeight: FontWeight.bold, fontSize: 12)),
                                const Text('solde dispo', style: TextStyle(color: Colors.white24, fontSize: 8)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),

        // ── FORMULAIRE CENTRAL ──
        Expanded(
          child: _selectedAgent == null
              ? const Center(child: Text('Veuillez sélectionner un agent à gauche.', style: TextStyle(color: Colors.white54)))
              : _buildFormulaireComplet(),
        ),
      ],
    );
  }

  Widget _buildFormulaireComplet() {
    final agent = _selectedAgent!;
    final agentId = _getAgentId(agent);
    final nom = _getAgentNom(agent);
    final prenom = _getAgentPrenom(agent);
    final initial = nom.isNotEmpty ? nom[0] : 'A';
    final types = _typesCongesAffiches;

    final typeActuel = types.firstWhere((t) => t['code'] == _selectedTypeCode, orElse: () => types.first);
    final bool isCongeAnnuel = _selectedTypeCode == 'CP';

    final int nombrePrises = _calculerNombrePrisesExistantes(agentId, _selectedTypeCode);
    final int prochainePrise = nombrePrises + 1;
    final int anneeCourante = DateTime.now().year;
    final String libellePrise = '$prochainePrise${prochainePrise == 1 ? 'ère' : 'ème'} Prise ($anneeCourante / ${anneeCourante + 1})';

    final int joursDejaPris = _calculerJoursDejaPris(agentId, _selectedTypeCode, isCongeAnnuel);

    String box1Val = '-';
    String box1SousVal = '-';
    String box2Val = '0 jour';
    String box2SousVal = '';
    String box3Val = '$joursDejaPris jour${joursDejaPris > 1 ? 's' : ''}';
    String box3SousVal = isCongeAnnuel ? 'Déductible du solde CP' : 'Non déductible du solde CP';
    String box4Val = '0 jour(s)';
    String box4SousVal = 'Droit ouvert';
    Color box4Color = Colors.greenAccent;

    int soldeTotalDisponible = 0;

    if (isCongeAnnuel) {
      final droits = _calculerDroitsAnciennete(agent);
      final int quotaAnnuel = (droits['joursDroit'] as int);
      final int soldeDispo = quotaAnnuel - joursDejaPris;
      soldeTotalDisponible = soldeDispo > 0 ? soldeDispo : 0;

      box1Val = droits['dateFormatee'];
      if (droits['hasDate'] == true) {
        box1SousVal = '${droits['annees']} an(s) d\'ancienneté';
        box2Val = '${droits['joursDroit']} jours / an';
        box2SousVal = droits['baremeTitre'];
      } else {
        box1SousVal = 'Non renseignée';
        box2Val = '26 jours max';
        box2SousVal = 'Base conventionnelle (26 j)';
      }

      box4Val = '$soldeTotalDisponible jour(s)';
      box4SousVal = soldeTotalDisponible > 0 ? 'Solde disponible' : 'Épuisé';
      box4Color = soldeTotalDisponible > 0 ? Colors.greenAccent : Colors.redAccent;
    } else {
      box1Val = '-';
      box1SousVal = 'Non applicable';
      box2Val = typeActuel['max'] ?? '${typeActuel['quota'] ?? 30} jours max';
      box2SousVal = 'Quota légal / autorisation';

      final int quotaType = typeActuel['quota'] ?? 30;
      final int soldeDispo = quotaType - joursDejaPris;
      soldeTotalDisponible = soldeDispo > 0 ? soldeDispo : 0;

      box4Val = '$soldeTotalDisponible jour(s)';
      box4SousVal = 'Autorisation spéciale';
      box4Color = soldeTotalDisponible > 0 ? Colors.greenAccent : Colors.redAccent;
    }

    final int soldeRestant = soldeTotalDisponible - _selectedDureeJours;

    final bool estStrictementPositif = soldeRestant > 0;
    final bool estPileZero = soldeRestant == 0 && soldeTotalDisponible > 0;
    final bool estEnDepassement = soldeRestant < 0 || soldeTotalDisponible <= 0;

    final bool peutSoumettre = (estStrictementPositif || estPileZero) && !_isSaving;

    Color bandeauBg = const Color(0xFF064E3B).withOpacity(0.35);
    Color bandeauBorder = Colors.greenAccent.withOpacity(0.5);
    Color bandeauTexte = Colors.greenAccent;
    IconData bandeauIcon = Icons.check_circle_outline;
    String bandeauMsg = 'Solde restant après ce congé : $soldeRestant jour(s)';

    if (estPileZero) {
      bandeauBg = const Color(0xFF78350F).withOpacity(0.35);
      bandeauBorder = const Color(0xFFF59E0B).withOpacity(0.6);
      bandeauTexte = const Color(0xFFFBBF24);
      bandeauIcon = Icons.warning_amber_rounded;
      bandeauMsg = 'Solde restant après ce congé : 0 jour (Quota annuel entièrement consommé)';
    } else if (estEnDepassement) {
      bandeauBg = const Color(0xFF7F1D1D).withOpacity(0.35);
      bandeauBorder = const Color(0xFFEF4444).withOpacity(0.6);
      bandeauTexte = const Color(0xFFFCA5A5);
      bandeauIcon = Icons.error_outline;
      bandeauMsg = 'Dépassement : solde restant $soldeRestant jour(s)';
    }

    return Scrollbar(
      controller: _mainVerticalScrollController,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _mainVerticalScrollController,
        padding: const EdgeInsets.only(right: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── 1. PANNEAU SUPÉRIEUR ──
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF16122D),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: const Color(0xFF9333EA),
                        child: Text(initial, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('$nom $prenom', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                            const SizedBox(height: 2),
                            Text('Agent • Service ${_getAgentService(agent)} (${_getAgentVille(agent)})', style: const TextStyle(color: Colors.white54, fontSize: 11.5)),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2A1552),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFF9333EA).withOpacity(0.5)),
                        ),
                        child: Text(libellePrise, style: const TextStyle(color: Color(0xFFD8B4FE), fontSize: 10.5, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final w = constraints.maxWidth;
                      final boxWidth = (w - 36) / 4;
                      return Wrap(
                        spacing: 12,
                        runSpacing: 10,
                        children: [
                          _buildStatBox(
                            largeur: boxWidth < 140 ? w : boxWidth,
                            titre: 'Date d\'embauche',
                            valeurPrincipale: box1Val,
                            sousValeur: box1SousVal,
                            valeurColor: Colors.white,
                          ),
                          _buildStatBox(
                            largeur: boxWidth < 140 ? w : boxWidth,
                            titre: 'Barème conventionnel',
                            valeurPrincipale: box2Val,
                            sousValeur: box2SousVal,
                            valeurColor: const Color(0xFF38BDF8),
                          ),
                          _buildStatBox(
                            largeur: boxWidth < 140 ? w : boxWidth,
                            titre: 'Jours déjà pris',
                            valeurPrincipale: box3Val,
                            sousValeur: box3SousVal,
                            valeurColor: const Color(0xFFFBBF24),
                          ),
                          _buildStatBox(
                            largeur: boxWidth < 140 ? w : boxWidth,
                            titre: 'Solde Disponible Actuel',
                            valeurPrincipale: box4Val,
                            sousValeur: box4SousVal,
                            valeurColor: box4Color,
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // ── 2. TYPES DE CONGÉS ──
            Scrollbar(
              controller: _typesHorizontalScrollController,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _typesHorizontalScrollController,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: types.map((t) {
                    final code = (t['code'] ?? '').toString();
                    final nomType = (t['nom'] ?? code).toString();
                    final bool ded = t['deductible'] == true;
                    final isSel = _selectedTypeCode.toUpperCase() == code.toUpperCase();

                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedTypeCode = code;
                          _recalculer();
                        });
                      },
                      child: Container(
                        width: 175,
                        margin: const EdgeInsets.only(right: 12),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isSel ? const Color(0xFF9333EA).withOpacity(0.2) : const Color(0xFF16122D),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSel ? const Color(0xFF9333EA) : Colors.white10,
                            width: isSel ? 1.8 : 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(4)),
                                  child: Text(code, style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold)),
                                ),
                                Text(
                                  ded ? 'Déductible' : 'Non déductible',
                                  style: TextStyle(color: ded ? Colors.greenAccent : const Color(0xFFF59E0B), fontSize: 9.5, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(nomType, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold), maxLines: 1, overflow: TextOverflow.ellipsis),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),

            const SizedBox(height: 14),

            // ── 3. MODE AUTO / MANUEL ──
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(color: const Color(0xFF16122D), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white10)),
              child: Row(
                children: [
                  const Text('Mode de sélection des dates :', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
                  const Spacer(),
                  ChoiceChip(
                    label: const Text('Mode Automatique (Durée)', style: TextStyle(fontSize: 11)),
                    selected: !_isModeManuel,
                    selectedColor: const Color(0xFF9333EA),
                    onSelected: (val) {
                      if (val) {
                        _isModeManuel = false;
                        _recalculer();
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Mode Manuel (Date Départ & Retour)', style: TextStyle(fontSize: 11)),
                    selected: _isModeManuel,
                    selectedColor: const Color(0xFF9333EA),
                    onSelected: (val) {
                      if (val) {
                        _isModeManuel = true;
                        _recalculer();
                      }
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // ── 4. DURÉE DU CONGÉ AVEC PASTILLES ──
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Durée du congé (en jours ouvrés) :', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: estEnDepassement ? const Color(0xFFEF4444).withOpacity(0.2) : const Color(0xFF9333EA).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: estEnDepassement ? const Color(0xFFEF4444) : const Color(0xFF9333EA)),
                  ),
                  child: Text(
                    '$_selectedDureeJours JOUR${_selectedDureeJours > 1 ? 'S' : ''} OUVRÉ${_selectedDureeJours > 1 ? 'S' : ''}',
                    style: TextStyle(color: estEnDepassement ? const Color(0xFFFCA5A5) : Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text('Les samedis sont d\'office comptés comme ouvrés (sauf fériés). Dimanches exclus.', style: TextStyle(color: Colors.white38, fontSize: 10.5)),
            const SizedBox(height: 10),

            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: List.generate(33, (i) => i + 1).map((j) {
                final isSelected = _selectedDureeJours == j;
                final isHovered = _hoveredJour == j && !isSelected;
                final bool depasseQuota = j > soldeTotalDisponible;

                return MouseRegion(
                  onEnter: (_) => setState(() => _hoveredJour = j),
                  onExit: (_) => setState(() => _hoveredJour = null),
                  cursor: _isModeManuel ? SystemMouseCursors.forbidden : SystemMouseCursors.click,
                  child: InkWell(
                    onTap: _isModeManuel ? null : () {
                      _selectedDureeJours = j;
                      _recalculer();
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      width: 40,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? (depasseQuota ? const Color(0xFFEF4444) : const Color(0xFF9333EA))
                            : isHovered
                                ? const Color(0xFF2E1A5A)
                                : const Color(0xFF16122D),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSelected
                              ? (depasseQuota ? Colors.redAccent : const Color(0xFFC084FC))
                              : isHovered
                                  ? const Color(0xFFC084FC)
                                  : (depasseQuota ? const Color(0xFFEF4444).withOpacity(0.5) : Colors.white12),
                          width: (isSelected || isHovered) ? 1.5 : 1,
                        ),
                      ),
                      child: Text(
                        '$j',
                        style: TextStyle(
                          color: isSelected
                              ? Colors.white
                              : depasseQuota
                                  ? const Color(0xFFF87171)
                                  : isHovered
                                      ? Colors.white
                                      : Colors.white70,
                          fontWeight: (isSelected || isHovered) ? FontWeight.bold : FontWeight.normal,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),

            const SizedBox(height: 16),

            // ── 5. BANDEAU DE SYNTHÈSE SOLDE RESTANT ──
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: bandeauBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: bandeauBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(bandeauIcon, color: bandeauTexte, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(bandeauMsg, style: TextStyle(color: bandeauTexte, fontSize: 13, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Divider(color: bandeauBorder.withOpacity(0.3), thickness: 0.3),
                  const SizedBox(height: 4),
                  if (_calculResult.feriesSautes.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Row(
                        children: [
                          const Icon(Icons.beach_access, size: 13, color: Color(0xFFF59E0B)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Jours fériés sautés non décomptés (${_calculResult.feriesSautes.length}) : ${_calculResult.feriesSautes.map((f) => _formatDate(f)).join(', ')}',
                              style: const TextStyle(color: Color(0xFFFDE68A), fontSize: 11, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (_calculResult.dimanchesSautes > 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_today, size: 13, color: Colors.white54),
                          const SizedBox(width: 6),
                          Text('${_calculResult.dimanchesSautes} dimanche(s) exclu(s) automatiquement du décompte.', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                        ],
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // ── 6. SÉLECTION DES DATES ──
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Date de départ en congé :', style: TextStyle(color: Colors.white70, fontSize: 11.5)),
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: () async {
                          final picked = await _choisirDateOuvrable(
                            context: context,
                            initialDate: _dateDepart,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                            nomChamp: 'Date de départ',
                          );
                          if (picked != null) {
                            _dateDepart = picked;
                            _recalculer();
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(color: const Color(0xFF16122D), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white12)),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(_formatDate(_dateDepart), style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                              const Icon(Icons.calendar_month, color: Colors.white38, size: 18),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Date de retour (fin de congé) :', style: TextStyle(color: Colors.white70, fontSize: 11.5)),
                          if (_isModeManuel) const Text('(Modifier)', style: TextStyle(color: Colors.purpleAccent, fontSize: 9.5)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: _isModeManuel
                            ? () async {
                                final picked = await _choisirDateOuvrable(
                                  context: context,
                                  initialDate: _dateRetour.isBefore(_dateDepart) ? _dateDepart : _dateRetour,
                                  firstDate: _dateDepart,
                                  lastDate: DateTime(2035),
                                  nomChamp: 'Date de retour',
                                );
                                if (picked != null) {
                                  _dateRetour = picked;
                                  _recalculer();
                                }
                              }
                            : null,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF16122D),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: _isModeManuel ? Colors.purpleAccent.withOpacity(0.6) : Colors.white12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(_formatDate(_dateRetour), style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                              Icon(_isModeManuel ? Icons.edit_calendar : Icons.event_available, color: Colors.white38, size: 18),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Date de reprise de service :', style: TextStyle(color: Colors.white70, fontSize: 11.5)),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(color: const Color(0xFF0F0A25), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.greenAccent.withOpacity(0.4))),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(_formatDate(_dateReprise), style: const TextStyle(color: Colors.greenAccent, fontSize: 13, fontWeight: FontWeight.bold)),
                            const Icon(Icons.work_outline, color: Colors.greenAccent, size: 18),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // ── 7. INFOS COMPLÉMENTAIRES ──
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _telephoneCtrl,
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                    decoration: InputDecoration(
                      labelText: 'Téléphone pendant le congé',
                      labelStyle: const TextStyle(color: Colors.white54, fontSize: 11),
                      filled: true,
                      fillColor: const Color(0xFF16122D),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _lieuCtrl,
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                    decoration: InputDecoration(
                      labelText: 'Lieu de séjour / Ville',
                      labelStyle: const TextStyle(color: Colors.white54, fontSize: 11),
                      filled: true,
                      fillColor: const Color(0xFF16122D),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _interimCtrl,
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                    decoration: InputDecoration(
                      labelText: 'Remplaçant / Intérim',
                      labelStyle: const TextStyle(color: Colors.white54, fontSize: 11),
                      filled: true,
                      fillColor: const Color(0xFF16122D),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // ── 8. BOUTON SOUMETTRE ──
            Align(
              alignment: Alignment.centerRight,
              child: SizedBox(
                width: 260,
                height: 44,
                child: ElevatedButton.icon(
                  icon: _isSaving
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Icon(Icons.send_rounded, size: 16),
                  label: Text(
                    estEnDepassement
                        ? 'SOLDE INSUFFISANT'
                        : (_isSaving ? 'Envoi...' : 'SOUMETTRE AU DEX'),
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: peutSoumettre ? const Color(0xFF9333EA) : Colors.white12,
                    foregroundColor: peutSoumettre ? Colors.white : Colors.white24,
                    elevation: peutSoumettre ? 4 : 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: peutSoumettre ? _soumettreDemandeConge : null,
                ),
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildStatBox({
    required double largeur,
    required String titre,
    required String valeurPrincipale,
    required String sousValeur,
    required Color valeurColor,
  }) {
    return Container(
      width: largeur,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0F0A25),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titre.toUpperCase(), style: const TextStyle(color: Colors.white38, fontSize: 9.5, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(valeurPrincipale, style: TextStyle(color: valeurColor, fontWeight: FontWeight.bold, fontSize: 15), maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 2),
          Text(sousValeur, style: const TextStyle(color: Colors.white54, fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Future<void> _soumettreDemandeConge() async {
    if (_selectedAgent == null) return;
    setState(() => _isSaving = true);

    try {
      final agentId = _getAgentId(_selectedAgent);
      final int prochainePrise = _calculerNombrePrisesExistantes(agentId, _selectedTypeCode) + 1;

      final dateDebutIso = _dateDepart.toIso8601String().substring(0, 10);
      final dateFinIso = _dateRetour.toIso8601String().substring(0, 10);
      final dateRepriseIso = _dateReprise.toIso8601String().substring(0, 10);

      final types = _typesCongesAffiches;
      final typeActuel = types.firstWhere(
        (t) => (t['code'] ?? '').toString().toUpperCase() == _selectedTypeCode.toUpperCase(),
        orElse: () => types.first,
      );
      final String? typeCongeUuid = typeActuel['id']?.toString();

      final List<String> details = [
        'Type: $_selectedTypeCode',
        'Prise: $prochainePrise',
        'Reprise: $dateRepriseIso',
        if (_telephoneCtrl.text.trim().isNotEmpty) 'Tel: ${_telephoneCtrl.text.trim()}',
        if (_lieuCtrl.text.trim().isNotEmpty) 'Lieu: ${_lieuCtrl.text.trim()}',
        if (_interimCtrl.text.trim().isNotEmpty) 'Interim: ${_interimCtrl.text.trim()}',
        if (_motifCtrl.text.trim().isNotEmpty) 'Motif: ${_motifCtrl.text.trim()}',
      ];

      final Map<String, dynamic> insertData = {
        'agent_id': agentId,
        'date_debut': dateDebutIso,
        'date_fin': dateFinIso,
        'jours_ouvres': _selectedDureeJours,
        'statut': 'En attente DEX',
        'commentaire': details.join(' | '),
        'demande_par': AuthManager.currentUserID ?? AuthManager.currentUserRole,
      };

      if (typeCongeUuid != null && typeCongeUuid.isNotEmpty) {
        insertData['type_conge_id'] = typeCongeUuid;
      }

      await Supabase.instance.client.from('demandes_conges').insert(insertData);

      _selectedDureeJours = 1;

      CongesCacheService.instance.actualiserEnAttenteCount();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Demande de congé soumise au DEX avec succès !'),
            backgroundColor: Color(0xFF10B981),
            duration: Duration(seconds: 2),
          ),
        );

        widget.onDemandeCreee?.call();
        widget.onDemandeEnregistree?.call();
      }
    } catch (e) {
      debugPrint('Erreur insertion: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}