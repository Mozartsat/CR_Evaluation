import 'package:flutter/material.dart';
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
Future<FlightReportData?> showFlightInitDialog(
  BuildContext context,
  FlightReportData current,
) {
  FlightOpMode mode = current.opMode;
  final profile = AuthManager.flightReportProfile;
  final bool fullInitAccess = profile == 'supops' || profile == 'rep_dex';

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

  return showDialog<FlightReportData>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final depActive = mode != FlightOpMode.arrivalOnly;
        final arrActive = mode != FlightOpMode.departureOnly;

        Widget field(
          String label,
          TextEditingController ctrl, {
          bool enabled = true,
          bool readOnly = false,
          bool isTime = false,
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
                onChanged: isTime ? (_) => setModalState(() {}) : null,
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
          title: const Row(
            children: [
              Icon(Icons.flight_takeoff, color: Color(0xFF38BDF8), size: 20),
              SizedBox(width: 8),
              Text(
                'Initialisation Vol',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 440,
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
                        width: fullInitAccess ? 190 : 210,
                      ),
                      field(
                        'Date (Calendrier)',
                        dateCtrl,
                        width: fullInitAccess ? 190 : 180,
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
                        field('Type Avion', typeCtrl),
                        field('Immatriculation', regCtrl),
                        field('Routing', routeCtrl),
                        field('Parking', parkCtrl),
                        field('STA', staCtrl, enabled: arrActive, isTime: true),
                        field('STD', stdCtrl, enabled: depActive, isTime: true),
                      ],
                    ],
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
              onPressed: () {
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
