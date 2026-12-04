import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'screens/conges/saisie_conges_view.dart';
import 'screens/conges/suivi_conges_view.dart';
import 'screens/conges/parametres_conges_view.dart';

//import 'saisie_conges_view.dart';
//import 'suivi_conges_view.dart';
//import 'parametres_conges_view.dart';
//import '../../auth_manager.dart';

class GestionCongesView extends StatefulWidget {
  final String? initialSubMenu;
  final ValueChanged<String>? onSubMenuChanged;
  final int enAttenteCount;
  final Function(int count)? onNombreEnAttenteChange; // 👈 AJOUTÉ ICI

  const GestionCongesView({
    super.key,
    this.initialSubMenu,
    this.onSubMenuChanged,
    this.enAttenteCount = 0, // 👈 Valeur par défaut corrigée à 0 au lieu de 2
     this.onNombreEnAttenteChange, // 👈 AJOUTÉ ICI
  });

  @override
  State<GestionCongesView> createState() => _GestionCongesViewState();
}

class _GestionCongesViewState extends State<GestionCongesView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _currentIndex = 0;

  // ⚡ Compteur dynamique alimenté en direct par Supabase
  late int _enAttenteCount;

  // ⚡ Suivi des onglets déjà visités pour ne jamais reconstruire inutilement
  final Set<int> _loadedTabs = {};

  int _indexFromSubMenu(String? sub) {
    if (sub == null) return 0;
    final s = sub.toLowerCase();
    if (s.contains('saisie')) return 1;
    if (s.contains('suivi')) return 2;
    return 0; // Paramètres par défaut
  }

  @override
  void initState() {
    super.initState();
    _currentIndex = _indexFromSubMenu(widget.initialSubMenu);
    _loadedTabs.add(_currentIndex); // Charge uniquement l'onglet initial
    _enAttenteCount = widget.enAttenteCount;

    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: _currentIndex,
    );

    _tabController.addListener(() {
      if (!_tabController.indexIsChanging && _tabController.index != _currentIndex) {
        setState(() {
          _currentIndex = _tabController.index;
          _loadedTabs.add(_currentIndex);
        });
        _notifierParent(_tabController.index);
      }
    });

    // ⚡ Charge le vrai nombre en attente depuis Supabase dès l'initialisation
    _rafraichirCompteurAttenteDepuisSupabase();
  }

  // ── REQUÊTE DIRECTE SUPABASE POUR AFFICHER LE VRAI NOMBRE (Ex: 10) ────────
  Future<void> _rafraichirCompteurAttenteDepuisSupabase() async {
    try {
      final res = await Supabase.instance.client
          .from('demandes_conges')
          .select('id, statut');

      final List<dynamic> liste = res as List<dynamic>;
      final int enAttente = liste.where((d) {
        final s = (d['statut'] ?? '').toString().toLowerCase();
        return s.contains('attente');
      }).length;

      if (mounted) {
        setState(() {
          _enAttenteCount = enAttente;
        });
      }
    } catch (e) {
      debugPrint('Erreur rafraîchissement compteur attente: $e');
    }
  }

  @override
  void didUpdateWidget(covariant GestionCongesView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSubMenu != oldWidget.initialSubMenu && widget.initialSubMenu != null) {
      final targetIndex = _indexFromSubMenu(widget.initialSubMenu);
      if (_currentIndex != targetIndex) {
        setState(() {
          _currentIndex = targetIndex;
          _loadedTabs.add(targetIndex);
          _tabController.index = targetIndex;
        });
      }
    }
    if (widget.enAttenteCount != oldWidget.enAttenteCount && widget.enAttenteCount > 0) {
      setState(() {
        _enAttenteCount = widget.enAttenteCount;
      });
    }
  }

  void _notifierParent(int index) {
    if (widget.onSubMenuChanged != null) {
      const noms = ['Paramètres', 'Saisie congés', 'Suivi congés'];
      widget.onSubMenuChanged!(noms[index]);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B071A),
      body: Column(
        children: [
          // En-tête avec onglets
          Container(
            margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFF16122D),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withOpacity(0.08)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TabBar(
                    controller: _tabController,
                    isScrollable: false,
                    padding: EdgeInsets.zero,
                    labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                    onTap: (index) {
                      if (_currentIndex != index) {
                        setState(() {
                          _currentIndex = index;
                          _loadedTabs.add(index);
                        });
                        _notifierParent(index);
                      }
                    },
                    indicator: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF9333EA), Color(0xFF7E22CE)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF9333EA).withOpacity(0.35),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    labelColor: Colors.white,
                    unselectedLabelColor: Colors.white60,
                    labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5),
                    indicatorSize: TabBarIndicatorSize.tab,
                    dividerColor: Colors.transparent,
                    tabs: [
                      const Tab(
                        icon: Icon(Icons.settings_outlined, size: 16),
                        text: '1. Paramètres & Paliers',
                        iconMargin: EdgeInsets.only(bottom: 2),
                      ),
                      const Tab(
                        icon: Icon(Icons.calendar_month_outlined, size: 16),
                        text: '2. Saisie Congés',
                        iconMargin: EdgeInsets.only(bottom: 2),
                      ),
                      Tab(
                        iconMargin: const EdgeInsets.only(bottom: 2),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.people_outline_rounded, size: 16),
                            const SizedBox(width: 4),
                            const Flexible(
                              child: Text('3. Suivi des Demandes', overflow: TextOverflow.ellipsis),
                            ),
                            // 👉 BADGE DYNAMIQUE (Affiche le vrai nombre, masqué si 0)
                            if (_enAttenteCount > 0) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF59E0B),
                                  borderRadius: BorderRadius.circular(10),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFFF59E0B).withOpacity(0.4),
                                      blurRadius: 4,
                                    ),
                                  ],
                                ),
                                child: Text(
                                  '$_enAttenteCount en attente', // 👈 AFFICHE DYNAMIQUEMENT (Ex: 10 en attente)
                                  style: const TextStyle(color: Colors.black, fontSize: 9, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0B071A),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.green.withOpacity(0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(Icons.storage_rounded, color: Color(0xFFC084FC), size: 13),
                      SizedBox(width: 4),
                      Text('• Supabase Connecté', style: TextStyle(color: Colors.greenAccent, fontSize: 10.5, fontWeight: FontWeight.bold)),
                      SizedBox(width: 3),
                      Icon(Icons.sync_rounded, color: Colors.white54, size: 13),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ⚡ INDEXEDSTACK PARESSEUX (LAZY) : Ne monte en mémoire que l'onglet sélectionné
          Expanded(
            child: IndexedStack(
              index: _currentIndex,
              children: [
                _loadedTabs.contains(0)
                    ? ParametresCongesView(enAttenteCount: _enAttenteCount)
                    : const SizedBox.shrink(),
                _loadedTabs.contains(1)
                    ? SaisieCongesView(
                        onDemandeEnregistree: () {
                          // Après une saisie, on bascule sur l'onglet Suivi et on met à jour le compteur
                          _rafraichirCompteurAttenteDepuisSupabase();
                          setState(() {
                            _currentIndex = 2;
                            _loadedTabs.add(2);
                            _tabController.index = 2;
                          });
                          _notifierParent(2);
                        },
                      )
                    : const SizedBox.shrink(),

                _loadedTabs.contains(2)
                    ? const SuiviCongesView(
                    
                      )
                      
                    : const SizedBox.shrink(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}