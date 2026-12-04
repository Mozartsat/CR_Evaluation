import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/conges_cache_service.dart';
import '../../services/conges_calcul_service.dart';

class ParametresCongesView extends StatefulWidget {
  final int enAttenteCount;

  const ParametresCongesView({super.key, this.enAttenteCount = 2});

  @override
  State<ParametresCongesView> createState() => _ParametresCongesViewState();
}

class _ParametresCongesViewState extends State<ParametresCongesView> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  int _activeSubTab = 0; // 0: Paliers, 1: Types, 2: Fériés, 3: Simulateur
  bool _isLoading = false;

  // ── Données Paliers d'Ancienneté ───────────────────────────────────────────
  List<Map<String, dynamic>> _paliers = [
    {
      'num': 1,
      'titre': '1ère année (0 à 1 an)',
      'min': 0,
      'max': 1,
      'jours': 24,
      'mensuel': '2.00 j / mois',
      'regle': 'Droit de base conventionnel...'
    },
    {
      'num': 2,
      'titre': 'Ancienneté 1 à 5 ans (+2 jours)',
      'min': 1,
      'max': 5,
      'jours': 26,
      'mensuel': '2.17 j / mois',
      'regle': 'Bonification conventionnelle...'
    },
    {
      'num': 3,
      'titre': 'Ancienneté 5 à 10 ans (+4 jours)',
      'min': 5,
      'max': 10,
      'jours': 28,
      'mensuel': '2.33 j / mois',
      'regle': 'Bonification d\'ancienneté...'
    },
    {
      'num': 4,
      'titre': 'Ancienneté 10 à 15 ans (+6 jours)',
      'min': 10,
      'max': 15,
      'jours': 30,
      'mensuel': '2.50 j / mois',
      'regle': 'Bonification conventionnelle...'
    },
    {
      'num': 5,
      'titre': 'Ancienneté 15 ans et + (+8 jours)',
      'min': 15,
      'max': 99,
      'jours': 32,
      'mensuel': '2.67 j / mois',
      'regle': 'Plafond conventionnel...'
    },
  ];

  // ── Données Types de Congés ──────────────────────────────────────────────────
  List<Map<String, dynamic>> _typesConges = [
    {
      'id': '1',
      'code': 'CP',
      'nom': 'Congé Annuel',
      'deductible': true,
      'max': 'Non plafonné',
      'quotaDefaut': 24,
      'justificatif': 'Facultatif',
      'description': 'Congé régulier déductible du solde annuel.',
      'color': const Color(0xFF0284C7),
    },
    {
      'id': '2',
      'code': 'CONV_PERS',
      'nom': 'Convenance Personnelle',
      'deductible': false,
      'max': '30 jours max',
      'quotaDefaut': 30,
      'justificatif': 'Obligatoire',
      'description': 'Autorisation d\'absence accordée sur demande.',
      'color': const Color(0xFFA855F7),
    },
    {
      'id': '3',
      'code': 'MAL',
      'nom': 'Congé Maladie / Accident',
      'deductible': false,
      'max': '30 jours max',
      'quotaDefaut': 30,
      'justificatif': 'Obligatoire',
      'description': 'Arrêt de travail avec certificat médical obligatoire.',
      'color': const Color(0xFFEA580C),
    },
    {
      'id': '4',
      'code': 'EVT_FAM',
      'nom': 'Événement Familial',
      'deductible': false,
      'max': '5 jours max',
      'quotaDefaut': 5,
      'justificatif': 'Obligatoire',
      'description': 'Mariage, naissance, obsèques de proches.',
      'color': const Color(0xFF0D9488),
    },
    {
      'id': '5',
      'code': 'MAT_PAT',
      'nom': 'Maternité / Paternité',
      'deductible': false,
      'max': '90 jours max',
      'quotaDefaut': 90,
      'justificatif': 'Obligatoire',
      'description': 'Repos légal maternité ou paternité.',
      'color': const Color(0xFFD97706),
    },
    {
      'id': '6',
      'code': 'CSS',
      'nom': 'Congé Sans Solde',
      'deductible': false,
      'max': '30 jours max',
      'quotaDefaut': 30,
      'justificatif': 'Obligatoire',
      'description': 'Congé exceptionnel non rémunéré.',
      'color': const Color(0xFF6366F1),
    },
  ];

  // ── Données Jours Fériés ─────────────────────────────────────────────────────
  List<Map<String, dynamic>> _joursFeries = [
    {'mois': 'JANV.', 'jour': '1', 'nom': 'Jour de l\'An', 'type': 'Date Fixe', 'chome': true},
    {'mois': 'AVR.', 'jour': '6', 'nom': 'Lundi de Pâques', 'type': 'Date Mobile', 'chome': true},
    {'mois': 'MAI', 'jour': '1', 'nom': 'Fête du Travail', 'type': 'Date Fixe', 'chome': true},
    {'mois': 'MAI', 'jour': '14', 'nom': 'Ascension', 'type': 'Date Mobile', 'chome': true},
    {'mois': 'MAI', 'jour': '25', 'nom': 'Lundi de Pentecôte', 'type': 'Date Mobile', 'chome': true},
    {'mois': 'JUIN', 'jour': '10', 'nom': 'Fête de la Réconciliation', 'type': 'Date Fixe', 'chome': true},
    {'mois': 'AOÛT', 'jour': '15', 'nom': 'Fête Nationale', 'type': 'Date Fixe', 'chome': true},
    {'mois': 'NOV.', 'jour': '1', 'nom': 'Toussaint', 'type': 'Date Fixe', 'chome': true},
    {'mois': 'NOV.', 'jour': '28', 'nom': 'Journée de la République', 'type': 'Date Fixe', 'chome': true},
    {'mois': 'DÉC.', 'jour': '25', 'nom': 'Noël', 'type': 'Date Fixe', 'chome': true},
  ];

  // ── Variables du Simulateur enrichi ──────────────────────────────────────
  DateTime _dateSimulateurEmbauche = DateTime(2022, 6, 15);
  DateTime _dateSimulateurDepart = DateTime.now();
  int _joursSimulateur = 14;

  final List<String> _moisNomsAbr = [
    'JANV.', 'FÉVR.', 'MARS', 'AVR.', 'MAI', 'JUIN',
    'JUIL.', 'AOÛT', 'SEPT.', 'OCT.', 'NOV.', 'DÉC.'
  ];

  @override
  void initState() {
    super.initState();
    _chargerToutDepuisSupabase();
  }

  // ── CHARGEMENT DYNAMIQUE ROBUSTE DEPUIS SUPABASE ─────────────────────────────
  Future<void> _chargerToutDepuisSupabase() async {
    setState(() => _isLoading = true);
    await Future.wait([
      _chargerPaliersSupabase(),
      _chargerTypesCongesSupabase(),
      _chargerJoursFeriesSupabase(),
    ]);
    await CongesCacheService.instance.chargerTout();
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _chargerPaliersSupabase() async {
    try {
      final res = await Supabase.instance.client
          .from('baremes_anciennete')
          .select()
          .order('num', ascending: true);

      if (res.isNotEmpty && mounted) {
        setState(() {
          _paliers = List<Map<String, dynamic>>.from(res.map((p) {
            final int numVal = int.tryParse(p['num']?.toString() ?? '') ?? 1;
            final int j = int.tryParse((p['jours_ouvres'] ?? p['jours'])?.toString() ?? '') ?? 24;
            final int minVal = int.tryParse((p['min_annees'] ?? p['min'])?.toString() ?? '') ?? 0;
            final int maxVal = int.tryParse((p['max_annees'] ?? p['max'])?.toString() ?? '') ?? 99;

            return {
              'num': numVal,
              'titre': (p['titre'] ?? 'Palier $numVal').toString(),
              'min': minVal,
              'max': maxVal,
              'jours': j,
              'mensuel': p['mensuel']?.toString() ?? '${(j / 12.0).toStringAsFixed(2)} j / mois',
              'regle': (p['regle'] ?? '').toString(),
            };
          }));
        });
      }
    } catch (e) {
      debugPrint('Info chargement paliers: $e');
    }
  }

  Future<void> _chargerTypesCongesSupabase() async {
    try {
      final res = await Supabase.instance.client.from('types_conges').select();

      if (res.isNotEmpty && mounted) {
        setState(() {
          _typesConges = List<Map<String, dynamic>>.from(res.map((t) {
            final String nom = (t['nom'] ?? '').toString();
            String code = (t['code'] ?? t['type_code'] ?? '').toString();
            if (code.isEmpty) {
              if (nom.toLowerCase().contains('annuel')) code = 'CP';
              else if (nom.toLowerCase().contains('convenance')) code = 'CONV_PERS';
              else if (nom.toLowerCase().contains('maladie')) code = 'MAL';
              else if (nom.toLowerCase().contains('familial')) code = 'EVT_FAM';
              else if (nom.toLowerCase().contains('maternité')) code = 'MAT_PAT';
              else if (nom.toLowerCase().contains('sans solde')) code = 'CSS';
              else code = nom.length >= 3 ? nom.substring(0, 3).toUpperCase() : 'CONG';
            }

            final bool ded = t['deduit_solde_annuel'] ?? t['deductible'] ?? false;
            final int quota = t['quota_defaut'] ?? (ded ? 24 : 30);
            final String maxStr = t['max_jours'] ?? t['max'] ?? (ded ? 'Non plafonné' : '$quota jours max');

            return {
              'id': t['id']?.toString(),
              'code': code,
              'nom': nom,
              'deductible': ded,
              'max': maxStr,
              'quotaDefaut': quota,
              'justificatif': (t['justificatif'] ?? (ded ? 'Facultatif' : 'Obligatoire')).toString(),
              'description': (t['description'] ?? '').toString(),
              'color': const Color(0xFF0284C7),
            };
          }));
        });
      }
    } catch (e) {
      debugPrint('Info chargement types: $e');
    }
  }

  Future<void> _chargerJoursFeriesSupabase() async {
    try {
      final res = await Supabase.instance.client
          .from('jours_feries')
          .select()
          .order('date', ascending: true);

      if (res.isNotEmpty && mounted) {
        setState(() {
          _joursFeries = List<Map<String, dynamic>>.from(res.map((f) {
            String moisStr = 'JANV.';
            String jourStr = '1';

            if (f['date'] != null) {
              final dt = DateTime.tryParse(f['date'].toString());
              if (dt != null) {
                moisStr = _moisNomsAbr[dt.month - 1];
                jourStr = '${dt.day}';
              }
            }

            return {
              'id': f['id']?.toString(),
              'dateComplete': f['date'] != null ? DateTime.tryParse(f['date'].toString()) : null,
              'mois': f['mois'] ?? moisStr,
              'jour': f['jour']?.toString() ?? jourStr,
              'nom': (f['libelle'] ?? f['nom'] ?? '').toString(),
              'type': (f['type'] ?? 'Date Fixe').toString(),
              'chome': f['chome'] ?? true,
            };
          }));
        });
      }
    } catch (e) {
      debugPrint('Info chargement fériés: $e');
    }
  }

  // ── SAUVEGARDES SUPABASE ULTRA-RAPIDES AVEC SYMBOL DE PROGRESSION ──────────
  Future<void> _sauvegarderPalierSupabase(Map<String, dynamic> p) async {
    CongesCacheService.instance.isSyncing.value = true;
    try {
      final int numVal = p['num'] as int;
      final int j = p['jours'] as int;
      final String mensuelVal = '${(j / 12.0).toStringAsFixed(2)} j / mois';

      await Supabase.instance.client.from('baremes_anciennete').upsert({
        'num': numVal,
        'titre': p['titre'],
        'min_annees': p['min'],
        'max_annees': p['max'],
        'jours_ouvres': j,
        'mensuel': mensuelVal,
        'regle': p['regle'],
      }, onConflict: 'num');

      await CongesCacheService.instance.chargerTout();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Barème "${p['titre']}" synchronisé !'),
            backgroundColor: const Color(0xFF059669),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      debugPrint('Erreur save palier: $e');
    } finally {
      CongesCacheService.instance.isSyncing.value = false;
    }
  }

  Future<void> _sauvegarderTypeCongeSupabase(Map<String, dynamic> t) async {
    CongesCacheService.instance.isSyncing.value = true;
    try {
      await Supabase.instance.client.from('types_conges').upsert({
        if (t['id'] != null && t['id'].toString().length > 10) 'id': t['id'],
        'code': t['code'],
        'nom': t['nom'],
        'max_jours': t['max'],
        'quota_defaut': t['quotaDefaut'] ?? 30,
        'deduit_solde_annuel': t['deductible'] == true,
        'description': t['description'],
        'justificatif': t['justificatif'] ?? 'Obligatoire',
      });

      await CongesCacheService.instance.chargerTout();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Type "${t['nom']}" synchronisé !'),
            backgroundColor: const Color(0xFF059669),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      debugPrint('Erreur save type: $e');
    } finally {
      CongesCacheService.instance.isSyncing.value = false;
    }
  }

  Future<void> _sauvegarderFerieSupabase(Map<String, dynamic> f) async {
    CongesCacheService.instance.isSyncing.value = true;
    try {
      String? dateIso;
      if (f['dateComplete'] != null && f['dateComplete'] is DateTime) {
        final dt = f['dateComplete'] as DateTime;
        dateIso = '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
      }

      await Supabase.instance.client.from('jours_feries').upsert({
        if (f['id'] != null && f['id'].toString().length > 10) 'id': f['id'],
        if (dateIso != null) 'date': dateIso,
        'libelle': f['nom'],
        'type': f['type'],
        'chome': f['chome'] == true,
      });

      await CongesCacheService.instance.chargerTout();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Jour férié "${f['nom']}" synchronisé !'),
            backgroundColor: const Color(0xFF059669),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      debugPrint('Erreur save férié: $e');
    } finally {
      CongesCacheService.instance.isSyncing.value = false;
    }
  }

  // ── SUPPRESSIONS ───────────────────────────────────────────────────────────
  Future<void> _supprimerPalierSupabase(int numPalier) async {
    CongesCacheService.instance.isSyncing.value = true;
    try {
      await Supabase.instance.client.from('baremes_anciennete').delete().eq('num', numPalier);
      await CongesCacheService.instance.chargerTout();
    } catch (e) {
      debugPrint('Erreur delete palier: $e');
    } finally {
      CongesCacheService.instance.isSyncing.value = false;
    }
  }

  Future<void> _supprimerTypeCongeSupabase(Map<String, dynamic> t) async {
    CongesCacheService.instance.isSyncing.value = true;
    try {
      if (t['id'] != null && t['id'].toString().length > 10) {
        await Supabase.instance.client.from('types_conges').delete().eq('id', t['id']);
      } else {
        await Supabase.instance.client.from('types_conges').delete().eq('code', t['code']);
      }
      await CongesCacheService.instance.chargerTout();
    } catch (e) {
      debugPrint('Erreur delete type: $e');
    } finally {
      CongesCacheService.instance.isSyncing.value = false;
    }
  }

  Future<void> _supprimerFerieSupabase(Map<String, dynamic> f) async {
    CongesCacheService.instance.isSyncing.value = true;
    try {
      if (f['id'] != null && f['id'].toString().length > 10) {
        await Supabase.instance.client.from('jours_feries').delete().eq('id', f['id']);
      } else {
        await Supabase.instance.client.from('jours_feries').delete().eq('libelle', f['nom']);
      }
      await CongesCacheService.instance.chargerTout();
    } catch (e) {
      debugPrint('Erreur delete férié: $e');
    } finally {
      CongesCacheService.instance.isSyncing.value = false;
    }
  }

  void _demanderConfirmationSuppression({
    required String titre,
    required String message,
    required Future<void> Function() onConfirm,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16122D),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFEF4444), width: 1.2),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.warning_amber_rounded, color: Color(0xFFEF4444), size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                titre,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
          ],
        ),
        content: Text(message, style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler', style: TextStyle(color: Colors.white54, fontWeight: FontWeight.w600)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await onConfirm();
            },
            child: const Text('Supprimer définitivement', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _confirmerEtEditerPalier(Map<String, dynamic>? palier) {
    final titreCtrl = TextEditingController(text: palier?['titre'] ?? '');
    final minCtrl = TextEditingController(text: palier?['min']?.toString() ?? '0');
    final maxCtrl = TextEditingController(text: palier?['max']?.toString() ?? '5');
    final joursCtrl = TextEditingController(text: palier?['jours']?.toString() ?? '26');
    final regleCtrl = TextEditingController(text: palier?['regle'] ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16122D),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF9333EA)),
        ),
        title: Text(
          palier != null ? 'Modifier le Barème' : 'Ajouter un Barème',
          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titreCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(labelText: 'Libellé', labelStyle: TextStyle(color: Colors.white54)),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: minCtrl,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(labelText: 'Min (ans)', labelStyle: TextStyle(color: Colors.white54)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: maxCtrl,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(labelText: 'Max (ans)', labelStyle: TextStyle(color: Colors.white54)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: joursCtrl,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(labelText: 'Jours Ouvrés / An', labelStyle: TextStyle(color: Colors.white54)),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: regleCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(labelText: 'Note / Règle', labelStyle: TextStyle(color: Colors.white54)),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler', style: TextStyle(color: Colors.white54))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF9333EA)),
            onPressed: () async {
              final int j = int.tryParse(joursCtrl.text) ?? 26;
              final int minVal = int.tryParse(minCtrl.text) ?? 0;
              final int maxVal = int.tryParse(maxCtrl.text) ?? 99;

              Map<String, dynamic> palierModifieOuCree = {};
              setState(() {
                if (palier != null) {
                  palier['titre'] = titreCtrl.text;
                  palier['min'] = minVal;
                  palier['max'] = maxVal;
                  palier['jours'] = j;
                  palier['mensuel'] = '${(j / 12.0).toStringAsFixed(2)} j / mois';
                  palier['regle'] = regleCtrl.text;
                  palierModifieOuCree = palier;
                } else {
                  final int nouveauNum = _paliers.isEmpty ? 1 : (_paliers.map((e) => e['num'] as int).reduce((a, b) => a > b ? a : b) + 1);
                  palierModifieOuCree = {
                    'num': nouveauNum,
                    'titre': titreCtrl.text.isEmpty ? 'Nouveau Palier' : titreCtrl.text,
                    'min': minVal,
                    'max': maxVal,
                    'jours': j,
                    'mensuel': '${(j / 12.0).toStringAsFixed(2)} j / mois',
                    'regle': regleCtrl.text,
                  };
                  _paliers.add(palierModifieOuCree);
                }
              });

              if (palierModifieOuCree.isNotEmpty) {
                await _sauvegarderPalierSupabase(palierModifieOuCree);
              }
              if (mounted) Navigator.pop(ctx);
            },
            child: const Text('Enregistrer', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _confirmerEtEditerType(Map<String, dynamic>? typeConge) {
    final codeCtrl = TextEditingController(text: typeConge?['code'] ?? '');
    final nomCtrl = TextEditingController(text: typeConge?['nom'] ?? '');
    final maxCtrl = TextEditingController(text: typeConge?['max']?.toString() ?? '30 jours max');
    final descCtrl = TextEditingController(text: typeConge?['description'] ?? '');
    bool deductible = typeConge?['deductible'] == true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          backgroundColor: const Color(0xFF16122D),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFA855F7)),
          ),
          title: Text(
            typeConge != null ? 'Modifier Type de Congé' : 'Nouveau Type de Congé',
            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: codeCtrl,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(labelText: 'Code (ex: CP)', labelStyle: TextStyle(color: Colors.white54)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: maxCtrl,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(labelText: 'Plafond (ex: 30 jours max)', labelStyle: TextStyle(color: Colors.white54)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nomCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(labelText: 'Libellé complet', labelStyle: TextStyle(color: Colors.white54)),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(labelText: 'Description / Note', labelStyle: TextStyle(color: Colors.white54)),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Déductible du solde annuel', style: TextStyle(color: Colors.white70, fontSize: 13)),
                  value: deductible,
                  activeColor: const Color(0xFFA855F7),
                  onChanged: (val) => setModalState(() => deductible = val),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler', style: TextStyle(color: Colors.white54))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFA855F7)),
              onPressed: () async {
                final int quota = int.tryParse(maxCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 30;
                Map<String, dynamic> typeModifieOuCree = {};
                setState(() {
                  if (typeConge != null) {
                    typeConge['code'] = codeCtrl.text.toUpperCase().trim();
                    typeConge['nom'] = nomCtrl.text.trim();
                    typeConge['max'] = maxCtrl.text;
                    typeConge['quotaDefaut'] = quota;
                    typeConge['description'] = descCtrl.text;
                    typeConge['deductible'] = deductible;
                    typeModifieOuCree = typeConge;
                  } else {
                    typeModifieOuCree = {
                      'code': codeCtrl.text.toUpperCase().trim(),
                      'nom': nomCtrl.text.trim(),
                      'max': maxCtrl.text,
                      'quotaDefaut': quota,
                      'justificatif': 'Obligatoire',
                      'description': descCtrl.text,
                      'deductible': deductible,
                      'color': const Color(0xFF6366F1),
                    };
                    _typesConges.add(typeModifieOuCree);
                  }
                });

                if (typeModifieOuCree.isNotEmpty) {
                  await _sauvegarderTypeCongeSupabase(typeModifieOuCree);
                }
                if (mounted) Navigator.pop(ctx);
              },
              child: const Text('Enregistrer', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmerEtEditerFerie(Map<String, dynamic>? ferie) {
    final nomCtrl = TextEditingController(text: ferie?['nom'] ?? '');
    String typeSelectionne = ferie?['type']?.toString() ?? 'Date Fixe';
    DateTime dateSelectionnee = ferie?['dateComplete'] ?? DateTime.now();
    bool chomeEtPaye = ferie?['chome'] ?? true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          backgroundColor: const Color(0xFF140E2A),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            ferie != null ? 'Modifier le jour férié' : 'Ajouter un jour férié',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18),
          ),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Nom de la fête', style: TextStyle(color: Colors.white54, fontSize: 12.5)),
                const SizedBox(height: 6),
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF0C071D),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withOpacity(0.12)),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: TextField(
                    controller: nomCtrl,
                    style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                    decoration: const InputDecoration(border: InputBorder.none, hintText: 'Ex: Fête de la Réconciliation', hintStyle: TextStyle(color: Colors.white24)),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: dateSelectionnee,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) setModalState(() => dateSelectionnee = picked);
                        },
                        child: Container(
                          height: 46,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0C071D),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white.withOpacity(0.12)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('${dateSelectionnee.day.toString().padLeft(2, '0')}/${dateSelectionnee.month.toString().padLeft(2, '0')}/${dateSelectionnee.year}', style: const TextStyle(color: Colors.white, fontSize: 13.5)),
                              const Icon(Icons.calendar_today_outlined, size: 16, color: Colors.white38),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 5,
                      child: Container(
                        height: 46,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0C071D),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white.withOpacity(0.12)),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: typeSelectionne,
                            dropdownColor: const Color(0xFF140E2A),
                            isExpanded: true,
                            items: const [
                              DropdownMenuItem(value: 'Date Fixe', child: Text('Date Fixe', style: TextStyle(color: Colors.white))),
                              DropdownMenuItem(value: 'Date Mobile', child: Text('Date Mobile', style: TextStyle(color: Colors.white))),
                            ],
                            onChanged: (val) => setModalState(() => typeSelectionne = val ?? 'Date Fixe'),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler', style: TextStyle(color: Colors.white70))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669)),
              onPressed: () async {
                if (nomCtrl.text.trim().isEmpty) return;
                Map<String, dynamic> ferieModifieOuCree = {};
                setState(() {
                  final moisStr = _moisNomsAbr[dateSelectionnee.month - 1];
                  final jourStr = '${dateSelectionnee.day}';

                  if (ferie != null) {
                    ferie['nom'] = nomCtrl.text.trim();
                    ferie['mois'] = moisStr;
                    ferie['jour'] = jourStr;
                    ferie['dateComplete'] = dateSelectionnee;
                    ferie['type'] = typeSelectionne;
                    ferie['chome'] = chomeEtPaye;
                    ferieModifieOuCree = ferie;
                  } else {
                    ferieModifieOuCree = {
                      'nom': nomCtrl.text.trim(),
                      'mois': moisStr,
                      'jour': jourStr,
                      'dateComplete': dateSelectionnee,
                      'type': typeSelectionne,
                      'chome': chomeEtPaye,
                    };
                    _joursFeries.add(ferieModifieOuCree);
                  }
                });

                if (ferieModifieOuCree.isNotEmpty) {
                  await _sauvegarderFerieSupabase(ferieModifieOuCree);
                }
                if (mounted) Navigator.pop(ctx);
              },
              child: const Text('Enregistrer', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  // ── BUILD PRINCIPAL ──────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Container(
      width: double.infinity,
      color: const Color(0xFF0C081E),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildTopTab(0, Icons.bookmark_border_rounded, 'Paliers d\'Ancienneté (${_paliers.length})'),
                  const SizedBox(width: 10),
                  _buildTopTab(1, Icons.sell_outlined, 'Types de Congés (${_typesConges.length})'),
                  const SizedBox(width: 10),
                  _buildTopTab(2, Icons.calendar_today_outlined, 'Jours Fériés & Chômés (${_joursFeries.length})'),
                  const SizedBox(width: 10),
                  _buildTopTab(3, Icons.auto_awesome, 'Simulateur de Droit d\'Ancienneté'),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // ── LIGNE D'ÉTAT & INDICATEUR DE SYNCHRONISATION (EXACTEMENT ICI) ──
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xFF140E2C),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white.withOpacity(0.08)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.storage_rounded, size: 14, color: Colors.white54),
                      const SizedBox(width: 8),
                      const Text('Connexion Supabase', style: TextStyle(color: Colors.white70, fontSize: 12)),
                      const SizedBox(width: 8),
                      Container(
                        width: 9,
                        height: 9,
                        decoration: const BoxDecoration(color: Color(0xFF22C55E), shape: BoxShape.circle),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),

                // 👉 ⚡ ICI EST INSÉRÉ L'INDICATEUR DE PROGRESSION RÉACTIF :
                ValueListenableBuilder<bool>(
                  valueListenable: CongesCacheService.instance.isSyncing,
                  builder: (context, syncing, _) {
                    if (!syncing && !_isLoading) return const SizedBox.shrink();
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF9333EA).withOpacity(0.18),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFF9333EA).withOpacity(0.5)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: const [
                          SizedBox(
                            width: 13,
                            height: 13,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFFC084FC),
                            ),
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Synchronisation Supabase en cours...',
                            style: TextStyle(color: Color(0xFFC084FC), fontSize: 11.5, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),

            const SizedBox(height: 20),

            if (_activeSubTab == 0) _buildSectionPaliers(),
            if (_activeSubTab == 1) _buildSectionTypesConges(),
            if (_activeSubTab == 2) _buildSectionJoursFeries(),
            if (_activeSubTab == 3) _buildSectionSimulateur(),
          ],
        ),
      ),
    );
  }

  Widget _buildTopTab(int index, IconData icon, String label) {
    final isSelected = _activeSubTab == index;
    return InkWell(
      onTap: () => setState(() => _activeSubTab = index),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF2A1552) : const Color(0xFF140E2C),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? const Color(0xFFA855F7) : Colors.white.withOpacity(0.08),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: isSelected ? const Color(0xFFC084FC) : Colors.white54),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.white70,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── 1. SECTION PALIERS D'ANCIENNETÉ ──────────────────────────────────────────
  Widget _buildSectionPaliers() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text('Barèmes des droits selon l\'ancienneté', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                  SizedBox(height: 4),
                  Text('La règle de calcul utilise la date d\'embauche de l\'agent pour déterminer automatiquement le quota annuel de jours ouvrés.', style: TextStyle(color: Colors.white54, fontSize: 12)),
                ],
              ),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFA855F7),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                elevation: 0,
              ),
              icon: const Icon(Icons.add, size: 16, color: Colors.white),
              label: const Text('Ajouter un palier', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
              onPressed: () => _confirmerEtEditerPalier(null),
            ),
          ],
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            int colonnes = 1;
            if (width > 1600) colonnes = 5;
            else if (width > 1250) colonnes = 4;
            else if (width > 850) colonnes = 3;
            else if (width > 550) colonnes = 2;

            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _paliers.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: colonnes,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                mainAxisExtent: 152,
              ),
              itemBuilder: (context, idx) {
                final p = _paliers[idx];
                return _buildBaremeCard(
                  index: p['num'] ?? (idx + 1),
                  titre: p['titre'] ?? '',
                  trancheAnnees: '${p['min']} à ${p['max'] >= 99 ? '15+' : p['max']} ans',
                  joursOuvresParAn: p['jours'] ?? 24,
                  acquisitionMois: p['mensuel'] ?? '',
                  noteRegle: p['regle'] ?? '',
                  onEdit: () => _confirmerEtEditerPalier(p),
                  onDelete: () => _demanderConfirmationSuppression(
                    titre: 'Supprimer ce barème ?',
                    message: 'Voulez-vous supprimer définitivement le barème "${p['titre']}" de Supabase ?',
                    onConfirm: () async {
                      final int numASupprimer = p['num'] as int;
                      setState(() => _paliers.removeAt(idx));
                      await _supprimerPalierSupabase(numASupprimer);
                    },
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildBaremeCard({
    required int index,
    required String titre,
    required String trancheAnnees,
    required int joursOuvresParAn,
    required String acquisitionMois,
    required String noteRegle,
    required VoidCallback onEdit,
    required VoidCallback onDelete,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF140E2C),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: const Color(0xFF2A1552),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFFA855F7).withOpacity(0.5)),
                ),
                alignment: Alignment.center,
                child: Text('$index', style: const TextStyle(color: Color(0xFFD8B4FE), fontWeight: FontWeight.bold, fontSize: 11.5)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  titre,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12.5),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 15, color: Colors.white38),
                onPressed: onEdit,
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 15, color: Colors.white38),
                onPressed: onDelete,
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Divider(color: Colors.white.withOpacity(0.06), height: 1),
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('TRANCHE ANCIENNETÉ', style: TextStyle(color: Colors.white38, fontSize: 8.5, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text(trancheAnnees, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12), overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('JOURS OUVRÉS / AN', style: TextStyle(color: Colors.white38, fontSize: 8.5, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text('$joursOuvresParAn jours', style: const TextStyle(color: Color(0xFFFBBF24), fontWeight: FontWeight.w900, fontSize: 14), overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('ACQUISITION / MOIS', style: TextStyle(color: Colors.white38, fontSize: 8.5, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text(acquisitionMois, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 11.5), overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('RÈGLE / NOTE', style: TextStyle(color: Colors.white38, fontSize: 8.5, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text(noteRegle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white54, fontStyle: FontStyle.italic, fontSize: 10.5)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── 2. SECTION TYPES DE CONGÉS ──────────────────────────────────────────────
  Widget _buildSectionTypesConges() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text('Catégories et natures de congés', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                  SizedBox(height: 4),
                  Text('Définissez les types d\'absences, leur déductibilité du solde légal et les plafonds applicables.', style: TextStyle(color: Colors.white54, fontSize: 12)),
                ],
              ),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFA855F7),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                elevation: 0,
              ),
              icon: const Icon(Icons.add, size: 16, color: Colors.white),
              label: const Text('Nouveau type', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
              onPressed: () => _confirmerEtEditerType(null),
            ),
          ],
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            int colonnes = 1;
            if (width > 1600) colonnes = 4;
            else if (width > 1150) colonnes = 3;
            else if (width > 650) colonnes = 2;

            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _typesConges.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: colonnes,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                mainAxisExtent: 165,
              ),
              itemBuilder: (context, idx) {
                final t = _typesConges[idx];
                final bool ded = t['deductible'] == true;
                final Color badgeColor = t['color'] ?? const Color(0xFF0284C7);

                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF140E2C),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white.withOpacity(0.08)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: badgeColor.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: badgeColor.withOpacity(0.5)),
                            ),
                            child: Text(t['code'] ?? '', style: TextStyle(color: badgeColor, fontWeight: FontWeight.w900, fontSize: 11)),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(t['nom'] ?? '', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis),
                          ),
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, size: 15, color: Colors.white38),
                            onPressed: () => _confirmerEtEditerType(t),
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 15, color: Colors.white38),
                            onPressed: () => _demanderConfirmationSuppression(
                              titre: 'Supprimer ce type ?',
                              message: 'Voulez-vous supprimer définitivement "${t['nom']}" (${t['code']}) de Supabase ?',
                              onConfirm: () async {
                                setState(() => _typesConges.removeAt(idx));
                                await _supprimerTypeCongeSupabase(t);
                              },
                            ),
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Divider(color: Colors.white.withOpacity(0.06), height: 1),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Déduction du solde :', style: TextStyle(color: Colors.white54, fontSize: 11.5)),
                          Text(ded ? '✓ Oui (Décompté)' : 'Non (Exceptionnel)', style: TextStyle(color: ded ? const Color(0xFF4ADE80) : const Color(0xFFFBBF24), fontWeight: FontWeight.bold, fontSize: 11.5)),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Plafond max :', style: TextStyle(color: Colors.white54, fontSize: 11.5)),
                          Text(t['max']?.toString() ?? 'Non plafonné', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11.5)),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Justificatif requis :', style: TextStyle(color: Colors.white54, fontSize: 11.5)),
                          Text(t['justificatif'] ?? (ded ? 'Facultatif' : 'Obligatoire'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 11.5)),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Divider(color: Colors.white.withOpacity(0.06), height: 1),
                      ),
                      Text(t['description'] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white54, fontStyle: FontStyle.italic, fontSize: 10.5)),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }

  // ── 3. SECTION JOURS FÉRIÉS & CHÔMÉS ─────────────────────────────────────────
  Widget _buildSectionJoursFeries() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text('Jours Fériés et Chômés', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                  SizedBox(height: 4),
                  Text('Ces dates sont automatiquement exclues du décompte des congés.', style: TextStyle(color: Colors.white54, fontSize: 12)),
                ],
              ),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFA855F7),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                elevation: 0,
              ),
              icon: const Icon(Icons.add, size: 16, color: Colors.white),
              label: const Text('Ajouter un jour férié', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
              onPressed: () => _confirmerEtEditerFerie(null),
            ),
          ],
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            int colonnes = 1;
            if (width > 1600) colonnes = 5;
            else if (width > 1200) colonnes = 4;
            else if (width > 800) colonnes = 3;
            else if (width > 500) colonnes = 2;

            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _joursFeries.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: colonnes,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                mainAxisExtent: 76,
              ),
              itemBuilder: (context, idx) {
                final f = _joursFeries[idx];
                final String typeLabel = f['type'] ?? 'Date Fixe';

                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF140E2C),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white.withOpacity(0.08)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0B2530),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF0D9488).withOpacity(0.5), width: 1.2),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(f['mois'] ?? '', style: const TextStyle(color: Color(0xFF2DD4BF), fontSize: 9.5, fontWeight: FontWeight.w900)),
                            Text(f['jour']?.toString() ?? '', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900, height: 1.1)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(f['nom'] ?? '', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 3),
                            Text('Chômé et payé • $typeLabel', style: const TextStyle(color: Colors.white54, fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 16, color: Colors.white38),
                        onPressed: () => _confirmerEtEditerFerie(f),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 16, color: Colors.white38),
                        onPressed: () => _demanderConfirmationSuppression(
                          titre: 'Supprimer ce jour férié ?',
                          message: 'Retirer définitivement "${f['nom']}" (${f['jour']} ${f['mois']}) de Supabase ?',
                          onConfirm: () async {
                            setState(() => _joursFeries.removeAt(idx));
                            await _supprimerFerieSupabase(f);
                          },
                        ),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }

  // ── 4. SECTION SIMULATEUR ENRICHI AVEC TOUS LES DÉTAILS ──────────────────────
  Widget _buildSectionSimulateur() {
    final now = DateTime.now();
    int diffMonths = (now.year - _dateSimulateurEmbauche.year) * 12 + (now.month - _dateSimulateurEmbauche.month);
    if (now.day < _dateSimulateurEmbauche.day) diffMonths--;
    if (diffMonths < 0) diffMonths = 0;

    final years = diffMonths ~/ 12;
    final months = diffMonths % 12;

    String ancienneteTexte = '$years an${years > 1 ? 's' : ''}';
    if (months > 0) ancienneteTexte += ' et $months mois';
    if (years == 0 && months == 0) ancienneteTexte = 'Moins d\'un mois';

    Map<String, dynamic> palierRetenu = _paliers.first;
    for (var p in _paliers) {
      if (years >= p['min'] && (years < p['max'] || p['max'] >= 99)) {
        palierRetenu = p;
        break;
      }
    }

    final joursAcquis = palierRetenu['jours'] as int;

    // Calcul complet avec le moteur de calcul (dates retour, reprise, fériés sautés)
    final feries = CongesCacheService.instance.joursFeries;
    final simulationResult = CongesCalculService.calculerDepuisDuree(
      dateDepart: _dateSimulateurDepart,
      nbJoursOuvres: _joursSimulateur,
      feries: feries,
    );

    String fmt(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFF140E2C),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.auto_awesome, color: Color(0xFFFBBF24), size: 20),
              SizedBox(width: 10),
              Text(
                'Simulateur & Test des Barèmes en Direct (Complet)',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Ligne des paramètres du simulateur
          Row(
            children: [
              // Date d'embauche simulée
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('1. Date d\'embauche de l\'agent :', style: TextStyle(color: Colors.white54, fontSize: 11.5)),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _dateSimulateurEmbauche,
                          firstDate: DateTime(1980),
                          lastDate: DateTime.now(),
                        );
                        if (picked != null) setState(() => _dateSimulateurEmbauche = picked);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(color: const Color(0xFF0C081E), borderRadius: BorderRadius.circular(12)),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(fmt(_dateSimulateurEmbauche), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5)),
                            const Icon(Icons.badge_outlined, size: 16, color: Colors.white54),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),

              // Date de départ simulée
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('2. Date de départ en congé :', style: TextStyle(color: Colors.white54, fontSize: 11.5)),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _dateSimulateurDepart,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2035),
                        );
                        if (picked != null) setState(() => _dateSimulateurDepart = picked);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(color: const Color(0xFF0C081E), borderRadius: BorderRadius.circular(12)),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(fmt(_dateSimulateurDepart), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13.5)),
                            const Icon(Icons.flight_takeoff_outlined, size: 16, color: Colors.white54),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),

              // Durée simulée
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('3. Jours ouvrés à poser :', style: TextStyle(color: Colors.white54, fontSize: 11.5)),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      decoration: BoxDecoration(color: const Color(0xFF0C081E), borderRadius: BorderRadius.circular(12)),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int>(
                          value: _joursSimulateur,
                          dropdownColor: const Color(0xFF140E2A),
                          isExpanded: true,
                          items: List.generate(33, (i) => i + 1).map((j) {
                            return DropdownMenuItem<int>(
                              value: j,
                              child: Text('$j jours ouvrés', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                            );
                          }).toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _joursSimulateur = v);
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // ── RÉSULTATS DÉTAILLÉS EN DIRECT ──
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF0C081E),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF9333EA).withOpacity(0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('ANCIENNETÉ CALCULÉE', style: TextStyle(color: Colors.white38, fontSize: 9.5, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 3),
                          Text(ancienneteTexte, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('PALIER ATTRIBUÉ', style: TextStyle(color: Colors.white38, fontSize: 9.5, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 3),
                          Text('${palierRetenu['titre']}', style: const TextStyle(color: Color(0xFF38BDF8), fontWeight: FontWeight.bold, fontSize: 13.5)),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('DROIT ANNUEL', style: TextStyle(color: Colors.white38, fontSize: 9.5, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 3),
                          Text('$joursAcquis jours / an', style: const TextStyle(color: Color(0xFFFBBF24), fontWeight: FontWeight.w900, fontSize: 15)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Divider(color: Colors.white.withOpacity(0.08), height: 1),
                const SizedBox(height: 12),

                // Calendrier déduit
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('DATE DE DÉPART', style: TextStyle(color: Colors.white38, fontSize: 9.5, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 3),
                          Text(fmt(simulationResult.dateDepart), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('DATE DE RETOUR (FIN CONGÉ)', style: TextStyle(color: Colors.white38, fontSize: 9.5, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 3),
                          Text(fmt(simulationResult.dateRetour), style: const TextStyle(color: Color(0xFFC084FC), fontWeight: FontWeight.bold, fontSize: 13)),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('REPRISE EFFECTIVE DE SERVICE', style: TextStyle(color: Colors.white38, fontSize: 9.5, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 3),
                          Text(fmt(simulationResult.dateReprise), style: const TextStyle(color: Color(0xFF22C55E), fontWeight: FontWeight.bold, fontSize: 13.5)),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),
                // Détails des jours fériés / dimanches sautés
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF140E2C),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, size: 14, color: Color(0xFFFBBF24)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          simulationResult.feriesSautes.isNotEmpty
                              ? 'Jours fériés sautés non décomptés : ${simulationResult.feriesSautes.map((f) => fmt(f)).join(', ')} • ${simulationResult.dimanchesSautes} dimanche(s) exclu(s).'
                              : 'Aucun jour férié dans la période • ${simulationResult.dimanchesSautes} dimanche(s) exclu(s).',
                          style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}