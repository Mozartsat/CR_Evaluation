class AgentModel {
  final String id;
  final String matricule;
  final String nom;
  final String prenom;
  final String service; // 'Passage', 'Piste', 'Fret', 'Maintenance', 'RH', etc.
  final String ville;   // 'PNR', 'BZV'
  String dateEmbauche;  // 'YYYY-MM-DD'
  final String telephone;
  final String? poste;

  AgentModel({
    required this.id,
    required this.matricule,
    required this.nom,
    required this.prenom,
    required this.service,
    required this.ville,
    this.dateEmbauche = '',
    required this.telephone,
    this.poste,
  });

  String get nomComplet => '$nom $prenom';
}

class TypeConge {
  final String id;
  final String code; // 'CP', 'DEM', 'CSS', 'EVT_FAM', etc.
  final String nom;
  final bool deductible; // Si vrai -> déduit du solde CP annuel
  final int quotaDefaut; // Ex: 3 pour CSS, 8 pour EVT_FAM

  TypeConge({
    required this.id,
    required this.code,
    required this.nom,
    required this.deductible,
    required this.quotaDefaut,
  });
}

class DemandeConge {
  final String id;
  final String agentId;
  final String agentNom;
  final String agentPrenom;
  final String service;
  final String ville;
  final String typeCongeCode;
  final String typeCongeLibelle;
  final DateTime dateDepart;
  final DateTime dateRetour;
  final int joursNets;
  final int numeroPrise;
  String statut; // 'EN_ATTENTE', 'VALIDE', 'REFUSE'
  final String telephoneContact;
  final String adresseSejour;
  final String interimRemplacant;
  final int soldeAvant;
  final int soldeApres;
  final bool deductible;
  String? observationDex;

  DemandeConge({
    required this.id,
    required this.agentId,
    required this.agentNom,
    required this.agentPrenom,
    required this.service,
    required this.ville,
    required this.typeCongeCode,
    required this.typeCongeLibelle,
    required this.dateDepart,
    required this.dateRetour,
    required this.joursNets,
    required this.numeroPrise,
    this.statut = 'EN_ATTENTE',
    required this.telephoneContact,
    required this.adresseSejour,
    required this.interimRemplacant,
    required this.soldeAvant,
    required this.soldeApres,
    required this.deductible,
    this.observationDex,
  });
}

class BaremeAnciennete {
  final int num;
  final int minAnnees;
  final int maxAnnees;
  final int joursParAn;
  final String titre;

  BaremeAnciennete({
    required this.num,
    required this.minAnnees,
    required this.maxAnnees,
    required this.joursParAn,
    required this.titre,
  });
}