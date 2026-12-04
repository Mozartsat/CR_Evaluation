// ============================================================================
// FICHIER : lib/models/conges_models.dart
// ============================================================================

class TypeConge {
  final String id;
  final String code;
  final String libelle;
  final bool deduitDuSolde;
  final String? description;

  const TypeConge({
    required this.id,
    required this.code,
    required this.libelle,
    required this.deduitDuSolde,
    this.description,
  });

  factory TypeConge.fromMap(Map<String, dynamic> map) {
    return TypeConge(
      id: map['id']?.toString() ?? '',
      code: map['code'] ?? '',
      libelle: map['libelle'] ?? '',
      deduitDuSolde: map['deduit_du_solde'] ?? true,
      description: map['description'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'code': code,
      'libelle': libelle,
      'deduit_du_solde': deduitDuSolde,
      'description': description,
    };
  }
}

class BaremeAnciennete {
  final String palier;
  final int anneesMin;
  final int? anneesMax;
  final int joursAlloues;

  const BaremeAnciennete({
    required this.palier,
    required this.anneesMin,
    this.anneesMax,
    required this.joursAlloues,
  });

  factory BaremeAnciennete.fromMap(Map<String, dynamic> map) {
    return BaremeAnciennete(
      palier: map['palier'] ?? '',
      anneesMin: map['annees_min'] ?? 0,
      anneesMax: map['annees_max'],
      joursAlloues: map['jours_alloues'] ?? 24,
    );
  }
}

class FerieDate {
  final String date;
  final String libelle;
  final String? ville;

  const FerieDate({
    required this.date,
    required this.libelle,
    this.ville,
  });

  factory FerieDate.fromMap(Map<String, dynamic> map) {
    return FerieDate(
      date: map['date'] ?? '',
      libelle: map['libelle'] ?? '',
      ville: map['ville'],
    );
  }
}

class DemandeConge {
  final String id;
  final String agentId;
  final String type;
  final bool deduitDuSolde;
  final String dateDebut;
  final String dateFin;
  final int joursNets;
  final String statut; // 'Validé' | 'En attente' | 'Refusé'
  final String? commentaire;
  final String? motifDex;
  final String? dateArbitrage;

  const DemandeConge({
    required this.id,
    required this.agentId,
    required this.type,
    required this.deduitDuSolde,
    required this.dateDebut,
    required this.dateFin,
    required this.joursNets,
    required this.statut,
    this.commentaire,
    this.motifDex,
    this.dateArbitrage,
  });

  factory DemandeConge.fromMap(Map<String, dynamic> map) {
    return DemandeConge(
      id: map['id']?.toString() ?? '',
      agentId: map['agent_id']?.toString() ?? '',
      type: map['type'] ?? 'Congé annuel',
      deduitDuSolde: map['deduit_du_solde'] ?? true,
      dateDebut: map['date_debut'] ?? '',
      dateFin: map['date_fin'] ?? '',
      joursNets: map['jours_nets'] ?? 0,
      statut: map['statut'] ?? 'En attente',
      commentaire: map['commentaire'],
      motifDex: map['motif_dex'],
      dateArbitrage: map['date_arbitrage'],
    );
  }
}

class AgentModel {
  final String id;
  final String matricule;
  final String nom;
  final String prenom;
  final String service;
  final String fonction;
  final String dateEmbauche;
  final int droitsAnnuels;
  final List<DemandeConge> demandes;

  const AgentModel({
    required this.id,
    required this.matricule,
    required this.nom,
    required this.prenom,
    required this.service,
    required this.fonction,
    required this.dateEmbauche,
    required this.droitsAnnuels,
    this.demandes = const [],
  });

  factory AgentModel.fromMap(Map<String, dynamic> map) {
    final rawDemandes = map['conge_demandes'] as List<dynamic>? ?? [];
    return AgentModel(
      id: map['id']?.toString() ?? '',
      matricule: map['matricule'] ?? '',
      nom: map['nom'] ?? '',
      prenom: map['prenom'] ?? '',
      service: map['service'] ?? '',
      fonction: map['fonction'] ?? '',
      dateEmbauche: map['date_embauche'] ?? '2020-01-01',
      droitsAnnuels: map['droits_annuels'] ?? 24,
      demandes: rawDemandes.map((d) => DemandeConge.fromMap(d)).toList(),
    );
  }
}

class DecompteJours {
  final int joursCalendaires;
  final int dimanches;
  final int feries;
  final int joursNets;

  const DecompteJours({
    required this.joursCalendaires,
    required this.dimanches,
    required this.feries,
    required this.joursNets,
  });
}

class AgentMetrics {
  final int droitsAnnuels;
  final int dejaConsommes;
  final int enAttente;
  final int soldeDisponible;

  const AgentMetrics({
    required this.droitsAnnuels,
    required this.dejaConsommes,
    required this.enAttente,
    required this.soldeDisponible,
  });
}