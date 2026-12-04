// lib/services/conges_calcul_service.dart
import '../models/conges_models.dart';

class CongesCalculResult {
  final DateTime dateDepart;
  final DateTime dateRetour; // Dernier jour effectif de congé
  final DateTime dateReprise; // Date exacte de reprise de service
  final int joursOuvres; // Nombre de jours ouvrés décomptés
  final List<DateTime> feriesSautes; // Jours fériés tombant dans la période
  final int dimanchesSautes; // Dimanches tombant dans la période
  final List<String> detailsExclusionReprise; // Ex: ["10 Août exclu (férié)", "12 Août exclu (Dimanche)"]

  CongesCalculResult({
    required this.dateDepart,
    required this.dateRetour,
    required this.dateReprise,
    required this.joursOuvres,
    required this.feriesSautes,
    required this.dimanchesSautes,
    required this.detailsExclusionReprise,
  });
}

class CongesCalculService {
  static const List<String> _moisFr = [
    '', 'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
    'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'
  ];

  static String formaterJourMois(DateTime d) {
    return '${d.day} ${_moisFr[d.month]}';
  }

  /// Vérifie si une date est un jour férié
  static bool estJourFerie(DateTime d, List<DateTime> feries) {
    return feries.any((f) => f.year == d.year && f.month == d.month && f.day == d.day);
  }

  /// Vérifie si une date est ouvrable (ni dimanche, ni férié)
  static bool estOuvrable(DateTime d, List<DateTime> feries) {
    if (d.weekday == DateTime.sunday) return false;
    if (estJourFerie(d, feries)) return false;
    return true;
  }

  /// Trouve la prochaine date ouvrable valide
  static DateTime trouverProchaineDateOuvrable(DateTime d, List<DateTime> feries) {
    DateTime next = d;
    while (!estOuvrable(next, feries)) {
      next = next.add(const Duration(days: 1));
    }
    return next;
  }

  /// ⚡ Calcul automatique : Date Départ + Nb Jours
  static CongesCalculResult calculerDepuisDuree({
    required DateTime dateDepart,
    required int nbJoursOuvres,
    required List<DateTime> feries,
  }) {
    if (nbJoursOuvres <= 0) {
      final rep = trouverProchaineDateOuvrable(dateDepart.add(const Duration(days: 1)), feries);
      return CongesCalculResult(
        dateDepart: dateDepart,
        dateRetour: dateDepart,
        dateReprise: rep,
        joursOuvres: 0,
        feriesSautes: [],
        dimanchesSautes: 0,
        detailsExclusionReprise: [],
      );
    }

    DateTime current = dateDepart;
    int joursComptes = 0;
    final List<DateTime> feriesPresents = [];
    int dimanches = 0;
    DateTime dateRetour = dateDepart;

    while (joursComptes < nbJoursOuvres) {
      final bool isDimanche = current.weekday == DateTime.sunday;
      final bool isFerie = estJourFerie(current, feries);

      if (isDimanche) {
        dimanches++;
      } else if (isFerie) {
        feriesPresents.add(DateTime(current.year, current.month, current.day));
      } else {
        joursComptes++;
        dateRetour = current;
      }

      if (joursComptes < nbJoursOuvres) {
        current = current.add(const Duration(days: 1));
      }
    }

    // Calcul précis de la date de reprise et traçabilité des jours exclus
    final List<String> detailsExclusionReprise = [];
    DateTime repriseCandidate = dateRetour.add(const Duration(days: 1));

    while (!estOuvrable(repriseCandidate, feries)) {
      if (repriseCandidate.weekday == DateTime.sunday) {
        detailsExclusionReprise.add('${formaterJourMois(repriseCandidate)} exclu (Dimanche)');
      } else if (estJourFerie(repriseCandidate, feries)) {
        detailsExclusionReprise.add('${formaterJourMois(repriseCandidate)} exclu (férié)');
      }
      repriseCandidate = repriseCandidate.add(const Duration(days: 1));
    }

    return CongesCalculResult(
      dateDepart: dateDepart,
      dateRetour: dateRetour,
      dateReprise: repriseCandidate,
      joursOuvres: nbJoursOuvres,
      feriesSautes: feriesPresents,
      dimanchesSautes: dimanches,
      detailsExclusionReprise: detailsExclusionReprise,
    );
  }

  /// ⚡ Calcul manuel : Date Départ + Date Retour
  static CongesCalculResult calculerDepuisPeriode({
    required DateTime dateDepart,
    required DateTime dateRetour,
    required List<DateTime> feries,
  }) {
    if (dateRetour.isBefore(dateDepart)) {
      dateRetour = dateDepart;
    }

    DateTime current = dateDepart;
    int joursOuvres = 0;
    final List<DateTime> feriesPresents = [];
    int dimanches = 0;

    while (!current.isAfter(dateRetour)) {
      final bool isDimanche = current.weekday == DateTime.sunday;
      final bool isFerie = estJourFerie(current, feries);

      if (isDimanche) {
        dimanches++;
      } else if (isFerie) {
        feriesPresents.add(DateTime(current.year, current.month, current.day));
      } else {
        joursOuvres++;
      }

      current = current.add(const Duration(days: 1));
    }

    final List<String> detailsExclusionReprise = [];
    DateTime repriseCandidate = dateRetour.add(const Duration(days: 1));

    while (!estOuvrable(repriseCandidate, feries)) {
      if (repriseCandidate.weekday == DateTime.sunday) {
        detailsExclusionReprise.add('${formaterJourMois(repriseCandidate)} exclu (Dimanche)');
      } else if (estJourFerie(repriseCandidate, feries)) {
        detailsExclusionReprise.add('${formaterJourMois(repriseCandidate)} exclu (férié)');
      }
      repriseCandidate = repriseCandidate.add(const Duration(days: 1));
    }

    return CongesCalculResult(
      dateDepart: dateDepart,
      dateRetour: dateRetour,
      dateReprise: repriseCandidate,
      joursOuvres: joursOuvres,
      feriesSautes: feriesPresents,
      dimanchesSautes: dimanches,
      detailsExclusionReprise: detailsExclusionReprise,
    );
  }

  static Map<String, dynamic> calculerAnciennete(DateTime dateEmbauche, [DateTime? dateRef]) {
    final ref = dateRef ?? DateTime.now();
    int years = ref.year - dateEmbauche.year;
    int months = ref.month - dateEmbauche.month;
    int days = ref.day - dateEmbauche.day;

    if (days < 0) {
      months -= 1;
      days += 30;
    }
    if (months < 0) {
      years -= 1;
      months += 12;
    }

    final totalFraction = years + (months / 12.0);
    String texte = '$years an${years > 1 ? 's' : ''}';
    if (months > 0) texte += ' et $months mois';

    return {
      'annees': years < 0 ? 0 : years,
      'mois': months < 0 ? 0 : months,
      'texte': texte,
      'totalFraction': totalFraction < 0 ? 0.0 : totalFraction,
    };
  }

  static BaremeAnciennete trouverBareme(double annees, List<BaremeAnciennete> baremes) {
    for (final b in baremes) {
      final num min = (b as dynamic).minAnnees ?? (b as dynamic).anneesMin ?? 0;
      final num? max = (b as dynamic).maxAnnees ?? (b as dynamic).anneesMax;

      if (annees >= min && (max == null || annees < max)) {
        return b;
      }
    }
    if (baremes.isNotEmpty) return baremes.last;

    return BaremeAnciennete(
      num: 1,
      titre: 'Défaut',
      minAnnees: 0,
      maxAnnees: 99,
      joursParAn: 26,
    );
  }
}