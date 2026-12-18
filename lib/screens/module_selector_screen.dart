import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../auth_manager.dart';
import '../change_password_dialog.dart';
import '../director_view.dart';
import '../login_screen.dart';
import '../main.dart';
import '../models/flight_report_model.dart';
import 'flight_report/flight_report_screen.dart';

class ModuleSelectorScreen extends StatefulWidget {
  const ModuleSelectorScreen({super.key});

  @override
  State<ModuleSelectorScreen> createState() => _ModuleSelectorScreenState();
}

class _ModuleSelectorScreenState extends State<ModuleSelectorScreen> {
  @override
  void initState() {
    super.initState();
    _syncPermissions();
  }

  Future<void> _syncPermissions() async {
    await AuthManager.refreshCurrentUser();
    if (mounted) setState(() {});
  }

  void _openCrEvaluation(BuildContext context) {
    if (!AuthManager.canAccessModule('cr_evaluation')) return;
    final role = AuthManager.currentUserRole.toLowerCase();
    final id = (AuthManager.currentUserID ?? '').toUpperCase();
    final isDex = role == 'dex' || id == 'DEXPNR' || id == 'DEXBZV';

    if (isDex) {
      final city =
          AuthManager.currentUserCity == 'BZV' || id == 'DEXBZV' ? 'BZV' : 'PNR';
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => DirectorDashboardView(
            targetCity: city,
            onBackToModules: () {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const ModuleSelectorScreen()),
              );
            },
          ),
        ),
      );
      return;
    }

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const MainDashboard()),
    );
  }

  Future<void> _openFlightReportWithInit(BuildContext context) async {
    if (!AuthManager.canAccessModule('flight_report')) return;
    if (AuthManager.flightReportProfile == 'rep_dex') {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const FlightReportScreen()),
      );
      return;
    }

    final now = DateTime.now();
    final today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final city = AuthManager.currentUserCity == 'BZV' ? 'BZV' : 'PNR';

    final draft = FlightReportData(
      ville: city,
      flightDate: today,
      flightNumber: '',
      aircraftType: '',
      registration: '',
      routing: '',
      parkingStand: '',
    );

    final initialized = await showFlightInitDialog(context, draft);
    if (initialized == null || !context.mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => FlightReportScreen(initialData: initialized),
      ),
    );
  }

  String _profileSubtitle() {
    if (!AuthManager.canAccessModule('flight_report')) {
      return 'Accès désactivé par l’administrateur';
    }
    final pdfSuffix =
        AuthManager.canDownloadFlightReportPdf ? ' · Impression & PDF' : '';
    switch (AuthManager.flightReportProfile) {
      case 'supkp':
        return 'Passage : Parts 2 (Passage), 4 (Arr) & 3 (Dép)$pdfSuffix';
      case 'supops':
        return 'Opérations : Infos Vol, Parts 2 (Opérations/Fret), 6 (Arr), 5 (Dép) & DL$pdfSuffix';
      case 'suppiste':
        return 'Piste : Parts 8 (Arr) & 7 (Dép)$pdfSuffix';
      case 'rep_dex':
        if (AuthManager.canLockFlightReport) {
          return 'Accès complet Parts 1 à 9 · Impression, PDF & Verrouillage';
        }
        return 'Formulaire synchronisé REP (Parts 1 à 9)$pdfSuffix';
      default:
        return 'Non habilité pour le module Flight Report';
    }
  }

  @override
  Widget build(BuildContext context) {
    final canOpenCrEval = AuthManager.canAccessModule('cr_evaluation');
    final canOpenFlightReport = AuthManager.canAccessModule('flight_report') &&
        AuthManager.flightReportProfile != 'none';

    return Scaffold(
      backgroundColor: const Color(0xFF0A051D),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF9333EA), Color(0xFFD946EF)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.flight_takeoff,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'PORTAIL OPÉRATIONS & ÉVALUATION',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.5,
                        ),
                      ),
                      Text(
                        '${AuthManager.currentUserID ?? ''} · ${AuthManager.currentUserCity} (${AuthManager.currentUserRole.toUpperCase()})',
                        style: const TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                    ],
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Changer mon mot de passe',
                    onPressed: () => showChangePasswordDialog(context),
                    icon: const Icon(Icons.key_outlined, color: Colors.white60),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton.icon(
                    onPressed: () {
                      AuthManager.logout();
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(builder: (_) => const LoginScreen()),
                        (_) => false,
                      );
                    },
                    icon: const Icon(Icons.logout, size: 16, color: Colors.redAccent),
                    label: const Text(
                      'Déconnexion',
                      style: TextStyle(color: Colors.redAccent),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: Colors.redAccent.withOpacity(0.4)),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              const Text(
                'Choisissez votre espace de travail',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Sélectionnez le module auquel vous souhaitez accéder pour cette session',
                style: TextStyle(color: Colors.white54, fontSize: 14),
              ),
              const SizedBox(height: 36),
              Wrap(
                spacing: 24,
                runSpacing: 24,
                alignment: WrapAlignment.center,
                children: [
                  _ModuleCard(
                    title: 'CR Evaluation',
                    subtitle: canOpenCrEval
                        ? 'Évaluation du personnel, scores, retards & congés'
                        : 'Accès désactivé par l’administrateur',
                    badge: canOpenCrEval
                        ? AuthManager.currentUserRole.toUpperCase()
                        : 'VERROUILLÉ',
                    icon: Icons.assessment_outlined,
                    accentColor: const Color(0xFFA855F7),
                    enabled: canOpenCrEval,
                    onTap: () => _openCrEvaluation(context),
                  ),
                  _ModuleCard(
                    title: 'Flight Report',
                    subtitle: _profileSubtitle(),
                    badge: canOpenFlightReport ? 'ESCALE · TOUCHÉE' : 'VERROUILLÉ',
                    icon: Icons.flight_land_rounded,
                    accentColor: const Color(0xFF38BDF8),
                    enabled: canOpenFlightReport,
                    onTap: () => _openFlightReportWithInit(context),
                  ),
                ],
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dialogue d'initialisation du vol :
/// - supkp / suppiste : Mode d'opération + N° de Vol (+ Date auto / modifiable)
/// - supops / rep / dex / admin : Toutes les infos vol (Avion, Immat, Routing, Parking, STA, STD)
/// - Option 1 : Liste des vols déjà créés à la date sélectionnée ("Rejoindre un vol existant")
/// - Option 2 : Alerte temps réel + confirmation en cas de N° de vol similaire (inversion / faute de frappe)
Future<FlightReportData?> showFlightInitDialog(
  BuildContext context,
  FlightReportData current, {
  List<Map<String, dynamic>>? existingDossiers,
}) {
  FlightOpMode mode = current.opMode;
  final profile = AuthManager.flightReportProfile;
  final bool fullInitAccess = profile == 'supops' || profile == 'rep_dex';
  final String city = current.ville.trim().toUpperCase().isEmpty
      ? (AuthManager.currentUserCity == 'BZV' ? 'BZV' : 'PNR')
      : current.ville.trim().toUpperCase();

  final numCtrl = TextEditingController(text: current.flightNumber);
  final typeCtrl = TextEditingController(text: current.aircraftType);
  final regCtrl = TextEditingController(text: current.registration);
  final normInitDate = FlightReportData.normalizeFlightDate(current.flightDate);
  final nowInit = DateTime.now();
  final todayStr =
      '${nowInit.year}-${nowInit.month.toString().padLeft(2, '0')}-${nowInit.day.toString().padLeft(2, '0')}';
  final dateCtrl = TextEditingController(
      text: normInitDate.isEmpty ? todayStr : normInitDate);
  final routeCtrl = TextEditingController(text: current.routing);
  final parkCtrl = TextEditingController(text: current.parkingStand);
  final stdCtrl = TextEditingController(text: current.std == 'N/A' ? '' : current.std);
  final staCtrl = TextEditingController(text: current.sta == 'N/A' ? '' : current.sta);
  String? validationError;

  List<Map<String, dynamic>> stationDossiers = existingDossiers != null
      ? List<Map<String, dynamic>>.from(existingDossiers)
      : <Map<String, dynamic>>[];
  bool loadingDossiers = existingDossiers == null;
  bool fetchStarted = existingDossiers != null;

  FlightOpMode parseOpMode(String raw) {
    switch (raw.trim()) {
      case 'departureOnly':
        return FlightOpMode.departureOnly;
      case 'arrivalOnly':
        return FlightOpMode.arrivalOnly;
      default:
        return FlightOpMode.turnaround;
    }
  }

  String opModeShortLabel(String raw) {
    switch (raw.trim()) {
      case 'departureOnly':
        return 'Dép';
      case 'arrivalOnly':
        return 'Arr';
      default:
        return 'T/A';
    }
  }

  IconData opModeIcon(String raw) {
    switch (raw.trim()) {
      case 'departureOnly':
        return Icons.flight_takeoff_rounded;
      case 'arrivalOnly':
        return Icons.flight_land_rounded;
      default:
        return Icons.sync_alt_rounded;
    }
  }

  Map<String, bool> serviceFlagsForRow(Map<String, dynamic> row) {
    try {
      final rawPayload = row['payload'] is Map
          ? Map<String, dynamic>.from(row['payload'])
          : <String, dynamic>{};
      final parsed = FlightReportData.fromJson(rawPayload);
      return {
        'Pass': parsed.hasPassageData,
        'Ops': parsed.hasOpsData,
        'Piste': parsed.hasPisteData,
      };
    } catch (_) {
      return {'Pass': false, 'Ops': false, 'Piste': false};
    }
  }

  Future<List<Map<String, dynamic>>> fetchStationDossiers() async {
    final db = Supabase.instance.client;
    List<dynamic> rawRows;
    try {
      rawRows = await db
          .from('flight_reports')
          .select(
              'report_key, ville, station, flight_date, flight_number, op_mode, updated_at, payload')
          .or('ville.eq.$city,station.eq.$city')
          .order('flight_date', ascending: false)
          .order('updated_at', ascending: false)
          .limit(120);
    } catch (_) {
      rawRows = await db
          .from('flight_reports')
          .select(
              'report_key, ville, flight_date, flight_number, op_mode, updated_at, payload')
          .eq('ville', city)
          .order('flight_date', ascending: false)
          .order('updated_at', ascending: false)
          .limit(120);
    }

    final Map<String, Map<String, dynamic>> grouped = {};
    for (final item in rawRows) {
      final row = Map<String, dynamic>.from(item as Map);
      final payload = row['payload'] is Map
          ? Map<String, dynamic>.from(row['payload'])
          : <String, dynamic>{};
      final d = FlightReportData.normalizeFlightDate(
          (row['flight_date'] ?? payload['flightDate'] ?? '').toString());
      final fn =
          (row['flight_number'] ?? payload['flightNumber'] ?? '').toString().trim();
      if (fn.isEmpty || fn == 'N/A') continue;
      final cKey = FlightReportData.canonicalReportKey(
        flightDate: d,
        ville: city,
        flightNumber: fn,
      );
      if (!grouped.containsKey(cKey)) {
        grouped[cKey] = {
          'report_key': (row['report_key'] ?? cKey).toString(),
          'canonical_key': cKey,
          'ville': city,
          'flight_date': d,
          'flight_number': fn,
          'op_mode': (row['op_mode'] ?? payload['opMode'] ?? 'turnaround').toString(),
          'payload': payload,
          'updated_at': (row['updated_at'] ?? '').toString(),
        };
      } else {
        // Cumul léger des flags de services si plusieurs lignes partagent la même clé
        final existing = grouped[cKey]!;
        final exPayload = Map<String, dynamic>.from(existing['payload'] ?? {});
        try {
          final pNew = FlightReportData.fromJson(payload);
          final pOld = FlightReportData.fromJson(exPayload);
          if (pNew.hasPassageData) exPayload['submittedByPassage'] = true;
          if (pNew.hasOpsData) exPayload['submittedByOps'] = true;
          if (pNew.hasPisteData) exPayload['submittedByPiste'] = true;
          if (pOld.hasPassageData) exPayload['submittedByPassage'] = true;
          if (pOld.hasOpsData) exPayload['submittedByOps'] = true;
          if (pOld.hasPisteData) exPayload['submittedByPiste'] = true;
          existing['payload'] = exPayload;
        } catch (_) {}
      }
    }
    return grouped.values.toList();
  }

  void applyExistingRowAndClose(BuildContext ctx, Map<String, dynamic> row) {
    final rowPayload = row['payload'] is Map
        ? Map<String, dynamic>.from(row['payload'])
        : <String, dynamic>{};
    final parsed = FlightReportData.fromJson(rowPayload);
    final rowMode = parseOpMode((row['op_mode'] ?? parsed.opMode.name).toString());
    final rowDate = FlightReportData.normalizeFlightDate(
        (row['flight_date'] ?? parsed.flightDate).toString());
    final rowNum = (row['flight_number'] ?? parsed.flightNumber).toString().trim().toUpperCase();

    current.applyOpMode(rowMode);
    current.ville = city;
    current.flightNumber = rowNum;
    if (rowDate.isNotEmpty) current.flightDate = rowDate;
    if (parsed.aircraftType.trim().isNotEmpty && parsed.aircraftType != 'N/A') {
      current.aircraftType = parsed.aircraftType;
    }
    if (parsed.registration.trim().isNotEmpty && parsed.registration != 'N/A') {
      current.registration = parsed.registration;
    }
    if (parsed.routing.trim().isNotEmpty && parsed.routing != 'N/A') {
      current.routing = parsed.routing;
    }
    if (parsed.parkingStand.trim().isNotEmpty && parsed.parkingStand != 'N/A') {
      current.parkingStand = parsed.parkingStand;
    }
    if (current.isArrivalActive && parsed.sta.trim().isNotEmpty && parsed.sta != 'N/A') {
      current.sta = parsed.sta;
    }
    if (current.isDepartureActive && parsed.std.trim().isNotEmpty && parsed.std != 'N/A') {
      current.std = parsed.std;
    }
    Navigator.pop(ctx, current);
  }

  Widget miniServicePill(String label, bool filled) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: filled
            ? const Color(0xFF10B981).withOpacity(0.18)
            : Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: filled
              ? const Color(0xFF34D399).withOpacity(0.55)
              : Colors.white12,
          width: 0.7,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: filled ? const Color(0xFF6EE7B7) : Colors.white38,
          fontSize: 9,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  return showDialog<FlightReportData>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        if (!fetchStarted) {
          fetchStarted = true;
          fetchStationDossiers().then((rows) {
            if (!ctx.mounted) return;
            setModalState(() {
              stationDossiers = rows;
              loadingDossiers = false;
            });
          }).catchError((_) {
            if (!ctx.mounted) return;
            setModalState(() => loadingDossiers = false);
          });
        }

        final depActive = mode != FlightOpMode.arrivalOnly;
        final arrActive = mode != FlightOpMode.departureOnly;
        final pickedDate = FlightReportData.normalizeFlightDate(dateCtrl.text.trim());
        final typedNum = numCtrl.text.trim().toUpperCase();

        final existingForDate = stationDossiers.where((r) {
          final rd = FlightReportData.normalizeFlightDate(
              (r['flight_date'] ?? '').toString());
          return pickedDate.isNotEmpty && rd == pickedDate;
        }).toList()
          ..sort((a, b) => (a['flight_number'] ?? '')
              .toString()
              .compareTo((b['flight_number'] ?? '').toString()));

        final similarFlights = typedNum.length >= 2
            ? FlightReportData.findSimilarDossiers(
                flightNumber: typedNum,
                flightDate: pickedDate,
                ville: city,
                dossiers: stationDossiers,
              )
            : const <Map<String, dynamic>>[];

        Widget field(
          String label,
          TextEditingController ctrl, {
          bool enabled = true,
          bool readOnly = false,
          bool isTime = false,
          bool rebuildOnChange = false,
          double width = 190,
          VoidCallback? onTap,
        }) {
          final invalid = isTime &&
              enabled &&
              ctrl.text.trim().isNotEmpty &&
              FlightReportData.normalizeTime(ctrl.text) == null;
          return SizedBox(
            width: width,
            height: invalid ? 58 : 44,
            child: Focus(
              onFocusChange: (hasFocus) {
                if (!hasFocus && isTime && enabled) {
                  final norm = FlightReportData.normalizeTime(ctrl.text);
                  if (norm != null && norm != ctrl.text) {
                    setModalState(() => ctrl.text = norm);
                  }
                }
              },
              child: TextField(
                controller: ctrl,
                enabled: enabled,
                readOnly: readOnly,
                onTap: onTap,
                onChanged: (isTime || rebuildOnChange)
                    ? (_) => setModalState(() {})
                    : null,
                onSubmitted: isTime
                    ? (v) {
                        final norm = FlightReportData.normalizeTime(v);
                        if (norm != null) setModalState(() => ctrl.text = norm);
                      }
                    : null,
                style: TextStyle(
                  color: enabled ? Colors.white : Colors.white24,
                  fontSize: 12.5,
                ),
                decoration: InputDecoration(
                  labelText: label,
                  errorText: invalid ? 'Format hh:mm invalide' : null,
                  labelStyle: const TextStyle(color: Colors.white54, fontSize: 11),
                  filled: true,
                  fillColor: enabled
                      ? Colors.white.withOpacity(0.06)
                      : Colors.white.withOpacity(0.02),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
          );
        }

        return AlertDialog(
          backgroundColor: const Color(0xFF16122D),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Row(
            children: [
              const Icon(Icons.flight_takeoff, color: Color(0xFF38BDF8), size: 20),
              const SizedBox(width: 8),
              const Text(
                'Initialisation Vol',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF38BDF8).withOpacity(0.14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  city,
                  style: const TextStyle(
                    color: Color(0xFF7DD3FC),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 470,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Type d’opération',
                    style: TextStyle(color: Colors.white54, fontSize: 11),
                  ),
                  const SizedBox(height: 6),
                  SegmentedButton<FlightOpMode>(
                    segments: const [
                      ButtonSegment(
                        value: FlightOpMode.turnaround,
                        label: Text('Turnaround', style: TextStyle(fontSize: 11)),
                      ),
                      ButtonSegment(
                        value: FlightOpMode.departureOnly,
                        label: Text('Départ Only', style: TextStyle(fontSize: 11)),
                      ),
                      ButtonSegment(
                        value: FlightOpMode.arrivalOnly,
                        label: Text('Arrivée Only', style: TextStyle(fontSize: 11)),
                      ),
                    ],
                    selected: {mode},
                    onSelectionChanged: (s) => setModalState(() => mode = s.first),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      field(
                        'N° de Vol *',
                        numCtrl,
                        width: fullInitAccess ? 210 : 230,
                        rebuildOnChange: true,
                      ),
                      field(
                        'Date (Calendrier)',
                        dateCtrl,
                        width: fullInitAccess ? 200 : 190,
                        readOnly: true,
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate:
                                DateTime.tryParse(dateCtrl.text) ?? DateTime.now(),
                            firstDate: DateTime(2023),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null) {
                            setModalState(() {
                              dateCtrl.text =
                                  '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                            });
                          }
                        },
                      ),
                      if (fullInitAccess) ...[
                        field('Type Avion', typeCtrl, width: 210),
                        field('Immatriculation', regCtrl, width: 200),
                        field('Routing', routeCtrl, width: 210),
                        field('Parking', parkCtrl, width: 200),
                        field('STA', staCtrl,
                            enabled: arrActive, isTime: true, width: 210),
                        field('STD', stdCtrl,
                            enabled: depActive, isTime: true, width: 200),
                      ],
                    ],
                  ),
                  if (similarFlights.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withOpacity(0.14),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFFFBBF24).withOpacity(0.75),
                          width: 1.0,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.warning_amber_rounded,
                                  color: Color(0xFFFBBF24), size: 16),
                              SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Vol similaire déjà créé — évitez une erreur de frappe',
                                  style: TextStyle(
                                    color: Color(0xFFFDE68A),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ...similarFlights.take(3).map((row) {
                            final rNum = (row['flight_number'] ?? '').toString();
                            final rMode = (row['op_mode'] ?? 'turnaround').toString();
                            final flags = serviceFlagsForRow(row);
                            return Padding(
                              padding: const EdgeInsets.only(top: 5),
                              child: Row(
                                children: [
                                  Icon(opModeIcon(rMode),
                                      size: 13, color: const Color(0xFFFCD34D)),
                                  const SizedBox(width: 6),
                                  Text(
                                    rNum,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  miniServicePill('Pass', flags['Pass'] == true),
                                  const SizedBox(width: 3),
                                  miniServicePill('Ops', flags['Ops'] == true),
                                  const SizedBox(width: 3),
                                  miniServicePill('Piste', flags['Piste'] == true),
                                  const Spacer(),
                                  ElevatedButton(
                                    onPressed: () => applyExistingRowAndClose(ctx, row),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFFF59E0B),
                                      foregroundColor: const Color(0xFF0F172A),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 4),
                                      minimumSize: const Size(0, 26),
                                      textStyle: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    child: const Text('Rejoindre'),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.04),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white12, width: 0.8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.link_rounded,
                                color: Color(0xFF38BDF8), size: 15),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Rejoindre un vol existant ($pickedDate)',
                                style: const TextStyle(
                                  color: Color(0xFFBAE6FD),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (loadingDossiers)
                              const SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.8,
                                  color: Color(0xFF38BDF8),
                                ),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF38BDF8).withOpacity(0.16),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${existingForDate.length}',
                                  style: const TextStyle(
                                    color: Color(0xFF7DD3FC),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        if (loadingDossiers)
                          const Text(
                            'Chargement des vols déjà ouverts...',
                            style: TextStyle(color: Colors.white38, fontSize: 10.5),
                          )
                        else if (existingForDate.isEmpty)
                          const Text(
                            'Aucun vol créé pour cette date. Saisissez le N° de vol ci-dessus pour ouvrir le dossier.',
                            style: TextStyle(color: Colors.white38, fontSize: 10.5),
                          )
                        else
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 146),
                            child: ListView.separated(
                              shrinkWrap: true,
                              itemCount: existingForDate.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 5),
                              itemBuilder: (_, idx) {
                                final row = existingForDate[idx];
                                final rNum = (row['flight_number'] ?? '').toString();
                                final rMode =
                                    (row['op_mode'] ?? 'turnaround').toString();
                                final flags = serviceFlagsForRow(row);
                                final isExact = typedNum.isNotEmpty &&
                                    FlightReportData.compactFlightNumber(rNum) ==
                                        FlightReportData.compactFlightNumber(typedNum);
                                return InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () => applyExistingRowAndClose(ctx, row),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 9, vertical: 7),
                                    decoration: BoxDecoration(
                                      color: isExact
                                          ? const Color(0xFF0284C7).withOpacity(0.24)
                                          : Colors.white.withOpacity(0.05),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: isExact
                                            ? const Color(0xFF38BDF8)
                                            : Colors.white12,
                                        width: isExact ? 1.1 : 0.7,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(opModeIcon(rMode),
                                            size: 14, color: const Color(0xFF7DD3FC)),
                                        const SizedBox(width: 7),
                                        Expanded(
                                          child: Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  rNum,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                opModeShortLabel(rMode),
                                                style: const TextStyle(
                                                  color: Colors.white54,
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        miniServicePill('Pass', flags['Pass'] == true),
                                        const SizedBox(width: 3),
                                        miniServicePill('Ops', flags['Ops'] == true),
                                        const SizedBox(width: 3),
                                        miniServicePill('Piste', flags['Piste'] == true),
                                        const SizedBox(width: 7),
                                        const Icon(Icons.arrow_forward_ios_rounded,
                                            size: 11, color: Color(0xFF38BDF8)),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (!fullInitAccess) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'Les infos avion (Type, Immat, Routing, Parking, STA/STD) sont renseignées par Opérations.',
                      style: TextStyle(color: Colors.white38, fontSize: 10.5),
                    ),
                  ],
                  if (validationError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      validationError!,
                      style: const TextStyle(
                        color: Colors.redAccent,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              style: ButtonStyle(
                foregroundColor: WidgetStateProperty.all(Colors.white54),
                side: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.focused)) {
                    return const BorderSide(color: Color(0xFFFBBF24), width: 1.8);
                  }
                  return BorderSide.none;
                }),
              ),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler'),
            ),
            OutlinedButton(
              style: ButtonStyle(
                foregroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.focused)) {
                    return Colors.white;
                  }
                  return const Color(0xFFE2E8F0);
                }),
                backgroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.focused)) {
                    return Colors.white.withOpacity(0.14);
                  }
                  return Colors.transparent;
                }),
                side: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.focused)) {
                    return const BorderSide(color: Color(0xFFFBBF24), width: 2.0);
                  }
                  return const BorderSide(color: Colors.white24);
                }),
              ),
              onPressed: () {
                current.applyOpMode(mode);
                Navigator.pop(ctx, current);
              },
              child: const Text('Ignorer et continuer'),
            ),
            ElevatedButton.icon(
              icon: const Icon(Icons.check_circle_outline, size: 16),
              label: const Text('Valider & Ouvrir'),
              style: ButtonStyle(
                backgroundColor: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.focused)) {
                    return const Color(0xFF0EA5E9);
                  }
                  if (states.contains(WidgetState.hovered)) {
                    return const Color(0xFF0369A1);
                  }
                  return const Color(0xFF0284C7);
                }),
                foregroundColor: WidgetStateProperty.all(Colors.white),
                elevation: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.focused) ? 8 : 2,
                ),
                side: WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.focused)) {
                    return const BorderSide(color: Color(0xFFFBBF24), width: 2.5);
                  }
                  return BorderSide.none;
                }),
              ),
              onPressed: () async {
                final cleanNum = numCtrl.text.trim().toUpperCase();
                final cleanDate =
                    FlightReportData.normalizeFlightDate(dateCtrl.text.trim());
                if (cleanNum.isEmpty || cleanDate.isEmpty) {
                  setModalState(() {
                    validationError =
                        'Veuillez renseigner le N° de Vol et la Date avant de continuer.';
                  });
                  return;
                }

                // Contrôle renforcé (Option 2) avant ouverture d'un vol au N° proche
                final nearMatches = FlightReportData.findSimilarDossiers(
                  flightNumber: cleanNum,
                  flightDate: cleanDate,
                  ville: city,
                  dossiers: stationDossiers,
                );
                if (nearMatches.isNotEmpty) {
                  final firstMatch = nearMatches.first;
                  final firstNum =
                      (firstMatch['flight_number'] ?? '').toString().trim();
                  final decision = await showDialog<String>(
                    context: ctx,
                    builder: (dCtx) => AlertDialog(
                      backgroundColor: const Color(0xFF16122D),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      title: const Row(
                        children: [
                          Icon(Icons.warning_amber_rounded,
                              color: Color(0xFFFBBF24), size: 20),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Contrôle doublon détecté',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      content: Text(
                        'Vous avez saisi « $cleanNum », très proche du vol existant « $firstNum » le $cleanDate.\n\nSouhaitez-vous rejoindre le dossier existant pour synchroniser les services ?',
                        style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dCtx, 'cancel'),
                          child: const Text('Corriger',
                              style: TextStyle(color: Colors.white54)),
                        ),
                        OutlinedButton(
                          onPressed: () => Navigator.pop(dCtx, 'create'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white70,
                            side: const BorderSide(color: Colors.white24),
                          ),
                          child: const Text('Créer quand même'),
                        ),
                        ElevatedButton(
                          onPressed: () => Navigator.pop(dCtx, 'join'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFF59E0B),
                            foregroundColor: const Color(0xFF0F172A),
                          ),
                          child: Text('Rejoindre $firstNum'),
                        ),
                      ],
                    ),
                  );
                  if (!ctx.mounted) return;
                  if (decision == null || decision == 'cancel') return;
                  if (decision == 'join') {
                    applyExistingRowAndClose(ctx, firstMatch);
                    return;
                  }
                }

                current.applyOpMode(mode);
                current.flightNumber = cleanNum;
                current.flightDate = cleanDate;
                if (fullInitAccess) {
                  current.aircraftType = typeCtrl.text.trim();
                  current.registration = regCtrl.text.trim();
                  current.routing = routeCtrl.text.trim();
                  current.parkingStand = parkCtrl.text.trim();
                  current.sta = arrActive
                      ? (FlightReportData.normalizeTime(staCtrl.text) ?? staCtrl.text.trim())
                      : 'N/A';
                  current.std = depActive
                      ? (FlightReportData.normalizeTime(stdCtrl.text) ?? stdCtrl.text.trim())
                      : 'N/A';
                }
                Navigator.pop(ctx, current);
              },
            ),
          ],
        );
      },
    ),
  );
}

class _ModuleCard extends StatefulWidget {
  final String title;
  final String subtitle;
  final String badge;
  final IconData icon;
  final Color accentColor;
  final bool enabled;
  final VoidCallback onTap;

  const _ModuleCard({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.icon,
    required this.accentColor,
    required this.enabled,
    required this.onTap,
  });

  @override
  State<_ModuleCard> createState() => _ModuleCardState();
}

class _ModuleCardState extends State<_ModuleCard> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scale = !widget.enabled ? 1.0 : (_pressed ? 0.94 : (_hovered ? 1.03 : 1.0));
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        onTapDown: widget.enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: widget.enabled
            ? (_) {
                setState(() => _pressed = false);
                widget.onTap();
              }
            : null,
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: scale,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutBack,
          child: Opacity(
            opacity: widget.enabled ? 1.0 : 0.45,
            child: Container(
              width: 340,
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: const Color(0xFF16122D),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: _hovered && widget.enabled
                      ? widget.accentColor
                      : widget.accentColor.withOpacity(0.35),
                  width: _hovered && widget.enabled ? 1.8 : 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: widget.accentColor.withOpacity(_hovered ? 0.22 : 0.08),
                    blurRadius: 28,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: widget.accentColor.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(widget.icon, color: widget.accentColor, size: 30),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: widget.accentColor.withOpacity(0.14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          widget.badge,
                          style: TextStyle(
                            color: widget.accentColor,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Text(
                    widget.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.subtitle,
                    style: const TextStyle(color: Colors.white60, fontSize: 13, height: 1.4),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Text(
                        widget.enabled ? 'Ouvrir le module' : 'Accès non autorisé',
                        style: TextStyle(
                          color: widget.enabled ? widget.accentColor : Colors.white38,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        widget.enabled ? Icons.arrow_forward_rounded : Icons.lock_outline,
                        color: widget.enabled ? widget.accentColor : Colors.white38,
                        size: 16,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
