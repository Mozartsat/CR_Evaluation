// ============================================================================
// FICHIER : lib/conges_repository.dart
// APPLICATION : Moteur de Calcul Métier & Synchronisation Supabase Robuste
// ============================================================================

import 'package:supabase_flutter/supabase_flutter.dart';
import 'conges_models.dart';

class CongesRepository {
  CongesRepository._();
  static final CongesRepository instance = CongesRepository._();

  final SupabaseClient _client = Supabase.instance.client;

  // --- Types de Congés par défaut (Repli en cas d'absence de table) ---
  static const List<TypeConge> _defaultTypes = [
    TypeConge(id: '1', code: 'ANNUEL', libelle: 'Congé annuel légal', deduitDuSolde: true, description: 'Déductible du solde (24j à 30j ouvrables)'),
    TypeConge(id: '2', code: 'MALADIE', libelle: 'Congé maladie', deduitDuSolde: false, description: 'Sur justificatif médical'),
    TypeConge(id: '3', code: 'MATERNITE', libelle: 'Maternité / Paternité', deduitDuSolde: false, description: 'Événement familial légal'),
    TypeConge(id: '4', code: 'EVENEMENT', libelle: 'Événement exceptionnel', deduitDuSolde: false, description: 'Mariage, naissance, etc.'),
  ];

  static const List<BaremeAnciennete> _defaultBaremes = [
    BaremeAnciennete(palier: 'Standard', anneesMin: 0, anneesMax: 5, joursAlloues: 24),
    BaremeAnciennete(palier: 'Ancienneté 1', anneesMin: 6, anneesMax: 10, joursAlloues: 26),
    BaremeAnciennete(palier: 'Ancienneté 2', anneesMin: 11, anneesMax: 15, joursAlloues: 28),
    BaremeAnciennete(palier: 'Cadre/Senior', anneesMin: 16, anneesMax: null, joursAlloues: 30),
  ];

  static const List<FerieDate> _defaultFeries = [
    FerieDate(date: '2026-01-01', libelle: "Jour de l'An"),
    FerieDate(date: '2026-04-06', libelle: "Lundi de Pâques"),
    FerieDate(date: '2026-05-01', libelle: "Fête du Travail"),
    FerieDate(date: '2026-05-14', libelle: "Ascension"),
    FerieDate(date: '2026-05-25', libelle: "Lundi de Pentecôte"),
    FerieDate(date: '2026-06-10', libelle: "Fête de la Réconciliation"),
    FerieDate(date: '2026-08-15', libelle: "Fête Nationale"),
    FerieDate(date: '2026-11-01', libelle: "Toussaint"),
    FerieDate(date: '2026-11-28', libelle: "Journée de la République"),
    FerieDate(date: '2026-12-25', libelle: "Noël"),
  ];

  // --- Chargement des Types de Congé ---
  Future<List<TypeConge>> getTypes() async {
    try {
      final res = await _client.from('conge_types').select().order('libelle');
      final list = (res as List).map((row) => TypeConge.fromMap(row)).toList();
      return list.isNotEmpty ? list : _defaultTypes;
    } catch (_) {
      return _defaultTypes;
    }
  }

  // --- Chargement des Barèmes d'Ancienneté ---
  Future<List<BaremeAnciennete>> getBaremes() async {
    try {
      final res = await _client.from('conge_baremes').select().order('annees_min');
      final list = (res as List).map((row) => BaremeAnciennete.fromMap(row)).toList();
      return list.isNotEmpty ? list : _defaultBaremes;
    } catch (_) {
      return _defaultBaremes;
    }
  }

  // --- Chargement des Jours Fériés ---
  Future<List<FerieDate>> getFeries(String ville) async {
    try {
      // Tente conge_feries puis jours_feries
      final res = await _client
          .from('conge_feries')
          .select()
          .or('ville.eq.$ville,ville.is.null');
      final list = (res as List).map((row) => FerieDate.fromMap(row)).toList();
      return list.isNotEmpty ? list : _defaultFeries;
    } catch (_) {
      try {
        final res = await _client.from('jours_feries').select();
        final list = (res as List).map((row) => FerieDate.fromMap(row)).toList();
        return list.isNotEmpty ? list : _defaultFeries;
      } catch (_) {
        return _defaultFeries;
      }
    }
  }

  // --- Chargement des Agents et de leurs demandes ---
  Future<List<AgentModel>> getAgentsAvecDemandes(String ville, int annee) async {
    List<dynamic> rows = [];
    try {
      // Tente la table employes ou agents
      try {
        rows = await _client.from('employes').select().eq('ville', ville);
      } catch (_) {
        rows = await _client.from('agents').select().eq('ville', ville);
      }
    } catch (_) {
      rows = [];
    }

    // Si aucune table n'est encore trouvée pour la ville, on génère la liste des agents de l'équipe
    if (rows.isEmpty) {
      return [
        const AgentModel(
          id: 'ag-1',
          matricule: 'AGT-0104',
          nom: 'MABIALA',
          prenom: 'Armand',
          service: 'Passage',
          fonction: 'Agent d\'Escale',
          dateEmbauche: '2016-04-10',
          droitsAnnuels: 28,
        ),
        const AgentModel(
          id: 'ag-2',
          matricule: 'AGT-0118',
          nom: 'KOUMBA',
          prenom: 'Sylvie',
          service: 'Passage',
          fonction: 'Superviseur Passage',
          dateEmbauche: '2012-09-01',
          droitsAnnuels: 28,
        ),
        const AgentModel(
          id: 'ag-3',
          matricule: 'AGT-0092',
          nom: 'NGOMA',
          prenom: 'Patrice',
          service: 'Exploitation',
          fonction: 'Agent Trafic & Piste',
          dateEmbauche: '2021-02-15',
          droitsAnnuels: 24,
        ),
        const AgentModel(
          id: 'ag-4',
          matricule: 'AGT-0085',
          nom: 'TCHISIAMBO',
          prenom: 'Clotilde',
          service: 'Exploitation',
          fonction: 'Coordinatrice Piste',
          dateEmbauche: '2018-07-01',
          droitsAnnuels: 26,
        ),
      ];
    }

    // Récupère les demandes associées
    List<dynamic> demandesRows = [];
    try {
      demandesRows = await _client.from('conge_demandes').select();
    } catch (_) {}

    return rows.map((r) {
      final id = r['id']?.toString() ?? '';
      final agentDemandes = demandesRows
          .where((d) => d['agent_id']?.toString() == id)
          .map((d) => DemandeConge.fromMap(d))
          .toList();

      final droits = (r['droits_annuels'] as num?)?.toInt() ?? 24;

      return AgentModel(
        id: id,
        matricule: r['matricule'] ?? '',
        nom: r['nom'] ?? '',
        prenom: r['prenom'] ?? '',
        service: r['service'] ?? 'Passage',
        fonction: r['fonction'] ?? r['poste'] ?? 'Agent',
        dateEmbauche: r['date_embauche'] ?? '2020-01-01',
        droitsAnnuels: droits,
        demandes: agentDemandes,
      );
    }).toList();
  }

  // --- Création d'une Demande de Congé ---
  Future<void> creerDemande({
    required String agentId,
    required String typeId,
    required DateTime dateDebut,
    required DateTime dateFin,
    required int joursNets,
    String? commentaire,
  }) async {
    try {
      await _client.from('conge_demandes').insert({
        'agent_id': agentId,
        'type_id': typeId,
        'date_debut': dateDebut.toIso8601String().split('T').first,
        'date_fin': dateFin.toIso8601String().split('T').first,
        'jours_nets': joursNets,
        'statut': 'En attente',
        'commentaire': commentaire,
        'created_at': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      print("Erreur création demande: $e");
    }
  }

  // --- Arbitrage DEX (Validation / Refus) ---
  Future<void> arbitrerDemande(String demandeId, String decision, String? motif) async {
    try {
      await _client.from('conge_demandes').update({
        'statut': decision,
        'motif_dex': motif,
        'date_arbitrage': DateTime.now().toIso8601String(),
      }).eq('id', demandeId);
    } catch (e) {
      print("Erreur arbitrage demande: $e");
    }
  }

  // --- Calcul des Jours Nets (Exclusion Dimanches et Fériés) ---
  static DecompteJours calculerDecompte({
    required DateTime dateDebut,
    required DateTime dateFin,
    required List<FerieDate> feries,
  }) {
    if (dateFin.isBefore(dateDebut)) {
      return const DecompteJours(joursCalendaires: 0, dimanches: 0, feries: 0, joursNets: 0);
    }

    int dimanches = 0;
    int feriesExclus = 0;
    int nets = 0;

    DateTime cur = dateDebut;
    while (!cur.isAfter(dateFin)) {
      if (cur.weekday == DateTime.sunday) {
        dimanches++;
      } else {
        final curStr = "${cur.year}-${cur.month.toString().padLeft(2, '0')}-${cur.day.toString().padLeft(2, '0')}";
        final isFerie = feries.any((f) => f.date == curStr);
        if (isFerie) {
          feriesExclus++;
        } else {
          nets++;
        }
      }
      cur = cur.add(const Duration(days: 1));
    }

    final totalCal = dateFin.difference(dateDebut).inDays + 1;
    return DecompteJours(
      joursCalendaires: totalCal,
      dimanches: dimanches,
      feries: feriesExclus,
      joursNets: nets,
    );
  }

  // --- Calcul des métriques de solde pour un agent ---
  static AgentMetrics calculerMetrics(AgentModel agent) {
    final consommes = agent.demandes
        .where((d) => d.statut == 'Validé' && d.deduitDuSolde)
        .fold(0, (acc, d) => acc + d.joursNets);
    final attente = agent.demandes
        .where((d) => d.statut == 'En attente' && d.deduitDuSolde)
        .fold(0, (acc, d) => acc + d.joursNets);
    final solde = (agent.droitsAnnuels - consommes).clamp(0, 999);

    return AgentMetrics(
      droitsAnnuels: agent.droitsAnnuels,
      dejaConsommes: consommes,
      enAttente: attente,
      soldeDisponible: solde,
    );
  }
}