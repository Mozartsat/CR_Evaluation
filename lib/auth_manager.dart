import 'package:supabase_flutter/supabase_flutter.dart';

class AuthManager {
  static String? currentUserID;
  static String currentUserCity = 'PNR';
  static Set<String> currentUserServices = {};
  static String currentUserRole = 'rep';
  static Set<String> currentUserModules = {
    'cr_evaluation',
    'flight_report',
    'conges',
    'deblocage',
    'retards',
    'dashboard',
  };

  /// Marqueur indiquant que les modules du compte ont été enregistrés
  /// avec la nouvelle liste incluant cr_evaluation et flight_report.
  static const String modulesV2Marker = '__m2';

  static const List<Map<String, String>> availableModules = [
    {
      'code': 'cr_evaluation',
      'label': 'CR Evaluation',
      'desc': 'Accès au module Évaluation du personnel',
    },
    {
      'code': 'flight_report',
      'label': 'Flight Report',
      'desc': 'Accès au module Touchée & Rapport de vol',
    },
    {
      'code': 'conges',
      'label': 'Gestion des congés',
      'desc': 'Paramètres, Saisie et Suivi des congés',
    },
    {
      'code': 'deblocage',
      'label': 'Déblocage évaluations',
      'desc': 'Déblocage des fiches bloquées > 48h',
    },
    {
      'code': 'retards',
      'label': 'Relevé des retards',
      'desc': "Suivi des retards à l'embauche",
    },
    {
      'code': 'dashboard',
      'label': 'Tableau de bord / Scores',
      'desc': 'Classements et nominés',
    },
  ];

  static bool get isRep => currentUserRole == 'rep';

  static bool get canUnlockEvaluations =>
      currentUserRole == 'rep' || currentUserRole == 'admin';

  static SupabaseClient get _db => Supabase.instance.client;
  static const String _tableComptes = 'comptes';

  // Fallback local si la table Supabase n'est pas encore peuplée ou hors-ligne
  static final Map<String, Map<String, dynamic>> _users = {
    'admin': {
      'password': '1234',
      'city': 'ALL',
      'services': ['Passage', 'Ops', 'Piste', 'Fret', 'Garage'],
      'role': 'admin',
    },
    'DEXpnr': {
      'password': '1234',
      'city': 'PNR',
      'services': ['Passage', 'Ops', 'Piste', 'Fret', 'Garage'],
      'role': 'dex',
    },
    'DEXbzv': {
      'password': '1234',
      'city': 'BZV',
      'services': ['Passage', 'Ops', 'Piste', 'Fret', 'Garage'],
      'role': 'dex',
    },
    'repkppnr': {
      'password': '1234',
      'city': 'PNR',
      'services': ['Passage'],
      'role': 'rep',
    },
    'repopspnr': {
      'password': '1234',
      'city': 'PNR',
      'services': ['Ops', 'Piste'],
      'role': 'rep',
    },
    'repfretpnr': {
      'password': '1234',
      'city': 'PNR',
      'services': ['Fret'],
      'role': 'rep',
    },
    'repgrgpnr': {
      'password': '1234',
      'city': 'PNR',
      'services': ['Garage'],
      'role': 'rep',
    },
    'repkpbzv': {
      'password': '1234',
      'city': 'BZV',
      'services': ['Passage'],
      'role': 'rep',
    },
    'repopsbzv': {
      'password': '1234',
      'city': 'BZV',
      'services': ['Ops', 'Piste'],
      'role': 'rep',
    },
    'repfretbzv': {
      'password': '1234',
      'city': 'BZV',
      'services': ['Fret'],
      'role': 'rep',
    },
    'repgrgbzv': {
      'password': '1234',
      'city': 'BZV',
      'services': ['Garage'],
      'role': 'rep',
    },
    'supkppnr': {
      'password': '1234',
      'city': 'PNR',
      'services': ['Passage'],
      'role': 'sup',
    },
    'supkpbzv': {
      'password': '1234',
      'city': 'BZV',
      'services': ['Passage'],
      'role': 'sup',
    },
    'supopspnr': {
      'password': '1234',
      'city': 'PNR',
      'services': ['Ops'],
      'role': 'sup',
    },
    'supopsbzv': {
      'password': '1234',
      'city': 'BZV',
      'services': ['Ops'],
      'role': 'sup',
    },
    'supfretpnr': {
      'password': '1234',
      'city': 'PNR',
      'services': ['Fret'],
      'role': 'sup',
    },
    'supfretbzv': {
      'password': '1234',
      'city': 'BZV',
      'services': ['Fret'],
      'role': 'sup',
    },
    'supgrgpnr': {
      'password': '1234',
      'city': 'PNR',
      'services': ['Garage'],
      'role': 'sup',
    },
    'supgrgbzv': {
      'password': '1234',
      'city': 'BZV',
      'services': ['Garage'],
      'role': 'sup',
    },
    'suppistepnr': {
      'password': '1234',
      'city': 'PNR',
      'services': ['Piste'],
      'role': 'sup',
    },
    'suppistebzv': {
      'password': '1234',
      'city': 'BZV',
      'services': ['Piste'],
      'role': 'sup',
    },
  };

  /// Détermine le profil Flight Report intrinsèque selon identifiant/rôle/services
  static String _intrinsicFlightReportProfile({
    required String identifiant,
    required String role,
    required Set<String> services,
  }) {
    final id = identifiant.toLowerCase();
    final r = role.toLowerCase();
    if (r == 'admin' || r == 'dex' || id.startsWith('dex')) {
      return 'rep_dex';
    }
    if (id.startsWith('repkp') || id.startsWith('repops')) {
      return 'rep_dex';
    }
    if (r == 'rep' &&
        (services.contains('Passage') ||
            services.contains('Ops') ||
            services.contains('Piste'))) {
      return 'rep_dex';
    }
    if (id.startsWith('supkp') ||
        (r == 'sup' && services.contains('Passage'))) {
      return 'supkp';
    }
    if (id.startsWith('supops') || (r == 'sup' && services.contains('Ops'))) {
      return 'supops';
    }
    if (id.startsWith('suppiste') ||
        (r == 'sup' && services.contains('Piste'))) {
      return 'suppiste';
    }
    return 'none';
  }

  /// Calcule les modules effectifs d'une ligne `comptes` (avec rétrocompatibilité
  /// pour les comptes créés avant l'ajout de `cr_evaluation` et `flight_report`).
  static Set<String> effectiveModulesForAccount(Map<String, dynamic> row) {
    final raw = row['modules_autorises'];
    final identifiant = (row['identifiant'] ?? '').toString();
    final role = (row['role'] ?? 'sup').toString();
    final services = Set<String>.from((row['services'] as List?) ?? const []);

    if (raw == null) {
      final defaults = <String>{
        'cr_evaluation',
        'conges',
        'deblocage',
        'retards',
        'dashboard',
      };
      if (_intrinsicFlightReportProfile(
            identifiant: identifiant,
            role: role,
            services: services,
          ) !=
          'none') {
        defaults.add('flight_report');
      }
      return defaults;
    }

    final parsed = (raw as List).map((e) => e.toString()).toSet();
    if (parsed.contains(modulesV2Marker)) {
      return parsed.where((e) => e != modulesV2Marker).toSet();
    }

    // Compte existant non encore ré-enregistré avec la liste v2 :
    // on préserve exactement ses cases cochées/décochées (y compris [] !)
    // et on déduit cr_evaluation + flight_report si non déjà spécifiés.
    final resolved = Set<String>.from(parsed);
    resolved.add('cr_evaluation');
    if (_intrinsicFlightReportProfile(
          identifiant: identifiant,
          role: role,
          services: services,
        ) !=
        'none') {
      resolved.add('flight_report');
    }
    return resolved;
  }

  /// Connexion (Supabase en priorité, sinon fallback local)
  static Future<bool> login(String id, String pw) async {
    final cleanId = id.trim();
    try {
      final rows = await _db
          .from(_tableComptes)
          .select()
          .ilike('identifiant', cleanId)
          .limit(1);

      if (rows.isNotEmpty) {
        final row = rows.first;
        final storedPw =
            (row['mot_de_passe'] ?? row['password'] ?? '').toString();
        final actif = row['actif'] != false;
        final bloque = row['bloque'] == true;

        if (storedPw == pw && actif && !bloque) {
          currentUserID = (row['identifiant'] ?? cleanId).toString();
          currentUserCity = (row['ville'] ?? 'PNR').toString();
          currentUserServices =
              Set<String>.from((row['services'] as List?) ?? const []);
          currentUserRole = (row['role'] ?? 'sup').toString();
          currentUserModules = effectiveModulesForAccount(row);

          try {
            await _db
                .from(_tableComptes)
                .update({'dernier_login': DateTime.now().toIso8601String()})
                .eq('id', row['id']);
          } catch (_) {}
          return true;
        }
        return false;
      }
    } catch (_) {
      // Fallback local si table inaccessible
    }

    final matchedEntry = _users.entries.cast<MapEntry<String, Map<String, dynamic>>?>().firstWhere(
          (e) => e!.key.toLowerCase() == cleanId.toLowerCase(),
          orElse: () => null,
        );
    if (matchedEntry != null && matchedEntry.value['password'] == pw) {
      final user = matchedEntry.value;
      currentUserID = matchedEntry.key;
      currentUserCity = user['city'] as String;
      currentUserServices = Set<String>.from(user['services'] as List<dynamic>);
      currentUserRole = user['role'] as String;
      currentUserModules = {
        'cr_evaluation',
        if (_intrinsicFlightReportProfile(
              identifiant: currentUserID!,
              role: currentUserRole,
              services: currentUserServices,
            ) !=
            'none')
          'flight_report',
        'conges',
        'deblocage',
        'retards',
        'dashboard',
      };
      return true;
    }
    return false;
  }

  /// Recharge les droits/modules du compte connecté depuis Supabase
  /// pour refléter immédiatement les modifications faites par l'admin.
  static Future<void> refreshCurrentUser() async {
    final id = currentUserID;
    if (id == null || id.isEmpty) return;
    try {
      final rows = await _db
          .from(_tableComptes)
          .select()
          .ilike('identifiant', id)
          .limit(1);
      if (rows.isNotEmpty) {
        final row = rows.first;
        currentUserCity = (row['ville'] ?? currentUserCity).toString();
        currentUserServices =
            Set<String>.from((row['services'] as List?) ?? const []);
        currentUserRole = (row['role'] ?? currentUserRole).toString();
        currentUserModules = effectiveModulesForAccount(row);
      }
    } catch (_) {}
  }

  static bool canAccessModule(String code) {
    if (currentUserRole == 'admin') return true;
    return currentUserModules.contains(code);
  }

  static bool canSeeCity(String city) {
    if (currentUserID == null) return false;
    if (currentUserCity == 'ALL') return true;
    return currentUserCity == city;
  }

  static bool hasAccess(String label) {
    if (currentUserID == null) return false;
    if (currentUserID == 'admin' || currentUserRole == 'admin') return true;

    final parts = label.split(' : ');
    if (parts.length < 2) return false;
    final segments = parts.last.split(' - ');
    if (segments.length < 2) return false;
    final city = segments.first;
    final service = segments.last;
    return currentUserCity == city && currentUserServices.contains(service);
  }

  static void logout() {
    currentUserID = null;
    currentUserCity = 'PNR';
    currentUserServices = {};
    currentUserRole = 'rep';
    currentUserModules = {
      'cr_evaluation',
      'flight_report',
      'conges',
      'deblocage',
      'retards',
      'dashboard',
    };
  }

  static Map<String, dynamic>? get juridiction {
    if (!isRep) return null;
    return {
      'services': currentUserServices.toList(),
      'ville': currentUserCity,
    };
  }

  // ---------- GESTION DES COMPTES (comptes_view.dart & change_password_dialog.dart) ----------
  static Future<List<Map<String, dynamic>>> listerComptes() async {
    final res = await _db.from(_tableComptes).select().order('identifiant');
    return List<Map<String, dynamic>>.from(res);
  }

  static List<String> _encodeModulesWithV2(List<String> modules) {
    final clean = modules.where((m) => m != modulesV2Marker).toSet().toList();
    return [modulesV2Marker, ...clean];
  }

  static Future<void> ajouterCompte({
    required String identifiant,
    required String motDePasse,
    required String role,
    required String ville,
    required List<String> services,
    List<String>? modules,
  }) async {
    await _db.from(_tableComptes).insert({
      'identifiant': identifiant,
      'mot_de_passe': motDePasse,
      'role': role,
      'ville': ville,
      'services': services,
      'modules_autorises': _encodeModulesWithV2(
        modules ??
            const [
              'cr_evaluation',
              'conges',
              'deblocage',
              'retards',
              'dashboard',
            ],
      ),
      'actif': true,
      'bloque': false,
    });
  }

  static Future<void> modifierDroitsCompte({
    required String compteId,
    required String identifiantPourJournal,
    required String role,
    required String ville,
    required List<String> services,
  }) async {
    await _db.from(_tableComptes).update({
      'role': role,
      'ville': ville,
      'services': services,
    }).eq('id', compteId);
  }

  static Future<void> modifierModulesCompte({
    required String compteId,
    required String identifiantPourJournal,
    required List<String> modules,
  }) async {
    await _db.from(_tableComptes).update({
      'modules_autorises': _encodeModulesWithV2(modules),
    }).eq('id', compteId);
  }

  static Future<bool> adminChangerMotDePasse({
    required String compteId,
    required String nouveauMotDePasse,
  }) async {
    try {
      await _db
          .from(_tableComptes)
          .update({'mot_de_passe': nouveauMotDePasse})
          .eq('id', compteId);
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> changerMonMotDePasse({
    required String ancienMotDePasse,
    required String nouveauMotDePasse,
  }) async {
    final id = currentUserID;
    if (id == null) return false;
    try {
      final rows = await _db
          .from(_tableComptes)
          .select()
          .ilike('identifiant', id)
          .limit(1);
      if (rows.isEmpty) return false;
      final row = rows.first;
      final actuel = (row['mot_de_passe'] ?? row['password'] ?? '').toString();
      if (actuel != ancienMotDePasse) return false;

      await _db
          .from(_tableComptes)
          .update({'mot_de_passe': nouveauMotDePasse})
          .eq('id', row['id']);
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> definirBlocage({
    required String compteId,
    required String identifiantPourJournal,
    required bool bloque,
  }) async {
    await _db
        .from(_tableComptes)
        .update({'bloque': bloque})
        .eq('id', compteId);
  }

  static Future<void> definirActivation({
    required String compteId,
    required String identifiantPourJournal,
    required bool actif,
  }) async {
    await _db
        .from(_tableComptes)
        .update({'actif': actif})
        .eq('id', compteId);
  }

  static Future<void> supprimerCompte({
    required String compteId,
    required String identifiantPourJournal,
  }) async {
    await _db.from(_tableComptes).delete().eq('id', compteId);
  }

  // === AJOUTS FLIGHT REPORT ===
  static void setDexFallbackSession(String id, String city) {
    currentUserID = id;
    currentUserCity = city;
    currentUserServices = {'Passage', 'Ops', 'Piste', 'Fret', 'Garage'};
    currentUserRole = 'dex';
    currentUserModules = {
      'cr_evaluation',
      'flight_report',
      'conges',
      'deblocage',
      'retards',
      'dashboard',
    };
  }

  static bool get isDexOrAdmin =>
      currentUserRole == 'dex' || currentUserRole == 'admin';

  /// Retourne : 'supkp' | 'supops' | 'suppiste' | 'rep_dex' | 'none'
  static String get flightReportProfile {
    if (!canAccessModule('flight_report')) return 'none';
    final p = _intrinsicFlightReportProfile(
      identifiant: currentUserID ?? '',
      role: currentUserRole,
      services: currentUserServices,
    );
    if (p != 'none') return p;
    // Si l'admin a explicitement attribué 'flight_report' à un autre compte
    return currentUserRole == 'sup' ? 'rep_dex' : 'rep_dex';
  }
}
