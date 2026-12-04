// lib/services/conges_cache_service.dart
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../auth_manager.dart';

class CongesCacheService extends ChangeNotifier {
  CongesCacheService._();
  static final CongesCacheService instance = CongesCacheService._();

  List<Map<String, dynamic>> baremes = [];
  List<Map<String, dynamic>> typesConges = [];
  List<DateTime> joursFeries = [];
  Map<String, int> soldesPris = {};
  bool isLoaded = false;

  // ⚡ Indicateur de synchronisation réactif (pour afficher le symbole de progression)
  final ValueNotifier<bool> isSyncing = ValueNotifier<bool>(false);

  // ⚡ Compteur réactif partagé pour le badge en attente
  final ValueNotifier<int> enAttenteDexCount = ValueNotifier<int>(0);

  Future<void> chargerTout() async {
    // ⚡ Attend que le build Flutter en cours soit terminé pour éviter l'exception
    await Future.delayed(Duration.zero);

    isSyncing.value = true;
    try {
      // 1. TYPES DE CONGÉS
      try {
        List raw = [];
        try { raw = await Supabase.instance.client.from('types_conges').select(); } catch (_) {
          raw = await Supabase.instance.client.from('conge_types').select();
        }
        if (raw.isNotEmpty) {
          typesConges = raw.map((t) {
            final map = Map<String, dynamic>.from(t as Map);
            final String nom = (map['nom'] ?? map['libelle'] ?? '').toString();
            String code = (map['code'] ?? map['type_code'] ?? '').toString();
            if (code.isEmpty) {
              final n = nom.toLowerCase();
              if (n.contains('annuel') || n.contains('payé')) code = 'CP';
              else if (n.contains('convenance')) code = 'CONV_PERS';
              else if (n.contains('maladie')) code = 'MAL';
              else if (n.contains('familial')) code = 'EVT_FAM';
              else if (n.contains('maternité') || n.contains('paternité')) code = 'MAT_PAT';
              else if (n.contains('sans solde')) code = 'CSS';
              else if (n.contains('naissance')) code = 'NAI';
              else code = nom.length >= 3 ? nom.substring(0, 3).toUpperCase() : 'CONG';
            }
            final bool ded = map['deduit_solde_annuel'] ?? map['deductible'] ?? map['deduit_du_solde'] ?? false;
            final int quota = int.tryParse((map['quota_defaut'] ?? map['quota'] ?? map['max_jours'])?.toString() ?? '') ?? (ded ? 24 : 30);
            return {
              'id': map['id']?.toString(),
              'code': code,
              'nom': nom.isEmpty ? code : nom,
              'deductible': ded,
              'max': (map['max_jours'] ?? map['max'] ?? (ded ? 'Non plafonné' : '$quota jours max')).toString(),
              'quota': quota,
              'justificatif': (map['justificatif'] ?? (ded ? 'Facultatif' : 'Obligatoire')).toString(),
              'description': (map['description'] ?? '').toString(),
            };
          }).toList();
        }
      } catch (e) {
        debugPrint('Erreur types: $e');
      }

      // 2. BARÈMES
      try {
        List raw = [];
        try { raw = await Supabase.instance.client.from('baremes_anciennete').select(); } catch (_) {
          raw = await Supabase.instance.client.from('conge_baremes').select();
        }
        if (raw.isNotEmpty) {
          baremes = raw.map((b) {
            final map = Map<String, dynamic>.from(b as Map);
            final int numVal = int.tryParse((map['num'] ?? map['id'] ?? '1').toString()) ?? 1;
            final int minVal = int.tryParse((map['min_annees'] ?? map['min'] ?? map['annees_min'] ?? '0').toString()) ?? 0;
            final int maxVal = int.tryParse((map['max_annees'] ?? map['max'] ?? map['annees_max'] ?? '99').toString()) ?? 99;
            final int j = int.tryParse((map['jours_ouvres'] ?? map['jours'] ?? map['jours_alloues'] ?? map['nb_jours'] ?? '24').toString()) ?? 24;
            return {
              'id': map['id']?.toString(),
              'num': numVal,
              'titre': (map['titre'] ?? map['libelle'] ?? map['palier'] ?? 'Palier $numVal').toString(),
              'min': minVal,
              'max': maxVal,
              'jours': j,
              'mensuel': map['mensuel']?.toString() ?? '${(j / 12.0).toStringAsFixed(2)} j / mois',
              'regle': (map['regle'] ?? map['description'] ?? '').toString(),
            };
          }).toList();
          baremes.sort((a, b) => (a['min'] as int).compareTo(b['min'] as int));
        }
      } catch (e) {
        debugPrint('Erreur barèmes: $e');
      }

      // 3. JOURS FÉRIÉS
      try {
        List raw = [];
        try { raw = await Supabase.instance.client.from('jours_feries').select(); } catch (_) {
          raw = await Supabase.instance.client.from('conge_feries').select();
        }
        joursFeries = raw.map((f) {
          if (f['date'] != null) {
            final dt = DateTime.tryParse(f['date'].toString());
            if (dt != null) return DateTime(dt.year, dt.month, dt.day);
          }
          return null;
        }).whereType<DateTime>().toList();
      } catch (e) {
        debugPrint('Erreur fériés: $e');
      }

      // 4. SOLDES & ATTENTE
      await actualiserEnAttenteCount();
    } finally {
      isLoaded = true;
      isSyncing.value = false;
      notifyListeners();
    }
  }

  // ⚡ AJOUT RAPIDE OPTIMISTE POUR LES FÉRIÉS
  Future<void> ajouterFerieOptimiste(DateTime date, String libelle) async {
    final d = DateTime(date.year, date.month, date.day);
    if (!joursFeries.contains(d)) {
      joursFeries.add(d);
      joursFeries.sort();
      notifyListeners();
    }
    isSyncing.value = true;
    try {
      await Supabase.instance.client.from('jours_feries').insert({
        'date': '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
        'libelle': libelle,
      });
    } catch (_) {
      try {
        await Supabase.instance.client.from('conge_feries').insert({
          'date': '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
          'libelle': libelle,
        });
      } catch (e) {
        debugPrint('Erreur insert férié: $e');
      }
    } finally {
      isSyncing.value = false;
    }
  }

  // ⚡ SUPPRESSION RAPIDE OPTIMISTE POUR LES FÉRIÉS
  Future<void> supprimerFerieOptimiste(DateTime date) async {
    final d = DateTime(date.year, date.month, date.day);
    joursFeries.removeWhere((f) => f.year == d.year && f.month == d.month && f.day == d.day);
    notifyListeners();

    isSyncing.value = true;
    final strDate = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    try {
      await Supabase.instance.client.from('jours_feries').delete().eq('date', strDate);
    } catch (_) {
      try {
        await Supabase.instance.client.from('conge_feries').delete().eq('date', strDate);
      } catch (e) {
        debugPrint('Erreur suppression férié: $e');
      }
    } finally {
      isSyncing.value = false;
    }
  }

  // ⚡ SAUVEGARDE / MODIFICATION RAPIDE DE PALIER (BARÈME)
  Future<void> sauvegarderBaremeOptimiste(Map<String, dynamic> b) async {
    final idx = baremes.indexWhere((item) => item['id'] == b['id'] || item['num'] == b['num']);
    if (idx != -1) {
      baremes[idx] = Map<String, dynamic>.from(b);
    } else {
      baremes.add(Map<String, dynamic>.from(b));
    }
    baremes.sort((a, b) => (a['min'] as int).compareTo(b['min'] as int));
    notifyListeners();

    isSyncing.value = true;
    try {
      await Supabase.instance.client.from('baremes_anciennete').upsert(b);
    } catch (_) {
      try {
        await Supabase.instance.client.from('conge_baremes').upsert(b);
      } catch (e) {
        debugPrint('Erreur upsert barème: $e');
      }
    } finally {
      isSyncing.value = false;
    }
  }

  // ⚡ SUPPRESSION RAPIDE DE PALIER
  Future<void> supprimerBaremeOptimiste(dynamic id) async {
    baremes.removeWhere((b) => b['id'] == id);
    notifyListeners();

    isSyncing.value = true;
    try {
      await Supabase.instance.client.from('baremes_anciennete').delete().eq('id', id);
    } catch (_) {
      try {
        await Supabase.instance.client.from('conge_baremes').delete().eq('id', id);
      } catch (e) {
        debugPrint('Erreur suppression barème: $e');
      }
    } finally {
      isSyncing.value = false;
    }
  }

  // ⚡ ACTUALISATION COMPTEUR ATTENTE
  Future<int> actualiserEnAttenteCount([int? countDirect]) async {
    if (countDirect != null && countDirect > 0) {
      enAttenteDexCount.value = countDirect;
      notifyListeners();
      return countDirect;
    }

    try {
      final role = AuthManager.currentUserRole.toLowerCase().trim();
      final city = AuthManager.currentUserCity.toUpperCase().trim();
      final servicesUser = AuthManager.currentUserServices.map((s) => s.toLowerCase().trim()).toList();
      final bool isAdmin = role == 'admin';
      final bool isDex = role == 'dex';

      List rawDemandes = [];
      try {
        rawDemandes = await Supabase.instance.client.from('demandes_conges').select('id, statut, service, ville, agent_id');
      } catch (_) {
        try {
          rawDemandes = await Supabase.instance.client.from('conge_demandes').select('id, statut, service, ville, agent_id');
        } catch (_) {}
      }

      int count = 0;
      for (final raw in rawDemandes) {
        final rawMap = Map<String, dynamic>.from(raw as Map);
        final statut = (rawMap['statut'] ?? '').toString().toLowerCase();
        if (!statut.contains('attente')) continue;

        final serviceDemand = (rawMap['service'] ?? '').toString().toLowerCase().trim();
        final villeDemand = (rawMap['ville'] ?? '').toString().toUpperCase().trim();

        if (!isAdmin) {
          if (city != 'ALL' && city.isNotEmpty && villeDemand.isNotEmpty && villeDemand != city) continue;
          if (!isDex && servicesUser.isNotEmpty && serviceDemand.isNotEmpty) {
            if (!servicesUser.any((s) => serviceDemand.contains(s) || s.contains(serviceDemand))) continue;
          }
        }
        count++;
      }

      enAttenteDexCount.value = count;
      notifyListeners();
      return count;
    } catch (e) {
      debugPrint('Erreur calcul attente: $e');
      return enAttenteDexCount.value;
    }
  }

  Map<String, dynamic> getDroitsPourAgent(DateTime? dateEmbauche) {
    if (dateEmbauche == null) {
      return {
        'hasDate': false,
        'annees': 0,
        'joursDroit': 26,
        'baremeTitre': 'Base conventionnelle (26 j)',
        'dateFormatee': 'Non renseignée',
      };
    }

    final now = DateTime.now();
    int years = now.year - dateEmbauche.year;
    int months = now.month - dateEmbauche.month;
    int days = now.day - dateEmbauche.day;

    if (days < 0) {
      months--;
      final previousMonth = DateTime(now.year, now.month, 0);
      days += previousMonth.day;
    }
    if (months < 0) {
      years--;
      months += 12;
    }
    if (years < 0) {
      years = 0;
      months = 0;
    }

    int joursDroit = 26;
    String baremeTitre = 'Ancienneté $years an(s)';

    if (baremes.isNotEmpty) {
      for (final b in baremes) {
        final int minA = b['min'] as int;
        final int maxA = b['max'] as int;
        final int j = b['jours'] as int;
        if (years >= minA && (years < maxA || maxA >= 99)) {
          joursDroit = j;
          baremeTitre = (b['titre'] ?? 'Palier $minA à $maxA ans').toString();
          break;
        }
      }
    }

    final dateFormatee = '${dateEmbauche.day.toString().padLeft(2, '0')}/${dateEmbauche.month.toString().padLeft(2, '0')}/${dateEmbauche.year}';
    return {
      'hasDate': true,
      'annees': years,
      'joursDroit': joursDroit,
      'baremeTitre': baremeTitre,
      'dateFormatee': dateFormatee,
    };
  }
}