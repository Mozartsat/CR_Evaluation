// lib/screens/conges/gestion_conges_screen.dart
import 'package:flutter/material.dart';
import '../../../services/conges_cache_service.dart';
import 'parametres_conges_view.dart';
import 'saisie_conges_view.dart';
import 'suivi_conges_view.dart';

class GestionCongesView extends StatefulWidget {
  final String? initialSubMenu;
  final ValueChanged<String>? onSubMenuChanged;
  final int? enAttenteCount;

  const GestionCongesView({
    super.key,
    this.initialSubMenu,
    this.onSubMenuChanged,
    this.enAttenteCount,
  });

  @override
  State<GestionCongesView> createState() => GestionCongesViewState();
}

class GestionCongesViewState extends State<GestionCongesView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _currentIndex = 0;

  final GlobalKey<SuiviCongesViewState> _suiviKey = GlobalKey<SuiviCongesViewState>();

  @override
  void initState() {
    super.initState();
    _currentIndex = _determinerIndexDepuisSousMenu(widget.initialSubMenu);
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: _currentIndex,
    );

    _tabController.addListener(_onTabControllerChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      CongesCacheService.instance.actualiserEnAttenteCount();
    });
  }

  int _determinerIndexDepuisSousMenu(String? sub) {
    if (sub == null) return 0;
    final s = sub.toLowerCase();
    if (s.contains('saisie')) return 1;
    if (s.contains('suivi')) return 2;
    return 0;
  }

  // ⚡ MÉTHODE PUBLIQUE : Permet à la barre latérale de changer d'onglet en 0 ms
  void changerSousMenu(String sousMenu) {
    final newIndex = _determinerIndexDepuisSousMenu(sousMenu);
    if (newIndex != _currentIndex) {
      _basculerVersOnglet(newIndex);
    }
  }

  @override
  void didUpdateWidget(covariant GestionCongesView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSubMenu != oldWidget.initialSubMenu &&
        widget.initialSubMenu != null) {
      final newIndex = _determinerIndexDepuisSousMenu(widget.initialSubMenu);
      if (newIndex != _currentIndex && !_tabController.indexIsChanging) {
        _basculerVersOnglet(newIndex);
      }
    }
  }

  void _onTabControllerChanged() {
    if (_tabController.indexIsChanging) return;
    if (_tabController.index != _currentIndex) {
      _basculerVersOnglet(_tabController.index);
    }
  }

  void _basculerVersOnglet(int index) {
    if (_currentIndex == index) return;
    setState(() {
      _currentIndex = index;
      _tabController.index = index;
    });

    // Si on bascule sur le suivi, on rafraîchit la vue
    if (index == 2) {
      _suiviKey.currentState?.rafraichir();
    }

    _notifierParent(index);
  }

  void _notifierParent(int index) {
    if (widget.onSubMenuChanged != null) {
      const noms = ['Paramètres', 'Saisie congés', 'Suivi congés'];
      final nomSelectionne = noms[index];

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.onSubMenuChanged!(nomSelectionne);
        }
      });
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabControllerChanged);
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF0A051D),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTabBar(),
          const SizedBox(height: 16),
          Expanded(
            child: IndexedStack(
              index: _currentIndex,
              children: [
                ParametresCongesView(
                  enAttenteCount:
                      CongesCacheService.instance.enAttenteDexCount.value,
                ),
                SaisieCongesView(
                  onDemandeEnregistree: () {
                    _basculerVersOnglet(2);
                  },
                ),
                SuiviCongesView(key: _suiviKey),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF16122D),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildTabButton(0, Icons.settings_outlined, 'Paramètres'),
          const SizedBox(width: 14),
          _buildTabButton(1, Icons.edit_calendar_outlined, 'Saisie congés'),
          const SizedBox(width: 14),
          _buildTabButton(2, Icons.people_outline_rounded, 'Suivi congés', avecBadge: true),
        ],
      ),
    );
  }

  Widget _buildTabButton(int index, IconData icon, String label, {bool avecBadge = false}) {
    final bool isSelected = _currentIndex == index;

    return InkWell(
      onTap: () => _basculerVersOnglet(index),
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF9333EA) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? const Color(0xFFC084FC) : Colors.transparent,
            width: 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF9333EA).withOpacity(0.4),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : [],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected ? Colors.white : Colors.white54,
            ),
            const SizedBox(width: 10),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.white70,
                fontSize: 13.5,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                letterSpacing: 0.3,
              ),
            ),
            if (avecBadge) ...[
              ValueListenableBuilder<int>(
                valueListenable: CongesCacheService.instance.enAttenteDexCount,
                builder: (context, count, _) {
                  if (count <= 0) return const SizedBox.shrink();
                  return Container(
                    margin: const EdgeInsets.only(left: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF59E0B),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$count',
                      style: const TextStyle(
                        color: Colors.black,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}