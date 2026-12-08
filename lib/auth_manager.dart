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
  static Set<String> currentUserFlightRights = {};

  /// Marqueur indiquant que les modules du compte ont été enregistrés
  /// avec la nouvelle liste incluant cr_evaluation et flight_report.
  static const String modulesV2Marker = '__m2';

  /// Marqueur indiquant que les droits détaillés Flight Report ont été enregistrés
  /// explicitement par l'administrateur dans `modules_autorises`.
  static const String flightRightsV2Marker = '__fr2';

  static const Set<String> _kFlightRightCodes = {
    'fr_rep_sync',
    'fr_pdf',
    'fr_lock',
  };

  static const Set<String> _kElevatedSupExactIds = {
    'SUPKPPNR',
    'SUPKPBZV',
    'SUPPISTEPNR',
    'SUPPISTEBZV',
    'SUPOPSPNR',
    'SUPOPSBZV',
  };

  static const List<Map<String, String>> availableFlightReportRights = [
    {
      'code': 'fr_rep_sync',
      'label': 'Formulaire synchronisé REP (Parts 01–09)',
      'desc': 'Voir et corriger le formulaire final combiné et les alertes de synchronisation',
    },
    {
      'code': 'fr_pdf',
      'label': 'Imprimer & Télécharger PDF',
      'desc': 'Activer les boutons Imprimer et Télécharger le rapport PDF final',
    },
    {
      'code': 'fr_lock',
      'label': 'Verrouiller / Archiver / Débloquer',
      'desc': 'Verrouiller, déverrouiller, archiver et restaurer les dossiers',
    },
  ];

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
    'C2PNR': {
      'password': '1234',
      'city': 'PNR',
      'services': ['Piste'],
      'role': 'sup',
      'modules': ['flight_report'],
      'flightRights': <String>[],
    },
    'opspnr': {
      'password': '1234',
      'city': 'PNR',
      'services': ['Ops'],
      'role': 'sup',
      'modules': ['flight_report'],
      'flightRights': <String>[],
    },
    'SUPKPPNR': {
      'password': '1234',
      'city': 'PNR',
      'services': ['Passage'],
      'role': 'sup',
      'flightRights': ['fr_rep_sync', 'fr_pdf'],
    },
    'SUPKPBZV': {
      'password': '1234',
      'city': 'BZV',
      'services': ['Passage'],
      'role': 'sup',
      'flightRights': ['fr_rep_sync', 'fr_pdf'],
    },
    'SUPPISTEPNR': {
      'password': '1234',
      'city': 'PNR',
      'services': ['Piste'],
      'role': 'sup',
      'flightRights': ['fr_rep_sync', 'fr_pdf'],
    },
    'SUPPISTEBZV': {
      'password': '1234',
      'city': 'BZV',
      'services': ['Piste'],
      'role': 'sup',
      'flightRights': ['fr_rep_sync', 'fr_pdf'],
    },
    'SUPOPSPNR': {
      'password': '1234',
      'city': 'PNR',
      'services': ['Ops'],
      'role': 'sup',
      'flightRights': ['fr_rep_sync', 'fr_pdf'],
    },
    'SUPOPSBZV': {
      'password': '1234',
      'city': 'BZV',
      'services': ['Ops'],
      'role': 'sup',
      'flightRights': ['fr_rep_sync', 'fr_pdf'],
    },
  };

  static bool _isDefaultRepOrDex({
    required String identifiant,
    required String role,
    required Set<String> services,
  }) {
    final id = identifiant.toLowerCase();
    final r = role.toLowerCase();
    if (r == 'admin' || r == 'dex' || id.startsWith('dex')) return true;
    if (id.startsWith('repkp') || id.startsWith('repops')) return true;
    if (r == 'rep' &&
        (services.contains('Passage') ||
            services.contains('Ops') ||
            services.contains('Piste'))) {
      return true;
    }
    return false;
  }

  /// Détermine le profil de service unique Flight Report ('supkp' | 'supops' | 'suppiste' | 'none')
  static String _serviceOnlyFlightReportProfile({
    required String identifiant,
    required String role,
    required Set<String> services,
  }) {
    final id = identifiant.toLowerCase();
    final r = role.toLowerCase();
    if (id.startsWith('supkp') ||
        id.startsWith('repkp') ||
        ((r == 'sup' || r == 'rep') && services.contains('Passage'))) {
      return 'supkp';
    }
    if (id.startsWith('supops') ||
        id == 'opspnr' ||
        id.startsWith('repops') ||
        ((r == 'sup' || r == 'rep') && services.contains('Ops'))) {
      return 'supops';
    }
    if (id.startsWith('suppiste') ||
        id == 'c2pnr' ||
        id.startsWith('reppiste') ||
        ((r == 'sup' || r == 'rep') && services.contains('Piste'))) {
      return 'suppiste';
    }
    return 'none';
  }

  /// Détermine le profil Flight Report intrinsèque selon identifiant/rôle/services
  static String _intrinsicFlightReportProfile({
    required String identifiant,
    required String role,
    required Set<String> services,
  }) {
    if (_isDefaultRepOrDex(
      identifiant: identifiant,
      role: role,
      services: services,
    )) {
      return 'rep_dex';
    }
    return _serviceOnlyFlightReportProfile(
      identifiant: identifiant,
      role: role,
      services: services,
    );
  }

  /// Calcule les droits détaillés Flight Report d'une ligne `comptes`.
  static Set<String> effectiveFlightReportRightsForAccount(
    Map<String, dynamic> row,
  ) {
    final identifiant = (row['identifiant'] ?? '').toString();
    final idExact = identifiant.trim();
    final role = (row['role'] ?? 'sup').toString();
    final roleLower = role.toLowerCase();
    if (roleLower == 'admin') {
      return Set<String>.from(_kFlightRightCodes);
    }

    final services = Set<String>.from((row['services'] as List?) ?? const []);
    final raw = row['modules_autorises'];
    if (raw is List) {
      final parsed = raw.map((e) => e.toString()).toSet();
      if (parsed.contains(flightRightsV2Marker)) {
        return parsed.where(_kFlightRightCodes.contains).toSet();
      }
    }

    if (_isDefaultRepOrDex(
      identifiant: identifiant,
      role: role,
      services: services,
    )) {
      return {'fr_rep_sync', 'fr_pdf', 'fr_lock'};
    }

    if (_kElevatedSupExactIds.contains(idExact)) {
      return {'fr_rep_sync', 'fr_pdf'};
    }

    return {};
  }

  /// Calcule les modules effectifs d'une ligne `comptes` (avec rétrocompatibilité
  /// pour les comptes créés avant l'ajout de `cr_evaluation` et `flight_report`).
  static Set<String> effectiveModulesForAccount(Map<String, dynamic> row) {
    final raw = row['modules_autorises'];
    final identifiant = (row['identifiant'] ?? '').toString();
    final idLower = identifiant.trim().toLowerCase();
    final role = (row['role'] ?? 'sup').toString();
    final services = Set<String>.from((row['services'] as List?) ?? const []);

    if (raw == null) {
      if (idLower == 'c2pnr' || idLower == 'opspnr') {
        return {'flight_report'};
      }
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

    final parsed = (raw as List)
        .map((e) => e.toString())
        .where((e) =>
            e != modulesV2Marker &&
            e != flightRightsV2Marker &&
            !_kFlightRightCodes.contains(e))
        .toSet();
    if ((raw).map((e) => e.toString()).contains(modulesV2Marker)) {
      return parsed;
    }

    // Compte existant non encore ré-enregistré avec la liste v2 :
    // on préserve exactement ses cases cochées/décochées (y compris [] !)
    // et on déduit cr_evaluation + flight_report si non déjà spécifiés.
    final resolved = Set<String>.from(parsed);
    if (idLower != 'c2pnr' && idLower != 'opspnr') {
      resolved.add('cr_evaluation');
    }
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

  static bool _defaultNewAccountsChecked = false;

  static Future<bool> _ensureMissingDefaultNewAccounts(
    List<Map<String, dynamic>> currentRows,
  ) async {
    final existingExactIds = currentRows
        .map((r) => (r['identifiant'] ?? '').toString().trim())
        .toSet();
    final existingLowerIds =
        existingExactIds.map((id) => id.toLowerCase()).toSet();
    bool inserted = false;

    if (!existingLowerIds.contains('c2pnr')) {
      try {
        await ajouterCompte(
          identifiant: 'C2PNR',
          motDePasse: '1234',
          role: 'sup',
          ville: 'PNR',
          services: const ['Piste'],
          modules: const ['flight_report'],
          flightRights: const [],
        );
        inserted = true;
      } catch (_) {}
    }

    if (!existingLowerIds.contains('opspnr')) {
      try {
        await ajouterCompte(
          identifiant: 'opspnr',
          motDePasse: '1234',
          role: 'sup',
          ville: 'PNR',
          services: const ['Ops'],
          modules: const ['flight_report'],
          flightRights: const [],
        );
        inserted = true;
      } catch (_) {}
    }

    const upperSupSeeds = [
      ('SUPKPPNR', 'PNR', ['Passage']),
      ('SUPKPBZV', 'BZV', ['Passage']),
      ('SUPPISTEPNR', 'PNR', ['Piste']),
      ('SUPPISTEBZV', 'BZV', ['Piste']),
      ('SUPOPSPNR', 'PNR', ['Ops']),
      ('SUPOPSBZV', 'BZV', ['Ops']),
    ];

    for (final seed in upperSupSeeds) {
      if (!existingExactIds.contains(seed.$1)) {
        try {
          await ajouterCompte(
            identifiant: seed.$1,
            motDePasse: '1234',
            role: 'sup',
            ville: seed.$2,
            services: seed.$3,
            modules: const [
              'cr_evaluation',
              'flight_report',
              'conges',
              'deblocage',
              'retards',
              'dashboard',
            ],
            flightRights: const ['fr_rep_sync', 'fr_pdf'],
          );
          inserted = true;
        } catch (_) {}
      }
    }

    return inserted;
  }

  static Map<String, dynamic>? _pickMatchingAccountRow(
    List<dynamic> rows,
    String targetId,
  ) {
    if (rows.isEmpty) return null;
    for (final raw in rows) {
      final r = Map<String, dynamic>.from(raw as Map);
      if ((r['identifiant'] ?? '').toString().trim() == targetId) {
        return r;
      }
    }
    if (_users.containsKey(targetId)) {
      return null;
    }
    if (rows.length == 1) {
      return Map<String, dynamic>.from(rows.first as Map);
    }
    return null;
  }

  /// Connexion (Supabase en priorité, sinon fallback local)
  static Future<bool> login(String id, String pw) async {
    final cleanId = id.trim();
    bool foundInSupabase = false;
    try {
      final rows = await _db
          .from(_tableComptes)
          .select()
          .ilike('identifiant', cleanId);

      final row = _pickMatchingAccountRow(rows, cleanId);
      if (row != null) {
        foundInSupabase = true;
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
          currentUserFlightRights = effectiveFlightReportRightsForAccount(row);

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

    MapEntry<String, Map<String, dynamic>>? matchedEntry;
    if (_users.containsKey(cleanId)) {
      matchedEntry = MapEntry(cleanId, _users[cleanId]!);
    } else {
      final ciMatches = _users.entries
          .where((e) => e.key.toLowerCase() == cleanId.toLowerCase())
          .toList();
      if (ciMatches.length == 1) {
        matchedEntry = ciMatches.first;
      }
    }

    if (matchedEntry != null && matchedEntry.value['password'] == pw) {
      final user = matchedEntry.value;
      currentUserID = matchedEntry.key;
      currentUserCity = user['city'] as String;
      currentUserServices = Set<String>.from(user['services'] as List<dynamic>);
      currentUserRole = user['role'] as String;

      final syntheticModules = user['modules'] as List<String>?;
      final syntheticRights = user['flightRights'] as List<String>?;
      if (syntheticModules != null) {
        currentUserModules = Set<String>.from(syntheticModules);
      } else {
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
      }

      if (syntheticRights != null) {
        currentUserFlightRights = Set<String>.from(syntheticRights);
      } else {
        currentUserFlightRights = effectiveFlightReportRightsForAccount({
          'identifiant': currentUserID,
          'role': currentUserRole,
          'services': currentUserServices.toList(),
          'modules_autorises': null,
        });
      }

      if (!foundInSupabase &&
          (cleanId.toLowerCase() == 'c2pnr' ||
              cleanId.toLowerCase() == 'opspnr' ||
              _kElevatedSupExactIds.contains(currentUserID))) {
        try {
          await ajouterCompte(
            identifiant: currentUserID!,
            motDePasse: pw,
            role: currentUserRole,
            ville: currentUserCity,
            services: currentUserServices.toList(),
            modules: currentUserModules.toList(),
            flightRights: currentUserFlightRights.toList(),
          );
        } catch (_) {}
      }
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
          .ilike('identifiant', id);
      final row = _pickMatchingAccountRow(rows, id);
      if (row != null) {
        currentUserCity = (row['ville'] ?? currentUserCity).toString();
        currentUserServices =
            Set<String>.from((row['services'] as List?) ?? const []);
        currentUserRole = (row['role'] ?? currentUserRole).toString();
        currentUserModules = effectiveModulesForAccount(row);
        currentUserFlightRights = effectiveFlightReportRightsForAccount(row);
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
    currentUserFlightRights = {};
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
    final list = List<Map<String, dynamic>>.from(res);
    if (!_defaultNewAccountsChecked) {
      _defaultNewAccountsChecked = true;
      final inserted = await _ensureMissingDefaultNewAccounts(list);
      if (inserted) {
        final refreshed =
            await _db.from(_tableComptes).select().order('identifiant');
        return List<Map<String, dynamic>>.from(refreshed);
      }
    }
    return list;
  }

  static List<String> _encodeModulesWithV2(
    List<String> modules, {
    List<String>? flightRights,
  }) {
    final cleanModules = modules
        .where((m) =>
            m != modulesV2Marker &&
            m != flightRightsV2Marker &&
            !_kFlightRightCodes.contains(m))
        .toSet()
        .toList();
    if (flightRights == null) {
      return [modulesV2Marker, ...cleanModules];
    }
    final cleanRights =
        flightRights.where(_kFlightRightCodes.contains).toSet().toList();
    return [modulesV2Marker, flightRightsV2Marker, ...cleanModules, ...cleanRights];
  }

  static Future<void> ajouterCompte({
    required String identifiant,
    required String motDePasse,
    required String role,
    required String ville,
    required List<String> services,
    List<String>? modules,
    List<String>? flightRights,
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
        flightRights: flightRights,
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
    List<String>? flightRights,
  }) async {
    await _db.from(_tableComptes).update({
      'modules_autorises': _encodeModulesWithV2(
        modules,
        flightRights: flightRights,
      ),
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
          .ilike('identifiant', id);
      final row = _pickMatchingAccountRow(rows, id);
      if (row == null) return false;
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
    currentUserFlightRights = {'fr_rep_sync', 'fr_pdf', 'fr_lock'};
  }

  static bool get isDexOrAdmin =>
      currentUserRole == 'dex' || currentUserRole == 'admin';

  static bool get canAccessFlightReportRepSync =>
      canAccessModule('flight_report') &&
      (currentUserRole == 'admin' ||
          currentUserFlightRights.contains('fr_rep_sync'));

  static bool get canDownloadFlightReportPdf =>
      canAccessModule('flight_report') &&
      (currentUserRole == 'admin' ||
          currentUserFlightRights.contains('fr_pdf'));

  static bool get canLockFlightReport =>
      canAccessModule('flight_report') &&
      (currentUserRole == 'admin' ||
          currentUserFlightRights.contains('fr_lock'));

  /// Retourne : 'supkp' | 'supops' | 'suppiste' | 'rep_dex' | 'none'
  static String get flightReportProfile {
    if (!canAccessModule('flight_report')) return 'none';
    if (canAccessFlightReportRepSync) return 'rep_dex';
    final p = _serviceOnlyFlightReportProfile(
      identifiant: currentUserID ?? '',
      role: currentUserRole,
      services: currentUserServices,
    );
    return p;
  }
}
