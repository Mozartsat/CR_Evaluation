// lib/screens/conges/suivi_conges_view.dart
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../auth_manager.dart';
import '../../employee_repository.dart';
import '../../services/conges_cache_service.dart';

class SuiviCongesView extends StatefulWidget {
  final Function(Map<String, dynamic> demande)? onImprimer;

  const SuiviCongesView({super.key, this.onImprimer});

  @override
  State<SuiviCongesView> createState() => SuiviCongesViewState();
}

class SuiviCongesViewState extends State<SuiviCongesView> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _toutesLesDemandes = [];

  String _filtreActif = 'ALL';
  String _searchQuery = '';
  String _filtreService = 'ALL';
  String _filtreVille = 'ALL';
  String _filtreTypeConge = 'ALL';

 

  final ScrollController _horizontalScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _initialiserFiltres();
    _chargerDemandesDepuisSupabase();

    CongesCacheService.instance.addListener(_onCacheNotification);
  }

 // ── 1. INITIALISATION DES FILTRES (PAR DÉFAUT OPS & PISTE POUR REPOPS) ──
 // ── 1. INITIALISATION DES FILTRES (PAR DÉFAUT OPS & PISTE POUR REPOPS) ──
  void _initialiserFiltres() {
    final role = AuthManager.currentUserRole.toLowerCase().trim();
    final bool isAdmin = role == 'admin' || role == 'superadmin';
    final bool isDex = role.contains('dex');
    final bool isRepOps = role.contains('repops');

    // Pour RepOps : cible Ops + Piste d'emblée
    if (isRepOps) {
      _filtreService = 'OPS_PISTE';
    } else if (!isAdmin && !isDex) {
      if (AuthManager.currentUserServices.isNotEmpty) {
        _filtreService = AuthManager.currentUserServices.first;
      }
    }

    final city = AuthManager.currentUserCity.toUpperCase().trim();
    if (city.isNotEmpty && city != 'ALL') {
      _filtreVille = city;
    }
  }

  // ── NOUVELLE FONCTION : FILTRAGE SPÉCIFIQUE OPS & PISTE (STYLE DIRECTOR_VIEW) ──
  bool _filtreServiceOps(String serviceDemande, String filtreChoisi) {
    final srv = serviceDemande.toLowerCase().trim();
    final f = filtreChoisi.toLowerCase().trim();

    // Filtre combiné Ops & Piste
    if (f == 'ops_piste' || f == 'ops & piste') {
      return srv.contains('ops') || srv.contains('piste');
    }

    if (f == 'ops') {
      return srv.contains('ops');
    }

    if (f == 'piste') {
      return srv.contains('piste');
    }

    if (f == 'all' || f == 'tous') {
      // Pour les responsables RepOps, leur "Tous" correspond strictement à Ops & Piste
      final role = AuthManager.currentUserRole.toLowerCase().trim();
      if (role.contains('repops')) {
        return srv.contains('ops') || srv.contains('piste');
      }
      return true;
    }

    return srv.contains(f);
  }
  

  void _onCacheNotification() {
    if (mounted) {
      _chargerDemandesDepuisSupabase();
    }
  }

  @override
  void dispose() {
    CongesCacheService.instance.removeListener(_onCacheNotification);
    _horizontalScrollController.dispose();
    super.dispose();
  }

  void rafraichir() {
    _chargerDemandesDepuisSupabase();
  }

  String _recupererPropriete(dynamic obj, String cle, [String defaut = '']) {
    if (obj == null) return defaut;
    try {
      if (obj is Map) return (obj[cle] ?? defaut).toString();
      return (obj.cle ?? defaut).toString();
    } catch (_) {
      return defaut;
    }
  }

  int _calculerSoldeDispo(String agentId, String typeCode, dynamic localAgent, List<dynamic> toutesDemandes) {
    final bool isCP = typeCode == 'CP' || typeCode.contains('ANNUEL');
    int quotaTotal = 26;

    if (isCP) {
      final dateStr = _recupererPropriete(localAgent, 'date_embauche', _recupererPropriete(localAgent, 'dateEmbauche', ''));
      final dtEmbauche = DateTime.tryParse(dateStr);
      final calc = CongesCacheService.instance.getDroitsPourAgent(dtEmbauche);
      quotaTotal = (calc['joursDroit'] as num?)?.toInt() ?? 26;
    } else {
      final types = CongesCacheService.instance.typesConges;
      final t = types.firstWhere(
        (elem) => (elem['code'] ?? '').toString().toUpperCase() == typeCode.toUpperCase(),
        orElse: () => <String, dynamic>{},
      );
      quotaTotal = t['quota'] ?? 30;
    }

    int joursPris = 0;
    for (final raw in toutesDemandes) {
      final rMap = Map<String, dynamic>.from(raw as Map);
      final aId = (rMap['agent_id'] ?? '').toString();
      final statut = (rMap['statut'] ?? '').toString().toLowerCase();
      if (aId != agentId || statut.contains('refus')) continue;

      String c = (rMap['type_conge_code'] ?? '').toString().toUpperCase();
      if (c.isEmpty) {
        final tId = (rMap['type_conge_id'] ?? '').toString();
        final matchType = CongesCacheService.instance.typesConges.firstWhere(
          (x) => x['id']?.toString() == tId,
          orElse: () => <String, dynamic>{},
        );
        c = (matchType['code'] ?? '').toString().toUpperCase();
      }
      if (c.isEmpty) {
        final comm = (rMap['commentaire'] ?? '').toString().toUpperCase();
        final match = RegExp(r'TYPE:\s*([A-Z_]+)').firstMatch(comm);
        if (match != null) c = match.group(1)!;
      }
      if (c.isEmpty) c = 'CP';

      if (isCP) {
        if (c == 'CP' || c.contains('ANNUEL')) {
          final j = rMap['jours_ouvres'] ?? rMap['duree'] ?? 0;
          joursPris += (j is num ? j.toInt() : (int.tryParse(j.toString()) ?? 0));
        }
      } else {
        if (c == typeCode.toUpperCase()) {
          final j = rMap['jours_ouvres'] ?? rMap['duree'] ?? 0;
          joursPris += (j is num ? j.toInt() : (int.tryParse(j.toString()) ?? 0));
        }
      }
    }

    final restant = quotaTotal - joursPris;
    return restant > 0 ? restant : 0;
  }

  Future<void> _chargerDemandesDepuisSupabase() async {
    setState(() => _isLoading = true);

    try {
      final res = await Supabase.instance.client
          .from('demandes_conges')
          .select('*')
          .order('date_debut', ascending: false);

      final List<dynamic> listeRaw = res as List<dynamic>;
      if (listeRaw.isEmpty) {
        if (mounted) setState(() { _toutesLesDemandes = []; _isLoading = false; });
        return;
      }

      final List<Map<String, dynamic>> listeFormatee = [];
      final typesConges = CongesCacheService.instance.typesConges;

      for (final raw in listeRaw) {
        final rawMap = Map<String, dynamic>.from(raw as Map);
        final agentId = (rawMap['agent_id'] ?? '').toString();

        dynamic localAgent;
        for (final e in EmployeeRepository.instance.employees) {
          final eId = _recupererPropriete(e, 'id');
          if (eId == agentId) { localAgent = e; break; }
        }

        final nom = _recupererPropriete(localAgent, 'nom', 'Agent');
        final prenom = _recupererPropriete(localAgent, 'prenom', '');
        final serviceAgent = _recupererPropriete(localAgent, 'service', 'Passage');
        final villeAgent = _recupererPropriete(localAgent, 'ville', 'PNR');

        final typeId = (rawMap['type_conge_id'] ?? '').toString();
        Map<String, dynamic>? typeTrouve;
        try {
          typeTrouve = typesConges.firstWhere((t) => t['id']?.toString() == typeId);
        } catch (_) {}

        String codeType = typeTrouve?['code'] ?? (rawMap['type_conge_code'] ?? '');
        if (codeType.isEmpty) {
          final comm = (rawMap['commentaire'] ?? '').toString().toUpperCase();
          final m = RegExp(r'TYPE:\s*([A-Z_]+)').firstMatch(comm);
          codeType = m != null ? m.group(1)! : 'CP';
        }

        final DateTime? dDebut = DateTime.tryParse((rawMap['date_debut'] ?? '').toString());
        final DateTime? dFin = DateTime.tryParse((rawMap['date_fin'] ?? '').toString());
        final int duree = rawMap['jours_ouvres'] ?? rawMap['duree'] ?? 0;

        int prise = 1;
        final String comm = (rawMap['commentaire'] ?? '').toString();
        if (comm.contains('Prise:')) {
          final m = RegExp(r'Prise:\s*(\d+)').firstMatch(comm);
          if (m != null) prise = int.parse(m.group(1)!);
        }

        String motifRefus = '';
        if (comm.contains('Refus DEX:')) {
          motifRefus = comm.split('Refus DEX:').last.trim();
        }

        final soldeRestant = _calculerSoldeDispo(agentId, codeType, localAgent, listeRaw);

        listeFormatee.add({
          'id': rawMap['id'].toString(),
          'agent_id': agentId,
          'nom_complet': '$nom $prenom'.trim(),
          'service': serviceAgent,
          'ville': villeAgent,
          'type_code': codeType,
          'type_libelle': typeTrouve?['nom'] ?? codeType,
          'date_depart': dDebut,
          'date_retour': dFin,
          'duree': duree,
          'numero_prise': prise,
          'solde_dispo': soldeRestant,
          'statut': (rawMap['statut'] ?? 'En attente DEX').toString(),
          'commentaire': comm,
          'motif_refus': motifRefus,
        });
      }

      listeFormatee.sort((a, b) => (a['nom_complet'] as String).compareTo(b['nom_complet'] as String));

      if (mounted) {
        setState(() {
          _toutesLesDemandes = listeFormatee;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Erreur chargement suivi congés: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _afficherMotifRefus(Map<String, dynamic> d) {
    final motif = d['motif_refus'].toString().isNotEmpty
        ? d['motif_refus']
        : 'Aucun motif textuel enregistré.';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16122D),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Row(
          children: const [
            Icon(Icons.report_problem_outlined, color: Colors.redAccent, size: 20),
            SizedBox(width: 8),
            Text('Justification du Refus DEX', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Agent : ${d['nom_complet']}', style: const TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.bold)),
            const SizedBox(height: 3),
            Text('Congé : ${d['type_libelle']} (${d['duree']} jours)', style: const TextStyle(color: Colors.white38, fontSize: 11)),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF7F1D1D).withOpacity(0.25),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFEF4444).withOpacity(0.4)),
              ),
              child: Text(
                motif,
                style: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 12.5, fontStyle: FontStyle.italic),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fermer', style: TextStyle(color: Colors.white70)),
          ),
        ],
      ),
    );
  }

  Future<void> _validerDemande(String demandeId) async {
    try {
      await Supabase.instance.client.from('demandes_conges').update({
        'statut': 'Validé DEX',
        'traite_par': AuthManager.currentUserID ?? AuthManager.currentUserRole,
        'traite_le': DateTime.now().toIso8601String(),
      }).eq('id', demandeId);

      await CongesCacheService.instance.actualiserEnAttenteCount();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Demande VALIDÉE avec succès.'), backgroundColor: Color(0xFF059669)),
        );
      }
      _chargerDemandesDepuisSupabase();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red));
    }
  }

  Future<void> _refuserDemandeDialog(Map<String, dynamic> d) async {
    final motifCtrl = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16122D),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Row(
          children: const [
            Icon(Icons.cancel_outlined, color: Colors.redAccent, size: 20),
            SizedBox(width: 8),
            Text('Refuser la demande', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Agent : ${d['nom_complet']} (${d['type_libelle']})', style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
            const SizedBox(height: 10),
            const Text('Motif du refus (obligatoire) :', style: TextStyle(color: Colors.white54, fontSize: 11)),
            const SizedBox(height: 6),
            TextField(
              controller: motifCtrl,
              maxLines: 3,
              style: const TextStyle(color: Colors.white, fontSize: 12),
              decoration: InputDecoration(
                hintText: 'Précisez la raison du refus DEX...',
                hintStyle: const TextStyle(color: Colors.white24, fontSize: 11),
                filled: true,
                fillColor: const Color(0xFF0F0A25),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler', style: TextStyle(color: Colors.white54))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () {
              if (motifCtrl.text.trim().isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Veuillez renseigner un motif.'), backgroundColor: Colors.orange),
                );
                return;
              }
              Navigator.pop(ctx, true);
            },
            child: const Text('Confirmer le Refus', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        final commActuel = d['commentaire'] ?? '';
        final nouveauComm = '$commActuel | Refus DEX: ${motifCtrl.text.trim()}'.trim();

        await Supabase.instance.client.from('demandes_conges').update({
          'statut': 'Refusé DEX',
          'commentaire': nouveauComm,
          'traite_par': AuthManager.currentUserID ?? AuthManager.currentUserRole,
          'traite_le': DateTime.now().toIso8601String(),
        }).eq('id', d['id']);

        await CongesCacheService.instance.actualiserEnAttenteCount();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Demande REFUSÉE avec motif enregistré.'), backgroundColor: Color(0xFFDC2626)),
          );
        }
        _chargerDemandesDepuisSupabase();
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red));
      }
    }
  }

  Future<void> _supprimerDemandeLigne(Map<String, dynamic> d) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16122D),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: const Text('Confirmer la suppression', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
        content: Text('Supprimer la demande de ${d['nom_complet']} (${d['type_libelle']}) ?', style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler', style: TextStyle(color: Colors.white54))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await Supabase.instance.client.from('demandes_conges').delete().eq('id', d['id']);
        await CongesCacheService.instance.actualiserEnAttenteCount();
        _chargerDemandesDepuisSupabase();
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red));
      }
    }
  }

  Future<void> _supprimerTouteLaListe(List<Map<String, dynamic>> liste) async {
    if (liste.isEmpty) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16122D),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Row(
          children: const [
            Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 20),
            SizedBox(width: 8),
            Text('Supprimer toute la sélection ?', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text('Voulez-vous supprimer définitivement les ${liste.length} demandes affichées ?', style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler', style: TextStyle(color: Colors.white54))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Supprimer (${liste.length})', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        for (final d in liste) {
          await Supabase.instance.client.from('demandes_conges').delete().eq('id', d['id']);
        }
        await CongesCacheService.instance.actualiserEnAttenteCount();
        _chargerDemandesDepuisSupabase();
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red));
      }
    }
  }

  // ──────────────────────────────────────────────────────────────────────────
  // SÉLECTION DU FORMAT D'IMPRESSION (PRINT 1 / PRINT 2)
  // ──────────────────────────────────────────────────────────────────────────
  void _ouvrirApercuImpression(Map<String, dynamic> d) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16122D),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF9333EA), width: 0.8),
        ),
        title: Row(
          children: const [
            Icon(Icons.print_outlined, color: Color(0xFF38BDF8), size: 22),
            SizedBox(width: 10),
            Text('Choisir le format d\'impression', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Agent : ${d['nom_complet']} (${d['service']} • ${d['ville']})', style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
            const SizedBox(height: 16),

            // OPTION 1 : TITRE RÉDUIT (PRINT 1)
            InkWell(
              onTap: () {
                Navigator.pop(ctx);
                _ouvrirApercuTitreReduit(d);
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F0A25),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF38BDF8).withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF38BDF8).withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.receipt_outlined, color: Color(0xFF38BDF8), size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text('Print 1 : Titre Réduit', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                          SizedBox(height: 2),
                          Text('Format synthétique officiel (Période, durée, solde dispo, statut décision)', style: TextStyle(color: Colors.white54, fontSize: 11)),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.white38),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // OPTION 2 : FORMULAIRE CONGO HANDLING (PRINT 2)
            InkWell(
              onTap: () {
                Navigator.pop(ctx);
                _ouvrirApercuCongoHandling(d);
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F0A25),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF9333EA).withOpacity(0.4)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF9333EA).withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.description_outlined, color: Color(0xFFC084FC), size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text('Print 2 : Formulaire Congo Handling (GEH)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                          SizedBox(height: 2),
                          Text('Feuille administrative officielle avec tableau éditable, motifs à cocher & signatures', style: TextStyle(color: Colors.white54, fontSize: 11)),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.white38),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler', style: TextStyle(color: Colors.white54))),
        ],
      ),
    );
  }

  // APERÇU PRINT 1 (TITRE RÉDUIT)
  void _ouvrirApercuTitreReduit(Map<String, dynamic> d) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFF16122D),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFF38BDF8), width: 0.8)),
        child: Container(
          width: 520,
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: const [
                      Icon(Icons.print_outlined, color: Color(0xFF38BDF8), size: 20),
                      SizedBox(width: 8),
                      Text('Aperçu : Titre de Congé Réduit (Print 1)', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  IconButton(icon: const Icon(Icons.close, color: Colors.white38, size: 18), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              const Divider(color: Colors.white12, height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: const Color(0xFF0F0A25), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white10)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Text('TITRE DE CONGÉ OFFICIEL • RÉF: ${d['id'].toString().substring(0, 8).toUpperCase()}',
                          style: const TextStyle(color: Color(0xFFC084FC), fontSize: 10.5, fontWeight: FontWeight.bold, letterSpacing: 0.8)),
                    ),
                    const SizedBox(height: 10),
                    _ligneApercu('Agent :', '${d['nom_complet']} (${d['service']} • ${d['ville']})'),
                    _ligneApercu('Type de congé :', '${d['type_libelle']} (${d['type_code']})'),
                    _ligneApercu('Prise :', '${d['numero_prise']}ère Prise'),
                    _ligneApercu('Période :', '${_formaterDate(d['date_depart'])} au ${_formaterDate(d['date_retour'])}'),
                    _ligneApercu('Durée totale :', '${d['duree']} jours ouvrés'),
                    _ligneApercu('Solde restant :', '${d['solde_dispo']} jour(s) disponibles'),
                    _ligneApercu('Statut décision :', '${d['statut']}'),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _ouvrirApercuImpression(d);
                    },
                    child: const Text('← Changer de format', style: TextStyle(color: Colors.white54)),
                  ),
                  const Spacer(),
                  TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fermer', style: TextStyle(color: Colors.white54))),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.print_rounded, size: 16),
                    label: const Text('Imprimer (Print 1)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF38BDF8),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      final printData = Map<String, dynamic>.from(d);
                      printData['mode_impression'] = 'TITRE_REDUIT';
                      widget.onImprimer?.call(printData);
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // APERÇU PRINT 2 (FORMULAIRE CONGO HANDLING GEH ÉDITABLE)
  void _ouvrirApercuCongoHandling(Map<String, dynamic> d) {
    final nomComplet = (d['nom_complet'] ?? '').toString().split(' ');
    final nomStr = nomComplet.isNotEmpty ? nomComplet.first : '';
    final prenomStr = nomComplet.length > 1 ? nomComplet.sublist(1).join(' ') : '';

    final nomCtrl = TextEditingController(text: nomStr);
    final prenomCtrl = TextEditingController(text: prenomStr);
    final matriculeCtrl = TextEditingController(text: d['agent_id']?.toString() ?? '');
    final fonctionCtrl = TextEditingController(text: '${d['service'] ?? ''} - ${d['ville'] ?? ''}');

    final duCtrl = TextEditingController(text: _formaterDate(d['date_depart']));
    final auCtrl = TextEditingController(text: _formaterDate(d['date_retour']));
    final nbJoursCtrl = TextEditingController(text: '${d['duree'] ?? 0}');

    final DateTime? dFin = d['date_retour'];
    final repriseDefaut = dFin != null ? _formaterDate(dFin.add(const Duration(days: 1))) : '-';
    final repriseCtrl = TextEditingController(text: repriseDefaut);
    final soldeDuCtrl = TextEditingController(text: '${d['solde_dispo'] ?? 0}');

    final typeCode = (d['type_code'] ?? '').toString().toUpperCase();
    bool isCongesPayes = typeCode == 'CP' || typeCode.contains('ANNUEL');
    bool isPermission = !isCongesPayes && (typeCode.contains('CSS') || typeCode.contains('MAT') || typeCode.contains('PAT') || typeCode.contains('MARIAGE'));
    bool isAbsencePro = typeCode.contains('MISSION') || typeCode.contains('FORM');
    bool isReposComp = typeCode.contains('RECUP') || typeCode.contains('REPOS');
    bool isConvenancePerso = typeCode.contains('SANS_SOLDE') || typeCode.contains('CONVENANCE');

    String motifExceptionnelSelectionne = 'mariage du travailleur (jusqu\'à 6 jours ouvrables)';
    if (typeCode.contains('NAISSANCE') || typeCode.contains('PAT')) {
      motifExceptionnelSelectionne = 'naissance d\'un enfant (jusqu\'à 3 jours ouvrables)';
    } else if (typeCode.contains('DECES') || typeCode.contains('CONJOINT')) {
      motifExceptionnelSelectionne = 'décès du conjoint (jusqu\'à 7 jours ouvrables)';
    }

    String modePaiementConges = 'paiement au retour';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          return Dialog(
            backgroundColor: const Color(0xFF16122D),
            insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFF9333EA), width: 0.8)),
            child: Container(
              width: 900,
              height: MediaQuery.of(ctx).size.height * 0.92,
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: const [
                          Icon(Icons.description_outlined, color: Color(0xFFC084FC), size: 22),
                          SizedBox(width: 10),
                          Text('Aperçu : Formulaire Congo Handling (Print 2 - Éditable)', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      IconButton(icon: const Icon(Icons.close, color: Colors.white38, size: 20), onPressed: () => Navigator.pop(ctx)),
                    ],
                  ),
                  const Divider(color: Colors.white12, height: 16),

                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.black26)),
                      child: Theme(
                        data: ThemeData.light(),
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // 1. LOGO & TITRE
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.flight_takeoff, color: Colors.black87, size: 38),
                                      const SizedBox(width: 8),
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: const [
                                          Text('CONGO HANDLING', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Colors.black, letterSpacing: 0.5)),
                                          Text('GEH', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black54)),
                                        ],
                                      ),
                                    ],
                                  ),
                                  const Expanded(
                                    child: Center(
                                      child: Text(
                                        'FORMULAIRE DE DEMANDE D\'ABSENCE',
                                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.black, decoration: TextDecoration.underline),
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 12),

                              // 2. TABLEAU DU HAUT
                              Table(
                                border: TableBorder.all(color: Colors.black, width: 1),
                                columnWidths: const {
                                  0: FlexColumnWidth(1.2),
                                  1: FlexColumnWidth(1.8),
                                  2: FlexColumnWidth(1.0),
                                  3: FlexColumnWidth(1.0),
                                  4: FlexColumnWidth(1.0),
                                  5: FlexColumnWidth(1.0),
                                },
                                children: [
                                  TableRow(
                                    children: [
                                      _celluleEntete('NOM'),
                                      _celluleEditable(nomCtrl, 'Nom'),
                                      _celluleEntete('DU'),
                                      _celluleEntete('AU'),
                                      _celluleEntete('NB JOURS'),
                                      _celluleEntete('REPRISE'),
                                    ],
                                  ),
                                  TableRow(
                                    children: [
                                      _celluleEntete('PRÉNOM'),
                                      _celluleEditable(prenomCtrl, 'Prénom'),
                                      _celluleEditable(duCtrl, 'jj/mm/aaaa', align: TextAlign.center),
                                      _celluleEditable(auCtrl, 'jj/mm/aaaa', align: TextAlign.center),
                                      _celluleEditable(nbJoursCtrl, 'Jours', align: TextAlign.center, bold: true),
                                      _celluleEditable(repriseCtrl, 'jj/mm/aaaa', align: TextAlign.center),
                                    ],
                                  ),
                                  TableRow(
                                    children: [
                                      _celluleEntete('MATRICULE'),
                                      _celluleEditable(matriculeCtrl, 'Matricule'),
                                      const TableCell(child: SizedBox(height: 28)),
                                      const TableCell(child: SizedBox(height: 28)),
                                      const TableCell(child: SizedBox(height: 28)),
                                      const TableCell(child: SizedBox(height: 28)),
                                    ],
                                  ),
                                  TableRow(
                                    children: [
                                      _celluleEntete('FONCTION'),
                                      _celluleEditable(fonctionCtrl, 'Fonction / Service'),
                                      const TableCell(child: SizedBox(height: 28)),
                                      const TableCell(child: SizedBox(height: 28)),
                                      const TableCell(child: SizedBox(height: 28)),
                                      const TableCell(child: SizedBox(height: 28)),
                                    ],
                                  ),
                                ],
                              ),

                              const SizedBox(height: 8),

                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                                decoration: BoxDecoration(color: Colors.grey.shade300, border: Border.all(color: Colors.black, width: 1)),
                                child: const Text(
                                  'MOTIF D\'ABSENCE : (merci de cocher le motif et d\'apporter les précisions et justificatifs demandés)',
                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black),
                                ),
                              ),

                              // 3. TABLEAU DES MOTIFS
                              Container(
                                decoration: BoxDecoration(border: Border.all(color: Colors.black, width: 1)),
                                child: Column(
                                  children: [
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: 220,
                                          padding: const EdgeInsets.all(8),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Checkbox(
                                                    value: isPermission,
                                                    activeColor: Colors.black,
                                                    onChanged: (v) => setModalState(() {
                                                      isPermission = v ?? false;
                                                      if (isPermission) {
                                                        isCongesPayes = false; isAbsencePro = false; isReposComp = false; isConvenancePerso = false;
                                                      }
                                                    }),
                                                  ),
                                                  const Expanded(
                                                    child: Text('PERMISSIONS EXCEPTIONNELLES', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black)),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 6),
                                              const Text('(Peuvent être accordées dans une limite de 12 jours par année civile.)',
                                                  style: TextStyle(fontSize: 8.5, color: Colors.black87, fontStyle: FontStyle.italic)),
                                              const SizedBox(height: 14),
                                              Container(
                                                padding: const EdgeInsets.all(6),
                                                color: Colors.grey.shade200,
                                                child: const Text('Pour ces motifs de permissions exceptionnelles vous devez joindre un justificatif à la demande.',
                                                    style: TextStyle(fontSize: 8, color: Colors.black87)),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Container(width: 1, height: 260, color: Colors.black),
                                        Expanded(
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                                            child: Column(
                                              children: [
                                                _radioMotifItem('mariage du travailleur (jusqu\'à 6 jours ouvrables)', motifExceptionnelSelectionne, (v) => setModalState(() => motifExceptionnelSelectionne = v)),
                                                _radioMotifItem('naissance d\'un enfant (jusqu\'à 3 jours ouvrables)', motifExceptionnelSelectionne, (v) => setModalState(() => motifExceptionnelSelectionne = v)),
                                                _radioMotifItem('mariage d\'un des enfants, d\'un frère ou d\'une sœur en ligne directe (jusqu\'à 2 jours ouvrables)', motifExceptionnelSelectionne, (v) => setModalState(() => motifExceptionnelSelectionne = v)),
                                                _radioMotifItem('décès du conjoint (jusqu\'à 7 jours ouvrables)', motifExceptionnelSelectionne, (v) => setModalState(() => motifExceptionnelSelectionne = v)),
                                                _radioMotifItem('décès d\'un ascendant ou d\'un descendant en ligne directe (jusqu\'à 7 jours ouvrables)', motifExceptionnelSelectionne, (v) => setModalState(() => motifExceptionnelSelectionne = v)),
                                                _radioMotifItem('décès d\'un frère ou d\'une sœur direct(e) (jusqu\'à 2 jours ouvrables)', motifExceptionnelSelectionne, (v) => setModalState(() => motifExceptionnelSelectionne = v)),
                                                _radioMotifItem('retrait de deuil du travailleur, du conjoint, d\'un ascendant, descendant ou collatéral direct (jusqu\'à 1 jour ouvrable)', motifExceptionnelSelectionne, (v) => setModalState(() => motifExceptionnelSelectionne = v)),
                                                _radioMotifItem('baptême ou première communion du travailleur, de son enfant ou de son conjoint (jusqu\'à 1 jour ouvrable)', motifExceptionnelSelectionne, (v) => setModalState(() => motifExceptionnelSelectionne = v)),
                                                _radioMotifItem('déménagement du travailleur (jusqu\'à 2 jours ouvrables)', motifExceptionnelSelectionne, (v) => setModalState(() => motifExceptionnelSelectionne = v)),
                                                _radioMotifItem('participation du travailleur à un concours ou examen professionnel (jusqu\'à 5 jours ouvrables)', motifExceptionnelSelectionne, (v) => setModalState(() => motifExceptionnelSelectionne = v)),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),

                                    const Divider(color: Colors.black, height: 1),

                                    _ligneCheckboxSimple(
                                      'ABSENCE PROFESSIONNELLE',
                                      isAbsencePro,
                                      'Merci de préciser le motif : (mission, formation, représentant du personnel, etc.)',
                                      (v) => setModalState(() {
                                        isAbsencePro = v ?? false;
                                        if (isAbsencePro) { isCongesPayes = false; isPermission = false; isReposComp = false; isConvenancePerso = false; }
                                      }),
                                    ),

                                    const Divider(color: Colors.black, height: 1),

                                    _ligneCheckboxSimple(
                                      'REPOS COMPENSATEUR LÉGAL',
                                      isReposComp,
                                      'Merci de préciser le motif :',
                                      (v) => setModalState(() {
                                        isReposComp = v ?? false;
                                        if (isReposComp) { isCongesPayes = false; isPermission = false; isAbsencePro = false; isConvenancePerso = false; }
                                      }),
                                    ),

                                    const Divider(color: Colors.black, height: 1),

                                    Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      child: Row(
                                        children: [
                                          Checkbox(
                                            value: isCongesPayes,
                                            activeColor: Colors.black,
                                            onChanged: (v) => setModalState(() {
                                              isCongesPayes = v ?? false;
                                              if (isCongesPayes) { isPermission = false; isAbsencePro = false; isReposComp = false; isConvenancePerso = false; }
                                            }),
                                          ),
                                          const Text('CONGÉS PAYÉS ANNUELS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black)),
                                          const SizedBox(width: 30),
                                          const Text('Nombre de jours restants dus : ', style: TextStyle(fontSize: 10, color: Colors.black)),
                                          SizedBox(
                                            width: 50,
                                            height: 24,
                                            child: TextField(
                                              controller: soldeDuCtrl,
                                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black),
                                              textAlign: TextAlign.center,
                                              decoration: const InputDecoration(border: OutlineInputBorder(), contentPadding: EdgeInsets.zero),
                                            ),
                                          ),
                                          const Spacer(),
                                          Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Radio<String>(
                                                    value: 'paiement au retour',
                                                    groupValue: modePaiementConges,
                                                    activeColor: Colors.black,
                                                    onChanged: (v) => setModalState(() => modePaiementConges = v!),
                                                  ),
                                                  const Text('paiement au retour', style: TextStyle(fontSize: 9.5, color: Colors.black)),
                                                ],
                                              ),
                                              Row(
                                                children: [
                                                  Radio<String>(
                                                    value: 'paiement à la fin du mois',
                                                    groupValue: modePaiementConges,
                                                    activeColor: Colors.black,
                                                    onChanged: (v) => setModalState(() => modePaiementConges = v!),
                                                  ),
                                                  const Text('paiement à la fin du mois', style: TextStyle(fontSize: 9.5, color: Colors.black)),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 6),
                              const Text(
                                'Si vous souhaitez vous absenter en dehors des motifs précédents et que vous n\'avez plus de jours de congés payés annuels :',
                                style: TextStyle(fontSize: 8.5, color: Colors.black, fontStyle: FontStyle.italic, decoration: TextDecoration.underline),
                              ),
                              const SizedBox(height: 4),

                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(border: Border.all(color: Colors.black, width: 1)),
                                child: Row(
                                  children: [
                                    Checkbox(
                                      value: isConvenancePerso,
                                      activeColor: Colors.black,
                                      onChanged: (v) => setModalState(() {
                                        isConvenancePerso = v ?? false;
                                        if (isConvenancePerso) { isCongesPayes = false; isPermission = false; isAbsencePro = false; isReposComp = false; }
                                      }),
                                    ),
                                    const Text('CONVENANCE PERSONNELLE : Absence non rémunérée, merci d\'en préciser le motif : ',
                                        style: TextStyle(fontSize: 9.5, color: Colors.black, fontWeight: FontWeight.bold)),
                                    const Expanded(child: Divider(color: Colors.black45, thickness: 1)),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 14),

                              Row(
                                children: [
                                  Expanded(child: _blocSignature('SIGNATURE DE L\'INTÉRESSÉ', duCtrl.text)),
                                  Container(width: 1, height: 65, color: Colors.black),
                                  Expanded(child: _blocSignature('VALIDATION DU MANAGER', '')),
                                  Container(width: 1, height: 65, color: Colors.black),
                                  Expanded(child: _blocSignature('VALIDATION DU DIRECTEUR', '')),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _ouvrirApercuImpression(d);
                        },
                        child: const Text('← Changer de format', style: TextStyle(color: Colors.white54)),
                      ),
                      const Spacer(),
                      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fermer', style: TextStyle(color: Colors.white60))),
                      const SizedBox(width: 10),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.print_rounded, size: 16),
                        label: const Text('Imprimer Formulaire (Print 2)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF9333EA),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          final printData = Map<String, dynamic>.from(d);
                          printData['nom_complet'] = '${nomCtrl.text.trim()} ${prenomCtrl.text.trim()}';
                          printData['duree'] = int.tryParse(nbJoursCtrl.text.trim()) ?? d['duree'];
                          printData['mode_impression'] = 'FORMULAIRE_OFFICIEL_CONGO_HANDLING';
                          printData['matricule'] = matriculeCtrl.text.trim();
                          printData['fonction'] = fonctionCtrl.text.trim();
                          printData['reprise'] = repriseCtrl.text.trim();
                          printData['motif_officiel'] = isCongesPayes
                              ? 'CONGÉS PAYÉS ANNUELS ($modePaiementConges)'
                              : (isPermission ? motifExceptionnelSelectionne : typeCode);
                          widget.onImprimer?.call(printData);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _ligneApercu(String label, String valeur) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 120, child: Text(label, style: const TextStyle(color: Colors.white38, fontSize: 11))),
          Expanded(child: Text(valeur, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold))),
        ],
      ),
    );
  }

  String _formaterDate(DateTime? d) => d == null ? '-' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  bool _estEnAttente(String s) => s.toLowerCase().contains('attente');
  bool _estValide(String s) => s.toLowerCase().contains('valid');
  bool _estRefuse(String s) => s.toLowerCase().contains('refus');

  @override
  Widget build(BuildContext context) {
    

   

    
      final role = AuthManager.currentUserRole.toLowerCase().trim();
    final bool isAdmin = role == 'admin' || role == 'superadmin';
    final bool isDex = role.contains('dex');
    final bool isArbitre = isAdmin || isDex;
    final bool isRepOps = role.contains('repops');

    // ── OPTIONS SERVICES SELON LE RÔLE (ADAPTÉ DIRECTOR_VIEW) ──
    List<String> optionsServices = [];
    bool peutChangerService = false;

    if (isAdmin || isDex) {
      optionsServices = ['ALL', 'Passage', 'Fret', 'OPS_PISTE', 'Ops', 'Piste', 'Garage'];
      peutChangerService = true;
    } else if (isRepOps) {
      // Pour RepOps : choix entre "Ops & Piste", "Ops" seul ou "Piste" seul
      optionsServices = ['OPS_PISTE', 'Ops', 'Piste'];
      peutChangerService = true;
      if (_filtreService == 'ALL') _filtreService = 'OPS_PISTE';
    } else {
      optionsServices = AuthManager.currentUserServices.isNotEmpty
          ? [AuthManager.currentUserServices.first]
          : ['Passage'];
      peutChangerService = false;
      _filtreService = optionsServices.first;
    }

    final typesDispos = {'ALL', ..._toutesLesDemandes.map((d) => d['type_code'].toString())}.toList();

    // ── PÉRIMÈTRE VIA _filtreServiceOps ──
    final demandesDuPerimetre = _toutesLesDemandes.where((d) {
      if (isAdmin) {
        if (_filtreVille != 'ALL' && d['ville'].toString().toUpperCase() != _filtreVille) return false;
      } else {
        final c = AuthManager.currentUserCity.toUpperCase().trim();
        if (c != 'ALL' && c.isNotEmpty && d['ville'].toString().toUpperCase() != c) return false;
      }

      final srv = (d['service'] ?? '').toString();
      if (!_filtreServiceOps(srv, _filtreService)) {
        return false;
      }
      return true;
    }).toList();

    // Liste filtrée finale pour le tableau
    final demandesFiltrees = demandesDuPerimetre.where((d) {
      if (_filtreTypeConge != 'ALL' && d['type_code'].toString().toUpperCase() != _filtreTypeConge.toUpperCase()) {
        return false;
      }

      if (_filtreActif == 'EN_ATTENTE' && !_estEnAttente(d['statut'])) return false;
      if (_filtreActif == 'VALIDE' && !_estValide(d['statut'])) return false;
      if (_filtreActif == 'REFUSE' && !_estRefuse(d['statut'])) return false;
      if (_filtreActif == 'SOLDES_POSITIFS' && (d['solde_dispo'] as int) <= 0) return false;

      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase().trim();
        final nom = d['nom_complet'].toString().toLowerCase();
        final code = d['type_code'].toString().toLowerCase();
        if (!nom.contains(q) && !code.contains(q)) return false;
      }
      return true;
    }).toList();

    final int countTotal = demandesDuPerimetre.length;
    final int countAttente = demandesDuPerimetre.where((d) => _estEnAttente(d['statut'])).length;
    final int countValides = demandesDuPerimetre.where((d) => _estValide(d['statut'])).length;
    final int countRefusees = demandesDuPerimetre.where((d) => _estRefuse(d['statut'])).length;
    final int countSoldes = demandesDuPerimetre.where((d) => (d['solde_dispo'] as int) > 0).length;

    return Scaffold(
      backgroundColor: const Color(0xFF0C081E),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── 1. BADGES DESIGN CARRÉ RESPONSIVE SANS ÉTIREMENT NI DÉFORMATION ──
            LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;

                // Sur grand écran (Home ou grand moniteur travail > 860px) : 5 colonnes égales sur 1 seule ligne
                if (w >= 860) {
                  return Row(
                    children: [
                      Expanded(
                        child: _buildStatPillCarre(
                          titre: 'TOUTES',
                          valeur: countTotal,
                          isSelected: _filtreActif == 'ALL',
                          color: const Color(0xFFA855F7),
                          onTap: () => setState(() => _filtreActif = 'ALL'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildStatPillCarre(
                          titre: 'EN ATTENTE DEX',
                          valeur: countAttente,
                          isSelected: _filtreActif == 'EN_ATTENTE',
                          color: const Color(0xFFFBBF24),
                          onTap: () => setState(() => _filtreActif = 'EN_ATTENTE'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildStatPillCarre(
                          titre: 'VALIDÉES DEX',
                          valeur: countValides,
                          isSelected: _filtreActif == 'VALIDE',
                          color: const Color(0xFF4ADE80),
                          onTap: () => setState(() => _filtreActif = 'VALIDE'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildStatPillCarre(
                          titre: 'REFUSÉES DEX',
                          valeur: countRefusees,
                          isSelected: _filtreActif == 'REFUSE',
                          color: const Color(0xFFEF4444),
                          onTap: () => setState(() => _filtreActif = 'REFUSE'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildStatPillCarre(
                          titre: 'SOLDES POSITIFS',
                          valeur: countSoldes,
                          isSelected: _filtreActif == 'SOLDES_POSITIFS',
                          color: const Color(0xFF06B6D4),
                          onTap: () => setState(() => _filtreActif = 'SOLDES_POSITIFS'),
                        ),
                      ),
                    ],
                  );
                }

                // Sur écran de travail intermédiaire, laptop ou zoom Windows (< 860px) :
                // Défilement horizontal fluide et régulier, aucune carte n'est déformée ni étirée
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: [
                      _buildStatPillCarre(
                        width: 165,
                        titre: 'TOUTES',
                        valeur: countTotal,
                        isSelected: _filtreActif == 'ALL',
                        color: const Color(0xFFA855F7),
                        onTap: () => setState(() => _filtreActif = 'ALL'),
                      ),
                      const SizedBox(width: 8),
                      _buildStatPillCarre(
                        width: 165,
                        titre: 'EN ATTENTE DEX',
                        valeur: countAttente,
                        isSelected: _filtreActif == 'EN_ATTENTE',
                        color: const Color(0xFFFBBF24),
                        onTap: () => setState(() => _filtreActif = 'EN_ATTENTE'),
                      ),
                      const SizedBox(width: 8),
                      _buildStatPillCarre(
                        width: 165,
                        titre: 'VALIDÉES DEX',
                        valeur: countValides,
                        isSelected: _filtreActif == 'VALIDE',
                        color: const Color(0xFF4ADE80),
                        onTap: () => setState(() => _filtreActif = 'VALIDE'),
                      ),
                      const SizedBox(width: 8),
                      _buildStatPillCarre(
                        width: 165,
                        titre: 'REFUSÉES DEX',
                        valeur: countRefusees,
                        isSelected: _filtreActif == 'REFUSE',
                        color: const Color(0xFFEF4444),
                        onTap: () => setState(() => _filtreActif = 'REFUSE'),
                      ),
                      const SizedBox(width: 8),
                      _buildStatPillCarre(
                        width: 165,
                        titre: 'SOLDES POSITIFS',
                        valeur: countSoldes,
                        isSelected: _filtreActif == 'SOLDES_POSITIFS',
                        color: const Color(0xFF06B6D4),
                        onTap: () => setState(() => _filtreActif = 'SOLDES_POSITIFS'),
                      ),
                    ],
                  ),
                );
              },
            ),

            const SizedBox(height: 12),

            // ── 2. BARRE DE RECHERCHE ET FILTRES SÉCURISÉE (SANS SPACER CRITIQUE DANS WRAP) ──
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF140E2C),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white10),
              ),
              child: LayoutBuilder(
                builder: (context, box) {
                  final bool isWide = box.maxWidth > 820;

                  // Champ de recherche textuel
                  final champRecherche = SizedBox(
                    width: isWide ? 220 : 180,
                    height: 34,
                    child: TextField(
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                      onChanged: (v) => setState(() => _searchQuery = v),
                      decoration: const InputDecoration(
                        hintText: 'Rechercher agent, code...',
                        hintStyle: TextStyle(color: Colors.white30, fontSize: 11),
                        prefixIcon: Icon(Icons.search, size: 15, color: Colors.white38),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(vertical: 8),
                      ),
                    ),
                  );

                 // Sélecteur de service (adapté director_view avec support Ops & Piste)
                  final selecteurService = Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Service : ', style: TextStyle(color: Colors.white54, fontSize: 11)),
                      Container(
                        height: 30,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0C081E),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: peutChangerService
                            ? DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: optionsServices.contains(_filtreService)
                                      ? _filtreService
                                      : optionsServices.first,
                                  dropdownColor: const Color(0xFF140E2C),
                                  style: const TextStyle(
                                    color: Color(0xFF38BDF8),
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  items: optionsServices.map((s) {
                                    String libelle = s;
                                    if (s == 'ALL') libelle = 'Tous';
                                    if (s == 'OPS_PISTE') libelle = 'Ops & Piste';
                                    return DropdownMenuItem(
                                      value: s,
                                      child: Text(libelle),
                                    );
                                  }).toList(),
                                  onChanged: (v) => setState(() {
                                    _filtreService = v ?? (isRepOps ? 'OPS_PISTE' : 'ALL');
                                  }),
                                ),
                              )
                            : Center(
                                child: Text(
                                  _filtreService == 'OPS_PISTE' ? 'Ops & Piste' : _filtreService,
                                  style: const TextStyle(
                                    color: Color(0xFF38BDF8),
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                      ),
                    ],
                  );

                  // Sélecteur de ville (Admin uniquement)
                  Widget? selecteurVille;
                  if (isAdmin) {
                    selecteurVille = Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Ville : ', style: TextStyle(color: Colors.white54, fontSize: 11)),
                        Container(
                          height: 30,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(color: const Color(0xFF0C081E), borderRadius: BorderRadius.circular(6)),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _filtreVille,
                              dropdownColor: const Color(0xFF140E2C),
                              style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 11, fontWeight: FontWeight.bold),
                              items: const [
                                DropdownMenuItem(value: 'ALL', child: Text('Toutes')),
                                DropdownMenuItem(value: 'PNR', child: Text('PNR')),
                                DropdownMenuItem(value: 'BZV', child: Text('BZV')),
                              ],
                              onChanged: (v) => setState(() => _filtreVille = v ?? 'ALL'),
                            ),
                          ),
                        ),
                      ],
                    );
                  }

                  // Sélecteur du type de congé
                  final selecteurType = Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Type : ', style: TextStyle(color: Colors.white54, fontSize: 11)),
                      Container(
                        height: 30,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(color: const Color(0xFF0C081E), borderRadius: BorderRadius.circular(6)),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _filtreTypeConge,
                            dropdownColor: const Color(0xFF140E2C),
                            style: const TextStyle(color: Color(0xFFC084FC), fontSize: 11, fontWeight: FontWeight.bold),
                            items: typesDispos.map((t) => DropdownMenuItem(value: t, child: Text(t == 'ALL' ? 'Tous' : t))).toList(),
                            onChanged: (v) => setState(() => _filtreTypeConge = v ?? 'ALL'),
                          ),
                        ),
                      ),
                    ],
                  );

                  // Bouton vider liste
                  final boutonVider = ElevatedButton.icon(
                    icon: const Icon(Icons.delete_sweep_rounded, size: 14),
                    label: Text('Vider liste (${demandesFiltrees.length})', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7F1D1D),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                    ),
                    onPressed: demandesFiltrees.isEmpty ? null : () => _supprimerTouteLaListe(demandesFiltrees),
                  );

                  // Si écran large : Row avec Spacer() 100% VALIDE (car à l'intérieur d'un Row)
                  if (isWide) {
                    return Row(
                      children: [
                        champRecherche,
                        const SizedBox(width: 10),
                        selecteurService,
                        if (selecteurVille != null) ...[
                          const SizedBox(width: 10),
                          selecteurVille,
                        ],
                        const SizedBox(width: 10),
                        selecteurType,
                        const Spacer(), // Parfaitement valide et sécurisé dans un Row
                        boutonVider,
                      ],
                    );
                  }

                  // Si écran réduit : Wrap sans Spacer, avec disposition aérée propre
                  return Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      champRecherche,
                      selecteurService,
                      if (selecteurVille != null) selecteurVille,
                      selecteurType,
                      boutonVider,
                    ],
                  );
                },
              ),
            ),

            const SizedBox(height: 12),

           // ── 3. TABLEAU DES CONGÉS SÉCURISÉ CONTRE LES ERREURS RELEASE ──
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFF140E2C),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white10),
              ),
              child: _isLoading
                  ? const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: CircularProgressIndicator(color: Color(0xFFA855F7))),
                    )
                  : demandesFiltrees.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(40),
                          child: Center(
                            child: Text(
                              'Aucune demande trouvée.',
                              style: TextStyle(color: Colors.white38, fontSize: 12),
                            ),
                          ),
                        )
                      : SingleChildScrollView(
                          controller: _horizontalScrollController,
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.only(bottom: 8),
                          child: DataTable(
                            headingRowHeight: 38,
                            dataRowMinHeight: 48,
                            dataRowMaxHeight: 56,
                            horizontalMargin: 14,
                            columnSpacing: 16,
                            headingRowColor: MaterialStateProperty.all(const Color(0xFF0C081E)),
                            columns: [
                              const DataColumn(label: Text('AGENT & SERVICE', style: TextStyle(color: Colors.white54, fontSize: 10.5, fontWeight: FontWeight.bold))),
                              const DataColumn(label: Text('MOTIF', style: TextStyle(color: Colors.white54, fontSize: 10.5, fontWeight: FontWeight.bold))),
                              const DataColumn(label: Text('PÉRIODE', style: TextStyle(color: Colors.white54, fontSize: 10.5, fontWeight: FontWeight.bold))),
                              const DataColumn(label: Text('DURÉE', style: TextStyle(color: Colors.white54, fontSize: 10.5, fontWeight: FontWeight.bold))),
                              const DataColumn(label: Text('SOLDE DISPO', style: TextStyle(color: Color(0xFF38BDF8), fontSize: 10.5, fontWeight: FontWeight.bold))),
                              const DataColumn(label: Text('STATUT', style: TextStyle(color: Colors.white54, fontSize: 10.5, fontWeight: FontWeight.bold))),
                              if (isArbitre) const DataColumn(label: Text('DÉCISION DEX', style: TextStyle(color: Color(0xFFFBBF24), fontSize: 10.5, fontWeight: FontWeight.bold))),
                              const DataColumn(label: Text('ACTIONS', style: TextStyle(color: Colors.white54, fontSize: 10.5, fontWeight: FontWeight.bold))),
                            ],
                            rows: demandesFiltrees.map((d) {
                              final statut = (d['statut'] ?? 'En attente DEX').toString();
                              final soldeVal = d['solde_dispo'];
                              final int solde = (soldeVal is num)
                                  ? soldeVal.toInt()
                                  : (int.tryParse(soldeVal?.toString() ?? '') ?? 0);
                              final bool enAttente = _estEnAttente(statut);
                              final bool estRefuse = _estRefuse(statut);
                              final String nomComplet = (d['nom_complet'] ?? 'Agent').toString();
                              final String serviceStr = (d['service'] ?? 'Passage').toString();
                              final String villeStr = (d['ville'] ?? 'PNR').toString();
                              final String typeCode = (d['type_code'] ?? 'CP').toString();
                              final String priseStr = (d['numero_prise'] ?? '1').toString();
                              final String dureeStr = (d['duree'] ?? '0').toString();

                              return DataRow(
                                cells: [
                                  DataCell(
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Text(nomComplet, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                                        Text('$serviceStr • $villeStr', style: const TextStyle(color: Colors.white38, fontSize: 10)),
                                      ],
                                    ),
                                  ),
                                  DataCell(
                                    Row(
                                      mainAxisSize: MainAxisSize.min, // Empêche l'explosion de largeur
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                          decoration: BoxDecoration(color: const Color(0xFF0F0A25), borderRadius: BorderRadius.circular(4)),
                                          child: Text(typeCode, style: const TextStyle(color: Color(0xFFD8B4FE), fontSize: 9.5, fontWeight: FontWeight.bold)),
                                        ),
                                        const SizedBox(width: 5),
                                        Text('${priseStr}e Prise', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                                      ],
                                    ),
                                  ),
                                  DataCell(
                                    Text('${_formaterDate(d['date_depart'])} → ${_formaterDate(d['date_retour'])}', style: const TextStyle(color: Colors.white, fontSize: 11.5)),
                                  ),
                                  DataCell(
                                    Text('$dureeStr j.', style: const TextStyle(color: Color(0xFFD8B4FE), fontWeight: FontWeight.bold, fontSize: 11.5)),
                                  ),
                                  DataCell(
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: solde > 0 ? const Color(0xFF064E3B).withOpacity(0.4) : const Color(0xFF7F1D1D).withOpacity(0.4),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text('$solde j.', style: TextStyle(color: solde > 0 ? Colors.greenAccent : Colors.redAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                                    ),
                                  ),
                                  DataCell(
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          statut,
                                          style: TextStyle(
                                            color: enAttente
                                                ? const Color(0xFFFBBF24)
                                                : (_estValide(statut) ? Colors.greenAccent : Colors.redAccent),
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        if (estRefuse) ...[
                                          const SizedBox(width: 4),
                                          IconButton(
                                            tooltip: 'Voir le motif du refus DEX',
                                            icon: const Icon(Icons.info_outline_rounded, color: Colors.redAccent, size: 16),
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                                            onPressed: () => _afficherMotifRefus(d),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  if (isArbitre)
                                    DataCell(
                                      enAttente
                                          ? Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                IconButton(
                                                  tooltip: 'Valider le congé',
                                                  icon: const Icon(Icons.check_circle_rounded, color: Color(0xFF4ADE80), size: 20),
                                                  onPressed: () => _validerDemande(d['id']?.toString() ?? ''),
                                                ),
                                                IconButton(
                                                  tooltip: 'Refuser avec motif',
                                                  icon: const Icon(Icons.cancel_rounded, color: Color(0xFFEF4444), size: 20),
                                                  onPressed: () => _refuserDemandeDialog(d),
                                                ),
                                              ],
                                            )
                                          : Text(
                                              statut.contains('Valide') ? '✓ Validé' : '✕ Refusé',
                                              style: TextStyle(color: statut.contains('Valide') ? Colors.greenAccent : Colors.white38, fontSize: 10.5),
                                            ),
                                    ),
                                  DataCell(
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          tooltip: 'Aperçu & Imprimer',
                                          icon: const Icon(Icons.print_outlined, color: Color(0xFF38BDF8), size: 17),
                                          onPressed: () => _ouvrirApercuImpression(d),
                                        ),
                                        IconButton(
                                          tooltip: 'Supprimer avec confirmation',
                                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.white38, size: 17),
                                          onPressed: () => _supprimerDemandeLigne(d),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
            ),

          ],
        ),
      ),
    );
  }

  // ── WIDGET STAT PILL CARRÉ UNIFIÉ (PARAMÈTRE WIDTH FACULTATIF) ──
  Widget _buildStatPillCarre({
    double? width,
    required String titre,
    required int valeur,
    required bool isSelected,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: width, // Si null (dans un Expanded), prend toute la largeur équitablement
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF231545) : const Color(0xFF140E2C),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? color : Colors.white.withOpacity(0.08),
            width: isSelected ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  titre,
                  style: TextStyle(
                    color: isSelected ? Colors.white70 : Colors.white38,
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '$valeur',
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.rectangle,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── HELPERS COMMUNS POUR LES FORMULAIRES ──
  Widget _celluleEntete(String texte) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
      color: Colors.grey.shade100,
      child: Text(
        texte,
        style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.black),
      ),
    );
  }

  Widget _celluleEditable(TextEditingController ctrl, String hint, {TextAlign align = TextAlign.left, bool bold = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      height: 28,
      child: TextField(
        controller: ctrl,
        textAlign: align,
        style: TextStyle(fontSize: 10.5, fontWeight: bold ? FontWeight.bold : FontWeight.normal, color: Colors.black),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: Colors.black26, fontSize: 9.5),
          border: InputBorder.none,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 7),
        ),
      ),
    );
  }

  Widget _radioMotifItem(String label, String groupValue, ValueChanged<String> onChanged) {
    final isSelected = groupValue == label;
    return InkWell(
      onTap: () => onChanged(label),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 1),
        child: Row(
          children: [
            Icon(isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked, size: 13, color: Colors.black),
            const SizedBox(width: 6),
            Expanded(
              child: Text(label, style: const TextStyle(fontSize: 8.5, color: Colors.black)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ligneCheckboxSimple(String titre, bool value, String subtitle, ValueChanged<bool?> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      child: Row(
        children: [
          Checkbox(value: value, activeColor: Colors.black, onChanged: onChanged),
          Text(titre, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(subtitle, style: const TextStyle(fontSize: 9, color: Colors.black87, fontStyle: FontStyle.italic)),
          ),
        ],
      ),
    );
  }

  Widget _blocSignature(String titre, String date) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Text(titre, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.black)),
          ),
          const SizedBox(height: 28),
          Text(
            date.isNotEmpty ? 'Le  $date' : 'Le     /     / 2026',
            style: const TextStyle(fontSize: 9.5, color: Colors.black),
          ),
        ],
      ),
    );
  }
}