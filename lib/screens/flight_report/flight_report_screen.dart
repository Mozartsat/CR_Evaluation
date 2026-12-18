import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../auth_manager.dart';
import '../../models/flight_report_model.dart';
import '../../services/flight_report_pdf_service.dart';
import '../module_selector_screen.dart';

class FlightReportScreen extends StatefulWidget {
  final FlightReportData? initialData;
  const FlightReportScreen({super.key, this.initialData});

  @override
  State<FlightReportScreen> createState() => _FlightReportScreenState();
}

class _FlightReportScreenState extends State<FlightReportScreen> {
  static const Color _bgPage = Color(0xFFF3EFE6);
  static const Color _bgCard = Color(0xFFFFFFFF);
  static const Color _navy = Color(0xFF0F2942);
  static const Color _steelBlue = Color(0xFF1E3A5F);
  static const Color _passageBlue = Color(0xFF0C4A6E);
  static const Color _opsTeal = Color(0xFF134E4A);
  static const Color _pisteIndigo = Color(0xFF312E81);
  static const Color _dlSlate = Color(0xFF1E293B);
  static const Color _skyBg = Color(0xFFE0F2FE);
  static const Color _border = Color(0xFFCBD5E1);
  static const Color _textMain = Color(0xFF0F172A);
  static const Color _textMuted = Color(0xFF475569);

  static const double _kAlignedWidth = 114;

  late FlightReportData _report;
  late String _selectedCity;
  bool _loading = true;
  bool _saving = false;
  bool _showRightPanel = true;
  int _sessionEpoch = 0;

  String? _loadedReportKey;
  List<String> _loadedSourceKeys = [];
  String? _expandedDateKey;
  RealtimeChannel? _realtimeChannel;
  Map<String, dynamic> _lastSyncedJson = {};

  List<Map<String, dynamic>> _savedDossiers = [];
  List<String> _ssrOptions = [
    'NIL',
    'WCHR',
    'WCHS',
    'WCHC',
    'UMNR',
    'BLND',
    'DEAF',
    'DEPA',
    'DEPU',
    'MEDA',
    'PETC',
    'STCR',
  ];
  Set<String> _hiddenFields = {};
  final Set<String> _dirtyKeys = {};

  int _slaCheckinOpenMin = 120;
  int _slaCheckinCloseMin = 40;
  int _slaBoardingStartMin = 40;

  final Map<String, TextEditingController> _controllers = {};
  final ValueNotifier<int> _statusRevision = ValueNotifier<int>(0);

  static const List<String> _kAuditOptions = [
    'ISAGO Audit Observation',
    'IOSA Ground Compliance',
    'IATA DGR Inspection',
    'Ramp Safety Audit',
    'Security Ramp Check',
  ];

  String get _profile => AuthManager.flightReportProfile;
  bool get _isAdmin => AuthManager.currentUserRole == 'admin';
  bool get _isDex =>
      AuthManager.currentUserRole == 'dex' ||
      (AuthManager.currentUserID ?? '').toUpperCase().startsWith('DEX');
  bool get _isRepOrDex => _profile == 'rep_dex';
  bool get _canExportPdf => AuthManager.canDownloadFlightReportPdf;
  bool get _canLockOrArchive => AuthManager.canLockFlightReport;

  bool get _isLockedByCurrentUser =>
      _report.lockedBy != null &&
      _report.lockedBy!.trim().isNotEmpty &&
      _report.lockedBy!.trim().toLowerCase() ==
          (AuthManager.currentUserID ?? '').trim().toLowerCase();

  /// Point 15 : verrouillé par REP => bloquant uniquement si l'utilisateur n'a pas le droit de verrouillage/déblocage
  bool get _isFormReadOnly {
    if (_report.isArchived) return true;
    if (_report.isLocked) {
      return !(_canLockOrArchive || _isLockedByCurrentUser);
    }
    return false;
  }

  bool get _canUnlock =>
      _isAdmin ||
      (_isDex &&
          (AuthManager.currentUserCity == 'ALL' ||
              AuthManager.currentUserCity == _selectedCity)) ||
      _canLockOrArchive ||
      _isLockedByCurrentUser;

  bool get _canRestore =>
      _isAdmin ||
      (_isDex &&
          (AuthManager.currentUserCity == 'ALL' ||
              AuthManager.currentUserCity == _selectedCity)) ||
      _canLockOrArchive ||
      (_report.archivedBy != null &&
          _report.archivedBy == AuthManager.currentUserID);

  @override
  void initState() {
    super.initState();
    _selectedCity = widget.initialData?.ville ??
        (AuthManager.currentUserCity == 'BZV' ? 'BZV' : 'PNR');
    final now = DateTime.now();
    final today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    _report = widget.initialData ??
        FlightReportData(ville: _selectedCity, flightDate: today);
    _report.flightDate =
        FlightReportData.normalizeFlightDate(_report.flightDate);
    if (_report.flightDate.isEmpty) _report.flightDate = today;
    _lastSyncedJson = _report.toJson();
    _bootstrap();
  }

  @override
  void dispose() {
    if (_realtimeChannel != null) {
      try {
        Supabase.instance.client.removeChannel(_realtimeChannel!);
      } catch (_) {}
      _realtimeChannel = null;
    }
    for (final c in _controllers.values) {
      c.dispose();
    }
    _statusRevision.dispose();
    super.dispose();
  }

  void _bumpStatus() {
    _statusRevision.value++;
  }

  Future<void> _bootstrap() async {
    setState(() => _loading = true);
    await Future.wait([
      _loadConfig(),
      _loadDossiersList(),
      _tryLoadMatchingReport(),
    ]);
    if (_report.flightNumber.trim().isEmpty && _visibleDossiers.isNotEmpty) {
      _applyRowToReport(_visibleDossiers.first);
    }
    _subscribeRealtime();
    if (mounted) {
      setState(() => _loading = false);
      _notifyIfLockedOrArchived();
    }
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      AuthManager.refreshCurrentUser(),
      _loadConfig(),
      _loadDossiersList(),
    ]);
    if (!mounted) return;
    if (_report.flightNumber.trim().isNotEmpty) {
      final targetCanonical = _report.canonicalKey;
      final match = _savedDossiers.cast<Map<String, dynamic>?>().firstWhere(
            (r) =>
                r != null &&
                (r['canonical_key'] == targetCanonical ||
                    (_loadedReportKey != null &&
                        r['report_key'] == _loadedReportKey)),
            orElse: () => null,
          );
      if (match != null) {
        _mergeRemoteUpdatesIntoOpenReport(match);
      }
    } else if (_visibleDossiers.isNotEmpty) {
      _applyRowToReport(_visibleDossiers.first);
    }
    if (mounted) {
      setState(() {});
      _notifyIfLockedOrArchived();
    }
  }

  void _notifyIfLockedOrArchived() {
    if (!mounted) return;
    if (!_report.isLocked && !_report.isArchived) return;
    final num = _report.flightNumber.trim().isEmpty
        ? 'ce dossier'
        : 'le dossier ${_report.flightNumber}';
    final msg = _report.isArchived
        ? 'Information : $num est archivé par ${(_report.archivedBy ?? "REP").toUpperCase()}.'
        : 'Information : $num est verrouillé par ${(_report.lockedBy ?? "REP").toUpperCase()}.';
    final bg = _report.isArchived
        ? const Color(0xFF0369A1)
        : const Color(0xFFB45309);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: bg,
            duration: const Duration(seconds: 4),
          ),
        );
    });
  }

  void _subscribeRealtime() {
    try {
      final db = Supabase.instance.client;
      if (_realtimeChannel != null) {
        try {
          db.removeChannel(_realtimeChannel!);
        } catch (_) {}
      }
      _realtimeChannel = db
          .channel(
              'flight_reports_live_${_selectedCity}_${DateTime.now().millisecondsSinceEpoch}')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'flight_reports',
            callback: (_) async {
              if (!mounted) return;
              await _loadDossiersList();
              if (!mounted) return;
              if (!_saving && _report.flightNumber.trim().isNotEmpty) {
                final targetCanonical = _report.canonicalKey;
                final match =
                    _savedDossiers.cast<Map<String, dynamic>?>().firstWhere(
                          (r) =>
                              r != null &&
                              (r['canonical_key'] == targetCanonical ||
                                  (_loadedReportKey != null &&
                                      r['report_key'] == _loadedReportKey)),
                          orElse: () => null,
                        );
                if (match != null) {
                  _mergeRemoteUpdatesIntoOpenReport(match);
                }
              }
              if (mounted) setState(() {});
            },
          )
          .subscribe();
    } catch (_) {}
  }

  void _syncMirrorsInMemory(FlightReportData d) {
    void pair(
      String a,
      String b,
      void Function(String) setA,
      void Function(String) setB,
    ) {
      final fa = a.trim().isNotEmpty && a.trim().toUpperCase() != 'N/A';
      final fb = b.trim().isNotEmpty && b.trim().toUpperCase() != 'N/A';
      if (fa && !fb) setB(a);
      if (fb && !fa) setA(b);
    }

    pair(d.topBoardingCabinReady, d.opsTopBoardingCrew,
        (x) => d.topBoardingCabinReady = x, (x) => d.opsTopBoardingCrew = x);
    pair(d.ataOnBlock, d.opsArrOnBlock, (x) => d.ataOnBlock = x,
        (x) => d.opsArrOnBlock = x);
    pair(d.atdOffBlock, d.opsDepOffBlock, (x) => d.atdOffBlock = x,
        (x) => d.opsDepOffBlock = x);
    pair(d.takeoff, d.opsDepTakeoff, (x) => d.takeoff = x,
        (x) => d.opsDepTakeoff = x);
  }

  static const Set<String> _kListPayloadKeys = {
    'intlAudits',
    'delays',
    'passageDepRemarks',
    'passageArrRemarks',
    'opsDepRemarks',
    'opsArrRemarks',
    'pisteDepRemarks',
    'pisteArrRemarks',
  };

  void _ensureDelayStateOnBlockChange() {
    if (_report.isBlockDepartureLate) {
      final delayMin = _report.blockDepartureDelayMinutes() ?? 0;
      final fmt = '$delayMin mn';
      if (_report.delays.isEmpty) {
        _report.delays.add(DelayLine(code: '', minutes: fmt, reason: ''));
        _ctrl('dl_m_0', fmt, forceSync: true);
        _ctrl('dl_r_0', '', forceSync: true);
        _dirtyKeys.add('delays');
      } else if (_report.delays.length == 1 &&
          _report.delays.first.code.trim().isEmpty &&
          _report.delays.first.reason.trim().isEmpty) {
        _report.delays.first.minutes = fmt;
        _ctrl('dl_m_0', fmt, forceSync: true);
        _dirtyKeys.add('delays');
      }
    } else if (_report.delays.length == 1 &&
        _report.delays.first.code.trim().isEmpty &&
        _report.delays.first.reason.trim().isEmpty) {
      _report.delays.clear();
      _controllers.remove('${_sessionEpoch}_dl_m_0');
      _controllers.remove('${_sessionEpoch}_dl_r_0');
    }
  }

  void _mergeRemoteUpdatesIntoOpenReport(Map<String, dynamic> row) {
    final remotePayload = Map<String, dynamic>.from(row['payload'] ?? {});
    final localJson = _report.toJson();

    for (final entry in remotePayload.entries) {
      final k = entry.key;
      final editedLocally = _dirtyKeys.contains(k) ||
          ('${localJson[k] ?? ""}' != '${_lastSyncedJson[k] ?? ""}');
      if (editedLocally) continue;

      final v = entry.value;
      if (v is List) {
        if (v.isNotEmpty || (localJson[k] as List? ?? []).isEmpty) {
          localJson[k] = v;
        }
      } else if (v is bool) {
        localJson[k] = (localJson[k] == true) || v;
      } else {
        final s = (v ?? '').toString().trim();
        if (s.isNotEmpty && s != 'N/A') {
          localJson[k] = v;
        }
      }
    }

    final updated = FlightReportData.fromJson(localJson);
    updated.ville = _selectedCity;
    updated.isLocked = row['is_locked'] == true || updated.isLocked;
    updated.lockedBy = row['locked_by']?.toString() ?? updated.lockedBy;
    updated.isArchived = row['is_archived'] == true || updated.isArchived;
    updated.archivedBy = row['archived_by']?.toString() ?? updated.archivedBy;
    _syncMirrorsInMemory(updated);

    _loadedReportKey = row['report_key']?.toString() ?? _loadedReportKey;
    _loadedSourceKeys =
        List<String>.from(row['source_keys'] ?? _loadedSourceKeys);
    _resetControllers();
    _report = updated;
    _lastSyncedJson = updated.toJson();
    _bumpStatus();
  }

  Future<void> _loadConfig() async {
    try {
      final cfg = await Supabase.instance.client
          .from('flight_report_config')
          .select()
          .eq('id', 'global')
          .maybeSingle();
      if (cfg != null) {
        final ssr = (cfg['ssr_options'] as List? ?? [])
            .map((e) => e.toString())
            .toList();
        if (!ssr.contains('NIL')) ssr.insert(0, 'NIL');
        _ssrOptions = ssr;
        _hiddenFields = (cfg['hidden_fields'] as List? ?? [])
            .map((e) => e.toString())
            .toSet();
        _slaCheckinOpenMin =
            int.tryParse((cfg['sla_checkin_open_min'] ?? 120).toString()) ??
                120;
        final parsedClose =
            int.tryParse((cfg['sla_checkin_close_min'] ?? 40).toString()) ??
                40;
        _slaCheckinCloseMin = parsedClose == 30 ? 40 : parsedClose;
        _slaBoardingStartMin =
            int.tryParse((cfg['sla_boarding_start_min'] ?? 40).toString()) ??
                40;
      }
    } catch (_) {}
  }

  Future<List<Map<String, dynamic>>> _fetchRawCityRows() async {
    final db = Supabase.instance.client;
    try {
      final rows = await db
          .from('flight_reports')
          .select(
              'report_key, ville, station, flight_date, flight_number, op_mode, is_locked, locked_by, is_archived, archived_by, updated_at, payload')
          .or('ville.eq.$_selectedCity,station.eq.$_selectedCity')
          .order('flight_date', ascending: false)
          .order('updated_at', ascending: false)
          .limit(120);
      return List<Map<String, dynamic>>.from(rows);
    } catch (_) {
      final rows = await db
          .from('flight_reports')
          .select(
              'report_key, ville, flight_date, flight_number, op_mode, is_locked, locked_by, is_archived, archived_by, updated_at, payload')
          .eq('ville', _selectedCity)
          .order('flight_date', ascending: false)
          .order('updated_at', ascending: false)
          .limit(120);
      return List<Map<String, dynamic>>.from(rows);
    }
  }

  Map<String, dynamic> _mergePayloadsForFlight(List<Map<String, dynamic>> rows) {
    // Trie du plus ancien au plus récent pour garder les valeurs les plus fraîches sans écraser les autres services
    final sorted = List<Map<String, dynamic>>.from(rows);
    sorted.sort((a, b) =>
        (a['updated_at'] ?? '').toString().compareTo((b['updated_at'] ?? '').toString()));

    final combined = <String, dynamic>{};
    bool anyLocked = false;
    String? lockedBy;
    bool anyArchived = false;
    String? archivedBy;
    bool subPass = false;
    bool subOps = false;
    bool subPiste = false;
    final List<String> sourceKeys = [];
    String bestDate = '';
    String bestFlightNum = '';
    String bestUpdated = '';
    String bestOpMode = 'turnaround';

    for (final r in sorted) {
      final rk = (r['report_key'] ?? '').toString();
      if (rk.isNotEmpty && !sourceKeys.contains(rk)) sourceKeys.add(rk);

      final rawPayload = Map<String, dynamic>.from(r['payload'] ?? {});
      final parsed = FlightReportData.fromJson(rawPayload);
      final normalizedMap = parsed.toJson();

      for (final entry in normalizedMap.entries) {
        final k = entry.key;
        final v = entry.value;
        if (_kListPayloadKeys.contains(k)) {
          if (v is List && v.isNotEmpty) {
            combined[k] = v;
          } else {
            combined.putIfAbsent(k, () => v);
          }
          continue;
        }
        if (v is bool) {
          combined[k] = (combined[k] == true) || v;
          continue;
        }
        final str = (v ?? '').toString().trim();
        final curStr = (combined[k] ?? '').toString().trim();
        if (str.isNotEmpty && str != 'N/A') {
          if (curStr.isEmpty || curStr == 'N/A' || curStr == 'NIL') {
            combined[k] = v;
          } else if (v != curStr) {
            // Plus récent gagne pour une même clé non vide
            combined[k] = v;
          }
        } else {
          combined.putIfAbsent(k, () => v);
        }
      }

      if (r['is_locked'] == true || parsed.isLocked) {
        anyLocked = true;
        lockedBy = (r['locked_by'] ?? parsed.lockedBy ?? lockedBy)?.toString();
      }
      if (r['is_archived'] == true || parsed.isArchived) {
        anyArchived = true;
        archivedBy =
            (r['archived_by'] ?? parsed.archivedBy ?? archivedBy)?.toString();
      }
      if (parsed.hasPassageData) subPass = true;
      if (parsed.hasOpsData) subOps = true;
      if (parsed.hasPisteData) subPiste = true;

      final d = FlightReportData.normalizeFlightDate(
          (r['flight_date'] ?? parsed.flightDate).toString());
      if (d.isNotEmpty) bestDate = d;
      final fn = (r['flight_number'] ?? parsed.flightNumber).toString().trim();
      if (fn.isNotEmpty && fn != 'N/A') bestFlightNum = fn;
      final up = (r['updated_at'] ?? '').toString();
      if (up.compareTo(bestUpdated) >= 0) {
        bestUpdated = up;
        bestOpMode = (r['op_mode'] ?? parsed.opMode.name).toString();
      }
    }

    combined['isLocked'] = anyLocked;
    combined['lockedBy'] = lockedBy;
    combined['isArchived'] = anyArchived;
    combined['archivedBy'] = archivedBy;
    combined['submittedByPassage'] = subPass;
    combined['submittedByOps'] = subOps;
    combined['submittedByPiste'] = subPiste;
    if (bestDate.isNotEmpty) combined['flightDate'] = bestDate;
    if (bestFlightNum.isNotEmpty) combined['flightNumber'] = bestFlightNum;
    combined['ville'] = _selectedCity;
    combined['opMode'] = bestOpMode;

    final canonical = FlightReportData.canonicalReportKey(
      flightDate: bestDate,
      ville: _selectedCity,
      flightNumber: bestFlightNum,
    );

    return {
      'report_key': sourceKeys.contains(canonical) ? canonical : sourceKeys.last,
      'canonical_key': canonical,
      'source_keys': sourceKeys,
      'ville': _selectedCity,
      'flight_date': bestDate,
      'flight_number': bestFlightNum.isEmpty ? 'N/A' : bestFlightNum,
      'op_mode': bestOpMode,
      'is_locked': anyLocked,
      'locked_by': lockedBy,
      'is_archived': anyArchived,
      'archived_by': archivedBy,
      'updated_at': bestUpdated,
      'payload': combined,
    };
  }

  Future<void> _loadDossiersList() async {
    try {
      final rawRows = await _fetchRawCityRows();
      final Map<String, List<Map<String, dynamic>>> grouped = {};

      for (final row in rawRows) {
        final payload = Map<String, dynamic>.from(row['payload'] ?? {});
        final d = FlightReportData.normalizeFlightDate(
            (row['flight_date'] ?? payload['flightDate'] ?? '').toString());
        final fn =
            (row['flight_number'] ?? payload['flightNumber'] ?? '').toString();
        final cKey = FlightReportData.canonicalReportKey(
          flightDate: d,
          ville: _selectedCity,
          flightNumber: fn,
        );
        grouped.putIfAbsent(cKey, () => []).add(row);
      }

      final combinedList = <Map<String, dynamic>>[];
      for (final entry in grouped.entries) {
        combinedList.add(_mergePayloadsForFlight(entry.value));
      }

      combinedList.sort((a, b) {
        final dc = (b['flight_date'] ?? '')
            .toString()
            .compareTo((a['flight_date'] ?? '').toString());
        if (dc != 0) return dc;
        return (b['updated_at'] ?? '')
            .toString()
            .compareTo((a['updated_at'] ?? '').toString());
      });

      _savedDossiers = combinedList;
    } catch (_) {}
  }

  Future<void> _tryLoadMatchingReport() async {
    if (_report.flightNumber.trim().isEmpty) return;
    final targetCanonical = _report.canonicalKey;
    final match = _savedDossiers.cast<Map<String, dynamic>?>().firstWhere(
          (r) =>
              r != null &&
              (r['canonical_key'] == targetCanonical ||
                  r['report_key'] == _reportKey),
          orElse: () => null,
        );
    if (match != null) {
      _applyRowToReport(match);
    }
  }

  String _dateKeyForRow(Map<String, dynamic> row) {
    final dateStr = (row['flight_date'] ?? '').toString().trim();
    return dateStr.isEmpty ? 'Sans date' : dateStr;
  }

  void _applyRowToReport(Map<String, dynamic> row, {bool expandDate = false}) {
    final payload = Map<String, dynamic>.from(row['payload'] ?? {});
    final d = FlightReportData.fromJson(payload);
    d.ville = _selectedCity;
    d.isLocked = row['is_locked'] == true || d.isLocked;
    d.lockedBy = row['locked_by']?.toString() ?? d.lockedBy;
    d.isArchived = row['is_archived'] == true || d.isArchived;
    d.archivedBy = row['archived_by']?.toString() ?? d.archivedBy;
    _syncMirrorsInMemory(d);
    _loadedReportKey = row['report_key']?.toString();
    _loadedSourceKeys = List<String>.from(row['source_keys'] ??
        [if (_loadedReportKey != null) _loadedReportKey!]);
    if (expandDate) {
      _expandedDateKey = _dateKeyForRow(row);
    }
    _dirtyKeys.clear();
    _resetControllers();
    _report = d;
    _lastSyncedJson = d.toJson();
    _bumpStatus();
  }

  void _resetToBlankReport({bool collapseDates = false}) {
    final now = DateTime.now();
    final today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    _loadedReportKey = null;
    _loadedSourceKeys = [];
    if (collapseDates) {
      _expandedDateKey = null;
    }
    _dirtyKeys.clear();
    _resetControllers();
    _report = FlightReportData(ville: _selectedCity, flightDate: today);
    _lastSyncedJson = _report.toJson();
    _bumpStatus();
  }

  TextEditingController _ctrl(String fieldKey, String value,
      {bool forceSync = false}) {
    final fullKey = '${_sessionEpoch}_$fieldKey';
    final existing = _controllers[fullKey];
    if (existing != null) {
      if (forceSync && existing.text != value) existing.text = value;
      return existing;
    }
    final c = TextEditingController(text: value);
    _controllers[fullKey] = c;
    return c;
  }

  void _resetControllers() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    _controllers.clear();
    _sessionEpoch++;
  }

  String get _reportKey => FlightReportData.canonicalReportKey(
        flightDate: _report.flightDate,
        ville: _selectedCity,
        flightNumber: _report.flightNumber,
      );

  void _syncPair(
    String partnerKey,
    String partnerCtrlKey,
    String val,
    void Function(String) assignPartner,
  ) {
    assignPartner(val);
    _ctrl(partnerCtrlKey, val, forceSync: true);
    _dirtyKeys.add(partnerKey);
  }

  Future<void> _upsertReportRow({
    required String targetKey,
    required FlightReportData data,
    required Map<String, dynamic> payload,
  }) async {
    final db = Supabase.instance.client;
    final cleanDate = FlightReportData.normalizeFlightDate(data.flightDate);
    final cleanNum = data.flightNumber.trim().isEmpty
        ? 'N/A'
        : data.flightNumber.trim().toUpperCase();

    final record = {
      'report_key': targetKey,
      'ville': _selectedCity,
      'station': _selectedCity,
      'flight_date': cleanDate,
      'flight_number': cleanNum,
      'op_mode': data.opMode.name,
      'payload': payload,
      'completion': data.sectionCompletionMap(
        hidden: _hiddenFields,
        slaOpenMin: _slaCheckinOpenMin,
        slaCloseMin: _slaCheckinCloseMin,
      ),
      'is_locked': data.isLocked,
      'locked_by': data.lockedBy,
      'is_archived': data.isArchived,
      'archived_by': data.archivedBy,
      'updated_by': AuthManager.currentUserID ?? 'unknown',
      'updated_at': DateTime.now().toIso8601String(),
    };

    try {
      await db.from('flight_reports').upsert(record, onConflict: 'report_key');
    } catch (_) {
      final fallback = Map<String, dynamic>.from(record)..remove('station');
      await db.from('flight_reports').upsert(fallback, onConflict: 'report_key');
    }
  }

  Future<void> _saveReport() => _persistReport(partial: false);

  Future<void> _validatePartialTurnaround() => _persistReport(partial: true);

  Future<void> _persistReport({required bool partial}) async {
    _report.normalizeAllTimesInPlace();
    _report.ville = _selectedCity;

    // Garde-fou Vol + Date obligatoire
    if (_report.flightNumber.trim().isEmpty || _report.flightDate.trim().isEmpty) {
      final updated = await showFlightInitDialog(
        context,
        _report,
        existingDossiers: _savedDossiers,
      );
      if (updated != null && mounted) {
        setState(() {
          _resetControllers();
          _report = updated;
          _report.ville = _selectedCity;
          _bumpStatus();
        });
      }
      return;
    }

    if (_isFormReadOnly) return;

    String partialSuccessMsg = '';
    if (partial) {
      final arrMissing = _report.missingFieldsForArrivalPhase(
        _profile,
        hidden: _hiddenFields,
        slaOpenMin: _slaCheckinOpenMin,
        slaCloseMin: _slaCheckinCloseMin,
      );
      final depMissing = _report.missingFieldsForDeparturePhase(
        _profile,
        hidden: _hiddenFields,
        slaOpenMin: _slaCheckinOpenMin,
        slaCloseMin: _slaCheckinCloseMin,
      );
      final arrOk = arrMissing.isEmpty;
      final depOk = depMissing.isEmpty;

      if (!arrOk && !depOk) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Complétez entièrement un volet avant de valider : Arrivée (${arrMissing.length} manquant(s)) ou Départ (${depMissing.length} manquant(s)).',
            ),
            backgroundColor: const Color(0xFFB45309),
            duration: const Duration(seconds: 4),
          ),
        );
        return;
      }

      if (arrOk && depOk) {
        partialSuccessMsg =
            'Volets Arrivée & Départ mémorisés. Utilisez Enregistrer pour clôturer.';
      } else if (arrOk) {
        partialSuccessMsg =
            'Volet Arrivée validé et mémorisé — le volet Départ pourra être complété plus tard.';
      } else {
        partialSuccessMsg =
            'Volet Départ validé et mémorisé — le volet Arrivée pourra être complété plus tard.';
      }
    } else {
      final missing = _report.missingFieldsForProfile(
        _profile,
        hidden: _hiddenFields,
        slaOpenMin: _slaCheckinOpenMin,
        slaCloseMin: _slaCheckinCloseMin,
      );
      if (missing.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Champs requis manquants (${missing.length}) : ${missing.take(5).join(", ")}${missing.length > 5 ? "..." : ""}',
            ),
            backgroundColor: const Color(0xFFB45309),
            duration: const Duration(seconds: 4),
          ),
        );
        return;
      }
    }

    setState(() => _saving = true);
    try {
      if (_profile == 'supkp') _report.submittedByPassage = true;
      if (_profile == 'supops') _report.submittedByOps = true;
      if (_profile == 'suppiste') _report.submittedByPiste = true;
      if (_profile == 'rep_dex') {
        if (_report.hasPassageData) _report.submittedByPassage = true;
        if (_report.hasOpsData) _report.submittedByOps = true;
        if (_report.hasPisteData) _report.submittedByPiste = true;
      }

      var targetKey = _reportKey;
      final local = _report.toJson();

      // Rechercher une fiche existante correspondant exactement à targetKey (date + escale + N° Vol)
      await _loadDossiersList();
      var targetGroup =
          _savedDossiers.cast<Map<String, dynamic>?>().firstWhere(
                (r) => r != null && r['canonical_key'] == targetKey,
                orElse: () => null,
              );

      // Contrôle renforcé (Option 2) : si aucun dossier exact, détecter les doublons proches (ex: inversion TLJ/TJL)
      if (targetGroup == null) {
        final similarRows = FlightReportData.findSimilarDossiers(
          flightNumber: _report.flightNumber,
          flightDate: _report.flightDate,
          ville: _selectedCity,
          dossiers: _savedDossiers,
        );
        if (similarRows.isNotEmpty) {
          if (mounted) setState(() => _saving = false);
          final firstSim = similarRows.first;
          final firstSimNum =
              (firstSim['flight_number'] ?? '').toString().trim();
          final currentNum = _report.flightNumber.trim().toUpperCase();
          final currentDate = _report.flightDate.trim();
          if (!mounted) return;
          final choice = await showDialog<String>(
            context: context,
            barrierDismissible: false,
            builder: (dCtx) {
              Widget svcTag(String lbl, bool ok) => Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: ok
                          ? const Color(0xFFDCFCE7)
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: ok
                            ? const Color(0xFF16A34A)
                            : const Color(0xFFCBD5E1),
                        width: 0.7,
                      ),
                    ),
                    child: Text(
                      lbl,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        color: ok
                            ? const Color(0xFF15803D)
                            : const Color(0xFF64748B),
                      ),
                    ),
                  );
              return AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                title: const Row(
                  children: [
                    Icon(Icons.warning_amber_rounded,
                        color: Color(0xFFD97706), size: 22),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Contrôle doublon détecté',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: _navy,
                        ),
                      ),
                    ),
                  ],
                ),
                content: SizedBox(
                  width: 440,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Le numéro saisi « $currentNum » est très proche d’un dossier déjà ouvert le $currentDate. Souhaitez-vous fusionner votre saisie dans ce dossier existant ?',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF334155),
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...similarRows.take(3).map((sr) {
                        final sNum = (sr['flight_number'] ?? '').toString();
                        final sMode =
                            (sr['op_mode'] ?? 'turnaround').toString();
                        final sParsed = FlightReportData.fromJson(
                          Map<String, dynamic>.from(sr['payload'] ?? {}),
                        );
                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: const Color(0xFFF59E0B),
                              width: 0.9,
                            ),
                          ),
                          child: Row(
                            children: [
                              _opModeIcons(sMode),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  sNum,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: _navy,
                                  ),
                                ),
                              ),
                              svcTag('Pass', sParsed.hasPassageData),
                              const SizedBox(width: 4),
                              svcTag('Ops', sParsed.hasOpsData),
                              const SizedBox(width: 4),
                              svcTag('Piste', sParsed.hasPisteData),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dCtx, 'cancel'),
                    child: const Text('Annuler'),
                  ),
                  OutlinedButton(
                    onPressed: () => Navigator.pop(dCtx, 'create'),
                    child: const Text('Créer quand même'),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => Navigator.pop(dCtx, 'join'),
                    icon: const Icon(Icons.link_rounded, size: 16),
                    label: Text('Rejoindre $firstSimNum'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD97706),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              );
            },
          );
          if (choice == null || choice == 'cancel') return;
          if (mounted) setState(() => _saving = true);
          if (choice == 'join') {
            _report.flightNumber = firstSimNum;
            local['flightNumber'] = firstSimNum;
            targetKey = (firstSim['canonical_key'] ??
                    FlightReportData.canonicalReportKey(
                      flightDate: _report.flightDate,
                      ville: _selectedCity,
                      flightNumber: firstSimNum,
                    ))
                .toString();
            targetGroup = firstSim;
          }
        }
      }

      Map<String, dynamic> merged;
      final keysToCleanup = <String>{..._loadedSourceKeys};

      if (_profile != 'rep_dex') {
        // Isolation stricte par service pour ne jamais contaminer les autres services (même sur un nouveau vol)
        final base = targetGroup != null
            ? Map<String, dynamic>.from(targetGroup['payload'] ?? {})
            : FlightReportData(
                opMode: _report.opMode,
                ville: _selectedCity,
                flightDate: _report.flightDate,
                flightNumber: _report.flightNumber,
              ).toJson();
        if (targetGroup != null) {
          keysToCleanup
              .addAll(List<String>.from(targetGroup['source_keys'] ?? const []));
        }
        final allowed = _ownKeysForProfile(_profile);
        for (final k in allowed) {
          final localVal = local[k];
          if (localVal is List) {
            if (_dirtyKeys.contains(k) || localVal.isNotEmpty) {
              base[k] = localVal;
            }
          } else if (_dirtyKeys.contains(k) ||
              localVal == true ||
              (localVal != null && localVal.toString().trim().isNotEmpty)) {
            base[k] = localVal;
          }
        }
        base['ville'] = _selectedCity;
        base['flightDate'] = _report.flightDate;
        base['flightNumber'] = _report.flightNumber;
        base['opMode'] = _report.opMode.name;
        base['isLocked'] = _report.isLocked || (base['isLocked'] == true);
        base['lockedBy'] = _report.lockedBy ?? base['lockedBy'];
        base['isArchived'] = _report.isArchived || (base['isArchived'] == true);
        base['archivedBy'] = _report.archivedBy ?? base['archivedBy'];
        merged = base;
      } else if (partial && targetGroup != null) {
        // Sauvegarde partielle REP/DEX/Admin : préserver les valeurs déjà renseignées de l'autre volet
        keysToCleanup
            .addAll(List<String>.from(targetGroup['source_keys'] ?? const []));
        final base = Map<String, dynamic>.from(targetGroup['payload'] ?? {});
        for (final entry in local.entries) {
          final k = entry.key;
          final v = entry.value;
          if (_kListPayloadKeys.contains(k)) {
            if (_dirtyKeys.contains(k) || (v is List && v.isNotEmpty)) {
              base[k] = v;
            }
          } else if (v is bool) {
            base[k] = (base[k] == true) || v;
          } else if (_dirtyKeys.contains(k) ||
              (v != null && v.toString().trim().isNotEmpty && v.toString().trim() != 'N/A')) {
            base[k] = v;
          }
        }
        base['ville'] = _selectedCity;
        base['flightDate'] = _report.flightDate;
        base['flightNumber'] = _report.flightNumber;
        base['opMode'] = _report.opMode.name;
        merged = base;
      } else if (targetGroup != null &&
          _loadedReportKey != null &&
          targetGroup['report_key'] != _loadedReportKey) {
        // Réconciliation REP/DEX/Admin lors d'une correction de N° de vol vers un vol déjà existant
        keysToCleanup
            .addAll(List<String>.from(targetGroup['source_keys'] ?? const []));
        final base = Map<String, dynamic>.from(targetGroup['payload'] ?? {});
        for (final entry in local.entries) {
          final k = entry.key;
          final v = entry.value;
          if (_kListPayloadKeys.contains(k)) {
            if (v is List && v.isNotEmpty) base[k] = v;
          } else if (v is bool) {
            base[k] = (base[k] == true) || v;
          } else {
            final str = (v ?? '').toString().trim();
            if (str.isNotEmpty && str != 'N/A') {
              base[k] = v;
            }
          }
        }
        base['ville'] = _selectedCity;
        base['flightDate'] = _report.flightDate;
        base['flightNumber'] = _report.flightNumber;
        base['opMode'] = _report.opMode.name;
        merged = base;
      } else {
        if (targetGroup != null) {
          keysToCleanup
              .addAll(List<String>.from(targetGroup['source_keys'] ?? const []));
        }
        merged = Map<String, dynamic>.from(local);
      }

      final mergedReport = FlightReportData.fromJson(merged);
      await _upsertReportRow(
        targetKey: targetKey,
        data: mergedReport,
        payload: merged,
      );

      // Nettoyer d'éventuels anciens doublons (ex: clé avant renommage ou clé non compactée)
      for (final oldKey in keysToCleanup) {
        if (oldKey.isNotEmpty && oldKey != targetKey) {
          try {
            await Supabase.instance.client
                .from('flight_reports')
                .delete()
                .eq('report_key', oldKey);
          } catch (_) {}
        }
      }

      await _loadDossiersList();
      if (!mounted) return;
      if (partial) {
        final savedDate = mergedReport.flightDate.trim().isEmpty
            ? 'Sans date'
            : mergedReport.flightDate.trim();
        setState(() {
          _loadedReportKey = targetKey;
          _loadedSourceKeys = [targetKey];
          _expandedDateKey = savedDate;
          _dirtyKeys.clear();
          _report = mergedReport;
          _lastSyncedJson = mergedReport.toJson();
          _bumpStatus();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(partialSuccessMsg),
            backgroundColor: const Color(0xFF15803D),
            duration: const Duration(seconds: 4),
          ),
        );
      } else {
        setState(() => _resetToBlankReport(collapseDates: true));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Dossier enregistré dans la colonne de droite. Formulaire réinitialisé.'),
            backgroundColor: Color(0xFF15803D),
            duration: Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur sauvegarde : $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _setLockState(bool lock) async {
    if (_report.flightNumber.trim().isEmpty || _report.flightDate.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Veuillez renseigner le N° de Vol et la Date avant de verrouiller.'),
          backgroundColor: Color(0xFFB45309),
        ),
      );
      return;
    }
    try {
      _report.isLocked = lock;
      _report.lockedBy = lock ? (AuthManager.currentUserID ?? 'REP') : null;
      await _upsertReportRow(
        targetKey: _reportKey,
        data: _report,
        payload: _report.toJson(),
      );
      await _loadDossiersList();
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur : $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Future<void> _setArchiveState(bool archive) async {
    if (_report.flightNumber.trim().isEmpty || _report.flightDate.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Veuillez renseigner le N° de Vol et la Date avant d’archiver.'),
          backgroundColor: Color(0xFFB45309),
        ),
      );
      return;
    }
    try {
      _report.isArchived = archive;
      _report.archivedBy = archive ? (AuthManager.currentUserID ?? 'REP') : null;
      await _upsertReportRow(
        targetKey: _reportKey,
        data: _report,
        payload: _report.toJson(),
      );
      await _loadDossiersList();
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur : $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Future<void> _deleteDossier(Map<String, dynamic> row) async {
    final locked = row['is_locked'] == true;
    final archived = row['is_archived'] == true;
    final num = (row['flight_number'] ?? 'N/A').toString();
    final date = (row['flight_date'] ?? '').toString();

    // Point 6 : un utilisateur sans droit de verrouillage ne peut pas supprimer un dossier verrouillé ou archivé
    if (!_canLockOrArchive && (locked || archived)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            locked
                ? 'Suppression impossible : le dossier $num est verrouillé par ${(row['locked_by'] ?? 'REP').toString().toUpperCase()}.'
                : 'Suppression impossible : le dossier $num est archivé.',
          ),
          backgroundColor: const Color(0xFFB91C1C),
          duration: const Duration(seconds: 4),
        ),
      );
      return;
    }

    if (_canLockOrArchive && (locked || archived)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            locked
                ? 'Dossier $num verrouillé : déverrouillez-le avant de le supprimer.'
                : 'Dossier $num archivé : restaurez-le avant de le supprimer.',
          ),
          backgroundColor: const Color(0xFFB45309),
          duration: const Duration(seconds: 4),
        ),
      );
      return;
    }

    final confirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: Colors.white,
            title: const Text(
              'Supprimer ce dossier ?',
              style: TextStyle(color: _navy, fontSize: 15, fontWeight: FontWeight.bold),
            ),
            content: Text(
              'Voulez-vous vraiment supprimer le dossier $num ($date) ? Cette action est irréversible.',
              style: const TextStyle(color: _textMain, fontSize: 12.5),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Annuler'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFDC2626),
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Supprimer'),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirm) return;

    try {
      final keys = List<String>.from(row['source_keys'] ?? [row['report_key']]);
      for (final k in keys) {
        if (k.trim().isEmpty) continue;
        await Supabase.instance.client
            .from('flight_reports')
            .delete()
            .eq('report_key', k);
      }
      if (row['canonical_key'] == _reportKey ||
          row['report_key'] == _loadedReportKey) {
        _resetToBlankReport();
      }
      await _loadDossiersList();
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Dossier $num ($date) supprimé.'),
            backgroundColor: const Color(0xFF334155),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur suppression : $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  List<String> _ownKeysForProfile(String profile) => switch (profile) {
        'supkp' => [
            'submittedByPassage',
            'paxReserved',
            'paxDep',
            'bagsDepCount',
            'bagsDepWeight',
            'noShow',
            'ssrCount',
            'ssrCode',
            'weapCount',
            'weapCode',
            'vipCount',
            'vipCode',
            'chkAgentsSetup',
            'chkOpen',
            'chkOpenObs',
            'chkClose',
            'chkCloseObs',
            'jetbridgeSetup',
            'flightClosureSent',
            'topBoardingCabinReady',
            'paxCobusFirst',
            'paxCobusLast',
            'cobusRotationsDep',
            'cobusRotationsDepReason',
            'vipMinibusDepRequired',
            'vipMinibusDepRotations',
            'vipMinibusDepReason',
            'paxAcFirst',
            'paxAcLast',
            'pilHanded',
            'pilHandedObs',
            'passageDepRmk',
            'passageDepRemarks',
            'passageDepIncidentRequired',
            'passageDepIncidentDesc',
            'passageDepAgents',
            'arrAgentsSetup',
            'paxDeboardFirst',
            'cabinBagFirst',
            'cabinBagLast',
            'paxDeboardLast',
            'cobusRotationsArr',
            'cobusRotationsArrReason',
            'vipMinibusArrRequired',
            'vipMinibusArrRotations',
            'vipMinibusArrReason',
            'passageArrRmk',
            'passageArrRemarks',
            'passageArrIncidentRequired',
            'passageArrIncidentDesc',
            'passageArrAgents',
          ],
        'supops' => [
            'submittedByOps',
            'aircraftType',
            'registration',
            'routing',
            'parkingStand',
            'std',
            'sta',
            'atdOffBlock',
            'takeoff',
            'ataOnBlock',
            'cargoWeight',
            'mailWeight',
            'comatWeight',
            'zfw',
            'tow',
            'notocRequired',
            'apisCrew',
            'gendecSigned',
            'intlAudits',
            'opsDepAgentOnGround',
            'opsDepSetupTime',
            'opsDepCrewArrAirport',
            'opsDepFirstContactCrew',
            'opsDepFlightFolderToCrew',
            'opsDepFuelRequired',
            'opsDepFuelRequest',
            'opsDepSnpcSent',
            'opsDepSnpcArrivalTime',
            'opsFlightClosureReceived',
            'opsFlightClosureToCrew',
            'opsWeatherToCrew',
            'opsTopBoardingCrew',
            'opsBoardingToGateReader',
            'loadsheetOnboard',
            'opsCabinDoorClosedDep',
            'opsDepOffBlock',
            'opsDepTakeoff',
            'opsDepRmk',
            'opsDepRemarks',
            'opsDepIncidentRequired',
            'opsDepIncidentDesc',
            'opsDepAgents',
            'opsArrAgentOnGround',
            'opsArrSetupTime',
            'opsArrOnBlock',
            'opsArrFirstContactCrew',
            'opsArrFlightFolderToCrew',
            'paxArr',
            'opsArrFuelRequired',
            'opsArrFuelRequest',
            'opsArrSnpcSent',
            'snpcArrivalTime',
            'cabinDoorClosedArr',
            'opsArrRmk',
            'opsArrRemarks',
            'opsArrIncidentRequired',
            'opsArrIncidentDesc',
            'delays',
          ],
        'suppiste' => [
            'submittedByPiste',
            'pisteDepEqptPos',
            'pisteDepAgentsOnGround',
            'pisteDepHoldDoorOpen',
            'baggageLoadingStart',
            'baggageLoadingEnd',
            'pisteDepBagHoldCount',
            'pisteDepBagCabinCount',
            'bagSearchRequired',
            'bagSearchTime',
            'bagSearchTo',
            'gpuRequired',
            'gpuConnected',
            'gpuDepTo',
            'lavatoryDepRequired',
            'lavatoryDepTime',
            'lavatoryDepTo',
            'asuDepRequired',
            'asuDepTime',
            'asuDepTo',
            'pisteDepHoldDoorClosed',
            'pisteDepFodAfter',
            'pisteDepRmk',
            'pisteDepRemarks',
            'pisteDepIncidentRequired',
            'pisteDepIncidentDesc',
            'pisteDepAgents',
            'pisteArrAgentsOnGround',
            'pisteArrEqptPos',
            'pisteArrFodBefore',
            'pisteArrHoldDoorOpen',
            'offloadBagsStart',
            'offloadBagsEnd',
            'bagsArrCount',
            'lavatoryArrRequired',
            'lavatoryArrFrom',
            'lavatoryArrTo',
            'firstBagBelt',
            'lastBagBelt',
            'pisteArrHoldDoorClosed',
            'gpuArrRequired',
            'gpuArrTime',
            'gpuArrTo',
            'asuArrRequired',
            'asuArrTime',
            'asuArrTo',
            'pisteArrRmk',
            'pisteArrRemarks',
            'pisteArrIncidentRequired',
            'pisteArrIncidentDesc',
            'pisteArrAgents',
          ],
        _ => [],
      };

  // ---------- VISIBILITÉ ----------
  bool _canSeePart(int part) {
    switch (_profile) {
      case 'supkp':
        return part == 1 || part == 2 || part == 3 || part == 4;
      case 'supops':
        return part == 1 || part == 2 || part == 5 || part == 6 || part == 9;
      case 'suppiste':
        return part == 1 || part == 7 || part == 8;
      case 'rep_dex':
        return true;
      default:
        return false;
    }
  }

  bool get _canEditPart1 =>
      !_isFormReadOnly && (_profile == 'supops' || _profile == 'rep_dex');
  bool get _canEditPart2Passage =>
      !_isFormReadOnly && (_profile == 'supkp' || _profile == 'rep_dex');
  bool get _canEditPart2Ops =>
      !_isFormReadOnly && (_profile == 'supops' || _profile == 'rep_dex');
  bool get _canEditOps =>
      !_isFormReadOnly && (_profile == 'supops' || _profile == 'rep_dex');
  bool get _canEditPiste =>
      !_isFormReadOnly && (_profile == 'suppiste' || _profile == 'rep_dex');
  bool get _canEditPassage =>
      !_isFormReadOnly && (_profile == 'supkp' || _profile == 'rep_dex');
  bool _isHidden(String fieldId) => _hiddenFields.contains(fieldId);

  List<Map<String, dynamic>> get _visibleDossiers {
    return _savedDossiers.where((row) {
      final p = Map<String, dynamic>.from(row['payload'] ?? {});
      final d = FlightReportData.fromJson(p);
      switch (_profile) {
        case 'supkp':
          return d.hasPassageData;
        case 'supops':
          return d.hasOpsData;
        case 'suppiste':
          return d.hasPisteData;
        case 'rep_dex':
          return true;
        default:
          return false;
      }
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData.light().copyWith(
        scaffoldBackgroundColor: _bgPage,
        colorScheme: const ColorScheme.light(primary: _navy, secondary: _steelBlue),
        textTheme: ThemeData.light()
            .textTheme
            .apply(bodyColor: _textMain, displayColor: _textMain),
      ),
      child: Scaffold(
        backgroundColor: _bgPage,
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(44),
          child: AppBar(
            backgroundColor: _navy,
            foregroundColor: Colors.white,
            elevation: 1,
            titleSpacing: 4,
            leading: _BounceTap(
              onTap: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const ModuleSelectorScreen()),
              ),
              child: const Tooltip(
                message: 'Changer de module',
                child: Padding(
                  padding: EdgeInsets.all(10),
                  child: Icon(Icons.apps_rounded, size: 18, color: Colors.white),
                ),
              ),
            ),
            title: Row(children: [
              const Icon(Icons.flight_takeoff, color: Color(0xFFFBBF24), size: 16),
              const SizedBox(width: 6),
              Text(
                'FLIGHT REPORT · $_selectedCity',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  AuthManager.currentUserID ?? '',
                  style: const TextStyle(
                    color: Color(0xFFE0F2FE),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _topPill(
                          Icons.edit_calendar_outlined,
                          'Initialisation Vol',
                          Colors.white.withOpacity(0.14),
                          Colors.white,
                          () async {
                            final now = DateTime.now();
                            final today =
                                '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
                            final draftSource = _isFormReadOnly
                                ? FlightReportData(
                                    ville: _selectedCity,
                                    flightDate: today,
                                  )
                                : FlightReportData.fromJson(_report.toJson());
                            final updated = await showFlightInitDialog(
                              context,
                              draftSource,
                              existingDossiers: _savedDossiers,
                            );
                            if (updated == null || !mounted) return;
                            updated.ville = _selectedCity;

                            final match = _savedDossiers
                                .cast<Map<String, dynamic>?>()
                                .firstWhere(
                                  (r) =>
                                      r != null &&
                                      r['canonical_key'] == updated.canonicalKey,
                                  orElse: () => null,
                                );

                            setState(() {
                              if (match != null &&
                                  (_loadedReportKey == null || _isFormReadOnly)) {
                                _applyRowToReport(match, expandDate: true);
                                _report.applyOpMode(updated.opMode);
                                _resetControllers();
                                _bumpStatus();
                              } else {
                                if (_isFormReadOnly) {
                                  _loadedReportKey = null;
                                  _loadedSourceKeys = [];
                                  _dirtyKeys.clear();
                                }
                                _resetControllers();
                                _report = updated;
                                _lastSyncedJson = _report.toJson();
                                _bumpStatus();
                              }
                            });
                          },
                        ),
                        const SizedBox(width: 4),
                        _topPill(
                          Icons.refresh_rounded,
                          'Actualiser',
                          Colors.white.withOpacity(0.14),
                          Colors.white,
                          _refreshAll,
                        ),
                        const SizedBox(width: 4),
                        _topPill(
                          Icons.folder_copy_outlined,
                          'Archives',
                          Colors.white.withOpacity(0.14),
                          Colors.white,
                          _openArchivesDialog,
                        ),
                        const SizedBox(width: 4),
                        _topPill(
                          _showRightPanel
                              ? Icons.chevron_right
                              : Icons.chevron_left,
                          'Liste',
                          Colors.white.withOpacity(0.14),
                          Colors.white,
                          () => setState(() => _showRightPanel = !_showRightPanel),
                        ),
                        if (_isAdmin) ...[
                          const SizedBox(width: 4),
                          _topPill(
                            Icons.tune,
                            'Admin / SLA',
                            const Color(0xFF475569),
                            Colors.white,
                            _openAdminConfigDialog,
                          ),
                        ],
                        if (_canLockOrArchive) ...[
                          const SizedBox(width: 4),
                          if (!_report.isLocked)
                            _topPill(
                              Icons.lock_outline,
                              'Verrouiller',
                              const Color(0xFFF59E0B),
                              Colors.black,
                              () => _setLockState(true),
                            )
                          else if (_canUnlock)
                            _topPill(
                              Icons.lock_open,
                              'Déverrouiller',
                              const Color(0xFF22C55E),
                              Colors.white,
                              () => _setLockState(false),
                            ),
                          const SizedBox(width: 4),
                          if (!_report.isArchived)
                            _topPill(
                              Icons.archive_outlined,
                              'Archiver',
                              const Color(0xFF64748B),
                              Colors.white,
                              () => _setArchiveState(true),
                            )
                          else if (_canRestore)
                            _topPill(
                              Icons.unarchive_outlined,
                              'Restaurer',
                              const Color(0xFF0EA5E9),
                              Colors.white,
                              () => _setArchiveState(false),
                            ),
                        ],
                        const SizedBox(width: 4),
                        ValueListenableBuilder<int>(
                          valueListenable: _statusRevision,
                          builder: (context, _, __) {
                            final missing = _report.missingFieldsForProfile(
                              _profile,
                              hidden: _hiddenFields,
                              slaOpenMin: _slaCheckinOpenMin,
                              slaCloseMin: _slaCheckinCloseMin,
                            );
                            final canSave = missing.isEmpty &&
                                !_saving &&
                                !_isFormReadOnly &&
                                _profile != 'none';
                            final disabledReason = _isFormReadOnly
                                ? 'Dossier verrouillé/archivé'
                                : 'Complétez les champs manquants (${missing.length}) : ${missing.take(6).join(", ")}';
                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_canExportPdf) ...[
                                  Tooltip(
                                    message: canSave
                                        ? 'Imprimer le rapport PDF'
                                        : disabledReason,
                                    child: _topPill(
                                      Icons.print_outlined,
                                      'Imprimer',
                                      canSave
                                          ? const Color(0xFFFEF3C7)
                                          : Colors.white.withOpacity(0.16),
                                      canSave
                                          ? const Color(0xFF92400E)
                                          : Colors.white54,
                                      canSave ? _previewPdf : null,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Tooltip(
                                    message: canSave
                                        ? 'Télécharger le PDF (Enregistrer sous)'
                                        : disabledReason,
                                    child: _topPill(
                                      Icons.download_rounded,
                                      'Télécharger',
                                      canSave
                                          ? const Color(0xFF0284C7)
                                          : Colors.white.withOpacity(0.16),
                                      canSave ? Colors.white : Colors.white54,
                                      canSave ? _downloadPdf : null,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                Tooltip(
                                  message: canSave
                                      ? 'Enregistrer le dossier'
                                      : disabledReason,
                                  child: _topPill(
                                    _saving
                                        ? Icons.hourglass_top
                                        : Icons.save_rounded,
                                    canSave
                                        ? 'Enregistrer'
                                        : 'Enreg. (${missing.length})',
                                    canSave
                                        ? const Color(0xFF16A34A)
                                        : Colors.white.withOpacity(0.16),
                                    canSave ? Colors.white : Colors.white54,
                                    _saving || _isFormReadOnly
                                        ? null
                                        : _saveReport,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ]),
            actions: const [],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator(color: _navy))
            : Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Stack(children: [
                      SingleChildScrollView(
                        padding: const EdgeInsets.all(8),
                        child: FocusTraversalGroup(
                          policy: OrderedTraversalPolicy(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ValueListenableBuilder<int>(
                                valueListenable: _statusRevision,
                                builder: (_, __, ___) => _buildTopStatusStrip(
                                  _report.sectionMissingMap(
                                    hidden: _hiddenFields,
                                    slaOpenMin: _slaCheckinOpenMin,
                                    slaCloseMin: _slaCheckinCloseMin,
                                  ),
                                ),
                              ),
                              if (_report.isLocked && !_isFormReadOnly) ...[
                                const SizedBox(height: 5),
                                _buildInProgressBanner(),
                              ],
                              if (_report.isArchived && !_isFormReadOnly) ...[
                                const SizedBox(height: 5),
                                _buildArchivedBanner(),
                              ],
                              const SizedBox(height: 5),
                              if (_canSeePart(1)) ...[
                                FocusTraversalOrder(
                                  order: const NumericFocusOrder(1),
                                  child: _buildPart1(),
                                ),
                                const SizedBox(height: 5),
                              ],
                              if (_canSeePart(2)) ...[
                                FocusTraversalOrder(
                                  order: const NumericFocusOrder(2),
                                  child: _buildPart2(),
                                ),
                                const SizedBox(height: 5),
                              ],
                              // Point 7 & 11 : Colonne Gauche (Arrivée) complète haut->bas puis Colonne Droite (Départ) haut->bas
                              FocusTraversalOrder(
                                order: const NumericFocusOrder(3),
                                child: _buildServiceColumns(),
                              ),
                              if (_canSeePart(9) && _report.isDepartureActive) ...[
                                const SizedBox(height: 5),
                                FocusTraversalOrder(
                                  order: const NumericFocusOrder(4),
                                  child: _buildPart9(),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      if (_isFormReadOnly) _buildProClassifiedOverlay(),
                    ]),
                  ),
                  if (_showRightPanel) _buildRightDossiersColumn(),
                ],
              ),
      ),
    );
  }

  Widget _buildArchivedBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFE0F2FE),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFF0284C7)),
      ),
      child: Row(
        children: [
          const Icon(Icons.inventory_2_outlined, size: 15, color: Color(0xFF0369A1)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Dossier archivé par ${(_report.archivedBy ?? "REP").toUpperCase()}.',
              style: const TextStyle(
                color: Color(0xFF0C4A6E),
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInProgressBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFF59E0B)),
      ),
      child: Row(
        children: [
          const Icon(Icons.lock_clock, size: 15, color: Color(0xFFB45309)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Dossier en cours — Verrouillé par ${(_report.lockedBy ?? "REP").toUpperCase()} (les superviseurs sont bloqués ; vous pouvez poursuivre l’édition).',
              style: const TextStyle(
                color: Color(0xFF92400E),
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProClassifiedOverlay() {
    final isLocked = _report.isLocked && !_report.isArchived;
    final actor = (isLocked ? _report.lockedBy : _report.archivedBy) ?? 'REP';
    final badgeColor =
        isLocked ? const Color(0xFF0F2942) : const Color(0xFF0369A1);

    return Positioned.fill(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
        child: Container(
          color: const Color(0xFF0F172A).withOpacity(0.28),
          alignment: Alignment.center,
          child: Container(
            width: 410,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.95),
              borderRadius: BorderRadius.circular(14),
              border:
                  Border.all(color: badgeColor.withOpacity(0.25), width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.22),
                  blurRadius: 32,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: badgeColor.withOpacity(0.10),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isLocked
                        ? Icons.verified_user_outlined
                        : Icons.inventory_2_outlined,
                    color: badgeColor,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  isLocked ? 'Dossier En Cours / Verrouillé' : 'Dossier Archivé',
                  style: TextStyle(
                    color: badgeColor,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isLocked
                      ? 'En cours de traitement / clôturé par ${actor.toUpperCase()}.\nSeuls REP, DEX $_selectedCity ou Admin peuvent modifier ou déverrouiller.'
                      : 'Archivé par ${actor.toUpperCase()}.\nSeul l’auteur, REP, DEX $_selectedCity ou Admin peut restaurer.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _textMuted,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                if ((isLocked && _canUnlock) || (!isLocked && _canRestore)) ...[
                  const SizedBox(height: 16),
                  _BounceTap(
                    onTap: () =>
                        isLocked ? _setLockState(false) : _setArchiveState(false),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isLocked
                            ? 'Déverrouiller ce dossier'
                            : 'Restaurer ce dossier',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _opModeIcons(String opModeName, {double size = 12}) {
    final mode = FlightOpMode.values.firstWhere(
      (e) => e.name == opModeName,
      orElse: () => FlightOpMode.turnaround,
    );
    switch (mode) {
      case FlightOpMode.arrivalOnly:
        return Icon(Icons.flight_land, size: size, color: const Color(0xFF0284C7));
      case FlightOpMode.departureOnly:
        return Icon(Icons.flight_takeoff, size: size, color: const Color(0xFF0EA5E9));
      case FlightOpMode.turnaround:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.flight_land, size: size - 1, color: const Color(0xFF0284C7)),
            const SizedBox(width: 2),
            Icon(Icons.flight_takeoff, size: size - 1, color: const Color(0xFF0EA5E9)),
          ],
        );
    }
  }

  Widget _serviceDot(String label, bool complete, bool hasData) {
    final color = complete
        ? const Color(0xFF16A34A)
        : (hasData ? const Color(0xFFF59E0B) : const Color(0xFFCBD5E1));
    return Tooltip(
      message: '$label : ${complete ? "Complet" : (hasData ? "En cours" : "Non saisi")}',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w700,
              color: complete
                  ? const Color(0xFF15803D)
                  : (hasData ? const Color(0xFFB45309) : _textMuted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRightDossiersColumn() {
    final visible = _visibleDossiers;
    final Map<String, List<Map<String, dynamic>>> byDate = {};
    for (final d in visible) {
      final dateStr = (d['flight_date'] ?? 'Sans date').toString();
      byDate.putIfAbsent(dateStr.isEmpty ? 'Sans date' : dateStr, () => []).add(d);
    }
    return Container(
      width: 244,
      decoration: const BoxDecoration(
        color: _bgCard,
        border: Border(left: BorderSide(color: _border)),
      ),
      child: Column(children: [
        Container(
          color: _navy,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(children: [
            const Icon(Icons.history, color: Color(0xFFFBBF24), size: 14),
            const SizedBox(width: 5),
            const Expanded(
              child: Text(
                'DOSSIERS VOL',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Tooltip(
              message: 'Actualiser la liste',
              child: _BounceTap(
                onTap: () async {
                  await _loadDossiersList();
                  if (mounted) setState(() {});
                },
                child: const Padding(
                  padding: EdgeInsets.only(right: 6),
                  child: Icon(Icons.refresh, color: Colors.white70, size: 14),
                ),
              ),
            ),
            _BounceTap(
              onTap: () => setState(() => _resetToBlankReport(collapseDates: true)),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  '+ Nouveau',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ]),
        ),
        Expanded(
          child: byDate.isEmpty
              ? const Center(
                  child: Text(
                    'Aucun dossier',
                    style: TextStyle(color: _textMuted, fontSize: 11),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
                  children: () {
                    final Map<String, List<MapEntry<String, List<Map<String, dynamic>>>>>
                        byMonth = {};
                    for (final entry in byDate.entries) {
                      final mKey =
                          FlightReportData.monthKeyFromDate(entry.key);
                      byMonth.putIfAbsent(mKey, () => []).add(entry);
                    }

                    final items = <Widget>[];
                    for (final monthEntry in byMonth.entries) {
                      final mKey = monthEntry.key;
                      final dateEntries = monthEntry.value;
                      final monthFlightsCount = dateEntries.fold<int>(
                        0,
                        (sum, e) => sum + e.value.length,
                      );
                      final monthLabel =
                          FlightReportData.formatMonthHeaderFr(mKey);
                      final isFirst = items.isEmpty;

                      items.add(
                        Container(
                          margin: EdgeInsets.only(
                            top: isFirst ? 2 : 10,
                            bottom: 6,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                Color(0xFF0F172A),
                                Color(0xFF1E3A5F),
                              ],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                            ),
                            borderRadius: BorderRadius.circular(7),
                            boxShadow: [
                              BoxShadow(
                                color: _navy.withOpacity(0.14),
                                blurRadius: 4,
                                offset: const Offset(0, 1.5),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.14),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Icon(
                                  Icons.calendar_month_rounded,
                                  size: 11.5,
                                  color: Color(0xFFFBBF24),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  monthLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9.8,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.7,
                                  ),
                                ),
                              ),
                              Container(
                                margin: const EdgeInsets.symmetric(horizontal: 5),
                                width: 16,
                                height: 1,
                                color: Colors.white.withOpacity(0.28),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5.5,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFBBF24).withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: const Color(0xFFFBBF24)
                                        .withOpacity(0.55),
                                    width: 0.6,
                                  ),
                                ),
                                child: Text(
                                  '$monthFlightsCount vol${monthFlightsCount > 1 ? 's' : ''}',
                                  style: const TextStyle(
                                    color: Color(0xFFFDE68A),
                                    fontSize: 8.4,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );

                      for (final entry in dateEntries) {
                        final dateKey = entry.key;
                        final rows = entry.value;
                        final isExpanded = _expandedDateKey == dateKey;
                        final hasActiveInside = rows.any((r) =>
                            r['canonical_key'] == _reportKey ||
                            r['report_key'] == _reportKey);
                        final unsyncedCount = _isRepOrDex
                            ? rows.where((r) {
                                final dTmp = FlightReportData.fromJson(
                                  Map<String, dynamic>.from(r['payload'] ?? {}),
                                );
                                return !dTmp.hasPassageData ||
                                    !dTmp.hasOpsData ||
                                    !dTmp.hasPisteData;
                              }).length
                            : 0;

                        items.add(
                          Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            decoration: BoxDecoration(
                              color: isExpanded
                                  ? const Color(0xFFF8FAFC)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isExpanded
                                    ? _navy
                                    : (hasActiveInside
                                        ? const Color(0xFF0284C7)
                                        : (unsyncedCount > 0
                                            ? const Color(0xFFFDBA74)
                                            : const Color(0xFFCBD5E1))),
                                width: isExpanded ? 1.25 : 0.9,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black
                                      .withOpacity(isExpanded ? 0.08 : 0.03),
                                  blurRadius: isExpanded ? 6 : 2,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Material(
                                  color: isExpanded
                                      ? const Color(0xFFEFF6FF)
                                      : const Color(0xFFF8FAFC),
                                  child: InkWell(
                                    onTap: () {
                                      setState(() {
                                        _expandedDateKey =
                                            isExpanded ? null : dateKey;
                                      });
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        border: Border(
                                          left: BorderSide(
                                            color: isExpanded
                                                ? _navy
                                                : (unsyncedCount > 0
                                                    ? const Color(0xFFEA580C)
                                                    : const Color(0xFF94A3B8)),
                                            width: 3,
                                          ),
                                          bottom: isExpanded
                                              ? const BorderSide(
                                                  color: Color(0xFFCBD5E1),
                                                  width: 0.7,
                                                )
                                              : BorderSide.none,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.calendar_today_rounded,
                                            size: 11.5,
                                            color: isExpanded
                                                ? _navy
                                                : const Color(0xFF475569),
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              dateKey,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: isExpanded
                                                    ? _navy
                                                    : const Color(0xFF1E293B),
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: 0.2,
                                              ),
                                            ),
                                          ),
                                          if (unsyncedCount > 0) ...[
                                            Tooltip(
                                              message:
                                                  '$unsyncedCount dossier(s) incomplet(s) / non sync',
                                              child: Container(
                                                margin:
                                                    const EdgeInsets.only(right: 4),
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 4.5,
                                                  vertical: 1.5,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFFFEDD5),
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                  border: Border.all(
                                                    color: const Color(0xFFEA580C),
                                                    width: 0.6,
                                                  ),
                                                ),
                                                child: Text(
                                                  '!$unsyncedCount',
                                                  style: const TextStyle(
                                                    fontSize: 8.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: Color(0xFFC2410C),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 5.5,
                                              vertical: 1.5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isExpanded
                                                  ? _navy
                                                  : const Color(0xFFE2E8F0),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              '${rows.length}',
                                              style: TextStyle(
                                                fontSize: 9,
                                                fontWeight: FontWeight.w800,
                                                color: isExpanded
                                                    ? Colors.white
                                                    : _navy,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          AnimatedRotation(
                                            turns: isExpanded ? 0.5 : 0.0,
                                            duration:
                                                const Duration(milliseconds: 180),
                                            child: Icon(
                                              Icons.keyboard_arrow_down_rounded,
                                              size: 16,
                                              color: isExpanded
                                                  ? _navy
                                                  : const Color(0xFF64748B),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 180),
                                  curve: Curves.easeOutCubic,
                                  alignment: Alignment.topCenter,
                                  child: isExpanded
                                      ? Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                            5,
                                            6,
                                            5,
                                            2,
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: rows.map((row) {
                                              final locked = row['is_locked'] == true;
                                              final archived =
                                                  row['is_archived'] == true;
                                              final num =
                                                  (row['flight_number'] ?? 'N/A')
                                                      .toString();
                                              final active =
                                                  row['canonical_key'] ==
                                                          _reportKey ||
                                                      row['report_key'] == _reportKey;
                                              final opName =
                                                  (row['op_mode'] ?? 'turnaround')
                                                      .toString();
                                              final dObj = FlightReportData.fromJson(
                                                Map<String, dynamic>.from(
                                                    row['payload'] ?? {}),
                                              );
                                              final comp =
                                                  dObj.sectionCompletionMap(
                                                hidden: _hiddenFields,
                                                slaOpenMin: _slaCheckinOpenMin,
                                                slaCloseMin: _slaCheckinCloseMin,
                                              );
                                              final missingServices = <String>[
                                                if (!dObj.hasPassageData) 'Passage',
                                                if (!dObj.hasOpsData) 'Ops',
                                                if (!dObj.hasPisteData) 'Piste',
                                              ];
                                              final isUnsynced = _isRepOrDex &&
                                                  missingServices.isNotEmpty;
                                              final syncWarning = !isUnsynced
                                                  ? null
                                                  : (missingServices.length == 1
                                                      ? 'No match for $num ${missingServices.first}'
                                                      : 'No match for $num ${missingServices.join(' & ')}. Unable to sync');

                                              return Padding(
                                                padding:
                                                    const EdgeInsets.only(bottom: 4),
                                                child: _BounceTap(
                                                  onTap: () {
                                                    setState(() => _applyRowToReport(
                                                        row,
                                                        expandDate: true));
                                                    _notifyIfLockedOrArchived();
                                                  },
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                      horizontal: 7,
                                                      vertical: 5,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: active
                                                          ? (isUnsynced
                                                              ? const Color(
                                                                  0xFFFED7AA)
                                                              : _skyBg)
                                                          : (isUnsynced
                                                              ? const Color(
                                                                  0xFFFFF7ED)
                                                              : Colors.white),
                                                      borderRadius:
                                                          BorderRadius.circular(5),
                                                      border: Border.all(
                                                        color: active
                                                            ? _navy
                                                            : (isUnsynced
                                                                ? const Color(
                                                                    0xFFEA580C)
                                                                : _border),
                                                        width: active || isUnsynced
                                                            ? 1.1
                                                            : 0.7,
                                                      ),
                                                    ),
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment.start,
                                                      children: [
                                                        Row(children: [
                                                          _opModeIcons(opName),
                                                          const SizedBox(width: 4),
                                                          Expanded(
                                                            child: Text(
                                                              num,
                                                              overflow: TextOverflow
                                                                  .ellipsis,
                                                              style: TextStyle(
                                                                fontSize: 11,
                                                                fontWeight:
                                                                    FontWeight.w700,
                                                                color: isUnsynced
                                                                    ? const Color(
                                                                        0xFF9A3412)
                                                                    : _navy,
                                                              ),
                                                            ),
                                                          ),
                                                          if (locked)
                                                            const Padding(
                                                              padding:
                                                                  EdgeInsets.only(
                                                                      right: 3),
                                                              child: Icon(
                                                                Icons.lock,
                                                                size: 12,
                                                                color:
                                                                    Color(0xFFB91C1C),
                                                              ),
                                                            )
                                                          else if (archived)
                                                            const Padding(
                                                              padding:
                                                                  EdgeInsets.only(
                                                                      right: 3),
                                                              child: Icon(
                                                                Icons.archive,
                                                                size: 12,
                                                                color:
                                                                    Color(0xFF0284C7),
                                                              ),
                                                            ),
                                                          InkWell(
                                                            onTap: () =>
                                                                _deleteDossier(row),
                                                            child: Tooltip(
                                                              message: (locked ||
                                                                      archived)
                                                                  ? 'Dossier verrouillé / archivé'
                                                                  : 'Supprimer ce dossier',
                                                              child: Icon(
                                                                Icons.delete_outline,
                                                                size: 13,
                                                                color: (locked ||
                                                                        archived)
                                                                    ? Colors.black26
                                                                    : const Color(
                                                                        0xFFDC2626),
                                                              ),
                                                            ),
                                                          ),
                                                        ]),
                                                        if (_isRepOrDex) ...[
                                                          const SizedBox(height: 3),
                                                          Wrap(
                                                            spacing: 6,
                                                            children: [
                                                              _serviceDot(
                                                                'Pass',
                                                                comp['Passage'] ==
                                                                    true,
                                                                dObj.hasPassageData,
                                                              ),
                                                              _serviceDot(
                                                                'Ops',
                                                                comp['Ops'] == true,
                                                                dObj.hasOpsData,
                                                              ),
                                                              _serviceDot(
                                                                'Piste',
                                                                comp['Piste'] == true,
                                                                dObj.hasPisteData,
                                                              ),
                                                            ],
                                                          ),
                                                          if (syncWarning !=
                                                              null) ...[
                                                            const SizedBox(height: 3),
                                                            Row(
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .start,
                                                              children: [
                                                                const Padding(
                                                                  padding:
                                                                      EdgeInsets.only(
                                                                          top: 1),
                                                                  child: Icon(
                                                                    Icons
                                                                        .warning_amber_rounded,
                                                                    size: 11,
                                                                    color: Color(
                                                                        0xFFC2410C),
                                                                  ),
                                                                ),
                                                                const SizedBox(
                                                                    width: 3),
                                                                Expanded(
                                                                  child: Text(
                                                                    syncWarning,
                                                                    style:
                                                                        const TextStyle(
                                                                      fontSize: 9,
                                                                      height: 1.2,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w700,
                                                                      color: Color(
                                                                          0xFFC2410C),
                                                                    ),
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          ],
                                                        ],
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              );
                                            }).toList(),
                                          ),
                                        )
                                      : const SizedBox.shrink(),
                                ),
                              ],
                            ),
                          ),
                        );
                      }
                    }
                    return items;
                  }(),
                ),
        ),
      ]),
    );
  }

  /// Bandeau Mode + Badges filtrés par profil
  Widget _buildTopStatusStrip(Map<String, List<String>> missingMap) {
    final visibleKeys = switch (_profile) {
      'supkp' => ['Passage'],
      'supops' => ['Ops'],
      'suppiste' => ['Piste'],
      'rep_dex' => ['Passage', 'Ops', 'Piste'],
      _ => <String>[],
    };

    final showPartialValidate =
        _report.opMode == FlightOpMode.turnaround && _profile != 'none';
    final arrMissing = showPartialValidate
        ? _report.missingFieldsForArrivalPhase(
            _profile,
            hidden: _hiddenFields,
            slaOpenMin: _slaCheckinOpenMin,
            slaCloseMin: _slaCheckinCloseMin,
          )
        : const <String>[];
    final depMissing = showPartialValidate
        ? _report.missingFieldsForDeparturePhase(
            _profile,
            hidden: _hiddenFields,
            slaOpenMin: _slaCheckinOpenMin,
            slaCloseMin: _slaCheckinCloseMin,
          )
        : const <String>[];
    final canPartialValidate = showPartialValidate &&
        !_saving &&
        !_isFormReadOnly &&
        (arrMissing.isEmpty || depMissing.isEmpty);
    final validateTooltip = _isFormReadOnly
        ? 'Dossier verrouillé / archivé'
        : (arrMissing.isEmpty && depMissing.isEmpty
            ? 'Mémoriser les volets Arrivée et Départ'
            : (arrMissing.isEmpty
                ? 'Mémoriser le volet Arrivée seul (Départ à compléter plus tard)'
                : (depMissing.isEmpty
                    ? 'Mémoriser le volet Départ seul (Arrivée à compléter plus tard)'
                    : 'Complétez entièrement Arrivée (${arrMissing.length} rest.) ou Départ (${depMissing.length} rest.) pour valider')));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _border),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: const Color(0xFFE2E8F0),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              _modeTab('Turnaround', FlightOpMode.turnaround),
              _modeTab('Departure', FlightOpMode.departureOnly),
              _modeTab('Arrival', FlightOpMode.arrivalOnly),
            ]),
          ),
          Text(
            '${_report.flightNumber.isEmpty ? "Nouveau vol" : _report.flightNumber} · ${_report.registration.isEmpty ? "-" : _report.registration} · ${_report.flightDate}',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: _navy,
            ),
          ),
          const SizedBox(width: 4),
          ...visibleKeys.map((k) {
            final missing = missingMap[k] ?? const [];
            final ok = missing.isEmpty;
            final hasPartial = switch (k) {
              'Passage' => _report.hasPassageData,
              'Ops' => _report.hasOpsData,
              'Piste' => _report.hasPisteData,
              _ => false,
            };
            final bg = ok
                ? const Color(0xFF16A34A)
                : (hasPartial
                    ? const Color(0xFFFEF3C7)
                    : const Color(0xFFF1F5F9));
            final bd = ok
                ? const Color(0xFF15803D)
                : (hasPartial ? const Color(0xFFF59E0B) : _border);
            final fg = ok
                ? Colors.white
                : (hasPartial ? const Color(0xFFB45309) : _textMuted);

            return Tooltip(
              message: ok
                  ? '$k : 100% renseigné'
                  : '$k — Restant (${missing.length}) : ${missing.join(", ")}',
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: bd),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(
                    ok
                        ? Icons.check_circle
                        : (hasPartial
                            ? Icons.timelapse_rounded
                            : Icons.pending_outlined),
                    size: 13,
                    color: fg,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    k,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: fg,
                    ),
                  ),
                ]),
              ),
            );
          }),
          if (showPartialValidate)
            Tooltip(
              message: validateTooltip,
              child: _topPill(
                _saving ? Icons.hourglass_top : Icons.task_alt_rounded,
                'Valider',
                const Color(0xFF31475C)
                    .withOpacity(canPartialValidate ? 1.0 : 0.72),
                Colors.white,
                (_saving || _isFormReadOnly)
                    ? null
                    : _validatePartialTurnaround,
              ),
            ),
        ],
      ),
    );
  }

  Widget _modeTab(String label, FlightOpMode mode) {
    final active = _report.opMode == mode;
    final canSwitch = !_isFormReadOnly && _profile != 'none';
    return _BounceTap(
      onTap: canSwitch
          ? () => setState(() {
                _report.applyOpMode(mode);
                _resetControllers();
                _bumpStatus();
              })
          : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: active ? _navy : Colors.transparent,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : _textMuted,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _topPill(
    IconData icon,
    String label,
    Color bg,
    Color fg,
    VoidCallback? onTap,
  ) =>
      _BounceTap(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(5),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ]),
        ),
      );

  /// Points 5 & 11 : Tabulation stricte colonne gauche (haut -> bas complet) puis colonne droite (haut -> bas complet)
  Widget _buildServiceColumns() {
    final leftCards = <Widget>[
      if (_canSeePart(4) && _report.isArrivalActive) _buildPart4(),
      if (_canSeePart(6) && _report.isArrivalActive) _buildPart6(),
      if (_canSeePart(8) && _report.isArrivalActive) _buildPart8(),
    ];
    final rightCards = <Widget>[
      if (_canSeePart(3) && _report.isDepartureActive) _buildPart3(),
      if (_canSeePart(5) && _report.isDepartureActive) _buildPart5(),
      if (_canSeePart(7) && _report.isDepartureActive) _buildPart7(),
    ];

    if (leftCards.isEmpty && rightCards.isEmpty) {
      return const SizedBox.shrink();
    }

    Widget buildCol(List<Widget> cards) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(height: 5),
              FocusTraversalOrder(
                order: NumericFocusOrder(i.toDouble()),
                child: cards[i],
              ),
            ],
          ],
        );

    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth < 860 || leftCards.isEmpty || rightCards.isEmpty) {
          final merged = [...leftCards, ...rightCards];
          return FocusTraversalGroup(
            policy: OrderedTraversalPolicy(),
            child: buildCol(merged),
          );
        }
        return FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: FocusTraversalOrder(
                  order: const NumericFocusOrder(1),
                  child: FocusTraversalGroup(
                    policy: OrderedTraversalPolicy(),
                    child: buildCol(leftCards),
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: FocusTraversalOrder(
                  order: const NumericFocusOrder(2),
                  child: FocusTraversalGroup(
                    policy: OrderedTraversalPolicy(),
                    child: buildCol(rightCards),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ---------- PART 1 : INFOS VOL & HORAIRES (Point 1 : champs ops masqués pour supkp et suppiste) ----------
  Widget _buildPart1() {
    final showOpsFields = _profile == 'supops' || _profile == 'rep_dex';
    final cells = <Widget>[
      _cellTxt(
        'N° de Vol',
        'p1_fn',
        _report.flightNumber,
        (v) => _report.flightNumber = v.toUpperCase(),
        width: 130,
        editable: !_isFormReadOnly &&
            (_canEditPart1 || _profile == 'supkp' || _profile == 'suppiste'),
      ),
      if (showOpsFields) ...[
        _cellTxt(
          'Type Avion',
          'p1_ac',
          _report.aircraftType,
          (v) => _report.aircraftType = v,
          width: 90,
          editable: _canEditPart1,
        ),
        _cellTxt(
          'Immat',
          'p1_reg',
          _report.registration,
          (v) => _report.registration = v,
          width: 95,
          editable: _canEditPart1,
        ),
      ],
      _cellDate(
        'Date',
        _report.flightDate,
        (v) => _report.flightDate = v,
        width: 122,
        editable: !_isFormReadOnly &&
            (_canEditPart1 || _profile == 'supkp' || _profile == 'suppiste'),
      ),
      if (showOpsFields) ...[
        _cellTxt(
          'Routing',
          'p1_rt',
          _report.routing,
          (v) => _report.routing = v,
          width: 155,
          editable: _canEditPart1,
        ),
        _cellTxt(
          'Parking',
          'p1_pk',
          _report.parkingStand,
          (v) => _report.parkingStand = v,
          width: 78,
          editable: _canEditPart1,
        ),
        if (_report.isArrivalActive) ...[
          _cellTime(
            'STA',
            'p1_sta',
            _report.sta,
            (v) => _report.sta = v,
            width: 76,
            editable: _canEditPart1,
          ),
          _cellTime(
            'ATA Bloc',
            'p1_ata',
            _report.ataOnBlock,
            (v) {
              _report.ataOnBlock = v;
              _syncPair(
                'opsArrOnBlock',
                'p6_ata',
                v,
                (x) => _report.opsArrOnBlock = x,
              );
            },
            width: 76,
            editable: _canEditPart1 && _profile == 'rep_dex',
            greyLocked: _profile != 'rep_dex',
          ),
        ],
      ],
      if (_report.isDepartureActive && showOpsFields) ...[
        _cellTime(
          'STD',
          'p1_std',
          _report.std,
          (v) {
            _report.std = v;
            _ensureDelayStateOnBlockChange();
          },
          width: 76,
          editable: _canEditPart1,
        ),
        _cellTime(
          'ATD Bloc',
          'p1_atd',
          _report.atdOffBlock,
          (v) {
            _report.atdOffBlock = v;
            _syncPair(
              'opsDepOffBlock',
              'p5_atd',
              v,
              (x) => _report.opsDepOffBlock = x,
            );
            _ensureDelayStateOnBlockChange();
          },
          width: 76,
          editable: _canEditPart1 && _profile == 'rep_dex',
          greyLocked: _profile != 'rep_dex',
          redText: _report.isBlockDepartureLate,
        ),
        _cellTime(
          'Décollage',
          'p1_tk',
          _report.takeoff,
          (v) {
            _report.takeoff = v;
            _syncPair(
              'opsDepTakeoff',
              'p5_tk',
              v,
              (x) => _report.opsDepTakeoff = x,
            );
          },
          width: 76,
          editable: _canEditPart1 && _profile == 'rep_dex',
          greyLocked: _profile != 'rep_dex',
        ),
      ],
    ];

    return _excelCard('01 · INFOS VOL & HORAIRES', _navy, [
      _subBand('DONNÉES VOL', const Color(0xFFE0F2FE), _navy),
      Padding(
        padding: const EdgeInsets.all(6),
        child: FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < cells.length; i++)
                    FocusTraversalOrder(
                      order: NumericFocusOrder(i.toDouble()),
                      child: cells[i],
                    ),
                ],
              ),
              ValueListenableBuilder<int>(
                valueListenable: _statusRevision,
                builder: (_, __, ___) {
                  final similar = FlightReportData.findSimilarDossiers(
                    flightNumber: _report.flightNumber,
                    flightDate: _report.flightDate,
                    ville: _selectedCity,
                    dossiers: _savedDossiers,
                  );
                  if (similar.isEmpty) return const SizedBox.shrink();
                  final firstSim = similar.first;
                  final firstNum =
                      (firstSim['flight_number'] ?? '').toString().trim();
                  return Container(
                    margin: const EdgeInsets.only(top: 7),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: const Color(0xFFD97706),
                        width: 0.9,
                      ),
                    ),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          size: 15,
                          color: Color(0xFFB45309),
                        ),
                        Text(
                          'Vol similaire détecté le ${_report.flightDate} : « $firstNum » (risque d’erreur de frappe)',
                          style: const TextStyle(
                            color: Color(0xFF92400E),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: () {
                            setState(
                              () => _applyRowToReport(
                                firstSim,
                                expandDate: true,
                              ),
                            );
                            _notifyIfLockedOrArchived();
                          },
                          icon: const Icon(Icons.link_rounded, size: 13),
                          label: Text('Rejoindre $firstNum'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFD97706),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            minimumSize: const Size(0, 24),
                            textStyle: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    ]);
  }

  Widget _buildPart2() {
    final showPassageBand = _profile == 'supkp' || _profile == 'rep_dex';
    final showOpsBand = _profile == 'supops' || _profile == 'rep_dex';
    final passageCells = <Widget>[
      _cellTxt(
        'Pax Rés.',
        'p2_pr',
        _report.paxReserved,
        (v) => _report.paxReserved = v,
        width: 76,
        editable: _canEditPart2Passage && _report.isDepartureActive,
        na: !_report.isDepartureActive,
      ),
      _cellTxt(
        'Pax Dép.',
        'p2_pd',
        _report.paxDep,
        (v) => _report.paxDep = v,
        width: 76,
        editable: _canEditPart2Passage && _report.isDepartureActive,
        na: !_report.isDepartureActive,
      ),
      Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _cellTxt(
            'Bag Dép (pcs)',
            'p2_bdc',
            _report.bagsDepCount,
            (v) => setState(() => _report.bagsDepCount = v),
            width: 82,
            editable: _canEditPart2Passage && _report.isDepartureActive,
            na: !_report.isDepartureActive,
            redText: _report.hasDepartureBagsMismatch,
          ),
          if (_report.hasDepartureBagsMismatch) ...[
            const SizedBox(width: 4),
            Container(
              height: 26,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFFEE2E2),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: const Color(0xFFEF4444), width: 0.9),
              ),
              child: const Text(
                'Point Bagage divergent avec piste',
                style: TextStyle(
                  color: Color(0xFFB91C1C),
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ],
      ),
      _cellTxt(
        'Weight Dep (kg)',
        'p2_bdw',
        _report.bagsDepWeight,
        (v) => _report.bagsDepWeight = v,
        width: 92,
        editable: _canEditPart2Passage && _report.isDepartureActive,
        na: !_report.isDepartureActive,
      ),
      if (!_isHidden('noShow'))
        _cellTxt(
          'No-Show',
          'p2_ns',
          _report.noShow,
          (v) => _report.noShow = v,
          width: 74,
          editable: _canEditPart2Passage && _report.isDepartureActive,
          na: !_report.isDepartureActive,
        ),
      if (!_isHidden('ssrWeapVip'))
        _buildSsrWeapVipSplitBox(_canEditPart2Passage),
    ];

    final opsCells = <Widget>[
      if (!_isHidden('cargoWeight'))
        _cellWithCheck(
          'Fret (kg)',
          'p2_fr',
          _report.cargoWeight,
          (v) => _report.cargoWeight = v,
          'NIL',
          width: 86,
          editable: _canEditPart2Ops,
        ),
      if (!_isHidden('mailWeight'))
        _cellWithCheck(
          'Poste (kg)',
          'p2_po',
          _report.mailWeight,
          (v) => _report.mailWeight = v,
          'NIL',
          width: 86,
          editable: _canEditPart2Ops,
        ),
      if (!_isHidden('comatWeight'))
        _cellWithCheck(
          'Comat (kg)',
          'p2_co',
          _report.comatWeight,
          (v) => _report.comatWeight = v,
          'NIL',
          width: 86,
          editable: _canEditPart2Ops,
        ),
      if (!_isHidden('zfw'))
        _cellWithCheck(
          'ZFW',
          'p2_zfw',
          _report.zfw,
          (v) => _report.zfw = v,
          'N/A',
          width: 86,
          editable: _canEditPart2Ops && _report.isDepartureActive,
          na: !_report.isDepartureActive,
        ),
      if (!_isHidden('tow'))
        _cellWithCheck(
          'TOW',
          'p2_tow',
          _report.tow,
          (v) => _report.tow = v,
          'N/A',
          width: 86,
          editable: _canEditPart2Ops && _report.isDepartureActive,
          na: !_report.isDepartureActive,
        ),
      if (!_isHidden('notocRequired')) _buildNotocWithNil(_canEditPart2Ops),
      if (!_isHidden('apisCrew'))
        _cellDropdown(
          'APIS Crew',
          _report.apisCrew,
          (v) => _report.apisCrew = v,
          width: 82,
          editable: _canEditPart2Ops,
        ),
      if (!_isHidden('gendecSigned'))
        _cellDropdown(
          'GENDEC Signé',
          _report.gendecSigned,
          (v) => _report.gendecSigned = v,
          width: 88,
          editable: _canEditPart2Ops,
        ),
    ];

    return _excelCard('02- PASSAGERS, FRET & DOCUMENTS (DEPART)', _steelBlue, [
      if (showPassageBand) ...[
        _subBand('PASSAGE', const Color(0xFFE0F2FE), _passageBlue),
        Padding(
          padding: const EdgeInsets.all(6),
          child: FocusTraversalGroup(
            policy: OrderedTraversalPolicy(),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.end,
              children: [
                for (var i = 0; i < passageCells.length; i++)
                  FocusTraversalOrder(
                    order: NumericFocusOrder(i.toDouble()),
                    child: passageCells[i],
                  ),
              ],
            ),
          ),
        ),
      ],
      if (showOpsBand) ...[
        _subBand('OPÉRATIONS / FRET / DOCS', const Color(0xFFFEF3C7),
            const Color(0xFF92400E)),
        Padding(
          padding: const EdgeInsets.all(6),
          child: FocusTraversalGroup(
            policy: OrderedTraversalPolicy(),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.start,
              children: [
                for (var i = 0; i < opsCells.length; i++)
                  FocusTraversalOrder(
                    order: NumericFocusOrder(i.toDouble()),
                    child: opsCells[i],
                  ),
              ],
            ),
          ),
        ),
        if (!_isHidden('intlAudits')) _buildAuditSection(_canEditPart2Ops),
      ],
    ]);
  }

  Widget _buildSsrWeapVipSplitBox(bool editable) {
    final counts = ['NIL', for (int i = 1; i <= 20; i++) '$i'];
    final ssrList = _ssrOptions.contains(_report.ssrCode)
        ? _ssrOptions
        : ['NIL', _report.ssrCode];
    const weapList = ['NIL', 'WEAP', 'ESCORT', 'MUNITIONS'];
    const vipList = ['NIL', 'VIP', 'VVIP', 'CIP', 'DIPLOMATE'];

    Widget pair(
      String title,
      String cnt,
      List<String> cntList,
      ValueChanged<String> onCnt,
      String code,
      List<String> codeList,
      ValueChanged<String> onCode,
      double codeW,
    ) {
      final alert = cnt != 'NIL' || code != 'NIL';
      return _FocusHighlightScope(
        builder: (_, hasFocus) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
          decoration: BoxDecoration(
            color: hasFocus
                ? const Color(0xFFFEF9C3)
                : (alert ? const Color(0xFFFED7AA) : _skyBg.withOpacity(0.55)),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
              color: hasFocus
                  ? const Color(0xFFD97706)
                  : (alert ? const Color(0xFFF59E0B) : const Color(0xFF7DD3FC)),
              width: hasFocus ? 1.4 : 1.0,
            ),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              padding: hasFocus
                  ? const EdgeInsets.symmetric(horizontal: 4, vertical: 1)
                  : EdgeInsets.zero,
              decoration: hasFocus
                  ? BoxDecoration(
                      color: const Color(0xFFFEF08A),
                      borderRadius: BorderRadius.circular(3),
                    )
                  : null,
              child: Text(
                title,
                style: TextStyle(
                  color: hasFocus ? const Color(0xFF92400E) : _textMuted,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Row(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(
                width: 78,
                height: 26,
                child: DropdownButtonFormField<String>(
                  value: cntList.contains(cnt) ? cnt : 'NIL',
                  isDense: true,
                  isExpanded: true,
                  iconSize: 15,
                  focusColor: const Color(0xFFFEF9C3),
                  dropdownColor: Colors.white,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: cnt != 'NIL' ? const Color(0xFFB45309) : _textMain,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    filled: true,
                    fillColor: Colors.white,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                      borderSide: const BorderSide(color: _border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                      borderSide:
                          const BorderSide(color: Color(0xFFD97706), width: 1.2),
                    ),
                  ),
                  items: cntList
                      .map((s) => DropdownMenuItem(
                            value: s,
                            child: Text(
                              s,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.visible,
                            ),
                          ))
                      .toList(),
                  onChanged: editable
                      ? (v) => setState(() {
                            onCnt(v ?? 'NIL');
                            _bumpStatus();
                          })
                      : null,
                ),
              ),
              const SizedBox(width: 3),
              SizedBox(
                width: codeW,
                height: 26,
                child: DropdownButtonFormField<String>(
                  value: codeList.contains(code) ? code : 'NIL',
                  isDense: true,
                  isExpanded: true,
                  iconSize: 15,
                  focusColor: const Color(0xFFFEF9C3),
                  dropdownColor: Colors.white,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: code != 'NIL' ? const Color(0xFFB45309) : _textMain,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    filled: true,
                    fillColor: Colors.white,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                      borderSide: const BorderSide(color: _border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                      borderSide:
                          const BorderSide(color: Color(0xFFD97706), width: 1.2),
                    ),
                  ),
                  items: codeList
                      .map((s) => DropdownMenuItem(
                            value: s,
                            child: Text(
                              s,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ))
                      .toList(),
                  onChanged: editable
                      ? (v) => setState(() {
                            onCode(v ?? 'NIL');
                            _bumpStatus();
                          })
                      : null,
                ),
              ),
            ]),
          ]),
        ),
      );
    }

    return Wrap(
      spacing: 5,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        pair(
          'SSR (Nb / Type)',
          _report.ssrCount,
          counts,
          (v) => _report.ssrCount = v,
          _report.ssrCode,
          ssrList,
          (v) => _report.ssrCode = v,
          100,
        ),
        pair(
          'WEAP (Nb / Type)',
          _report.weapCount,
          counts,
          (v) => _report.weapCount = v,
          _report.weapCode,
          weapList,
          (v) => _report.weapCode = v,
          108,
        ),
        pair(
          'VIP (Nb / Type)',
          _report.vipCount,
          counts,
          (v) => _report.vipCount = v,
          _report.vipCode,
          vipList,
          (v) => _report.vipCode = v,
          110,
        ),
        if (_isAdmin)
          _BounceTap(
            onTap: _openAdminSsrDialog,
            child: const Tooltip(
              message: 'Modifier la liste SSR (Admin)',
              child: Padding(
                padding: EdgeInsets.all(4),
                child: Icon(Icons.settings, size: 16, color: _navy),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildNotocWithNil(bool editable) {
    final items = FlightReportData.notocOptions;
    final current =
        items.contains(_report.notocRequired) ? _report.notocRequired : 'NIL';
    final isAlert = current != 'NIL';
    return _FocusHighlightScope(
      builder: (_, hasFocus) => SizedBox(
        width: 245,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: hasFocus
                ? const EdgeInsets.symmetric(horizontal: 4, vertical: 1)
                : EdgeInsets.zero,
            decoration: hasFocus
                ? BoxDecoration(
                    color: const Color(0xFFFEF9C3),
                    borderRadius: BorderRadius.circular(3),
                  )
                : null,
            child: Text(
              'NOTOC Req.',
              style: TextStyle(
                color: hasFocus ? const Color(0xFF92400E) : _textMuted,
                fontSize: 9.5,
                fontWeight: hasFocus ? FontWeight.w800 : FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 2),
          SizedBox(
            height: 26,
            child: DropdownButtonFormField<String>(
              value: current,
              isDense: true,
              isExpanded: true,
              focusColor: const Color(0xFFFEF9C3),
              dropdownColor: Colors.white,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: isAlert ? const Color(0xFFB45309) : _textMain,
              ),
              decoration: InputDecoration(
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                filled: true,
                fillColor: hasFocus && editable
                    ? const Color(0xFFFEF9C3)
                    : (isAlert ? const Color(0xFFFED7AA) : _skyBg),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                  borderSide: const BorderSide(color: _border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                  borderSide:
                      const BorderSide(color: Color(0xFFD97706), width: 1.2),
                ),
              ),
              items: items
                  .map((s) => DropdownMenuItem(
                        value: s,
                        child: Text(
                          s,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 10.5),
                        ),
                      ))
                  .toList(),
              onChanged: editable
                  ? (v) => setState(() {
                        _report.notocRequired = v ?? 'NIL';
                        _bumpStatus();
                      })
                  : null,
            ),
          ),
          _inlineCheck('NIL', _report.notocRequired == 'NIL', editable,
              (checked) {
            setState(() {
              _report.notocRequired = checked ? 'NIL' : items[1];
              _bumpStatus();
            });
          }),
        ]),
      ),
    );
  }

  // ---------- PART 3 : PASSAGE DÉPART ----------
  Widget _buildPart3() {
    final openLate = _report.isCheckInOpenLate(slaOpenMin: _slaCheckinOpenMin);
    final closeLate =
        _report.isCheckInCloseLate(slaCloseMin: _slaCheckinCloseMin);
    final boardLate =
        _report.isBoardingStartLate(slaBoardMin: _slaBoardingStartMin);
    final openStatus =
        _report.checkInOpenStatus(slaOpenMin: _slaCheckinOpenMin);
    final chkDur = _report.checkInDurationMin();

    return _excelCard('03 · PASSAGE DÉPART', _passageBlue, [
      if (!_isHidden('chkAgentsSetup'))
        _rowTime(
          'Mise en place comptoir',
          'p3_ag',
          _report.chkAgentsSetup,
          (v) => _report.chkAgentsSetup = v,
          editable: _canEditPassage && _report.isDepartureActive,
          na: !_report.isDepartureActive,
          zebra: false,
        ),
      _rowTime(
        'Ouverture comptoir (STD-${_slaCheckinOpenMin}m)',
        'p3_op',
        _report.chkOpen,
        (v) => _report.chkOpen = v,
        editable: _canEditPassage && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        slaRedText: openLate,
        badge: openStatus,
        badgeBg: openStatus == 'OK'
            ? const Color(0xFFDCFCE7)
            : (openLate ? const Color(0xFFFEE2E2) : null),
        badgeFg: openStatus == 'OK'
            ? const Color(0xFF15803D)
            : (openLate ? const Color(0xFFB91C1C) : _textMuted),
        zebra: true,
      ),
      if (openLate && _report.isDepartureActive)
        _rowWideTxt(
          'Obs. retard ouverture',
          'p3_opo',
          _report.chkOpenObs,
          (v) => _report.chkOpenObs = v,
          hint: 'Ex: À la demande du chef d\'escale',
          editable: _canEditPassage,
          zebra: false,
        ),
      _rowShell(
        false,
        'Fermeture comptoir (STD-${_slaCheckinCloseMin}m)',
        FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              _traitBox(
                chkDur == null ? '-- mn' : '${chkDur} mn',
                bg: closeLate
                    ? const Color(0xFFFEE2E2)
                    : const Color(0xFFDCFCE7),
                fg: closeLate
                    ? const Color(0xFFB91C1C)
                    : const Color(0xFF15803D),
                bd: closeLate
                    ? const Color(0xFFEF4444)
                    : const Color(0xFF86EFAC),
              ),
              const SizedBox(width: 5),
              SizedBox(
                width: 74,
                child: FocusTraversalOrder(
                  order: const NumericFocusOrder(0),
                  child: _timeInputBox(
                    'p3_cl',
                    _report.chkClose,
                    (v) => _report.chkClose = v,
                    editable: _canEditPassage && _report.isDepartureActive,
                    na: !_report.isDepartureActive,
                    redText: closeLate,
                  ),
                ),
              ),
              if (closeLate && _report.isDepartureActive) ...[
                const SizedBox(width: 5),
                Expanded(
                  child: SizedBox(
                    height: 23,
                    child: FocusTraversalOrder(
                      order: const NumericFocusOrder(1),
                      child: _SmartInputBox(
                        controller: _ctrl('p3_clo', _report.chkCloseObs),
                        editable: _canEditPassage,
                        na: false,
                        isTime: false,
                        redText: true,
                        hint: 'Obs. fermeture tardive',
                        textAlign: TextAlign.left,
                        baseFillColor: const Color(0xFFFEF2F2),
                        onChanged: (v) {
                          _report.chkCloseObs = v;
                          _bumpStatus();
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        width: closeLate && _report.isDepartureActive ? 290 : 148,
      ),
      if (!_isHidden('flightClosureSent'))
        _rowTime(
          'Transmission arrêt de vol',
          'p3_fc',
          _report.flightClosureSent,
          (v) => _report.flightClosureSent = v,
          editable: _canEditPassage && _report.isDepartureActive,
          na: !_report.isDepartureActive,
          zebra: false,
        ),
      if (!_isHidden('topBoardingCabinReady'))
        _rowTime(
          'Top embarquement / Cabin ready',
          'p3_bm',
          _report.topBoardingCabinReady,
          (v) {
            _report.topBoardingCabinReady = v;
            _syncPair(
              'opsTopBoardingCrew',
              'p5_top',
              v,
              (x) => _report.opsTopBoardingCrew = x,
            );
          },
          editable: _canEditPassage && _report.isDepartureActive,
          na: !_report.isDepartureActive,
          zebra: true,
        ),
      _rowPairTime(
        '1er / Dernier Pax Cobus',
        'p3_c1',
        _report.paxCobusFirst,
        (v) => _report.paxCobusFirst = v,
        'p3_c2',
        _report.paxCobusLast,
        (v) => _report.paxCobusLast = v,
        editable: _canEditPassage && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        zebra: false,
      ),
      _rowTxt(
        'Nbre de rotations Cobus (embarquement)',
        'p3_cob_rot',
        _report.cobusRotationsDep,
        (v) => setState(() {
          _report.cobusRotationsDep = v;
          if (!FlightReportData.isCobusRotationsExceeded(v)) {
            _report.cobusRotationsDepReason = '';
            _ctrl('p3_cob_obs', '', forceSync: true);
          } else {
            _report.cobusRotationsDepReason =
                _cleanEditableValue(_report.cobusRotationsDepReason);
          }
        }),
        hint: 'Max 2',
        keyboardType: TextInputType.number,
        editable: _canEditPassage && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        redText: _report.isCobusRotationsDepExceeded,
        badge: _report.isCobusRotationsDepExceeded ? 'Max 2 dépassé' : null,
        badgeBg: const Color(0xFFFEE2E2),
        badgeFg: const Color(0xFFB91C1C),
        zebra: true,
      ),
      if (_report.isCobusRotationsDepExceeded && _report.isDepartureActive)
        _rowWideTxt(
          'Motif rotations > 2',
          'p3_cob_obs',
          _cleanEditableValue(_report.cobusRotationsDepReason),
          (v) => _report.cobusRotationsDepReason = v,
          hint: 'Préciser le motif (> 2 rotations Cobus)...',
          editable: _canEditPassage,
          redText: true,
          width: 300,
          zebra: false,
        ),
      _rowVipMinibus(
        _report.vipMinibusDepRequired,
        (v) => _report.vipMinibusDepRequired = v,
        'p3_vipbus_rot',
        _report.vipMinibusDepRotations,
        (v) => _report.vipMinibusDepRotations = v,
        'p3_vipbus_obs',
        _report.vipMinibusDepReason,
        (v) => _report.vipMinibusDepReason = v,
        exceeded: _report.isVipMinibusDepExceeded,
        editable: _canEditPassage && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        zebra: false,
      ),
      if (_report.isVipMinibusDepExceeded && _report.isDepartureActive)
        _rowWideTxt(
          'Motif rotation > 2',
          'p3_vipbus_obs',
          _cleanEditableValue(_report.vipMinibusDepReason),
          (v) => _report.vipMinibusDepReason = v,
          hint: 'Préciser le motif (> 2 rotations minibus VIP)...',
          editable: _canEditPassage,
          redText: true,
          width: 300,
          zebra: true,
        ),
      _rowPairTime(
        '1er / Dernier Pax Avion',
        'p3_a1',
        _report.paxAcFirst,
        (v) => _report.paxAcFirst = v,
        'p3_a2',
        _report.paxAcLast,
        (v) => _report.paxAcLast = v,
        editable: _canEditPassage && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        firstRedText: boardLate,
        zebra: true,
      ),
      _rowDropdown(
        'Remise PIL équipage',
        _report.pilHanded,
        (v) => _report.pilHanded = v,
        editable: _canEditPassage && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        zebra: false,
      ),
      if (FlightReportData.normalizeOuiNon(_report.pilHanded) == 'NON' &&
          _report.isDepartureActive)
        _rowWideTxt(
          'Obs. PIL non remise',
          'p3_plo',
          _report.pilHandedObs,
          (v) => _report.pilHandedObs = v,
          editable: _canEditPassage,
          zebra: true,
        ),
      _buildDynamicRemarksRow(
        'RMK Passage Départ',
        'p3_rmk',
        _report.passageDepRemarks,
        fieldKey: 'passageDepRemarks',
        onSyncLegacy: () {
          _report.passageDepRmk = _joinRmks(_report.passageDepRemarks);
          _dirtyKeys.add('passageDepRmk');
        },
        editable: _canEditPassage && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        zebra: true,
      ),
      _rowIncident(
        _report.passageDepIncidentRequired,
        (v) => _report.passageDepIncidentRequired = v,
        'p3_inc',
        _report.passageDepIncidentDesc,
        (v) => _report.passageDepIncidentDesc = v,
        editable: _canEditPassage && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        zebra: false,
      ),
      _rowWideTxt(
        'Agent(s)',
        'p3_agt',
        _report.passageDepAgents,
        (v) => _report.passageDepAgents = v,
        editable: _canEditPassage && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        zebra: true,
      ),
    ]);
  }

  // ---------- PART 4 : PASSAGE ARRIVÉE ----------
  Widget _buildPart4() {
    final arrCobusExceeded =
        _report.isCobusRotationsArrExceeded && _report.isArrivalActive;
    final arrVipExceeded =
        _report.isVipMinibusArrExceeded && _report.isArrivalActive;
    return _excelCard('04 · PASSAGE ARRIVÉE', _passageBlue, [
      if (!_isHidden('arrAgentsSetup'))
        _rowTime(
          'Mise en place Agents',
          'p4_ag',
          _report.arrAgentsSetup,
          (v) => _report.arrAgentsSetup = v,
          editable: _canEditPassage && _report.isArrivalActive,
          na: !_report.isArrivalActive,
          zebra: false,
        ),
      _rowTime(
        '1er Pax débarqué',
        'p4_d1',
        _report.paxDeboardFirst,
        (v) => _report.paxDeboardFirst = v,
        editable: _canEditPassage && _report.isArrivalActive,
        na: !_report.isArrivalActive,
        zebra: true,
      ),
      _rowPairTime(
        'Livraison 1er / Dernier bagage cabine',
        'p4_cb1',
        _report.cabinBagFirst,
        (v) => _report.cabinBagFirst = v,
        'p4_cb2',
        _report.cabinBagLast,
        (v) => _report.cabinBagLast = v,
        editable: _canEditPassage && _report.isArrivalActive,
        na: !_report.isArrivalActive,
        zebra: false,
      ),
      _rowTime(
        'Dernier Pax débarqué',
        'p4_d2',
        _report.paxDeboardLast,
        (v) => _report.paxDeboardLast = v,
        editable: _canEditPassage && _report.isArrivalActive,
        na: !_report.isArrivalActive,
        zebra: true,
      ),
      _rowTxt(
        'Nbre de rotations Cobus (débarquement)',
        'p4_cob_rot',
        _report.cobusRotationsArr,
        (v) => setState(() {
          _report.cobusRotationsArr = v;
          if (!FlightReportData.isCobusRotationsExceeded(v)) {
            _report.cobusRotationsArrReason = '';
            _ctrl('p4_cob_obs', '', forceSync: true);
          } else {
            _report.cobusRotationsArrReason =
                _cleanEditableValue(_report.cobusRotationsArrReason);
          }
        }),
        hint: 'Max 2',
        keyboardType: TextInputType.number,
        editable: _canEditPassage && _report.isArrivalActive,
        na: !_report.isArrivalActive,
        redText: _report.isCobusRotationsArrExceeded,
        badge: _report.isCobusRotationsArrExceeded ? 'Max 2 dépassé' : null,
        badgeBg: const Color(0xFFFEE2E2),
        badgeFg: const Color(0xFFB91C1C),
        zebra: false,
      ),
      if (arrCobusExceeded)
        _rowWideTxt(
          'Motif rotations > 2',
          'p4_cob_obs',
          _cleanEditableValue(_report.cobusRotationsArrReason),
          (v) => _report.cobusRotationsArrReason = v,
          hint: 'Préciser le motif (> 2 rotations Cobus)...',
          editable: _canEditPassage,
          redText: true,
          width: 300,
          zebra: true,
        ),
      _rowVipMinibus(
        _report.vipMinibusArrRequired,
        (v) => _report.vipMinibusArrRequired = v,
        'p4_vipbus_rot',
        _report.vipMinibusArrRotations,
        (v) => _report.vipMinibusArrRotations = v,
        'p4_vipbus_obs',
        _report.vipMinibusArrReason,
        (v) => _report.vipMinibusArrReason = v,
        exceeded: _report.isVipMinibusArrExceeded,
        editable: _canEditPassage && _report.isArrivalActive,
        na: !_report.isArrivalActive,
        zebra: !arrCobusExceeded,
      ),
      if (arrVipExceeded)
        _rowWideTxt(
          'Motif rotation > 2',
          'p4_vipbus_obs',
          _cleanEditableValue(_report.vipMinibusArrReason),
          (v) => _report.vipMinibusArrReason = v,
          hint: 'Préciser le motif (> 2 rotations minibus VIP)...',
          editable: _canEditPassage,
          redText: true,
          width: 300,
          zebra: arrCobusExceeded,
        ),
      _buildDynamicRemarksRow(
        'Autre remarque arrivée',
        'p4_rmk',
        _report.passageArrRemarks,
        fieldKey: 'passageArrRemarks',
        onSyncLegacy: () {
          _report.passageArrRmk = _joinRmks(_report.passageArrRemarks);
          _dirtyKeys.add('passageArrRmk');
        },
        editable: _canEditPassage && _report.isArrivalActive,
        na: !_report.isArrivalActive,
        zebra: false,
      ),
      _rowIncident(
        _report.passageArrIncidentRequired,
        (v) => _report.passageArrIncidentRequired = v,
        'p4_inc',
        _report.passageArrIncidentDesc,
        (v) => _report.passageArrIncidentDesc = v,
        editable: _canEditPassage && _report.isArrivalActive,
        na: !_report.isArrivalActive,
        zebra: true,
      ),
      _rowWideTxt(
        'Agent(s)',
        'p4_agt',
        _report.passageArrAgents,
        (v) => _report.passageArrAgents = v,
        editable: _canEditPassage && _report.isArrivalActive,
        na: !_report.isArrivalActive,
        zebra: false,
      ),
    ]);
  }

  // ---------- PART 5 : OPÉRATIONS DÉPART ----------
  Widget _buildPart5() {
    final taxi = _report.taxiMinutes();
    final isDepOnly = _report.opMode == FlightOpMode.departureOnly;
    final fuelDepYes =
        FlightReportData.normalizeOuiNon(_report.opsDepFuelRequired) == 'OUI';
    final depSnpcWait = _report.depSnpcWaitMinutes();
    final blockDepLate = _report.isBlockDepartureLate;
    final blockDepDelayMin = _report.blockDepartureDelayMinutes();

    return _excelCard('05 · OPÉRATIONS DÉPART', _opsTeal, [
      if (isDepOnly) ...[
        _rowWideTxt(
          'Nom agent opérations',
          'p5_ag',
          _report.opsDepAgentOnGround,
          (v) => _report.opsDepAgentOnGround = v,
          hint: 'Nom complet',
          editable: _canEditOps && _report.isDepartureActive,
          na: !_report.isDepartureActive,
          zebra: false,
        ),
        _rowTime(
          'Mise en place terrain',
          'p5_ag_t',
          _report.opsDepSetupTime,
          (v) => _report.opsDepSetupTime = v,
          editable: _canEditOps && _report.isDepartureActive,
          na: !_report.isDepartureActive,
          zebra: true,
        ),
        _rowTime(
          'Arrivée crew (ou N/A)',
          'p5_ca',
          _report.opsDepCrewArrAirport,
          (v) => _report.opsDepCrewArrAirport = v,
          editable: _canEditOps && _report.isDepartureActive,
          na: !_report.isDepartureActive,
          zebra: false,
        ),
        _rowTime(
          '1er contact avec crew',
          'p5_1st',
          _report.opsDepFirstContactCrew,
          (v) => _report.opsDepFirstContactCrew = v,
          editable: _canEditOps && _report.isDepartureActive,
          na: !_report.isDepartureActive,
          zebra: true,
        ),
        _rowTime(
          'Remise du dossier de vol au crew',
          'p5_fld_crew',
          _report.opsDepFlightFolderToCrew,
          (v) => _report.opsDepFlightFolderToCrew = v,
          editable: _canEditOps && _report.isDepartureActive,
          na: !_report.isDepartureActive,
          zebra: false,
        ),
        _rowConditionalYesNoTime(
          'Demande fuel par crew',
          _report.opsDepFuelRequired,
          (v) {
            _report.opsDepFuelRequired = v;
            if (v == 'NON') {
              _report.opsDepSnpcSent = '';
              _report.opsDepSnpcArrivalTime = '';
              _ctrl('p5_snpc', '', forceSync: true);
              _ctrl('p5_snpc_arr', '', forceSync: true);
            } else {
              _report.opsDepFuelRequest =
                  _cleanEditableValue(_report.opsDepFuelRequest);
              _report.opsDepSnpcSent =
                  _cleanEditableValue(_report.opsDepSnpcSent);
              _report.opsDepSnpcArrivalTime =
                  _cleanEditableValue(_report.opsDepSnpcArrivalTime);
              _ctrl('p5_fl', _report.opsDepFuelRequest, forceSync: true);
              _ctrl('p5_snpc', _report.opsDepSnpcSent, forceSync: true);
              _ctrl('p5_snpc_arr', _report.opsDepSnpcArrivalTime,
                  forceSync: true);
            }
          },
          'p5_fl',
          _report.opsDepFuelRequest,
          (v) => _report.opsDepFuelRequest = v,
          editable: _canEditOps && _report.isDepartureActive,
          na: !_report.isDepartureActive,
          hideTimeWhenNo: true,
          zebra: false,
        ),
        if (fuelDepYes && _report.isDepartureActive) ...[
          _rowTime(
            'Transmission message SNPC',
            'p5_snpc',
            _cleanEditableValue(_report.opsDepSnpcSent),
            (v) => _report.opsDepSnpcSent = v,
            editable: _canEditOps && _report.isDepartureActive,
            na: !_report.isDepartureActive,
            zebra: true,
          ),
          _rowShell(
            false,
            'Heure arrivée SNPC',
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _traitBox(
                  depSnpcWait == null ? '-- mn' : '$depSnpcWait mn',
                  bg: const Color(0xFFFEF3C7),
                  fg: const Color(0xFFB45309),
                  bd: const Color(0xFFF59E0B),
                ),
                const SizedBox(width: 5),
                SizedBox(
                  width: 74,
                  child: _timeInputBox(
                    'p5_snpc_arr',
                    _cleanEditableValue(_report.opsDepSnpcArrivalTime),
                    (v) => _report.opsDepSnpcArrivalTime = v,
                    editable: _canEditOps && _report.isDepartureActive,
                    na: !_report.isDepartureActive,
                  ),
                ),
              ],
            ),
            width: 150,
          ),
        ],
      ],
      _rowTime(
        'Réception arrêt de vol',
        'p5_rcv',
        _report.opsFlightClosureReceived,
        (v) => _report.opsFlightClosureReceived = v,
        editable: _canEditOps && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        zebra: true,
      ),
      _rowTime(
        'Remise arrêt de vol au Crew',
        'p5_avc',
        _report.opsFlightClosureToCrew,
        (v) => _report.opsFlightClosureToCrew = v,
        editable: _canEditOps && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        zebra: false,
      ),
      if (!_isHidden('opsWeatherToCrew'))
        _rowTime(
          'Remise dossier météo au Crew',
          'p5_wx',
          _report.opsWeatherToCrew,
          (v) => _report.opsWeatherToCrew = v,
          editable: _canEditOps && _report.isDepartureActive,
          na: !_report.isDepartureActive,
          zebra: true,
        ),
      _rowTime(
        'Top embarquement par crew',
        'p5_top',
        _report.opsTopBoardingCrew,
        (v) {
          _report.opsTopBoardingCrew = v;
          _syncPair(
            'topBoardingCabinReady',
            'p3_bm',
            v,
            (x) => _report.topBoardingCabinReady = x,
          );
        },
        editable: _canEditOps && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        zebra: false,
      ),
      _rowTime(
        'Transmission top embarq. lecteur',
        'p5_ldr',
        _report.opsBoardingToGateReader,
        (v) => _report.opsBoardingToGateReader = v,
        editable: _canEditOps && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        zebra: true,
      ),
      _rowTime(
        'Loadsheet à bord',
        'p5_ls',
        _report.loadsheetOnboard,
        (v) => _report.loadsheetOnboard = v,
        editable: _canEditOps && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        zebra: false,
      ),
      _rowTime(
        'Fermeture porte cabine',
        'p5_cdc',
        _report.opsCabinDoorClosedDep,
        (v) => _report.opsCabinDoorClosedDep = v,
        editable: _canEditOps && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        zebra: true,
      ),
      _rowTime(
        'Block Départ',
        'p5_atd',
        _report.opsDepOffBlock,
        (v) {
          _report.opsDepOffBlock = v;
          _syncPair(
            'atdOffBlock',
            'p1_atd',
            v,
            (x) => _report.atdOffBlock = x,
          );
          _ensureDelayStateOnBlockChange();
        },
        editable: _canEditOps && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        slaRedText: blockDepLate,
        badge: blockDepLate && blockDepDelayMin != null
            ? '+$blockDepDelayMin mn'
            : null,
        badgeBg: const Color(0xFFFEE2E2),
        badgeFg: const Color(0xFFB91C1C),
        zebra: false,
      ),
      _rowShell(
        true,
        'Décollage',
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            _traitBox(
              taxi == null ? '-- min Taxi' : '$taxi min Taxi',
              bg: _skyBg,
              fg: _navy,
              bd: const Color(0xFF7DD3FC),
            ),
            const SizedBox(width: 5),
            SizedBox(
              width: 74,
              child: _timeInputBox(
                'p5_tk',
                _report.opsDepTakeoff,
                (v) {
                  _report.opsDepTakeoff = v;
                  _syncPair(
                    'takeoff',
                    'p1_tk',
                    v,
                    (x) => _report.takeoff = x,
                  );
                },
                editable: _canEditOps && _report.isDepartureActive,
                na: !_report.isDepartureActive,
              ),
            ),
          ],
        ),
        width: 170,
      ),
      _buildDynamicRemarksRow(
        'RMK',
        'p5_rmk',
        _report.opsDepRemarks,
        fieldKey: 'opsDepRemarks',
        onSyncLegacy: () {
          _report.opsDepRmk = _joinRmks(_report.opsDepRemarks);
          _dirtyKeys.add('opsDepRmk');
        },
        editable: _canEditOps && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        zebra: false,
      ),
      _rowIncident(
        _report.opsDepIncidentRequired,
        (v) => _report.opsDepIncidentRequired = v,
        'p5_inc',
        _report.opsDepIncidentDesc,
        (v) => _report.opsDepIncidentDesc = v,
        editable: _canEditOps && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        zebra: true,
      ),
      _rowWideTxt(
        'Agent(s)',
        'p5_agt',
        _report.opsDepAgents,
        (v) => _report.opsDepAgents = v,
        editable: _canEditOps && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        zebra: false,
      ),
    ]);
  }

  // ---------- PART 6 : OPÉRATIONS ARRIVÉE ----------
  Widget _buildPart6() {
    final snpcWait = _report.snpcWaitMinutes();
    final arrGround = _report.arrivalGroundTimeMinutes();
    final fuelArrYes =
        FlightReportData.normalizeOuiNon(_report.opsArrFuelRequired) == 'OUI';
    final isArrOnly = _report.opMode == FlightOpMode.arrivalOnly;
    final isTurnaround = _report.opMode == FlightOpMode.turnaround;
    return _excelCard('06 · OPÉRATIONS ARRIVÉE', _opsTeal, [
      _rowWideTxt(
        'Nom agent opérations',
        'p6_ag',
        _report.opsArrAgentOnGround,
        (v) => _report.opsArrAgentOnGround = v,
        hint: 'Nom complet',
        editable: _canEditOps && _report.isArrivalActive,
        na: !_report.isArrivalActive,
        zebra: false,
      ),
      _rowTime(
        'Mise en place terrain',
        'p6_ag_t',
        _report.opsArrSetupTime,
        (v) => _report.opsArrSetupTime = v,
        editable: _canEditOps && _report.isArrivalActive,
        na: !_report.isArrivalActive,
        zebra: true,
      ),
      _rowTime(
        'Block arrivée',
        'p6_ata',
        _report.opsArrOnBlock,
        (v) {
          _report.opsArrOnBlock = v;
          _syncPair(
            'ataOnBlock',
            'p1_ata',
            v,
            (x) => _report.ataOnBlock = x,
          );
        },
        editable: _canEditOps && _report.isArrivalActive,
        na: !_report.isArrivalActive,
        zebra: false,
      ),
      _rowTime(
        '1er contact avec crew',
        'p6_1st',
        _report.opsArrFirstContactCrew,
        (v) => _report.opsArrFirstContactCrew = v,
        editable: _canEditOps && _report.isArrivalActive,
        na: !_report.isArrivalActive,
        zebra: true,
      ),
      if (isTurnaround)
        _rowWideTxt(
          'Remise du dossier de vol au crew',
          'p6_fld_crew',
          _report.opsArrFlightFolderToCrew,
          (v) => _report.opsArrFlightFolderToCrew = v,
          hint: 'Heure ou précision...',
          editable: _canEditOps && _report.isArrivalActive,
          na: !_report.isArrivalActive,
          zebra: false,
        ),
      _rowTxt(
        'Nbre pax arrivée',
        'p6_pa',
        _report.paxArr,
        (v) => _report.paxArr = v,
        editable: _canEditOps && _report.isArrivalActive,
        na: !_report.isArrivalActive,
        zebra: false,
      ),
      _rowConditionalYesNoTime(
        'Demande fuel',
        _report.opsArrFuelRequired,
        (v) {
          _report.opsArrFuelRequired = v;
          if (v == 'NON') {
            _report.opsArrFuelRequest = '';
            _report.opsArrSnpcSent = '';
            _report.snpcArrivalTime = '';
            _ctrl('p6_fl', '', forceSync: true);
            _ctrl('p6_msnpc', '', forceSync: true);
            _ctrl('p6_snpc', '', forceSync: true);
          } else {
            _report.opsArrFuelRequest =
                _cleanEditableValue(_report.opsArrFuelRequest);
            _report.opsArrSnpcSent =
                _cleanEditableValue(_report.opsArrSnpcSent);
            _report.snpcArrivalTime =
                _cleanEditableValue(_report.snpcArrivalTime);
            _ctrl('p6_fl', _report.opsArrFuelRequest, forceSync: true);
            _ctrl('p6_msnpc', _report.opsArrSnpcSent, forceSync: true);
            _ctrl('p6_snpc', _report.snpcArrivalTime, forceSync: true);
          }
        },
        'p6_fl',
        _report.opsArrFuelRequest,
        (v) => _report.opsArrFuelRequest = v,
        editable: _canEditOps && _report.isArrivalActive,
        na: !_report.isArrivalActive,
        hideTimeWhenNo: true,
        zebra: true,
      ),
      if (fuelArrYes && _report.isArrivalActive) ...[
        _rowTime(
          'Transmission message SNPC',
          'p6_msnpc',
          _cleanEditableValue(_report.opsArrSnpcSent),
          (v) => _report.opsArrSnpcSent = v,
          editable: _canEditOps && _report.isArrivalActive,
          na: !_report.isArrivalActive,
          zebra: false,
        ),
        _rowShell(
          true,
          'Heure arrivée SNPC',
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              _traitBox(
                snpcWait == null ? '-- mn' : '$snpcWait mn',
                bg: const Color(0xFFFEF3C7),
                fg: const Color(0xFFB45309),
                bd: const Color(0xFFF59E0B),
              ),
              const SizedBox(width: 5),
              SizedBox(
                width: 74,
                child: _timeInputBox(
                  'p6_snpc',
                  _cleanEditableValue(_report.snpcArrivalTime),
                  (v) => _report.snpcArrivalTime = v,
                  editable: _canEditOps && _report.isArrivalActive,
                  na: !_report.isArrivalActive,
                ),
              ),
            ],
          ),
          width: 150,
        ),
      ],
      if (isArrOnly)
        _rowTime(
          'Fermeture porte cabine',
          'p6_cdc',
          _report.cabinDoorClosedArr,
          (v) => _report.cabinDoorClosedArr = v,
          editable: _canEditOps && _report.isArrivalActive,
          na: !_report.isArrivalActive,
          badge: arrGround == null ? null : '${arrGround}m',
          badgeBg: _skyBg,
          badgeFg: _navy,
          zebra: false,
        ),
      _buildDynamicRemarksRow(
        'RMK',
        'p6_rmk',
        _report.opsArrRemarks,
        fieldKey: 'opsArrRemarks',
        onSyncLegacy: () {
          _report.opsArrRmk = _joinRmks(_report.opsArrRemarks);
          _dirtyKeys.add('opsArrRmk');
        },
        editable: _canEditOps && _report.isArrivalActive,
        na: !_report.isArrivalActive,
        zebra: true,
      ),
      _rowIncident(
        _report.opsArrIncidentRequired,
        (v) => _report.opsArrIncidentRequired = v,
        'p6_inc',
        _report.opsArrIncidentDesc,
        (v) => _report.opsArrIncidentDesc = v,
        editable: _canEditOps && _report.isArrivalActive,
        na: !_report.isArrivalActive,
        zebra: false,
      ),
    ]);
  }

  // ---------- PART 7 : PISTE DÉPART ----------
  Widget _buildPart7() {
    final isDepOnly = _report.opMode == FlightOpMode.departureOnly;
    return _excelCard('07 · PISTE DÉPART', _pisteIndigo, [
      if (isDepOnly) ...[
        _rowTime(
          'Positionnement matériel apparaux',
          'p7_eq',
          _report.pisteDepEqptPos,
          (v) => _report.pisteDepEqptPos = v,
          editable: _canEditPiste && _report.isDepartureActive,
          na: !_report.isDepartureActive,
          zebra: false,
        ),
        _rowTime(
          'Positionnement agent piste sur le terrain',
          'p7_ag',
          _report.pisteDepAgentsOnGround,
          (v) => _report.pisteDepAgentsOnGround = v,
          editable: _canEditPiste && _report.isDepartureActive,
          na: !_report.isDepartureActive,
          zebra: true,
        ),
        _rowTime(
          'Ouverture porte de soute',
          'p7_hdo',
          _report.pisteDepHoldDoorOpen,
          (v) => _report.pisteDepHoldDoorOpen = v,
          editable: _canEditPiste && _report.isDepartureActive,
          na: !_report.isDepartureActive,
          zebra: false,
        ),
      ],
      _rowTime(
        'Chargement 1er bagages',
        'p7_ls',
        _report.baggageLoadingStart,
        (v) => _report.baggageLoadingStart = v,
        editable: _canEditPiste && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        zebra: true,
      ),
      _rowTime(
        'Chargement dernier bagage',
        'p7_le',
        _report.baggageLoadingEnd,
        (v) => _report.baggageLoadingEnd = v,
        editable: _canEditPiste && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        zebra: false,
      ),
      _rowPairText(
        'Bag Dep Soute / Cabine',
        'p7_bs',
        _report.pisteDepBagHoldCount,
        'Soute',
        (v) => setState(() => _report.pisteDepBagHoldCount = v),
        'p7_bc',
        _report.pisteDepBagCabinCount,
        'Cabine',
        (v) => _report.pisteDepBagCabinCount = v,
        editable: _canEditPiste && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        badge: _report.hasDepartureBagsMismatch
            ? 'Point Bagage divergent avec passage'
            : null,
        badgeBg: const Color(0xFFFEE2E2),
        badgeFg: const Color(0xFFB91C1C),
        firstRedText: _report.hasDepartureBagsMismatch,
        zebra: true,
      ),
      _rowConditionalYesNoRange(
        'Recherche bagage(s) (De → À)',
        _report.bagSearchRequired,
        (v) => _report.bagSearchRequired = v,
        'p7_srch',
        _report.bagSearchTime,
        (v) => _report.bagSearchTime = v,
        'p7_srch_to',
        _report.bagSearchTo,
        (v) => _report.bagSearchTo = v,
        editable: _canEditPiste && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        zebra: false,
      ),
      if (!_isHidden('gpuDepRow'))
        _rowConditionalYesNoRange(
          'Utilisation GPU (De → À)',
          _report.gpuRequired,
          (v) => _report.gpuRequired = v,
          'p7_gpu',
          _report.gpuConnected,
          (v) => _report.gpuConnected = v,
          'p7_gpu_to',
          _report.gpuDepTo,
          (v) => _report.gpuDepTo = v,
          editable: _canEditPiste && _report.isDepartureActive,
          na: !_report.isDepartureActive,
          zebra: true,
        ),
      if (!_isHidden('lavatoryDepRow'))
        _rowConditionalYesNoRange(
          'Vidange toilette (De → À)',
          _report.lavatoryDepRequired,
          (v) => _report.lavatoryDepRequired = v,
          'p7_lav',
          _report.lavatoryDepTime,
          (v) => _report.lavatoryDepTime = v,
          'p7_lav_to',
          _report.lavatoryDepTo,
          (v) => _report.lavatoryDepTo = v,
          editable: _canEditPiste && _report.isDepartureActive,
          na: !_report.isDepartureActive,
          zebra: false,
        ),
      if (!_isHidden('asuDepRow'))
        _rowConditionalYesNoRange(
          'Utilisation ASU (De → À)',
          _report.asuDepRequired,
          (v) => _report.asuDepRequired = v,
          'p7_asu',
          _report.asuDepTime,
          (v) => _report.asuDepTime = v,
          'p7_asu_to',
          _report.asuDepTo,
          (v) => _report.asuDepTo = v,
          editable: _canEditPiste && _report.isDepartureActive,
          na: !_report.isDepartureActive,
          zebra: true,
        ),
      _rowTime(
        'Fermeture porte soute',
        'p7_hdc',
        _report.pisteDepHoldDoorClosed,
        (v) => _report.pisteDepHoldDoorClosed = v,
        editable: _canEditPiste && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        zebra: false,
      ),
      _rowTime(
        'Fouille FOD après départ vol',
        'p7_fod',
        _report.pisteDepFodAfter,
        (v) => _report.pisteDepFodAfter = v,
        editable: _canEditPiste && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        zebra: true,
      ),
      _buildDynamicRemarksRow(
        'RMK',
        'p7_rmk',
        _report.pisteDepRemarks,
        fieldKey: 'pisteDepRemarks',
        onSyncLegacy: () {
          _report.pisteDepRmk = _joinRmks(_report.pisteDepRemarks);
          _dirtyKeys.add('pisteDepRmk');
        },
        editable: _canEditPiste && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        zebra: false,
      ),
      _rowIncident(
        _report.pisteDepIncidentRequired,
        (v) => _report.pisteDepIncidentRequired = v,
        'p7_inc',
        _report.pisteDepIncidentDesc,
        (v) => _report.pisteDepIncidentDesc = v,
        editable: _canEditPiste && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        zebra: true,
      ),
      _rowWideTxt(
        'Agents',
        'p7_agt',
        _report.pisteDepAgents,
        (v) => _report.pisteDepAgents = v,
        editable: _canEditPiste && _report.isDepartureActive,
        na: !_report.isDepartureActive,
        zebra: false,
      ),
    ]);
  }

  // ---------- PART 8 : PISTE ARRIVÉE ----------
  Widget _buildPart8() => _excelCard('08 · PISTE ARRIVÉE', _pisteIndigo, [
        _rowTime(
          'Positionnement agent piste sur le terrain',
          'p8_ag',
          _report.pisteArrAgentsOnGround,
          (v) => _report.pisteArrAgentsOnGround = v,
          editable: _canEditPiste && _report.isArrivalActive,
          na: !_report.isArrivalActive,
          zebra: false,
        ),
        _rowTime(
          'Positionnement matériel apparaux',
          'p8_eq',
          _report.pisteArrEqptPos,
          (v) => _report.pisteArrEqptPos = v,
          editable: _canEditPiste && _report.isArrivalActive,
          na: !_report.isArrivalActive,
          zebra: true,
        ),
        _rowTime(
          "Fouille FOD avant l'arrivée",
          'p8_fod',
          _report.pisteArrFodBefore,
          (v) => _report.pisteArrFodBefore = v,
          editable: _canEditPiste && _report.isArrivalActive,
          na: !_report.isArrivalActive,
          zebra: false,
        ),
        _rowTime(
          'Ouverture porte soute',
          'p8_hdo',
          _report.pisteArrHoldDoorOpen,
          (v) => _report.pisteArrHoldDoorOpen = v,
          editable: _canEditPiste && _report.isArrivalActive,
          na: !_report.isArrivalActive,
          zebra: true,
        ),
        _rowTime(
          'Déchargement 1er bag soute',
          'p8_os',
          _report.offloadBagsStart,
          (v) => _report.offloadBagsStart = v,
          editable: _canEditPiste && _report.isArrivalActive,
          na: !_report.isArrivalActive,
          zebra: false,
        ),
        _rowTime(
          'Déchargement dernier bag soute',
          'p8_oe',
          _report.offloadBagsEnd,
          (v) => _report.offloadBagsEnd = v,
          editable: _canEditPiste && _report.isArrivalActive,
          na: !_report.isArrivalActive,
          zebra: true,
        ),
        _rowTxt(
          'Nbre Bagages ARR',
          'p8_bac',
          _report.bagsArrCount,
          (v) => _report.bagsArrCount = v,
          editable: _canEditPiste && _report.isArrivalActive,
          na: !_report.isArrivalActive,
          zebra: false,
        ),
        _rowConditionalYesNoRange(
          'Vidange toilette (De → À)',
          _report.lavatoryArrRequired,
          (v) => _report.lavatoryArrRequired = v,
          'p8_l1',
          _report.lavatoryArrFrom,
          (v) => _report.lavatoryArrFrom = v,
          'p8_l2',
          _report.lavatoryArrTo,
          (v) => _report.lavatoryArrTo = v,
          editable: _canEditPiste && _report.isArrivalActive,
          na: !_report.isArrivalActive,
          zebra: true,
        ),
        _rowTime(
          'Livraison 1er bagage',
          'p8_b1',
          _report.firstBagBelt,
          (v) => _report.firstBagBelt = v,
          editable: _canEditPiste && _report.isArrivalActive,
          na: !_report.isArrivalActive,
          zebra: false,
        ),
        _rowTime(
          'Livraison dernier bagage',
          'p8_b2',
          _report.lastBagBelt,
          (v) => _report.lastBagBelt = v,
          editable: _canEditPiste && _report.isArrivalActive,
          na: !_report.isArrivalActive,
          zebra: true,
        ),
        if (_report.opMode == FlightOpMode.arrivalOnly)
          _rowTime(
            'Fermeture porte soute',
            'p8_hdc',
            _report.pisteArrHoldDoorClosed,
            (v) => _report.pisteArrHoldDoorClosed = v,
            editable: _canEditPiste && _report.isArrivalActive,
            na: !_report.isArrivalActive,
            zebra: false,
          ),
        if (!_isHidden('gpuArrRow'))
          _rowConditionalYesNoRange(
            'Utilisation GPU (De → À)',
            _report.gpuArrRequired,
            (v) => _report.gpuArrRequired = v,
            'p8_gpu',
            _report.gpuArrTime,
            (v) => _report.gpuArrTime = v,
            'p8_gpu_to',
            _report.gpuArrTo,
            (v) => _report.gpuArrTo = v,
            editable: _canEditPiste && _report.isArrivalActive,
            na: !_report.isArrivalActive,
            zebra: true,
          ),
        if (!_isHidden('asuArrRow'))
          _rowConditionalYesNoRange(
            'Utilisation ASU (De → À)',
            _report.asuArrRequired,
            (v) => _report.asuArrRequired = v,
            'p8_asu',
            _report.asuArrTime,
            (v) => _report.asuArrTime = v,
            'p8_asu_to',
            _report.asuArrTo,
            (v) => _report.asuArrTo = v,
            editable: _canEditPiste && _report.isArrivalActive,
            na: !_report.isArrivalActive,
            zebra: false,
          ),
        _buildDynamicRemarksRow(
          'RMK',
          'p8_rmk',
          _report.pisteArrRemarks,
          fieldKey: 'pisteArrRemarks',
          onSyncLegacy: () {
            _report.pisteArrRmk = _joinRmks(_report.pisteArrRemarks);
            _dirtyKeys.add('pisteArrRmk');
          },
          editable: _canEditPiste && _report.isArrivalActive,
          na: !_report.isArrivalActive,
          zebra: true,
        ),
        _rowIncident(
          _report.pisteArrIncidentRequired,
          (v) => _report.pisteArrIncidentRequired = v,
          'p8_inc',
          _report.pisteArrIncidentDesc,
          (v) => _report.pisteArrIncidentDesc = v,
          editable: _canEditPiste && _report.isArrivalActive,
          na: !_report.isArrivalActive,
          zebra: false,
        ),
        _rowWideTxt(
          'Agents',
          'p8_agt',
          _report.pisteArrAgents,
          (v) => _report.pisteArrAgents = v,
          editable: _canEditPiste && _report.isArrivalActive,
          na: !_report.isArrivalActive,
          zebra: true,
        ),
      ]);

  // ---------- PART 9 : RETARDS (DL) OPS / REP UNIQUEMENT ----------
  Widget _buildPart9() {
    final canEdit = _canEditOps;
    return _excelCard('09 · RETARDS (DL)', _dlSlate, [
      _buildDelaysList(canEdit),
    ]);
  }

  // ---------- COMPOSANTS RÉUTILISABLES ----------
  Widget _excelCard(String title, Color headerColor, List<Widget> rows) =>
      Container(
        decoration: BoxDecoration(
          color: _bgCard,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: _border),
        ),
        clipBehavior: Clip.antiAlias,
        child: FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: headerColor,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              for (var i = 0; i < rows.length; i++)
                FocusTraversalOrder(
                  order: NumericFocusOrder(i.toDouble()),
                  child: rows[i],
                ),
            ],
          ),
        ),
      );

  Widget _traitBox(
    String text, {
    Color bg = const Color(0xFFF1F5F9),
    Color fg = _navy,
    Color bd = _border,
  }) =>
      Container(
        height: 23,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(3),
          border: Border.all(color: bd, width: 0.8),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: fg,
          ),
        ),
      );

  Widget _subBand(String title, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        color: bg,
        child: Text(
          title,
          style: TextStyle(color: fg, fontSize: 9.5, fontWeight: FontWeight.w800),
        ),
      );

  Widget _inlineCheck(
    String label,
    bool val,
    bool enabled,
    ValueChanged<bool> onChanged,
  ) =>
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: Checkbox(
              value: val,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
              onChanged: enabled ? (v) => onChanged(v ?? false) : null,
            ),
          ),
          const SizedBox(width: 3),
          Text(
            label,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: _textMuted,
            ),
          ),
        ],
      );

  Widget _cellWithCheck(
    String label,
    String key,
    String value,
    ValueChanged<String> onChanged,
    String checkValue, {
    required double width,
    bool editable = true,
    bool na = false,
  }) {
    final isChecked = !na && value.trim().toUpperCase() == checkValue;
    return SizedBox(
      width: width,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _cellTxt(
          label,
          key,
          value,
          onChanged,
          width: width,
          editable: editable && !isChecked,
          na: na,
        ),
        _inlineCheck(checkValue, isChecked, editable && !na, (checked) {
          final next = checked ? checkValue : '';
          _ctrl(key, next, forceSync: true);
          setState(() {
            onChanged(next);
            _bumpStatus();
          });
        }),
      ]),
    );
  }

  Widget _cellDate(
    String label,
    String value,
    ValueChanged<String> onChanged, {
    required double width,
    bool editable = true,
  }) {
    final norm = FlightReportData.normalizeFlightDate(value);
    final c = _ctrl('p1_date', norm);
    return _FocusHighlightScope(
      builder: (_, hasFocus) => SizedBox(
        width: width,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: hasFocus
                ? const EdgeInsets.symmetric(horizontal: 4, vertical: 1)
                : EdgeInsets.zero,
            decoration: hasFocus
                ? BoxDecoration(
                    color: const Color(0xFFFEF9C3),
                    borderRadius: BorderRadius.circular(3),
                  )
                : null,
            child: Text(
              label,
              style: TextStyle(
                color: hasFocus ? const Color(0xFF92400E) : _textMuted,
                fontSize: 9.5,
                fontWeight: hasFocus ? FontWeight.w800 : FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 2),
          SizedBox(
            height: 26,
            child: TextField(
              controller: c,
              readOnly: true,
              enabled: editable,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: _textMain,
              ),
              decoration: InputDecoration(
                isDense: true,
                suffixIcon: const Icon(Icons.calendar_month, size: 13, color: _navy),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                filled: true,
                fillColor: hasFocus && editable
                    ? const Color(0xFFFEF9C3)
                    : (editable ? Colors.white : const Color(0xFFF1F5F9)),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                  borderSide: const BorderSide(color: _border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                  borderSide: const BorderSide(color: Color(0xFFD97706), width: 1.2),
                ),
                disabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
              ),
              onTap: editable
                  ? () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: DateTime.tryParse(c.text) ?? DateTime.now(),
                        firstDate: DateTime(2023),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) {
                        final fmt =
                            '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                        c.text = fmt;
                        setState(() {
                          onChanged(fmt);
                          _bumpStatus();
                        });
                      }
                    }
                  : null,
            ),
          ),
        ]),
      ),
    );
  }

  Widget _cellTxt(
    String label,
    String key,
    String value,
    ValueChanged<String> onChanged, {
    required double width,
    bool editable = true,
    bool na = false,
    bool redText = false,
  }) {
    final c = _ctrl(key, na ? 'N/A' : value);
    return _FocusHighlightScope(
      builder: (_, hasFocus) => SizedBox(
        width: width,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: hasFocus
                ? const EdgeInsets.symmetric(horizontal: 4, vertical: 1)
                : EdgeInsets.zero,
            decoration: hasFocus
                ? BoxDecoration(
                    color: const Color(0xFFFEF9C3),
                    borderRadius: BorderRadius.circular(3),
                  )
                : null,
            child: Text(
              label,
              style: TextStyle(
                color: redText
                    ? const Color(0xFFB91C1C)
                    : (hasFocus ? const Color(0xFF92400E) : _textMuted),
                fontSize: 9.5,
                fontWeight: (hasFocus || redText) ? FontWeight.w800 : FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 2),
          SizedBox(
            height: 26,
            child: _SmartInputBox(
              controller: c,
              editable: editable && !na,
              na: na,
              isTime: false,
              redText: redText,
              textAlign: TextAlign.left,
              baseFillColor: Colors.white,
              onChanged: (v) {
                onChanged(v);
                _bumpStatus();
              },
            ),
          ),
        ]),
      ),
    );
  }

  Widget _cellTime(
    String label,
    String key,
    String value,
    ValueChanged<String> onChanged, {
    required double width,
    bool editable = true,
    bool na = false,
    bool greyLocked = false,
    bool redText = false,
  }) {
    final effective = na ? 'N/A' : value;
    final c = _ctrl(key, effective);
    final active = editable && !na && !greyLocked;

    return _FocusHighlightScope(
      builder: (_, hasFocus) => SizedBox(
        width: width,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: hasFocus
                ? const EdgeInsets.symmetric(horizontal: 4, vertical: 1)
                : EdgeInsets.zero,
            decoration: hasFocus
                ? BoxDecoration(
                    color: const Color(0xFFFEF9C3),
                    borderRadius: BorderRadius.circular(3),
                  )
                : null,
            child: Text(
              label,
              style: TextStyle(
                color: redText
                    ? const Color(0xFFB91C1C)
                    : (hasFocus ? const Color(0xFF92400E) : _textMuted),
                fontSize: 9.5,
                fontWeight: (hasFocus || redText) ? FontWeight.w800 : FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Tooltip(
            message: greyLocked
                ? 'Alimenté par Opérations uniquement'
                : 'Format heure : 08:40, 08h40, 0840 ou N/A',
            child: SizedBox(
              height: 26,
              child: _SmartInputBox(
                controller: c,
                editable: active,
                na: na || greyLocked,
                isTime: true,
                redText: redText,
                textAlign: TextAlign.center,
                baseFillColor: Colors.white,
                onChanged: (v) {
                  onChanged(v);
                  _bumpStatus();
                  if (v.trim().isEmpty ||
                      FlightReportData.normalizeTime(v) != null) {
                    setState(() {});
                  }
                },
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _cellDropdown(
    String label,
    String value,
    ValueChanged<String> onChanged, {
    required double width,
    bool editable = true,
  }) {
    const items = ['OUI', 'NON', 'N/A'];
    final normVal = FlightReportData.normalizeOuiNon(value, 'OUI');
    final cur = items.contains(normVal) ? normVal : 'OUI';
    return _FocusHighlightScope(
      builder: (_, hasFocus) => SizedBox(
        width: width,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: hasFocus
                ? const EdgeInsets.symmetric(horizontal: 4, vertical: 1)
                : EdgeInsets.zero,
            decoration: hasFocus
                ? BoxDecoration(
                    color: const Color(0xFFFEF9C3),
                    borderRadius: BorderRadius.circular(3),
                  )
                : null,
            child: Text(
              label,
              style: TextStyle(
                color: hasFocus ? const Color(0xFF92400E) : _textMuted,
                fontSize: 9.5,
                fontWeight: hasFocus ? FontWeight.w800 : FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 2),
          SizedBox(
            height: 26,
            child: DropdownButtonFormField<String>(
              value: cur,
              isDense: true,
              isExpanded: true,
              focusColor: const Color(0xFFFEF9C3),
              dropdownColor: Colors.white,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: _textMain,
              ),
              decoration: InputDecoration(
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                filled: true,
                fillColor: hasFocus && editable
                    ? const Color(0xFFFEF9C3)
                    : Colors.white,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                  borderSide: const BorderSide(color: _border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                  borderSide:
                      const BorderSide(color: Color(0xFFD97706), width: 1.2),
                ),
              ),
              items: items
                  .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                  .toList(),
              onChanged: editable
                  ? (v) => setState(() {
                        onChanged(v ?? 'OUI');
                        _bumpStatus();
                      })
                  : null,
            ),
          ),
        ]),
      ),
    );
  }

  // ---------- RANGÉES ALIGNÉES (Point 12 : surbrillance du label au focus) ----------
  Widget _rowShell(
    bool zebra,
    String label,
    Widget rightControl, {
    double? width,
    String? badge,
    Color? badgeBg,
    Color? badgeFg,
    Color? rowBgColor,
    Color? leftAccentColor,
    Color? labelColor,
    bool boldLabel = false,
  }) {
    return _FocusHighlightScope(
      builder: (_, hasFocus) => AnimatedContainer(
        duration: const Duration(milliseconds: 110),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
        decoration: BoxDecoration(
          color: hasFocus
              ? const Color(0xFFFEF9C3)
              : (rowBgColor ?? (zebra ? const Color(0xFFF8FAFC) : Colors.white)),
          border: Border(
            left: BorderSide(
              color: hasFocus
                  ? const Color(0xFFD97706)
                  : (leftAccentColor ?? Colors.transparent),
              width: 3,
            ),
            bottom: const BorderSide(color: Color(0xFFE2E8F0), width: 0.6),
          ),
        ),
        child: Row(children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: (hasFocus || boldLabel)
                    ? FontWeight.w800
                    : FontWeight.w400,
                color: hasFocus
                    ? const Color(0xFF92400E)
                    : (labelColor ?? _textMain),
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (badge != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
              margin: const EdgeInsets.only(right: 5),
              decoration: BoxDecoration(
                color: badgeBg ?? const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(3),
                border: badgeBg == const Color(0xFFFEE2E2)
                    ? Border.all(color: const Color(0xFFEF4444), width: 0.7)
                    : (badgeFg != null
                        ? Border.all(color: badgeFg.withOpacity(0.55), width: 0.7)
                        : null),
              ),
              child: Text(
                badge,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: badgeFg ?? _textMain,
                ),
              ),
            ),
          ],
          SizedBox(width: width ?? _kAlignedWidth, child: rightControl),
        ]),
      ),
    );
  }

  Widget _timeInputBox(
    String key,
    String value,
    ValueChanged<String> onChanged, {
    required bool editable,
    required bool na,
    bool redText = false,
  }) {
    final eff = na ? 'N/A' : value;
    final c = _ctrl(key, eff, forceSync: !na && eff.isEmpty && _controllers['${_sessionEpoch}_$key']?.text.trim().toUpperCase() == 'N/A');

    return Tooltip(
      message: 'Format heure : 08:40, 08h40, 0840 ou N/A',
      child: SizedBox(
        height: 23,
        child: _SmartInputBox(
          controller: c,
          editable: editable && !na,
          na: na,
          isTime: true,
          redText: redText,
          textAlign: TextAlign.center,
          baseFillColor: _skyBg.withOpacity(0.35),
          onChanged: (v) {
            onChanged(v);
            _bumpStatus();
            if (v.trim().isEmpty || FlightReportData.normalizeTime(v) != null) {
              setState(() {});
            }
          },
        ),
      ),
    );
  }

  Widget _rowTime(
    String label,
    String key,
    String value,
    ValueChanged<String> onChanged, {
    bool editable = true,
    bool na = false,
    bool slaRedText = false,
    String? badge,
    Color? badgeBg,
    Color? badgeFg,
    required bool zebra,
  }) =>
      _rowShell(
        zebra,
        label,
        _timeInputBox(
          key,
          value,
          onChanged,
          editable: editable,
          na: na,
          redText: slaRedText,
        ),
        badge: badge,
        badgeBg: badgeBg,
        badgeFg: badgeFg,
      );

  Widget _rowPairTime(
    String label,
    String k1,
    String v1,
    ValueChanged<String> on1,
    String k2,
    String v2,
    ValueChanged<String> on2, {
    bool editable = true,
    bool na = false,
    bool firstRedText = false,
    required bool zebra,
  }) =>
      _rowShell(
        zebra,
        label,
        FocusTraversalGroup(
          policy: OrderedTraversalPolicy(),
          child: Row(children: [
            Expanded(
              child: FocusTraversalOrder(
                order: const NumericFocusOrder(0),
                child: _timeInputBox(
                  k1,
                  v1,
                  on1,
                  editable: editable,
                  na: na,
                  redText: firstRedText,
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 2),
              child: Text('→', style: TextStyle(fontSize: 9, color: _textMuted)),
            ),
            Expanded(
              child: FocusTraversalOrder(
                order: const NumericFocusOrder(1),
                child: _timeInputBox(k2, v2, on2, editable: editable, na: na),
              ),
            ),
          ]),
        ),
      );

  Widget _rowTxt(
    String label,
    String key,
    String value,
    ValueChanged<String> onChanged, {
    String? hint,
    TextInputType? keyboardType,
    bool editable = true,
    bool na = false,
    bool redText = false,
    String? badge,
    Color? badgeBg,
    Color? badgeFg,
    required bool zebra,
  }) {
    final c = _ctrl(key, na ? 'N/A' : value);
    return _rowShell(
      zebra,
      label,
      SizedBox(
        height: 23,
        child: _SmartInputBox(
          controller: c,
          editable: editable && !na,
          na: na,
          isTime: false,
          redText: redText,
          hint: hint,
          keyboardType: keyboardType,
          textAlign: TextAlign.center,
          baseFillColor: redText ? const Color(0xFFFEE2E2) : Colors.white,
          onChanged: (v) {
            onChanged(v);
            _bumpStatus();
          },
        ),
      ),
      badge: badge,
      badgeBg: badgeBg,
      badgeFg: badgeFg,
    );
  }

  Widget _rowWideTxt(
    String label,
    String key,
    String value,
    ValueChanged<String> onChanged, {
    String? hint,
    bool editable = true,
    bool na = false,
    bool redText = false,
    double width = 225,
    required bool zebra,
  }) {
    final c = _ctrl(key, na ? 'N/A' : value);
    return _rowShell(
      zebra,
      label,
      SizedBox(
        height: 24,
        child: _SmartInputBox(
          controller: c,
          editable: editable && !na,
          na: na,
          isTime: false,
          redText: redText,
          hint: hint,
          textAlign: TextAlign.left,
          baseFillColor: redText ? const Color(0xFFFEE2E2) : Colors.white,
          onChanged: (v) {
            onChanged(v);
            _bumpStatus();
          },
        ),
      ),
      width: width,
    );
  }

  Widget _rowPairText(
    String label,
    String k1,
    String v1,
    String h1,
    ValueChanged<String> on1,
    String k2,
    String v2,
    String h2,
    ValueChanged<String> on2, {
    bool editable = true,
    bool na = false,
    String? badge,
    Color? badgeBg,
    Color? badgeFg,
    bool firstRedText = false,
    required bool zebra,
  }) {
    Widget box(String k, String v, String h, ValueChanged<String> onC, bool red) {
      final c = _ctrl(k, na ? 'N/A' : v);
      return SizedBox(
        height: 23,
        child: _SmartInputBox(
          controller: c,
          editable: editable && !na,
          na: na,
          isTime: false,
          redText: red,
          hint: h,
          textAlign: TextAlign.center,
          baseFillColor: Colors.white,
          onChanged: (val) {
            onC(val);
            _bumpStatus();
          },
        ),
      );
    }

    return _rowShell(
      zebra,
      label,
      FocusTraversalGroup(
        policy: OrderedTraversalPolicy(),
        child: Row(children: [
          Expanded(
            child: FocusTraversalOrder(
              order: const NumericFocusOrder(0),
              child: box(k1, v1, h1, on1, firstRedText),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 2),
            child: Text('/', style: TextStyle(fontSize: 10, color: _textMuted)),
          ),
          Expanded(
            child: FocusTraversalOrder(
              order: const NumericFocusOrder(1),
              child: box(k2, v2, h2, on2, false),
            ),
          ),
        ]),
      ),
      badge: badge,
      badgeBg: badgeBg,
      badgeFg: badgeFg,
    );
  }

  Widget _yesNoPill(
    String cur,
    bool editable,
    bool na,
    ValueChanged<String?>? onChanged, {
    Color? yesFillColor,
    Color? yesTextColor,
    Color? yesBorderColor,
  }) {
    final norm = na ? 'N/A' : FlightReportData.normalizeOuiNon(cur, 'NON');
    final fill = norm == 'NON'
        ? const Color(0xFFFEE2E2)
        : (norm == 'OUI'
            ? (yesFillColor ?? const Color(0xFFDCFCE7))
            : const Color(0xFFF1F5F9));
    final txtColor = norm == 'NON'
        ? const Color(0xFFB91C1C)
        : (norm == 'OUI' ? (yesTextColor ?? _navy) : _navy);
    final brdColor = (norm == 'OUI' && yesBorderColor != null)
        ? yesBorderColor
        : _border;

    return SizedBox(
      width: 74,
      height: 23,
      child: DropdownButtonFormField<String>(
        value: norm,
        isDense: true,
        isExpanded: true,
        iconSize: 15,
        focusColor: const Color(0xFFFEF9C3),
        dropdownColor: Colors.white,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: txtColor,
        ),
        decoration: InputDecoration(
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          filled: true,
          fillColor: fill,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(3),
            borderSide: BorderSide(color: brdColor, width: 0.8),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(3),
            borderSide: const BorderSide(color: Color(0xFFD97706), width: 1.2),
          ),
          disabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(3),
            borderSide: const BorderSide(color: Color(0xFFE2E8F0), width: 0.7),
          ),
        ),
        items: (na ? const ['N/A'] : const ['OUI', 'NON'])
            .map(
              (s) => DropdownMenuItem(
                value: s,
                child: Text(
                  s,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                ),
              ),
            )
            .toList(),
        onChanged: (editable && !na) ? onChanged : null,
      ),
    );
  }

  Widget _rowDropdown(
    String label,
    String value,
    ValueChanged<String> onChanged, {
    bool editable = true,
    bool na = false,
    required bool zebra,
  }) {
    const items = ['OUI', 'NON', 'N/A'];
    final normVal = FlightReportData.normalizeOuiNon(value, 'OUI');
    final cur = na ? 'N/A' : (items.contains(normVal) ? normVal : 'OUI');
    return _rowShell(
      zebra,
      label,
      Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          SizedBox(
            width: 74,
            height: 23,
            child: DropdownButtonFormField<String>(
              value: cur,
              isDense: true,
              isExpanded: true,
              iconSize: 15,
              focusColor: const Color(0xFFFEF9C3),
              dropdownColor: Colors.white,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: cur == 'NON' ? const Color(0xFFB91C1C) : _navy,
              ),
              decoration: InputDecoration(
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                filled: true,
                fillColor: cur == 'NON'
                    ? const Color(0xFFFEE2E2)
                    : (cur == 'OUI'
                        ? const Color(0xFFDCFCE7)
                        : const Color(0xFFF1F5F9)),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(3),
                  borderSide: const BorderSide(color: _border, width: 0.7),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(3),
                  borderSide: const BorderSide(color: Color(0xFFD97706), width: 1.2),
                ),
                disabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(3),
                  borderSide:
                      const BorderSide(color: Color(0xFFE2E8F0), width: 0.7),
                ),
              ),
              items: items
                  .map((s) => DropdownMenuItem(
                        value: s,
                        child: Text(s, maxLines: 1, softWrap: false),
                      ))
                  .toList(),
              onChanged: (editable && !na)
                  ? (v) => setState(() {
                        onChanged(v ?? 'OUI');
                        _bumpStatus();
                      })
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  String _cleanEditableValue(String v) =>
      v.trim().toUpperCase() == 'N/A' ? '' : v;

  /// Points 6, 8 & 13 : OUI/NON aligné à droite sans N/A résiduel lors du passage à OUI
  Widget _rowConditionalYesNoTime(
    String label,
    String yesNoVal,
    ValueChanged<String> onYesNo,
    String timeKey,
    String timeVal,
    ValueChanged<String> onTime, {
    required bool editable,
    required bool na,
    bool hideTimeWhenNo = false,
    required bool zebra,
  }) {
    final cur = na
        ? 'N/A'
        : (FlightReportData.normalizeOuiNon(yesNoVal) == 'NON' ? 'NON' : 'OUI');
    final showTime = !na && cur == 'OUI';
    final cleanTime = showTime ? _cleanEditableValue(timeVal) : 'N/A';
    if (showTime &&
        _controllers['${_sessionEpoch}_$timeKey']?.text.trim().toUpperCase() ==
            'N/A') {
      _ctrl(timeKey, '', forceSync: true);
    }

    return _rowShell(
      zebra,
      label,
      FocusTraversalGroup(
        policy: OrderedTraversalPolicy(),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            FocusTraversalOrder(
              order: const NumericFocusOrder(0),
              child: _yesNoPill(cur, editable, na, (v) {
                final next = v ?? 'NON';
                setState(() {
                  onYesNo(next);
                  if (next == 'NON') {
                    onTime('');
                    _ctrl(timeKey, '', forceSync: true);
                  } else if (timeVal.trim().toUpperCase() == 'N/A') {
                    onTime('');
                    _ctrl(timeKey, '', forceSync: true);
                  }
                  _bumpStatus();
                });
              }),
            ),
            if (showTime || !hideTimeWhenNo) ...[
              const SizedBox(width: 5),
              FocusTraversalOrder(
                order: const NumericFocusOrder(1),
                child: SizedBox(
                  width: 72,
                  child: _timeInputBox(
                    timeKey,
                    cleanTime,
                    onTime,
                    editable: editable && showTime,
                    na: !showTime,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      width: 196,
    );
  }

  /// Points 6 & 13 : OUI/NON + plage De -> À conditionnelle (champs vides au passage à OUI)
  Widget _rowConditionalYesNoRange(
    String label,
    String yesNoVal,
    ValueChanged<String> onYesNo,
    String k1,
    String v1,
    ValueChanged<String> on1,
    String k2,
    String v2,
    ValueChanged<String> on2, {
    required bool editable,
    required bool na,
    required bool zebra,
  }) {
    final cur = na
        ? 'N/A'
        : (FlightReportData.normalizeOuiNon(yesNoVal) == 'NON' ? 'NON' : 'OUI');
    final showRange = !na && cur == 'OUI';
    final clean1 = _cleanEditableValue(v1);
    final clean2 = _cleanEditableValue(v2);
    if (showRange) {
      if (_controllers['${_sessionEpoch}_$k1']?.text.trim().toUpperCase() ==
          'N/A') {
        _ctrl(k1, '', forceSync: true);
      }
      if (_controllers['${_sessionEpoch}_$k2']?.text.trim().toUpperCase() ==
          'N/A') {
        _ctrl(k2, '', forceSync: true);
      }
    }

    return _rowShell(
      zebra,
      label,
      FocusTraversalGroup(
        policy: OrderedTraversalPolicy(),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            FocusTraversalOrder(
              order: const NumericFocusOrder(0),
              child: _yesNoPill(cur, editable, na, (v) {
                final next = v ?? 'NON';
                setState(() {
                  onYesNo(next);
                  if (next == 'NON') {
                    on1('');
                    on2('');
                    _ctrl(k1, '', forceSync: true);
                    _ctrl(k2, '', forceSync: true);
                  } else {
                    if (v1.trim().toUpperCase() == 'N/A') on1('');
                    if (v2.trim().toUpperCase() == 'N/A') on2('');
                    _ctrl(k1, _cleanEditableValue(v1), forceSync: true);
                    _ctrl(k2, _cleanEditableValue(v2), forceSync: true);
                  }
                  _bumpStatus();
                });
              }),
            ),
            if (showRange) ...[
              const SizedBox(width: 5),
              FocusTraversalOrder(
                order: const NumericFocusOrder(1),
                child: SizedBox(
                  width: 56,
                  child: _timeInputBox(
                    k1,
                    clean1,
                    on1,
                    editable: editable,
                    na: false,
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 2),
                child: Text('→', style: TextStyle(fontSize: 9, color: _textMuted)),
              ),
              FocusTraversalOrder(
                order: const NumericFocusOrder(2),
                child: SizedBox(
                  width: 56,
                  child: _timeInputBox(
                    k2,
                    clean2,
                    on2,
                    editable: editable,
                    na: false,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      width: 210,
    );
  }

  /// Utilisation minibus VIP (NON -> rien ; OUI -> Nbre de rotation max 2)
  Widget _rowVipMinibus(
    String yesNoVal,
    ValueChanged<String> onYesNo,
    String rotKey,
    String rotVal,
    ValueChanged<String> onRot,
    String obsKey,
    String obsVal,
    ValueChanged<String> onObs, {
    required bool exceeded,
    required bool editable,
    required bool na,
    required bool zebra,
  }) {
    final cur = na
        ? 'N/A'
        : (FlightReportData.normalizeOuiNon(yesNoVal) == 'OUI' ? 'OUI' : 'NON');
    final showRot = !na && cur == 'OUI';
    final cleanRot = _cleanEditableValue(rotVal);
    if (showRot &&
        _controllers['${_sessionEpoch}_$rotKey']?.text.trim().toUpperCase() ==
            'N/A') {
      _ctrl(rotKey, '', forceSync: true);
    }
    final rotCtrl = _ctrl(rotKey, showRot ? cleanRot : '');

    return _rowShell(
      zebra,
      'Utilisation minibus VIP / Nbre de rotations',
      FocusTraversalGroup(
        policy: OrderedTraversalPolicy(),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            FocusTraversalOrder(
              order: const NumericFocusOrder(0),
              child: _yesNoPill(cur, editable, na, (v) {
                final next = v ?? 'NON';
                setState(() {
                  onYesNo(next);
                  if (next == 'NON') {
                    onRot('');
                    onObs('');
                    _ctrl(rotKey, '', forceSync: true);
                    _ctrl(obsKey, '', forceSync: true);
                  } else {
                    if (rotVal.trim().toUpperCase() == 'N/A') onRot('');
                    _ctrl(rotKey, _cleanEditableValue(rotVal), forceSync: true);
                  }
                  _bumpStatus();
                });
              }),
            ),
            if (showRot) ...[
              const SizedBox(width: 6),
              FocusTraversalOrder(
                order: const NumericFocusOrder(1),
                child: SizedBox(
                  width: 96,
                  height: 23,
                  child: _SmartInputBox(
                    controller: rotCtrl,
                    editable: editable,
                    na: false,
                    isTime: false,
                    redText: exceeded,
                    hint: 'Nbre rot.',
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    baseFillColor:
                        exceeded ? const Color(0xFFFEE2E2) : Colors.white,
                    onChanged: (v) {
                      setState(() {
                        onRot(v);
                        if (!FlightReportData.isCobusRotationsExceeded(v)) {
                          onObs('');
                          _ctrl(obsKey, '', forceSync: true);
                        } else {
                          onObs(_cleanEditableValue(obsVal));
                        }
                        _bumpStatus();
                      });
                    },
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      badge: (showRot && exceeded) ? 'Max 2 dépassé' : null,
      badgeBg: const Color(0xFFFEE2E2),
      badgeFg: const Color(0xFFB91C1C),
      width: showRot ? 176 : 74,
    );
  }

  /// Rubrique Incidents (NON -> rien ; OUI -> grand champ avec teinte Magenta unique)
  Widget _rowIncident(
    String yesNoVal,
    ValueChanged<String> onYesNo,
    String descKey,
    String descVal,
    ValueChanged<String> onDesc, {
    required bool editable,
    required bool na,
    required bool zebra,
  }) {
    final cur = na
        ? 'N/A'
        : (FlightReportData.normalizeOuiNon(yesNoVal) == 'OUI' ? 'OUI' : 'NON');
    final isYes = !na && cur == 'OUI';
    final cleanDesc = _cleanEditableValue(descVal);
    if (isYes &&
        _controllers['${_sessionEpoch}_$descKey']?.text.trim().toUpperCase() ==
            'N/A') {
      _ctrl(descKey, '', forceSync: true);
    }
    final descCtrl = _ctrl(descKey, isYes ? cleanDesc : '');

    return _rowShell(
      zebra,
      'Incidents',
      FocusTraversalGroup(
        policy: OrderedTraversalPolicy(),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            FocusTraversalOrder(
              order: const NumericFocusOrder(0),
              child: _yesNoPill(
                cur,
                editable,
                na,
                (v) {
                  final next = v ?? 'NON';
                  setState(() {
                    onYesNo(next);
                    if (next == 'NON') {
                      onDesc('');
                      _ctrl(descKey, '', forceSync: true);
                    } else {
                      if (descVal.trim().toUpperCase() == 'N/A') onDesc('');
                      _ctrl(descKey, _cleanEditableValue(descVal),
                          forceSync: true);
                    }
                    _bumpStatus();
                  });
                },
                yesFillColor: const Color(0xFFFCE7F3),
                yesTextColor: const Color(0xFF9D174D),
                yesBorderColor: const Color(0xFFDB2777),
              ),
            ),
            if (isYes) ...[
              const SizedBox(width: 6),
              Expanded(
                child: FocusTraversalOrder(
                  order: const NumericFocusOrder(1),
                  child: SizedBox(
                    height: 24,
                    child: _SmartInputBox(
                      controller: descCtrl,
                      editable: editable,
                      na: false,
                      isTime: false,
                      hint: "Grandes lignes de l'incident",
                      textAlign: TextAlign.left,
                      baseFillColor: const Color(0xFFFCE7F3),
                      customBorderColor: const Color(0xFFDB2777),
                      customTextColor: const Color(0xFF831843),
                      onChanged: (v) {
                        onDesc(v);
                        _bumpStatus();
                      },
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      badge: isYes ? 'INCIDENT' : null,
      badgeBg: const Color(0xFFFCE7F3),
      badgeFg: const Color(0xFF9D174D),
      rowBgColor: isYes ? const Color(0xFFFDF2F8) : null,
      leftAccentColor: isYes ? const Color(0xFFBE185D) : null,
      labelColor: isYes ? const Color(0xFF831843) : null,
      boldLabel: isYes,
      width: isYes ? 345 : 74,
    );
  }

  String _joinRmks(List<String> remarks) =>
      remarks.map((e) => e.trim()).where((e) => e.isNotEmpty).join(' ; ');

  Widget _buildDynamicRemarksRow(
    String label,
    String keyPrefix,
    List<String> remarks, {
    required String fieldKey,
    required VoidCallback onSyncLegacy,
    required bool editable,
    required bool na,
    required bool zebra,
  }) {
    return _FocusHighlightScope(
      builder: (_, hasFocus) => AnimatedContainer(
        duration: const Duration(milliseconds: 110),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: hasFocus
              ? const Color(0xFFFEF9C3)
              : (zebra ? const Color(0xFFF8FAFC) : Colors.white),
          border: Border(
            left: BorderSide(
              color: hasFocus ? const Color(0xFFD97706) : Colors.transparent,
              width: 3,
            ),
            bottom: const BorderSide(color: Color(0xFFE2E8F0), width: 0.6),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: hasFocus ? FontWeight.w800 : FontWeight.w400,
                  color: hasFocus ? const Color(0xFF92400E) : _textMain,
                ),
              ),
              const Spacer(),
              if (editable && !na)
                _miniActionBtn(
                  '+ Remarque',
                  () => setState(() {
                    remarks.add('');
                    onSyncLegacy();
                    _dirtyKeys.add(fieldKey);
                    _bumpStatus();
                  }),
                ),
            ]),
            if (na)
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Text('N/A', style: TextStyle(color: Colors.black38, fontSize: 10)),
              )
            else if (remarks.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Text('NIL', style: TextStyle(color: Colors.black38, fontSize: 10)),
              )
            else
              ...remarks.asMap().entries.map((entry) {
                final i = entry.key;
                final val = entry.value;
                final c = _ctrl('${keyPrefix}_$i', val);
                return Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Row(children: [
                    Expanded(
                      child: SizedBox(
                        height: 24,
                        child: _SmartInputBox(
                          controller: c,
                          editable: editable,
                          na: false,
                          isTime: false,
                          hint: 'Saisir remarque...',
                          textAlign: TextAlign.left,
                          baseFillColor: Colors.white,
                          onChanged: (v) {
                            remarks[i] = v;
                            onSyncLegacy();
                            _dirtyKeys.add(fieldKey);
                            _bumpStatus();
                          },
                        ),
                      ),
                    ),
                    if (editable)
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.red, size: 14),
                        padding: EdgeInsets.zero,
                        constraints:
                            const BoxConstraints(minWidth: 22, minHeight: 22),
                        onPressed: () => setState(() {
                          remarks.removeAt(i);
                          for (var j = i; j < remarks.length; j++) {
                            _ctrl('${keyPrefix}_$j', remarks[j], forceSync: true);
                          }
                          _controllers
                              .remove('${_sessionEpoch}_${keyPrefix}_${remarks.length}');
                          onSyncLegacy();
                          _dirtyKeys.add(fieldKey);
                          _bumpStatus();
                        }),
                      ),
                  ]),
                );
              }),
          ],
        ),
      ),
    );
  }

  // ---------- LISTES DYNAMIQUES ----------
  Widget _miniActionBtn(String label, VoidCallback onTap) => _BounceTap(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: _skyBg,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: const Color(0xFF7DD3FC)),
          ),
          child: Text(
            label,
            style: const TextStyle(
              color: _passageBlue,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      );

  Widget _buildAuditSection(bool editable) => _FocusHighlightScope(
        builder: (_, hasFocus) => AnimatedContainer(
          duration: const Duration(milliseconds: 110),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: hasFocus ? const Color(0xFFFEF9C3) : Colors.transparent,
            border: Border(
              left: BorderSide(
                color: hasFocus ? const Color(0xFFD97706) : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(
                'International Standards Audit',
                style: TextStyle(
                  color: hasFocus ? const Color(0xFF92400E) : _textMuted,
                  fontSize: 10,
                  fontWeight: hasFocus ? FontWeight.w800 : FontWeight.w700,
                ),
              ),
              const Spacer(),
              if (editable)
                _miniActionBtn(
                  '+ Audit',
                  () => setState(() {
                    _report.intlAudits.add(AuditLine(item: _kAuditOptions.first));
                    _bumpStatus();
                  }),
                ),
            ]),
            if (_report.intlAudits.isEmpty)
              const Text('NIL', style: TextStyle(color: Colors.black38, fontSize: 10))
            else
              ..._report.intlAudits.asMap().entries.map((entry) {
                final i = entry.key;
                final item = entry.value;
                return Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Row(children: [
                    Expanded(
                      child: SizedBox(
                        height: 24,
                        child: DropdownButtonFormField<String>(
                          value: _kAuditOptions.contains(item.item)
                              ? item.item
                              : _kAuditOptions.first,
                          isDense: true,
                          isExpanded: true,
                          focusColor: const Color(0xFFFEF9C3),
                          dropdownColor: Colors.white,
                          style: const TextStyle(fontSize: 10.5, color: _textMain),
                          decoration: InputDecoration(
                            isDense: true,
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(4),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(4),
                              borderSide: const BorderSide(
                                color: Color(0xFFD97706),
                                width: 1.2,
                              ),
                            ),
                          ),
                          items: _kAuditOptions
                              .map((o) =>
                                  DropdownMenuItem(value: o, child: Text(o)))
                              .toList(),
                          onChanged: editable
                              ? (v) => setState(
                                  () => item.item = v ?? _kAuditOptions.first)
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'OUI',
                        style: TextStyle(
                          color: Color(0xFF15803D),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (editable)
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.red, size: 14),
                        padding: EdgeInsets.zero,
                        constraints:
                            const BoxConstraints(minWidth: 22, minHeight: 22),
                        onPressed: () =>
                            setState(() => _report.intlAudits.removeAt(i)),
                      ),
                  ]),
                );
              }),
          ]),
        ),
      );

  Widget _buildDelaysList(bool editable) {
    final codes = FlightReportData.iataDelayDescriptions.keys.toList();
    final blockLate = _report.isBlockDepartureLate;
    final delayMin = _report.blockDepartureDelayMinutes();
    return _FocusHighlightScope(
      builder: (_, hasFocus) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: hasFocus
              ? const Color(0xFFFEF9C3)
              : (blockLate ? const Color(0xFFFEF2F2) : Colors.white),
          border: Border(
            left: BorderSide(
              color: hasFocus
                  ? const Color(0xFFD97706)
                  : (blockLate ? const Color(0xFFDC2626) : Colors.transparent),
              width: 3,
            ),
          ),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(
              'Lignes Retard (DL)',
              style: TextStyle(
                color: blockLate
                    ? const Color(0xFFB91C1C)
                    : (hasFocus ? const Color(0xFF92400E) : _dlSlate),
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (blockLate && delayMin != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(color: const Color(0xFFEF4444), width: 0.7),
                ),
                child: Text(
                  'Block Départ > STD (+$delayMin mn) — sélectionnez un DL',
                  style: const TextStyle(
                    color: Color(0xFFB91C1C),
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
            const Spacer(),
            if (editable)
              _miniActionBtn(
                '+ DL',
                () => setState(() {
                  _report.delays.add(DelayLine(code: '', minutes: '', reason: ''));
                  _dirtyKeys.add('delays');
                  _bumpStatus();
                }),
              ),
          ]),
          if (_report.delays.isEmpty)
            const Text('NIL', style: TextStyle(color: Colors.black38, fontSize: 10))
          else
            ..._report.delays.asMap().entries.map((e) {
              final i = e.key;
              final dl = e.value;
              final String? currentCode =
                  codes.contains(dl.code) ? dl.code : null;
              final minCtrl = _ctrl('dl_m_$i', dl.minutes);
              final reasonCtrl = _ctrl('dl_r_$i', dl.reason);

              return Container(
                margin: const EdgeInsets.only(top: 3),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: currentCode == null
                        ? const Color(0xFFEF4444)
                        : _border,
                  ),
                ),
                child: Row(children: [
                  SizedBox(
                    width: 112,
                    height: 24,
                    child: DropdownButtonFormField<String>(
                      value: currentCode,
                      isDense: true,
                      isExpanded: true,
                      focusColor: const Color(0xFFFEF9C3),
                      dropdownColor: Colors.white,
                      hint: const Text(
                        'Sélectionner DL',
                        style: TextStyle(
                          fontSize: 9.5,
                          color: Color(0xFFB91C1C),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: _navy,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(3),
                          borderSide: BorderSide(
                            color: currentCode == null
                                ? const Color(0xFFEF4444)
                                : _border,
                            width: 0.8,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(3),
                          borderSide: const BorderSide(
                            color: Color(0xFFD97706),
                            width: 1.2,
                          ),
                        ),
                      ),
                      items: codes
                          .map((c) => DropdownMenuItem(value: c, child: Text('DL $c')))
                          .toList(),
                      onChanged: editable
                          ? (v) {
                              if (v == null) return;
                              final desc =
                                  FlightReportData.iataDelayDescriptions[v] ?? '';
                              reasonCtrl.text = desc;
                              setState(() {
                                dl.code = v;
                                dl.reason = desc;
                                _dirtyKeys.add('delays');
                                _bumpStatus();
                              });
                            }
                          : null,
                    ),
                  ),
                  const SizedBox(width: 4),
                  SizedBox(
                    width: 72,
                    height: 24,
                    child: Focus(
                      onFocusChange: (hasFocus) {
                        if (!hasFocus && editable) {
                          final formatted =
                              FlightReportData.formatDelayMinutes(minCtrl.text);
                          minCtrl.text = formatted;
                          dl.minutes = formatted;
                          _dirtyKeys.add('delays');
                          _bumpStatus();
                        }
                      },
                      child: TextField(
                        controller: minCtrl,
                        enabled: editable,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: _navy,
                          fontWeight: FontWeight.w800,
                        ),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: 'min',
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 3,
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(3),
                            borderSide: const BorderSide(color: _border, width: 0.7),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(3),
                            borderSide: const BorderSide(
                              color: Color(0xFFD97706),
                              width: 1.2,
                            ),
                          ),
                        ),
                        onChanged: (v) {
                          dl.minutes = v;
                          _dirtyKeys.add('delays');
                          _bumpStatus();
                        },
                        onSubmitted: (v) {
                          final formatted = FlightReportData.formatDelayMinutes(v);
                          minCtrl.text = formatted;
                          dl.minutes = formatted;
                          _dirtyKeys.add('delays');
                          _bumpStatus();
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: SizedBox(
                      height: 24,
                      child: TextField(
                        controller: reasonCtrl,
                        enabled: editable,
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: _textMain,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: InputDecoration(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 3,
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(3),
                            borderSide: const BorderSide(color: _border, width: 0.7),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(3),
                            borderSide: const BorderSide(
                              color: Color(0xFFD97706),
                              width: 1.2,
                            ),
                          ),
                        ),
                        onChanged: (v) {
                          dl.reason = v;
                          _dirtyKeys.add('delays');
                        },
                      ),
                    ),
                  ),
                  if (editable)
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.red, size: 14),
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 22, minHeight: 22),
                      onPressed: () => setState(() {
                        _report.delays.removeAt(i);
                        _dirtyKeys.add('delays');
                        _bumpStatus();
                      }),
                    ),
                ]),
              );
            }),
        ]),
      ),
    );
  }

  // ---------- DIALOGUES ADMIN (SSR, CHAMPS MASQUÉS, SLA) & ARCHIVES ----------
  void _openAdminSsrDialog() {
    final addCtrl = TextEditingController();
    final localList = List<String>.from(_ssrOptions);
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: Colors.white,
          title: const Text(
            'Liste SSR dynamique (Admin)',
            style: TextStyle(color: _navy, fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: SizedBox(
            width: 340,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: addCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Nouveau code SSR',
                      isDense: true,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add_circle, color: _navy),
                  onPressed: () {
                    final v = addCtrl.text.trim().toUpperCase();
                    if (v.isNotEmpty && !localList.contains(v)) {
                      setModalState(() {
                        localList.add(v);
                        addCtrl.clear();
                      });
                    }
                  },
                ),
              ]),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: localList
                    .map((c) => Chip(
                          label: Text(c, style: const TextStyle(fontSize: 11)),
                          onDeleted: c == 'NIL'
                              ? null
                              : () => setModalState(() => localList.remove(c)),
                        ))
                    .toList(),
              ),
            ]),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _navy,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                await Supabase.instance.client
                    .from('flight_report_config')
                    .upsert({
                  'id': 'global',
                  'ssr_options': localList,
                  'updated_by': AuthManager.currentUserID,
                  'updated_at': DateTime.now().toIso8601String(),
                });
                if (!ctx.mounted) return;
                setState(() => _ssrOptions = localList);
                Navigator.pop(ctx);
              },
              child: const Text('Sauvegarder'),
            ),
          ],
        ),
      ),
    );
  }

  void _openAdminConfigDialog() {
    final localHidden = Set<String>.from(_hiddenFields);
    final openCtrl = TextEditingController(text: '$_slaCheckinOpenMin');
    final closeCtrl = TextEditingController(text: '$_slaCheckinCloseMin');
    final boardCtrl = TextEditingController(text: '$_slaBoardingStartMin');

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: Colors.white,
          title: const Text(
            'Administration SLA & Champs actifs',
            style: TextStyle(color: _navy, fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: SizedBox(
            width: 430,
            height: 450,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text(
                'Timings SLA avant STD (en minutes)',
                style: TextStyle(
                  color: _navy,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: openCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Ouverture (120=2h)',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: closeCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Fermeture (40m)',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: boardCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Embarq. (40m)',
                      isDense: true,
                    ),
                  ),
                ),
              ]),
              const Divider(height: 20),
              const Text(
                'Champs visibles par service',
                style: TextStyle(
                  color: _navy,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Expanded(
                child: ListView(
                  children: FlightReportData.configurableFields.entries.map((e) {
                    final visible = !localHidden.contains(e.key);
                    return CheckboxListTile(
                      dense: true,
                      title: Text(e.value, style: const TextStyle(fontSize: 11.5)),
                      value: visible,
                      activeColor: _navy,
                      onChanged: (v) => setModalState(() {
                        if (v == true) {
                          localHidden.remove(e.key);
                        } else {
                          localHidden.add(e.key);
                        }
                      }),
                    );
                  }).toList(),
                ),
              ),
            ]),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _navy,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final o = int.tryParse(openCtrl.text.trim()) ?? 120;
                final cl = int.tryParse(closeCtrl.text.trim()) ?? 40;
                final b = int.tryParse(boardCtrl.text.trim()) ?? 40;
                await Supabase.instance.client
                    .from('flight_report_config')
                    .upsert({
                  'id': 'global',
                  'hidden_fields': localHidden.toList(),
                  'sla_checkin_open_min': o,
                  'sla_checkin_close_min': cl,
                  'sla_boarding_start_min': b,
                  'updated_by': AuthManager.currentUserID,
                  'updated_at': DateTime.now().toIso8601String(),
                });
                if (!ctx.mounted) return;
                setState(() {
                  _hiddenFields = localHidden;
                  _slaCheckinOpenMin = o;
                  _slaCheckinCloseMin = cl;
                  _slaBoardingStartMin = b;
                  _bumpStatus();
                });
                Navigator.pop(ctx);
              },
              child: const Text('Appliquer'),
            ),
          ],
        ),
      ),
    );
  }

  void _openArchivesDialog() {
    final visible = _visibleDossiers;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text(
          'Dossiers & Archives — $_selectedCity',
          style: const TextStyle(
            color: _navy,
            fontSize: 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SizedBox(
          width: 470,
          height: 380,
          child: visible.isEmpty
              ? const Center(child: Text('Aucun dossier enregistré.'))
              : ListView.separated(
                  itemCount: visible.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final r = visible[i];
                    final locked = r['is_locked'] == true;
                    final archived = r['is_archived'] == true;
                    final opName = (r['op_mode'] ?? 'turnaround').toString();
                    final num = (r['flight_number'] ?? 'N/A').toString();
                    final dObj = FlightReportData.fromJson(
                      Map<String, dynamic>.from(r['payload'] ?? {}),
                    );
                    final missingServices = <String>[
                      if (!dObj.hasPassageData) 'Passage',
                      if (!dObj.hasOpsData) 'Ops',
                      if (!dObj.hasPisteData) 'Piste',
                    ];
                    final statusSub = locked
                        ? 'Verrouillé par ${r['locked_by']}'
                        : (archived
                            ? 'Archivé par ${r['archived_by']}'
                            : 'Ouvert à l’édition');
                    final syncWarn = (_isRepOrDex && missingServices.isNotEmpty)
                        ? (missingServices.length == 1
                            ? ' · No match for $num ${missingServices.first}'
                            : ' · No match for $num ${missingServices.join(' & ')}. Unable to sync')
                        : '';
                    return ListTile(
                      dense: true,
                      leading: _opModeIcons(opName, size: 15),
                      title: Text(
                        '$num (${r['flight_date']})',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                        ),
                      ),
                      subtitle: Text(
                        '$statusSub$syncWarn',
                        style: TextStyle(
                          fontSize: 11,
                          color: syncWarn.isNotEmpty
                              ? const Color(0xFFC2410C)
                              : null,
                        ),
                      ),
                      trailing: IconButton(
                        icon: Icon(
                          Icons.delete_outline,
                          size: 16,
                          color: (locked || archived)
                              ? Colors.black26
                              : const Color(0xFFDC2626),
                        ),
                        tooltip: (locked || archived)
                            ? 'Dossier verrouillé / archivé'
                            : 'Supprimer',
                        onPressed: () async {
                          await _deleteDossier(r);
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        setState(() => _applyRowToReport(r, expandDate: true));
                        _notifyIfLockedOrArchived();
                      },
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  Future<void> _previewPdf() async {
    _report.normalizeAllTimesInPlace();
    final bytes = await FlightReportPdfService.buildPdf(_report);
    await Printing.layoutPdf(onLayout: (_) async => bytes);
  }

  Future<void> _downloadPdf() async {
    _report.normalizeAllTimesInPlace();
    final bytes = await FlightReportPdfService.buildPdf(_report);
    final num = FlightReportData.compactFlightNumber(_report.flightNumber);
    final date = FlightReportData.normalizeFlightDate(_report.flightDate);
    final filename =
        'FlightReport_${_selectedCity}_${num.isEmpty ? "VOL" : num}_${date.isEmpty ? "DATE" : date}.pdf';
    await Printing.sharePdf(bytes: bytes, filename: filename);
  }
}

/// Champ intelligent avec surbrillance jaune uniquement au focus et auto-normalisation horaire sur perte de focus
class _SmartInputBox extends StatefulWidget {
  final TextEditingController controller;
  final bool editable;
  final bool na;
  final bool isTime;
  final bool redText;
  final String? hint;
  final TextInputType? keyboardType;
  final TextAlign textAlign;
  final Color baseFillColor;
  final Color? customBorderColor;
  final Color? customTextColor;
  final ValueChanged<String> onChanged;

  const _SmartInputBox({
    required this.controller,
    required this.editable,
    required this.na,
    required this.isTime,
    required this.textAlign,
    required this.baseFillColor,
    required this.onChanged,
    this.redText = false,
    this.hint,
    this.keyboardType,
    this.customBorderColor,
    this.customTextColor,
  });

  @override
  State<_SmartInputBox> createState() => _SmartInputBoxState();
}

class _SmartInputBoxState extends State<_SmartInputBox> {
  late final FocusNode _focusNode;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
    _focusNode.addListener(_handleFocusChange);
  }

  void _handleFocusChange() {
    if (!mounted) return;
    final hasFocus = _focusNode.hasFocus;
    if (!hasFocus && widget.isTime && widget.editable && !widget.na) {
      final norm = FlightReportData.normalizeTime(widget.controller.text);
      if (norm != null && norm != widget.controller.text) {
        widget.controller.text = norm;
        widget.onChanged(norm);
      }
    }
    if (_focused != hasFocus) {
      setState(() => _focused = hasFocus);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.controller.text;
    final invalid = widget.isTime &&
        !widget.na &&
        text.isNotEmpty &&
        FlightReportData.normalizeTime(text) == null;

    final fillColor = _focused && widget.editable
        ? const Color(0xFFFEF9C3) // Jaune doux au focus uniquement
        : (invalid
            ? const Color(0xFFFEE2E2)
            : (widget.na ? const Color(0xFFF1F5F9) : widget.baseFillColor));

    final borderColor = _focused && widget.editable
        ? const Color(0xFFD97706)
        : ((invalid || widget.redText)
            ? const Color(0xFFDC2626)
            : (widget.customBorderColor ?? const Color(0xFFCBD5E1)));

    return TextField(
      controller: widget.controller,
      focusNode: _focusNode,
      enabled: widget.editable && !widget.na,
      keyboardType: widget.keyboardType,
      textAlign: widget.textAlign,
      style: TextStyle(
        fontSize: 11,
        fontFamily: widget.isTime ? 'monospace' : null,
        fontWeight: widget.isTime ? FontWeight.w800 : FontWeight.w600,
        color: (invalid || widget.redText)
            ? const Color(0xFFDC2626)
            : (widget.na
                ? Colors.black38
                : (widget.customTextColor ?? const Color(0xFF0F2942))),
      ),
      decoration: InputDecoration(
        isDense: true,
        hintText: widget.hint,
        hintStyle: const TextStyle(fontSize: 9.5, color: Colors.black26),
        contentPadding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
        filled: true,
        fillColor: fillColor,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(3),
          borderSide: BorderSide(color: borderColor, width: 0.7),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(3),
          borderSide: BorderSide(color: borderColor, width: 1.2),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(3),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0), width: 0.7),
        ),
      ),
      onChanged: (v) {
        widget.onChanged(v);
        if (widget.isTime) setState(() {});
      },
      onSubmitted: widget.isTime
          ? (v) {
              final norm = FlightReportData.normalizeTime(v);
              if (norm != null) {
                widget.controller.text = norm;
                widget.onChanged(norm);
                setState(() {});
              }
            }
          : null,
    );
  }
}

/// Observe le focus de n'importe quel champ enfant sans perturber le parcours Tab
class _FocusHighlightScope extends StatefulWidget {
  final Widget Function(BuildContext context, bool hasFocus) builder;
  const _FocusHighlightScope({required this.builder});

  @override
  State<_FocusHighlightScope> createState() => _FocusHighlightScopeState();
}

class _FocusHighlightScopeState extends State<_FocusHighlightScope> {
  bool _hasFocus = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (f) {
        if (_hasFocus != f && mounted) {
          setState(() => _hasFocus = f);
        }
      },
      child: widget.builder(context, _hasFocus),
    );
  }
}

class _BounceTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const _BounceTap({required this.child, this.onTap});

  @override
  State<_BounceTap> createState() => _BounceTapState();
}

class _BounceTapState extends State<_BounceTap> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapUp: enabled
            ? (_) {
                setState(() => _down = false);
                widget.onTap!();
              }
            : null,
        onTapCancel: () => setState(() => _down = false),
        child: AnimatedScale(
          scale: _down ? 0.92 : 1.0,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutBack,
          child: widget.child,
        ),
      ),
    );
  }
}
