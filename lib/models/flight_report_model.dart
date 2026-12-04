enum FlightOpMode { turnaround, departureOnly, arrivalOnly }

class DelayLine {
  String code;
  String minutes;
  String reason;
  DelayLine({this.code = '', this.minutes = '', this.reason = ''});

  Map<String, dynamic> toJson() => {
        'code': code,
        'minutes': minutes,
        'reason': reason,
      };

  factory DelayLine.fromJson(Map<String, dynamic> j) => DelayLine(
        code: (j['code'] ?? '').toString(),
        minutes: (j['minutes'] ?? '').toString(),
        reason: (j['reason'] ?? '').toString(),
      );
}

class RemarkLine {
  String service;
  String text;
  RemarkLine({this.service = '', this.text = ''});

  Map<String, dynamic> toJson() => {'service': service, 'text': text};
  factory RemarkLine.fromJson(Map<String, dynamic> j) => RemarkLine(
        service: (j['service'] ?? '').toString(),
        text: (j['text'] ?? '').toString(),
      );
}

class AuditLine {
  String item;
  String obs;
  AuditLine({this.item = '', this.obs = ''});

  Map<String, dynamic> toJson() => {'item': item, 'obs': obs};
  factory AuditLine.fromJson(Map<String, dynamic> j) => AuditLine(
        item: (j['item'] ?? '').toString(),
        obs: (j['obs'] ?? '').toString(),
      );
}

class FlightReportData {
  FlightOpMode opMode;
  String ville;

  bool isLocked;
  String? lockedBy;
  bool isArchived;
  String? archivedBy;

  bool submittedByPassage;
  bool submittedByOps;
  bool submittedByPiste;

  // PART 1 - INFOS VOL & HORAIRES
  String flightNumber;
  String aircraftType;
  String registration;
  String flightDate;
  String routing;
  String parkingStand;
  String std;
  String atdOffBlock;
  String takeoff;
  String sta;
  String ataOnBlock;

  // PART 2A - PASSAGE
  String paxReserved;
  String paxDep;
  String bagsDepCount;
  String bagsDepWeight; // Weight Dep (kg)
  String noShow;
  String ssrCount;
  String ssrCode;
  String weapCount;
  String weapCode;
  String vipCount;
  String vipCode;

  // PART 2B - OPS / FRET / DOCS
  String cargoWeight;
  String mailWeight;
  String comatWeight;
  String zfw;
  String tow;
  String notocRequired;
  String apisCrew;
  String gendecSigned;
  List<AuditLine> intlAudits;

  // PART 3 - PASSAGE DÉPART
  String chkAgentsSetup; // Mise en place comptoir
  String chkOpen;
  String chkOpenObs;
  String chkClose;
  String chkCloseObs;
  String jetbridgeSetup; // Conservé pour compat JSON (retiré de l'affichage)
  String flightClosureSent; // Sync <-> opsFlightClosureReceived
  String topBoardingCabinReady; // Sync <-> opsTopBoardingCrew
  String paxCobusFirst;
  String paxCobusLast;
  String paxAcFirst;
  String paxAcLast;
  String pilHanded;
  String pilHandedObs;
  String depBagsHoldPcs;
  String depBagsHoldKg;
  String boardingDoorClosed; // Sync <-> opsCabinDoorClosedDep
  String passageDepRmk; // Legacy / concaténation
  List<String> passageDepRemarks; // RMK Passage Départ dynamique
  String passageDepAgents;

  // PART 4 - PASSAGE ARRIVÉE
  String arrAgentsSetup;
  String paxDeboardFirst;
  String cabinBagFirst;
  String cabinBagLast;
  String paxDeboardLast;
  String passageArrRmk; // Legacy / concaténation
  List<String> passageArrRemarks; // Autres remarques arrivée (dynamique)
  String passageArrAgents;

  // PART 5 - OPS DÉPART (Trafic Départ)
  String opsDepAgentOnGround; // Nom agent opérations (departureOnly)
  String opsDepSetupTime; // Mise en place terrain (departureOnly)
  String opsDepCrewArrAirport; // Arrivée crew (departureOnly)
  String opsDepFirstContactCrew; // (departureOnly)
  String opsDepFuelRequired; // YES / NO (défaut NO, departureOnly)
  String opsDepFuelRequest;
  String opsDepSnpcSent;
  String opsDepSnpcArrivalTime; // Heure arrivée SNPC (departureOnly)
  String opsFlightClosureReceived; // Sync <-> flightClosureSent
  String opsFlightClosureToCrew;
  String opsWeatherToCrew;
  String opsTopBoardingCrew; // Sync <-> topBoardingCabinReady
  String opsBoardingToGateReader;
  String loadsheetOnboard; // Placé en dessous de Transmission top emb. lecteur
  String opsCabinDoorClosedDep; // Fermeture porte cabine (Ops uniquement)
  String opsDepOffBlock; // Sync <-> atdOffBlock
  String opsDepTakeoff; // Sync <-> takeoff
  String opsDepRmk; // Legacy / concaténation
  List<String> opsDepRemarks; // RMK Opérations Départ dynamique
  String opsDepAgents;

  // PART 6 - OPS ARRIVÉE (Trafic Arrivée)
  String opsArrAgentOnGround; // Nom agent opérations
  String opsArrSetupTime; // Mise en place terrain
  String opsArrOnBlock; // Sync <-> ataOnBlock
  String opsArrFirstContactCrew;
  String paxArr; // Source unique Nbre Pax Arrivée
  String opsArrFuelRequired; // YES / NO (défaut NO)
  String opsArrFuelRequest;
  String opsArrSnpcSent;
  String snpcArrivalTime;
  String cabinDoorClosedArr; // Visible uniquement en arrivalOnly
  String opsArrRmk; // Legacy / concaténation
  List<String> opsArrRemarks; // RMK Opérations Arrivée dynamique

  // PART 7 - PISTE DÉPART
  String pisteDepEqptPos;
  String pisteDepAgentsOnGround;
  String pisteDepHoldDoorOpen;
  String baggageLoadingStart;
  String baggageLoadingEnd;
  String pisteDepBagHoldCount;
  String pisteDepBagCabinCount;
  String bagSearchRequired; // YES / NO
  String bagSearchTime;
  String gpuRequired; // YES / NO
  String gpuConnected; // De
  String gpuDepTo; // À
  String lavatoryDepRequired; // YES / NO
  String lavatoryDepTime; // De
  String lavatoryDepTo; // À
  String asuDepRequired; // YES / NO
  String asuDepTime; // De
  String asuDepTo; // À
  String pisteDepHoldDoorClosed;
  String pisteDepFodAfter;
  String pisteDepRmk; // Legacy / concaténation
  List<String> pisteDepRemarks; // RMK Piste Départ dynamique
  String pisteDepAgents;

  // PART 8 - PISTE ARRIVÉE
  String pisteArrAgentsOnGround;
  String pisteArrEqptPos;
  String pisteArrFodBefore;
  String pisteArrHoldDoorOpen;
  String offloadBagsStart;
  String offloadBagsEnd;
  String bagsArrCount;
  String lavatoryArrRequired; // YES / NO
  String lavatoryArrFrom; // De
  String lavatoryArrTo; // À
  String firstBagBelt;
  String lastBagBelt;
  String pisteArrHoldDoorClosed; // En dessous de livraison dernier bagage
  String gpuArrRequired; // YES / NO
  String gpuArrTime; // De
  String gpuArrTo; // À
  String asuArrRequired; // YES / NO
  String asuArrTime; // De
  String asuArrTo; // À
  String pisteArrRmk; // Legacy / concaténation
  List<String> pisteArrRemarks; // RMK Piste Arrivée dynamique
  String pisteArrAgents;

  // PART 9 - RETARDS (DL) UNIQUEMENT
  List<DelayLine> delays;

  FlightReportData({
    this.opMode = FlightOpMode.turnaround,
    this.ville = 'PNR',
    this.isLocked = false,
    this.lockedBy,
    this.isArchived = false,
    this.archivedBy,
    this.submittedByPassage = false,
    this.submittedByOps = false,
    this.submittedByPiste = false,
    this.flightNumber = '',
    this.aircraftType = '',
    this.registration = '',
    this.flightDate = '',
    this.routing = '',
    this.parkingStand = '',
    this.std = '',
    this.atdOffBlock = '',
    this.takeoff = '',
    this.sta = '',
    this.ataOnBlock = '',
    this.paxReserved = '',
    this.paxDep = '',
    this.bagsDepCount = '',
    this.bagsDepWeight = '',
    this.noShow = '',
    this.ssrCount = 'NIL',
    this.ssrCode = 'NIL',
    this.weapCount = 'NIL',
    this.weapCode = 'NIL',
    this.vipCount = 'NIL',
    this.vipCode = 'NIL',
    this.cargoWeight = '',
    this.mailWeight = '',
    this.comatWeight = '',
    this.zfw = '',
    this.tow = '',
    this.notocRequired = 'NIL',
    this.apisCrew = 'YES',
    this.gendecSigned = 'YES',
    List<AuditLine>? intlAudits,
    this.chkAgentsSetup = '',
    this.chkOpen = '',
    this.chkOpenObs = '',
    this.chkClose = '',
    this.chkCloseObs = '',
    this.jetbridgeSetup = '',
    this.flightClosureSent = '',
    this.topBoardingCabinReady = '',
    this.paxCobusFirst = '',
    this.paxCobusLast = '',
    this.paxAcFirst = '',
    this.paxAcLast = '',
    this.pilHanded = 'YES',
    this.pilHandedObs = '',
    this.depBagsHoldPcs = '',
    this.depBagsHoldKg = '',
    this.boardingDoorClosed = '',
    this.passageDepRmk = '',
    List<String>? passageDepRemarks,
    this.passageDepAgents = '',
    this.arrAgentsSetup = '',
    this.paxDeboardFirst = '',
    this.cabinBagFirst = '',
    this.cabinBagLast = '',
    this.paxDeboardLast = '',
    this.passageArrRmk = '',
    List<String>? passageArrRemarks,
    this.passageArrAgents = '',
    this.opsDepAgentOnGround = '',
    this.opsDepSetupTime = '',
    this.opsDepCrewArrAirport = '',
    this.opsDepFirstContactCrew = '',
    this.opsDepFuelRequired = 'NO',
    this.opsDepFuelRequest = '',
    this.opsDepSnpcSent = '',
    this.opsDepSnpcArrivalTime = '',
    this.opsFlightClosureReceived = '',
    this.opsFlightClosureToCrew = '',
    this.opsWeatherToCrew = '',
    this.opsTopBoardingCrew = '',
    this.opsBoardingToGateReader = '',
    this.loadsheetOnboard = '',
    this.opsCabinDoorClosedDep = '',
    this.opsDepOffBlock = '',
    this.opsDepTakeoff = '',
    this.opsDepRmk = '',
    List<String>? opsDepRemarks,
    this.opsDepAgents = '',
    this.opsArrAgentOnGround = '',
    this.opsArrSetupTime = '',
    this.opsArrOnBlock = '',
    this.opsArrFirstContactCrew = '',
    this.paxArr = '',
    this.opsArrFuelRequired = 'NO',
    this.opsArrFuelRequest = '',
    this.opsArrSnpcSent = '',
    this.snpcArrivalTime = '',
    this.cabinDoorClosedArr = '',
    this.opsArrRmk = '',
    List<String>? opsArrRemarks,
    this.pisteDepEqptPos = '',
    this.pisteDepAgentsOnGround = '',
    this.pisteDepHoldDoorOpen = '',
    this.baggageLoadingStart = '',
    this.baggageLoadingEnd = '',
    this.pisteDepBagHoldCount = '',
    this.pisteDepBagCabinCount = '',
    this.bagSearchRequired = 'NO',
    this.bagSearchTime = '',
    this.gpuRequired = 'NO',
    this.gpuConnected = '',
    this.gpuDepTo = '',
    this.lavatoryDepRequired = 'NO',
    this.lavatoryDepTime = '',
    this.lavatoryDepTo = '',
    this.asuDepRequired = 'NO',
    this.asuDepTime = '',
    this.asuDepTo = '',
    this.pisteDepHoldDoorClosed = '',
    this.pisteDepFodAfter = '',
    this.pisteDepRmk = '',
    List<String>? pisteDepRemarks,
    this.pisteDepAgents = '',
    this.pisteArrAgentsOnGround = '',
    this.pisteArrEqptPos = '',
    this.pisteArrFodBefore = '',
    this.pisteArrHoldDoorOpen = '',
    this.offloadBagsStart = '',
    this.offloadBagsEnd = '',
    this.bagsArrCount = '',
    this.lavatoryArrRequired = 'NO',
    this.lavatoryArrFrom = '',
    this.lavatoryArrTo = '',
    this.firstBagBelt = '',
    this.lastBagBelt = '',
    this.pisteArrHoldDoorClosed = '',
    this.gpuArrRequired = 'NO',
    this.gpuArrTime = '',
    this.gpuArrTo = '',
    this.asuArrRequired = 'NO',
    this.asuArrTime = '',
    this.asuArrTo = '',
    this.pisteArrRmk = '',
    List<String>? pisteArrRemarks,
    this.pisteArrAgents = '',
    List<DelayLine>? delays,
  })  : intlAudits = intlAudits ?? [],
        passageDepRemarks = passageDepRemarks ?? [],
        passageArrRemarks = passageArrRemarks ?? [],
        opsDepRemarks = opsDepRemarks ?? [],
        opsArrRemarks = opsArrRemarks ?? [],
        pisteDepRemarks = pisteDepRemarks ?? [],
        pisteArrRemarks = pisteArrRemarks ?? [],
        delays = delays ?? [];

  bool get isDepartureActive => opMode != FlightOpMode.arrivalOnly;
  bool get isArrivalActive => opMode != FlightOpMode.departureOnly;

  static bool _hasMeaningful(List<String> values) => values.any((v) {
        final t = v.trim().toUpperCase();
        return t.isNotEmpty && t != 'N/A';
      });

  bool get hasPassageData =>
      submittedByPassage ||
      _hasMeaningful(passageDepRemarks) ||
      _hasMeaningful(passageArrRemarks) ||
      _hasMeaningful([
        paxReserved,
        paxDep,
        bagsDepCount,
        bagsDepWeight,
        noShow,
        chkAgentsSetup,
        chkOpen,
        chkClose,
        chkCloseObs,
        paxCobusFirst,
        paxCobusLast,
        paxAcFirst,
        paxAcLast,
        passageDepRmk,
        passageDepAgents,
        arrAgentsSetup,
        paxDeboardFirst,
        cabinBagFirst,
        cabinBagLast,
        paxDeboardLast,
        passageArrRmk,
        passageArrAgents,
      ]);

  bool get hasOpsData =>
      submittedByOps ||
      _hasMeaningful(opsDepRemarks) ||
      _hasMeaningful(opsArrRemarks) ||
      _hasMeaningful([
        cargoWeight,
        mailWeight,
        comatWeight,
        zfw,
        tow,
        opsDepAgentOnGround,
        opsDepSetupTime,
        opsDepCrewArrAirport,
        opsDepFirstContactCrew,
        opsDepFuelRequest,
        opsDepSnpcSent,
        opsDepSnpcArrivalTime,
        opsFlightClosureToCrew,
        opsWeatherToCrew,
        opsBoardingToGateReader,
        loadsheetOnboard,
        opsCabinDoorClosedDep,
        opsDepOffBlock,
        opsDepTakeoff,
        opsDepRmk,
        opsDepAgents,
        opsArrAgentOnGround,
        opsArrSetupTime,
        opsArrOnBlock,
        opsArrFirstContactCrew,
        paxArr,
        opsArrFuelRequest,
        opsArrSnpcSent,
        snpcArrivalTime,
        cabinDoorClosedArr,
        opsArrRmk,
      ]);

  bool get hasPisteData =>
      submittedByPiste ||
      _hasMeaningful(pisteDepRemarks) ||
      _hasMeaningful(pisteArrRemarks) ||
      _hasMeaningful([
        pisteDepEqptPos,
        pisteDepAgentsOnGround,
        pisteDepHoldDoorOpen,
        baggageLoadingStart,
        baggageLoadingEnd,
        pisteDepBagHoldCount,
        pisteDepBagCabinCount,
        bagSearchTime,
        gpuConnected,
        gpuDepTo,
        lavatoryDepTime,
        lavatoryDepTo,
        asuDepTime,
        asuDepTo,
        pisteDepHoldDoorClosed,
        pisteDepFodAfter,
        pisteDepRmk,
        pisteDepAgents,
        pisteArrAgentsOnGround,
        pisteArrEqptPos,
        pisteArrFodBefore,
        pisteArrHoldDoorOpen,
        offloadBagsStart,
        offloadBagsEnd,
        bagsArrCount,
        lavatoryArrFrom,
        lavatoryArrTo,
        firstBagBelt,
        lastBagBelt,
        pisteArrHoldDoorClosed,
        gpuArrTime,
        gpuArrTo,
        asuArrTime,
        asuArrTo,
        pisteArrRmk,
        pisteArrAgents,
      ]);

  /// Normalise un numéro de vol en retirant espaces et séparateurs (ex: TLJ 222A -> TLJ222A)
  static String compactFlightNumber(String raw) =>
      raw.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  /// Normalise toute date vers YYYY-MM-DD (ex: 02.12.26 ou 02/12/2026 -> 2026-12-02)
  static String normalizeFlightDate(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return '';
    if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s)) return s;
    final dmyFull = RegExp(r'^(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{4})$').firstMatch(s);
    if (dmyFull != null) {
      final d = dmyFull.group(1)!.padLeft(2, '0');
      final m = dmyFull.group(2)!.padLeft(2, '0');
      final y = dmyFull.group(3)!;
      return '$y-$m-$d';
    }
    final dmyShort = RegExp(r'^(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{2})$').firstMatch(s);
    if (dmyShort != null) {
      final d = dmyShort.group(1)!.padLeft(2, '0');
      final m = dmyShort.group(2)!.padLeft(2, '0');
      final y = '20${dmyShort.group(3)!}';
      return '$y-$m-$d';
    }
    return s;
  }

  static String canonicalReportKey({
    required String flightDate,
    required String ville,
    required String flightNumber,
  }) {
    final d = normalizeFlightDate(flightDate);
    final v = ville.trim().toUpperCase().isEmpty ? 'PNR' : ville.trim().toUpperCase();
    final n = compactFlightNumber(flightNumber);
    return '${d.isEmpty ? "SANS_DATE" : d}_${v}_${n.isEmpty ? "SANS_NUM" : n}';
  }

  String get canonicalKey => canonicalReportKey(
        flightDate: flightDate,
        ville: ville,
        flightNumber: flightNumber,
      );

  /// Met automatiquement N/A sur les champs inactifs et réouvre ceux redevenus actifs
  void applyOpMode(FlightOpMode nextMode) {
    opMode = nextMode;
    final depActive = isDepartureActive;
    final arrActive = isArrivalActive;

    String toggle(String current, bool active) {
      if (!active) return 'N/A';
      return current.trim().toUpperCase() == 'N/A' ? '' : current;
    }

    String toggleYesNo(String current, bool active, String defaultActive) {
      if (!active) return 'N/A';
      if (current == 'YES' || current == 'NO') return current;
      return defaultActive;
    }

    // Départ
    std = toggle(std, depActive);
    atdOffBlock = toggle(atdOffBlock, depActive);
    takeoff = toggle(takeoff, depActive);
    paxReserved = toggle(paxReserved, depActive);
    paxDep = toggle(paxDep, depActive);
    bagsDepCount = toggle(bagsDepCount, depActive);
    bagsDepWeight = toggle(bagsDepWeight, depActive);
    noShow = toggle(noShow, depActive);
    zfw = toggle(zfw, depActive);
    tow = toggle(tow, depActive);

    chkAgentsSetup = toggle(chkAgentsSetup, depActive);
    chkOpen = toggle(chkOpen, depActive);
    chkOpenObs = toggle(chkOpenObs, depActive);
    chkClose = toggle(chkClose, depActive);
    chkCloseObs = toggle(chkCloseObs, depActive);
    jetbridgeSetup = toggle(jetbridgeSetup, depActive);
    flightClosureSent = toggle(flightClosureSent, depActive);
    topBoardingCabinReady = toggle(topBoardingCabinReady, depActive);
    paxCobusFirst = toggle(paxCobusFirst, depActive);
    paxCobusLast = toggle(paxCobusLast, depActive);
    paxAcFirst = toggle(paxAcFirst, depActive);
    paxAcLast = toggle(paxAcLast, depActive);
    pilHanded = toggleYesNo(pilHanded, depActive, 'YES');
    pilHandedObs = toggle(pilHandedObs, depActive && pilHanded == 'NO');
    depBagsHoldPcs = toggle(depBagsHoldPcs, false);
    depBagsHoldKg = toggle(depBagsHoldKg, false);
    boardingDoorClosed = toggle(boardingDoorClosed, false);
    passageDepRmk = toggle(passageDepRmk, depActive);
    passageDepAgents = toggle(passageDepAgents, depActive);

    final depOnly = nextMode == FlightOpMode.departureOnly;
    final arrOnly = nextMode == FlightOpMode.arrivalOnly;

    opsDepAgentOnGround = toggle(opsDepAgentOnGround, depOnly);
    opsDepSetupTime = toggle(opsDepSetupTime, depOnly);
    opsDepCrewArrAirport = toggle(opsDepCrewArrAirport, depOnly);
    opsDepFirstContactCrew = toggle(opsDepFirstContactCrew, depOnly);
    opsDepFuelRequired = toggleYesNo(opsDepFuelRequired, depOnly, 'NO');
    opsDepFuelRequest = toggle(opsDepFuelRequest, depOnly && opsDepFuelRequired == 'YES');
    opsDepSnpcSent = toggle(opsDepSnpcSent, depOnly && opsDepFuelRequired == 'YES');
    opsDepSnpcArrivalTime = toggle(opsDepSnpcArrivalTime, depOnly && opsDepFuelRequired == 'YES');
    opsFlightClosureReceived = toggle(opsFlightClosureReceived, depActive);
    opsFlightClosureToCrew = toggle(opsFlightClosureToCrew, depActive);
    opsWeatherToCrew = toggle(opsWeatherToCrew, depActive);
    opsTopBoardingCrew = toggle(opsTopBoardingCrew, depActive);
    opsBoardingToGateReader = toggle(opsBoardingToGateReader, depActive);
    loadsheetOnboard = toggle(loadsheetOnboard, depActive);
    opsCabinDoorClosedDep = toggle(opsCabinDoorClosedDep, depActive);
    opsDepOffBlock = toggle(opsDepOffBlock, depActive);
    opsDepTakeoff = toggle(opsDepTakeoff, depActive);
    opsDepRmk = toggle(opsDepRmk, depActive);
    opsDepAgents = toggle(opsDepAgents, depActive);

    pisteDepEqptPos = toggle(pisteDepEqptPos, depOnly);
    pisteDepAgentsOnGround = toggle(pisteDepAgentsOnGround, depOnly);
    pisteDepHoldDoorOpen = toggle(pisteDepHoldDoorOpen, depOnly);
    baggageLoadingStart = toggle(baggageLoadingStart, depActive);
    baggageLoadingEnd = toggle(baggageLoadingEnd, depActive);
    pisteDepBagHoldCount = toggle(pisteDepBagHoldCount, depActive);
    pisteDepBagCabinCount = toggle(pisteDepBagCabinCount, depActive);
    bagSearchRequired = toggleYesNo(bagSearchRequired, depActive, 'NO');
    gpuRequired = toggleYesNo(gpuRequired, depActive, 'NO');
    lavatoryDepRequired = toggleYesNo(lavatoryDepRequired, depActive, 'NO');
    asuDepRequired = toggleYesNo(asuDepRequired, depActive, 'NO');
    bagSearchTime = toggle(bagSearchTime, depActive && bagSearchRequired == 'YES');
    gpuConnected = toggle(gpuConnected, depActive && gpuRequired == 'YES');
    gpuDepTo = toggle(gpuDepTo, depActive && gpuRequired == 'YES');
    lavatoryDepTime = toggle(lavatoryDepTime, depActive && lavatoryDepRequired == 'YES');
    lavatoryDepTo = toggle(lavatoryDepTo, depActive && lavatoryDepRequired == 'YES');
    asuDepTime = toggle(asuDepTime, depActive && asuDepRequired == 'YES');
    asuDepTo = toggle(asuDepTo, depActive && asuDepRequired == 'YES');
    pisteDepHoldDoorClosed = toggle(pisteDepHoldDoorClosed, depActive);
    pisteDepFodAfter = toggle(pisteDepFodAfter, depActive);
    pisteDepRmk = toggle(pisteDepRmk, depActive);
    pisteDepAgents = toggle(pisteDepAgents, depActive);

    // Arrivée
    sta = toggle(sta, arrActive);
    ataOnBlock = toggle(ataOnBlock, arrActive);
    arrAgentsSetup = toggle(arrAgentsSetup, arrActive);
    paxDeboardFirst = toggle(paxDeboardFirst, arrActive);
    cabinBagFirst = toggle(cabinBagFirst, arrActive);
    cabinBagLast = toggle(cabinBagLast, arrActive);
    paxDeboardLast = toggle(paxDeboardLast, arrActive);
    passageArrRmk = toggle(passageArrRmk, arrActive);
    passageArrAgents = toggle(passageArrAgents, arrActive);

    opsArrAgentOnGround = toggle(opsArrAgentOnGround, arrActive);
    opsArrSetupTime = toggle(opsArrSetupTime, arrActive);
    opsArrOnBlock = toggle(opsArrOnBlock, arrActive);
    opsArrFirstContactCrew = toggle(opsArrFirstContactCrew, arrActive);
    paxArr = toggle(paxArr, arrActive);
    opsArrFuelRequired = toggleYesNo(opsArrFuelRequired, arrActive, 'NO');
    opsArrFuelRequest = toggle(opsArrFuelRequest, arrActive && opsArrFuelRequired == 'YES');
    opsArrSnpcSent = toggle(opsArrSnpcSent, arrActive && opsArrFuelRequired == 'YES');
    snpcArrivalTime = toggle(snpcArrivalTime, arrActive && opsArrFuelRequired == 'YES');
    cabinDoorClosedArr = toggle(cabinDoorClosedArr, arrOnly);
    opsArrRmk = toggle(opsArrRmk, arrActive);

    pisteArrAgentsOnGround = toggle(pisteArrAgentsOnGround, arrActive);
    pisteArrEqptPos = toggle(pisteArrEqptPos, arrActive);
    pisteArrFodBefore = toggle(pisteArrFodBefore, arrActive);
    pisteArrHoldDoorOpen = toggle(pisteArrHoldDoorOpen, arrActive);
    offloadBagsStart = toggle(offloadBagsStart, arrActive);
    offloadBagsEnd = toggle(offloadBagsEnd, arrActive);
    bagsArrCount = toggle(bagsArrCount, arrActive);
    lavatoryArrRequired = toggleYesNo(lavatoryArrRequired, arrActive, 'NO');
    gpuArrRequired = toggleYesNo(gpuArrRequired, arrActive, 'NO');
    asuArrRequired = toggleYesNo(asuArrRequired, arrActive, 'NO');
    lavatoryArrFrom = toggle(lavatoryArrFrom, arrActive && lavatoryArrRequired == 'YES');
    lavatoryArrTo = toggle(lavatoryArrTo, arrActive && lavatoryArrRequired == 'YES');
    gpuArrTime = toggle(gpuArrTime, arrActive && gpuArrRequired == 'YES');
    gpuArrTo = toggle(gpuArrTo, arrActive && gpuArrRequired == 'YES');
    asuArrTime = toggle(asuArrTime, arrActive && asuArrRequired == 'YES');
    asuArrTo = toggle(asuArrTo, arrActive && asuArrRequired == 'YES');
    firstBagBelt = toggle(firstBagBelt, arrActive);
    lastBagBelt = toggle(lastBagBelt, arrActive);
    pisteArrHoldDoorClosed = toggle(pisteArrHoldDoorClosed, arrOnly);
    pisteArrRmk = toggle(pisteArrRmk, arrActive);
    pisteArrAgents = toggle(pisteArrAgents, arrActive);
  }

  static const List<String> notocOptions = [
    'NIL',
    'REX — Explosives (normally forbidden) · Classe 1 (1.1-1.3, 1.4F, 1.5, 1.6)',
    'RCX — Explosives 1.3C · Classe 1.3C',
    'RGX — Explosives 1.3G · Classe 1.3G',
    'RXB / RXC / RXD / RXE / RXG / RXS — Explosives 1.4 · Classe 1.4',
    'RFG — Flammable Gas · Classe 2.1',
    'RNG — Non-Flammable Non-Toxic Gas · Classe 2.2',
    'RPG — Toxic Gas · Classe 2.3',
    'RFL — Flammable Liquid · Classe 3',
    'RFS — Flammable Solid · Classe 4.1',
    'RSC — Spontaneously Combustible · Classe 4.2',
    'RFW — Dangerous When Wet · Classe 4.3',
    'ROX — Oxidizer · Classe 5.1',
    'ROP — Organic Peroxide · Classe 5.2',
    'RPB — Toxic Substance · Classe 6.1',
    'RIS — Infectious Substance · Classe 6.2',
    'RRW — Radioactive Material Cat I-White · Classe 7',
    'RRY — Radioactive Material Cat II & III-Yellow · Classe 7',
    'RCM — Corrosive Material · Classe 8',
    'RMD — Miscellaneous Dangerous Goods · Classe 9',
    'ICE — Dry Ice (UN1845) · Classe 9',
    'RLI — Fully Regulated Lithium Ion Batteries · Classe 9',
    'RLM — Fully Regulated Lithium Metal Batteries · Classe 9',
    'ELI — Lithium Ion Batteries (Excepted) · Classe 9',
    'ELM — Lithium Metal Batteries (Excepted) · Classe 9',
    'MAG — Magnetized Material · Classe 9',
    'REQ — Dangerous Goods in Excepted Quantities · Toutes',
    'RRE — Excepted Quantities of Radioactive Material · Classe 7',
    'AVI — Live Animals / Animaux vivants',
    'HUM — Human Remains in Coffin / Dépouille mortelle',
    'PER — Perishable Cargo / Denrées périssables',
    'PIL — Pharmaceuticals / Produits pharmaceutiques',
    'HEA — Heavy Cargo (≥ 150 kg)',
    'BIG — Outsized Cargo / Hors gabarit',
    'VAL — Valuable Cargo / Fret de valeur',
    'VUN — Vulnerable Cargo / Fret vulnérable',
    'DIP — Diplomatic Mail / Valise diplomatique',
    'WEAP — Weapons / Firearms',
    'COM — Company Mail / COMAT',
    'EAT — Foodstuffs / Produits alimentaires',
    'FIL — Undeveloped Film',
    'PEF / PEM / PEP — Flowers / Meat / Fruits & Vegetables',
    'WET — Wet Cargo / Fret humide',
  ];

  static const Map<String, String> iataDelayDescriptions = {
    '01': 'Code interne spécifique compagnie',
    '06': 'Indisponibilité porte/poste liée à la compagnie',
    '07': 'Correspondance avion pour maintenance',
    '08': 'Correspondance avion (trafic, assistance, cabine)',
    '09': 'Temps d’escale prévu inférieur au minimum déclaré',
    '11': 'Enregistrement tardif, acceptation après heure limite',
    '12': 'Enregistrement tardif, congestion comptoirs',
    '13': 'Erreur d’enregistrement (passagers et bagages)',
    '14': 'Surréservation, erreurs de réservation',
    '15': 'Embarquement, écarts, appels, passager manquant en porte',
    '16': 'Commodité passagers, VIP, presse, repas au sol',
    '17': 'Commande commissariat tardive ou erronée',
    '18': 'Traitement et tri des bagages',
    '19': 'Mobilité réduite (PMR), embarquement/débarquement',
    '21': 'Documentation fret, erreurs',
    '22': 'Positionnement tardif du fret',
    '23': 'Acceptation tardive du fret',
    '31': 'Documentation avion tardive/inexacte (Loadsheet, GENDEC, PIL)',
    '32': 'Chargement/déchargement, charge spéciale, manque d’agents',
    '33': 'Matériel de chargement indisponible ou en panne',
    '34': 'Matériel de servitude en panne ou manquant (passerelle, Cobus)',
    '35': 'Nettoyage cabine avion',
    '36': 'Avitaillement / reprise carburant, fournisseur carburant (SNPC)',
    '37': 'Commissariat, livraison ou chargement tardif',
    '38': 'ULD, conteneurs, palettes manquants ou endommagés',
    '39': 'Matériel technique piste manquant ou en panne (pushback, GPU, ASU)',
    '41': 'Panne / défaut technique avion',
    '42': 'Maintenance programmée, remise tardive',
    '43': 'Maintenance non programmée, vérifications spéciales',
    '51': 'Dommages en vol (impact aviaire, foudre, turbulence)',
    '52': 'Dommages lors des opérations au sol',
    '55': 'Système DCS, enregistrement, lecteur d’embarquement en panne',
    '61': 'Plan de vol tardif ou modification documentation vol',
    '62': 'Exigences opérationnelles, carburant, modification charge',
    '63': 'Embarquement tardif équipage ou procédures départ',
    '64': 'Manque PNT, repos équipage',
    '65': 'Demande spéciale PNT / commandant hors exigences opérationnelles',
    '66': 'Embarquement tardif PNC',
    '68': 'Erreur ou demande spéciale PNC',
    '69': 'Demande extraordinaire de sûreté par le commandant',
    '71': 'Conditions météo à l’escale de départ',
    '72': 'Conditions météo à l’escale de destination',
    '77': 'Assistance au sol perturbée par météo défavorable',
    '81': 'Régulation ATC en route ou capacité',
    '83': 'Régulation ATC à destination',
    '85': 'Sûreté obligatoire',
    '86': 'Immigration, douanes, santé',
    '87': 'Installations aéroportuaires, postes, congestion piste',
    '89': 'Restrictions aéroport de départ, mise en route / repoussage',
    '91': 'Correspondance passagers ou charge d’un autre vol',
    '93': 'Rotation avion, arrivée tardive vol précédent',
    '95': 'Rotation équipage d’un autre vol',
    '96': 'Contrôle opérations, déroutement, changement appareil',
    '99': 'Divers, non spécifié ailleurs',
  };

  static const Map<String, String> configurableFields = {
    'noShow': 'Part 2 · No-Show',
    'ssrWeapVip': 'Part 2 · SSR / WEAP / VIP',
    'cargoWeight': 'Part 2B · Fret (kg)',
    'mailWeight': 'Part 2B · Poste (kg)',
    'comatWeight': 'Part 2B · Comat (kg)',
    'zfw': 'Part 2B · ZFW',
    'tow': 'Part 2B · TOW',
    'notocRequired': 'Part 2B · NOTOC Req.',
    'apisCrew': 'Part 2B · APIS Crew',
    'gendecSigned': 'Part 2B · GENDEC Signé',
    'intlAudits': 'Part 2B · International Standards Audit',
    'chkAgentsSetup': 'Part 3 · Mise en place comptoir',
    'flightClosureSent': 'Part 3 · Transmission arrêt de vol',
    'topBoardingCabinReady': 'Part 3 · Top embarquement / Cabin ready',
    'arrAgentsSetup': 'Part 4 · Mise en place Agents Arr',
    'opsWeatherToCrew': 'Part 5 · Remise dossier météo Crew',
    'gpuDepRow': 'Part 7 · Utilisation GPU (Dép)',
    'lavatoryDepRow': 'Part 7 · Vidange toilette (Dép)',
    'asuDepRow': 'Part 7 · Utilisation ASU (Dép)',
    'gpuArrRow': 'Part 8 · Utilisation GPU (Arr)',
    'asuArrRow': 'Part 8 · Utilisation ASU (Arr)',
  };

  // --------- UTILITAIRES HEURES & SLA ---------
  static String? normalizeTime(String raw) {
    final s = raw.trim().toUpperCase().replaceAll('H', ':').replaceAll('.', ':');
    if (s.isEmpty) return '';
    if (s == 'N/A' || s == 'NIL') return s;

    String hhmm;
    if (RegExp(r'^\d{3,4}$').hasMatch(s)) {
      final p = s.padLeft(4, '0');
      hhmm = '${p.substring(0, 2)}:${p.substring(2, 4)}';
    } else if (RegExp(r'^\d{1,2}:\d{1,2}$').hasMatch(s)) {
      final sp = s.split(':');
      hhmm = '${sp[0].padLeft(2, '0')}:${sp[1].padLeft(2, '0')}';
    } else {
      return null;
    }

    final sp = hhmm.split(':');
    final h = int.tryParse(sp[0]) ?? -1;
    final m = int.tryParse(sp[1]) ?? -1;
    if (h < 0 || h > 23 || m < 0 || m > 59) return null;
    return hhmm;
  }

  static String formatDelayMinutes(String raw) {
    final digits = RegExp(r'\d+').stringMatch(raw.trim());
    if (digits == null || digits.isEmpty) return '';
    return '$digits mn';
  }

  static int? toMinutes(String hhmm) {
    final n = normalizeTime(hhmm);
    if (n == null || n.isEmpty || n == 'N/A' || n == 'NIL') return null;
    final sp = n.split(':');
    return int.parse(sp[0]) * 60 + int.parse(sp[1]);
  }

  static int? diffMinutes(String start, String end) {
    final s = toMinutes(start);
    final e = toMinutes(end);
    if (s == null || e == null) return null;
    var d = e - s;
    if (d < 0) d += 1440;
    return d;
  }

  static int? signedDeltaMinutes(String ref, String target) {
    final r = toMinutes(ref);
    final t = toMinutes(target);
    if (r == null || t == null) return null;
    var d = t - r;
    if (d > 720) d -= 1440;
    if (d < -720) d += 1440;
    return d;
  }

  int? delayAgainstStdOffset(String timeVal, int offsetBeforeStdMin) {
    if (!isDepartureActive) return null;
    final s = toMinutes(std);
    final v = toMinutes(timeVal);
    if (s == null || v == null) return null;
    final target = (s - offsetBeforeStdMin + 1440) % 1440;
    var delta = v - target;
    if (delta > 720) delta -= 1440;
    if (delta < -720) delta += 1440;
    return delta;
  }

  String checkInOpenStatus({int slaOpenMin = 120}) {
    if (!isDepartureActive) return 'N/A';
    final d = delayAgainstStdOffset(chkOpen, slaOpenMin);
    if (d == null) return '—';
    return d <= 0 ? 'OK' : '+$d min';
  }

  bool isCheckInOpenLate({int slaOpenMin = 120}) {
    final d = delayAgainstStdOffset(chkOpen, slaOpenMin);
    return d != null && d > 0;
  }

  bool isCheckInCloseLate({int slaCloseMin = 40}) {
    final d = delayAgainstStdOffset(chkClose, slaCloseMin);
    return d != null && d > 0;
  }

  bool isBoardingStartLate({int slaBoardMin = 40}) {
    final d = delayAgainstStdOffset(paxAcFirst, slaBoardMin);
    return d != null && d > 0;
  }

  int? checkInDurationMin() =>
      isDepartureActive ? diffMinutes(chkOpen, chkClose) : null;

  int? taxiMinutes() {
    if (!isDepartureActive) return null;
    final off = opsDepOffBlock.isNotEmpty ? opsDepOffBlock : atdOffBlock;
    final tk = opsDepTakeoff.isNotEmpty ? opsDepTakeoff : takeoff;
    return diffMinutes(off, tk);
  }

  int? arrivalGroundTimeMinutes() {
    if (!isArrivalActive) return null;
    final on = opsArrOnBlock.isNotEmpty ? opsArrOnBlock : ataOnBlock;
    return diffMinutes(on, cabinDoorClosedArr);
  }

  int? snpcDeltaMinutes() {
    if (!isArrivalActive) return null;
    final on = opsArrOnBlock.isNotEmpty ? opsArrOnBlock : ataOnBlock;
    return signedDeltaMinutes(on, snpcArrivalTime);
  }

  int? snpcWaitMinutes() {
    if (!isArrivalActive || opsArrFuelRequired != 'YES') return null;
    return diffMinutes(opsArrSnpcSent, snpcArrivalTime);
  }

  int? depSnpcWaitMinutes() {
    if (opMode != FlightOpMode.departureOnly || opsDepFuelRequired != 'YES') {
      return null;
    }
    return diffMinutes(opsDepSnpcSent, opsDepSnpcArrivalTime);
  }

  int? blockDepartureDelayMinutes() {
    if (!isDepartureActive) return null;
    final off = opsDepOffBlock.trim().isNotEmpty &&
            opsDepOffBlock.trim().toUpperCase() != 'N/A'
        ? opsDepOffBlock
        : atdOffBlock;
    return signedDeltaMinutes(std, off);
  }

  bool get isBlockDepartureLate {
    final d = blockDepartureDelayMinutes();
    return d != null && d > 0;
  }

  bool get hasDepartureBagsMismatch {
    if (!isDepartureActive) return false;
    final p = bagsDepCount.trim();
    final r = pisteDepBagHoldCount.trim();
    if (p.isEmpty || r.isEmpty) return false;
    if (p.toUpperCase() == 'N/A' || r.toUpperCase() == 'N/A') return false;
    final pi = int.tryParse(p);
    final ri = int.tryParse(r);
    if (pi != null && ri != null) return pi != ri;
    return p.toUpperCase() != r.toUpperCase();
  }

  static bool isFilled(String v) => v.trim().isNotEmpty;

  List<String> missingFieldsForSection(
    String section, {
    Set<String> hidden = const {},
    int slaOpenMin = 120,
    int slaCloseMin = 40,
  }) {
    final missing = <String>[];
    void req(
      String label,
      String val, {
      bool active = true,
      String? fieldId,
      bool isTime = false,
    }) {
      if (!active) return;
      if (fieldId != null && hidden.contains(fieldId)) return;
      if (!isFilled(val)) {
        missing.add(label);
        return;
      }
      if (isTime && normalizeTime(val) == null) {
        missing.add('$label (heure invalide)');
      }
    }

    switch (section) {
      case 'part1_basic':
        req('Vol', flightNumber);
        req('Date', flightDate);
        break;

      case 'part1':
        req('Vol', flightNumber);
        req('Type Avion', aircraftType);
        req('Immat', registration);
        req('Date', flightDate);
        req('Routing', routing);
        req('Parking', parkingStand);
        req('STD', std, active: isDepartureActive, isTime: true);
        req('ATD Bloc', atdOffBlock, active: isDepartureActive, isTime: true);
        req('Décollage', takeoff, active: isDepartureActive, isTime: true);
        req('STA', sta, active: isArrivalActive, isTime: true);
        req('ATA Bloc', ataOnBlock, active: isArrivalActive, isTime: true);
        break;

      case 'part2_passage':
        if (isDepartureActive) {
          req('Pax Réservés', paxReserved);
          req('Pax Départ', paxDep);
          req('Bag Dép (pcs)', bagsDepCount);
          req('Weight Dep (kg)', bagsDepWeight);
          req('No-Show', noShow, fieldId: 'noShow');
        }
        if (!hidden.contains('ssrWeapVip')) {
          req('SSR Nb', ssrCount);
          req('SSR Type', ssrCode);
          req('WEAP Nb', weapCount);
          req('WEAP Type', weapCode);
          req('VIP Nb', vipCount);
          req('VIP Type', vipCode);
        }
        break;

      case 'part2_ops':
        req('Fret (kg)', cargoWeight, fieldId: 'cargoWeight');
        req('Poste (kg)', mailWeight, fieldId: 'mailWeight');
        req('Comat (kg)', comatWeight, fieldId: 'comatWeight');
        req('ZFW', zfw, active: isDepartureActive, fieldId: 'zfw');
        req('TOW', tow, active: isDepartureActive, fieldId: 'tow');
        req('NOTOC Req.', notocRequired, fieldId: 'notocRequired');
        req('APIS Crew', apisCrew, fieldId: 'apisCrew');
        req('GENDEC Signé', gendecSigned, fieldId: 'gendecSigned');
        break;

      case 'part3':
        if (isDepartureActive) {
          req('Mise en place comptoir', chkAgentsSetup,
              fieldId: 'chkAgentsSetup', isTime: true);
          req('Ouverture comptoir', chkOpen, isTime: true);
          if (isCheckInOpenLate(slaOpenMin: slaOpenMin)) {
            req('Obs. retard ouverture', chkOpenObs);
          }
          req('Fermeture comptoir', chkClose, isTime: true);
          if (isCheckInCloseLate(slaCloseMin: slaCloseMin)) {
            req('Obs. fermeture tardive', chkCloseObs);
          }
          req('Transmission arrêt de vol', flightClosureSent,
              fieldId: 'flightClosureSent', isTime: true);
          req('Top embarquement / Cabin ready', topBoardingCabinReady,
              fieldId: 'topBoardingCabinReady', isTime: true);
          req('1er Pax Cobus', paxCobusFirst, isTime: true);
          req('Dernier Pax Cobus', paxCobusLast, isTime: true);
          req('1er Pax Avion', paxAcFirst, isTime: true);
          req('Dernier Pax Avion', paxAcLast, isTime: true);
          req('Remise PIL', pilHanded);
          if (pilHanded == 'NO') req('Obs. PIL', pilHandedObs);
          req('Agent(s) Passage Dép', passageDepAgents);
        }
        break;

      case 'part4':
        if (isArrivalActive) {
          req('Mise en place Agents Arr', arrAgentsSetup,
              fieldId: 'arrAgentsSetup', isTime: true);
          req('1er Pax débarqué', paxDeboardFirst, isTime: true);
          req('1er bagage cabine', cabinBagFirst, isTime: true);
          req('Dernier bagage cabine', cabinBagLast, isTime: true);
          req('Dernier Pax débarqué', paxDeboardLast, isTime: true);
          req('Agent(s) Passage Arr', passageArrAgents);
        }
        break;

      case 'part5':
        if (isDepartureActive) {
          if (opMode == FlightOpMode.departureOnly) {
            req('Nom agent opérations Dép', opsDepAgentOnGround);
            req('Mise en place terrain Dép', opsDepSetupTime, isTime: true);
            req('Arrivée crew', opsDepCrewArrAirport, isTime: true);
            req('1er contact crew', opsDepFirstContactCrew, isTime: true);
            if (opsDepFuelRequired == 'YES') {
              req('Demande fuel crew', opsDepFuelRequest, isTime: true);
              req('Transmission SNPC', opsDepSnpcSent, isTime: true);
              req('Heure arrivée SNPC Dép', opsDepSnpcArrivalTime, isTime: true);
            }
          }
          req('Réception arrêt de vol', opsFlightClosureReceived, isTime: true);
          req('Remise arrêt de vol Crew', opsFlightClosureToCrew, isTime: true);
          req('Remise dossier météo Crew', opsWeatherToCrew,
              fieldId: 'opsWeatherToCrew', isTime: true);
          req('Top embarquement par crew', opsTopBoardingCrew, isTime: true);
          req('Transmission top au lecteur', opsBoardingToGateReader,
              isTime: true);
          req('Loadsheet à bord', loadsheetOnboard, isTime: true);
          req('Fermeture porte cabine Dép', opsCabinDoorClosedDep, isTime: true);
          req('Block Départ', opsDepOffBlock, isTime: true);
          req('Décollage', opsDepTakeoff, isTime: true);
          req('Agent(s) Opérations Dép', opsDepAgents);
        }
        break;

      case 'part6':
        if (isArrivalActive) {
          req('Nom agent opérations Arr', opsArrAgentOnGround);
          req('Mise en place terrain Arr', opsArrSetupTime, isTime: true);
          req('Block arrivée', opsArrOnBlock, isTime: true);
          req('1er contact crew Arr', opsArrFirstContactCrew, isTime: true);
          req('Nbre pax arrivée', paxArr);
          if (opsArrFuelRequired == 'YES') {
            req('Demande fuel Arr', opsArrFuelRequest, isTime: true);
            req('Transmission msg SNPC', opsArrSnpcSent, isTime: true);
            req('Heure arrivée SNPC', snpcArrivalTime, isTime: true);
          }
          if (opMode == FlightOpMode.arrivalOnly) {
            req('Fermeture porte cabine Arr', cabinDoorClosedArr, isTime: true);
          }
        }
        break;

      case 'part7':
        if (isDepartureActive) {
          if (opMode == FlightOpMode.departureOnly) {
            req('Pos. matériel apparaux', pisteDepEqptPos, isTime: true);
            req('Positionnement agent piste sur le terrain',
                pisteDepAgentsOnGround,
                isTime: true);
            req('Ouverture porte soute Dép', pisteDepHoldDoorOpen, isTime: true);
          }
          req('Chargement 1er bag', baggageLoadingStart, isTime: true);
          req('Chargement dernier bag', baggageLoadingEnd, isTime: true);
          req('Bag Dep Soute', pisteDepBagHoldCount);
          req('Bag Dep Cabine', pisteDepBagCabinCount);
          if (bagSearchRequired == 'YES') {
            req('Heure recherche bag', bagSearchTime, isTime: true);
          }
          if (!hidden.contains('gpuDepRow') && gpuRequired == 'YES') {
            req('GPU Dép (De)', gpuConnected, isTime: true);
            req('GPU Dép (À)', gpuDepTo, isTime: true);
          }
          if (!hidden.contains('lavatoryDepRow') &&
              lavatoryDepRequired == 'YES') {
            req('Vidange Dép (De)', lavatoryDepTime, isTime: true);
            req('Vidange Dép (À)', lavatoryDepTo, isTime: true);
          }
          if (!hidden.contains('asuDepRow') && asuDepRequired == 'YES') {
            req('ASU Dép (De)', asuDepTime, isTime: true);
            req('ASU Dép (À)', asuDepTo, isTime: true);
          }
          req('Fermeture porte soute Dép', pisteDepHoldDoorClosed, isTime: true);
          req('Fouille FOD après départ', pisteDepFodAfter, isTime: true);
          req('Agents Piste Dép', pisteDepAgents);
        }
        break;

      case 'part8':
        if (isArrivalActive) {
          req('Positionnement agent piste sur le terrain',
              pisteArrAgentsOnGround,
              isTime: true);
          req('Pos. matériel apparaux Arr', pisteArrEqptPos, isTime: true);
          req('Fouille FOD avant arrivée', pisteArrFodBefore, isTime: true);
          req('Ouverture porte soute Arr', pisteArrHoldDoorOpen, isTime: true);
          req('Déchargement 1er bag soute', offloadBagsStart, isTime: true);
          req('Déchargement dernier bag soute', offloadBagsEnd, isTime: true);
          req('Bagages Arrv', bagsArrCount);
          if (lavatoryArrRequired == 'YES') {
            req('Vidange Arr (De)', lavatoryArrFrom, isTime: true);
            req('Vidange Arr (À)', lavatoryArrTo, isTime: true);
          }
          req('Livraison 1er bag', firstBagBelt, isTime: true);
          req('Livraison dernier bag', lastBagBelt, isTime: true);
          if (opMode == FlightOpMode.arrivalOnly) {
            req('Fermeture porte soute Arr', pisteArrHoldDoorClosed,
                isTime: true);
          }
          if (!hidden.contains('gpuArrRow') && gpuArrRequired == 'YES') {
            req('GPU Arr (De)', gpuArrTime, isTime: true);
            req('GPU Arr (À)', gpuArrTo, isTime: true);
          }
          if (!hidden.contains('asuArrRow') && asuArrRequired == 'YES') {
            req('ASU Arr (De)', asuArrTime, isTime: true);
            req('ASU Arr (À)', asuArrTo, isTime: true);
          }
          req('Agents Piste Arr', pisteArrAgents);
        }
        break;

      case 'part9_ops':
        if (!isDepartureActive) return missing;
        if (isBlockDepartureLate && delays.isEmpty) {
          missing.add('Retard DL (Block Départ > STD)');
        }
        for (var i = 0; i < delays.length; i++) {
          final dl = delays[i];
          if (dl.code.trim().isEmpty) missing.add('Retard DL #${i + 1} Code');
          if (dl.minutes.trim().isEmpty) missing.add('Retard DL #${i + 1} Durée');
        }
        break;
    }
    return missing;
  }

  /// 3 Badges : Passage / Ops / Piste (incluant champs d'initialisation requis)
  Map<String, List<String>> sectionMissingMap({
    Set<String> hidden = const {},
    int slaOpenMin = 120,
    int slaCloseMin = 40,
  }) =>
      {
        'Passage': [
          ...missingFieldsForSection('part1_basic',
              hidden: hidden, slaOpenMin: slaOpenMin, slaCloseMin: slaCloseMin),
          ...missingFieldsForSection('part2_passage',
              hidden: hidden, slaOpenMin: slaOpenMin, slaCloseMin: slaCloseMin),
          ...missingFieldsForSection('part4',
              hidden: hidden, slaOpenMin: slaOpenMin, slaCloseMin: slaCloseMin),
          ...missingFieldsForSection('part3',
              hidden: hidden, slaOpenMin: slaOpenMin, slaCloseMin: slaCloseMin),
        ],
        'Ops': [
          ...missingFieldsForSection('part1',
              hidden: hidden, slaOpenMin: slaOpenMin, slaCloseMin: slaCloseMin),
          ...missingFieldsForSection('part2_ops',
              hidden: hidden, slaOpenMin: slaOpenMin, slaCloseMin: slaCloseMin),
          ...missingFieldsForSection('part6',
              hidden: hidden, slaOpenMin: slaOpenMin, slaCloseMin: slaCloseMin),
          ...missingFieldsForSection('part5',
              hidden: hidden, slaOpenMin: slaOpenMin, slaCloseMin: slaCloseMin),
          ...missingFieldsForSection('part9_ops',
              hidden: hidden, slaOpenMin: slaOpenMin, slaCloseMin: slaCloseMin),
        ],
        'Piste': [
          ...missingFieldsForSection('part1_basic',
              hidden: hidden, slaOpenMin: slaOpenMin, slaCloseMin: slaCloseMin),
          ...missingFieldsForSection('part8',
              hidden: hidden, slaOpenMin: slaOpenMin, slaCloseMin: slaCloseMin),
          ...missingFieldsForSection('part7',
              hidden: hidden, slaOpenMin: slaOpenMin, slaCloseMin: slaCloseMin),
        ],
      };

  Map<String, bool> sectionCompletionMap({
    Set<String> hidden = const {},
    int slaOpenMin = 120,
    int slaCloseMin = 40,
  }) {
    final m = sectionMissingMap(
        hidden: hidden, slaOpenMin: slaOpenMin, slaCloseMin: slaCloseMin);
    return {for (final e in m.entries) e.key: e.value.isEmpty};
  }

  List<String> missingFieldsForProfile(
    String profile, {
    Set<String> hidden = const {},
    int slaOpenMin = 120,
    int slaCloseMin = 40,
  }) {
    final sections = switch (profile) {
      'supkp' => ['part1_basic', 'part2_passage', 'part4', 'part3'],
      'supops' => ['part1', 'part2_ops', 'part6', 'part5', 'part9_ops'],
      'suppiste' => ['part1_basic', 'part8', 'part7'],
      'rep_dex' => [
        'part1',
        'part2_passage',
        'part2_ops',
        'part4',
        'part3',
        'part6',
        'part5',
        'part8',
        'part7',
        'part9_ops',
      ],
      _ => <String>[],
    };
    return [
      for (final s in sections)
        ...missingFieldsForSection(s,
            hidden: hidden, slaOpenMin: slaOpenMin, slaCloseMin: slaCloseMin),
    ];
  }

  void normalizeAllTimesInPlace() {
    String norm(String v) => normalizeTime(v) ?? v;
    flightDate = normalizeFlightDate(flightDate);
    std = norm(std);
    atdOffBlock = norm(atdOffBlock);
    takeoff = norm(takeoff);
    sta = norm(sta);
    ataOnBlock = norm(ataOnBlock);
    chkAgentsSetup = norm(chkAgentsSetup);
    chkOpen = norm(chkOpen);
    chkClose = norm(chkClose);
    jetbridgeSetup = norm(jetbridgeSetup);
    flightClosureSent = norm(flightClosureSent);
    topBoardingCabinReady = norm(topBoardingCabinReady);
    paxCobusFirst = norm(paxCobusFirst);
    paxCobusLast = norm(paxCobusLast);
    paxAcFirst = norm(paxAcFirst);
    paxAcLast = norm(paxAcLast);
    boardingDoorClosed = norm(boardingDoorClosed);
    arrAgentsSetup = norm(arrAgentsSetup);
    paxDeboardFirst = norm(paxDeboardFirst);
    cabinBagFirst = norm(cabinBagFirst);
    cabinBagLast = norm(cabinBagLast);
    paxDeboardLast = norm(paxDeboardLast);
    opsDepSetupTime = norm(opsDepSetupTime);
    opsDepCrewArrAirport = norm(opsDepCrewArrAirport);
    opsDepFirstContactCrew = norm(opsDepFirstContactCrew);
    opsDepFuelRequest = norm(opsDepFuelRequest);
    opsDepSnpcSent = norm(opsDepSnpcSent);
    opsDepSnpcArrivalTime = norm(opsDepSnpcArrivalTime);
    opsFlightClosureReceived = norm(opsFlightClosureReceived);
    opsFlightClosureToCrew = norm(opsFlightClosureToCrew);
    opsWeatherToCrew = norm(opsWeatherToCrew);
    opsTopBoardingCrew = norm(opsTopBoardingCrew);
    opsBoardingToGateReader = norm(opsBoardingToGateReader);
    loadsheetOnboard = norm(loadsheetOnboard);
    opsCabinDoorClosedDep = norm(opsCabinDoorClosedDep);
    opsDepOffBlock = norm(opsDepOffBlock);
    opsDepTakeoff = norm(opsDepTakeoff);
    opsArrSetupTime = norm(opsArrSetupTime);
    opsArrOnBlock = norm(opsArrOnBlock);
    opsArrFirstContactCrew = norm(opsArrFirstContactCrew);
    opsArrFuelRequest = norm(opsArrFuelRequest);
    opsArrSnpcSent = norm(opsArrSnpcSent);
    snpcArrivalTime = norm(snpcArrivalTime);
    cabinDoorClosedArr = norm(cabinDoorClosedArr);
    pisteDepEqptPos = norm(pisteDepEqptPos);
    pisteDepAgentsOnGround = norm(pisteDepAgentsOnGround);
    pisteDepHoldDoorOpen = norm(pisteDepHoldDoorOpen);
    baggageLoadingStart = norm(baggageLoadingStart);
    baggageLoadingEnd = norm(baggageLoadingEnd);
    bagSearchTime = norm(bagSearchTime);
    gpuConnected = norm(gpuConnected);
    gpuDepTo = norm(gpuDepTo);
    lavatoryDepTime = norm(lavatoryDepTime);
    lavatoryDepTo = norm(lavatoryDepTo);
    asuDepTime = norm(asuDepTime);
    asuDepTo = norm(asuDepTo);
    pisteDepHoldDoorClosed = norm(pisteDepHoldDoorClosed);
    pisteDepFodAfter = norm(pisteDepFodAfter);
    pisteArrAgentsOnGround = norm(pisteArrAgentsOnGround);
    pisteArrEqptPos = norm(pisteArrEqptPos);
    pisteArrFodBefore = norm(pisteArrFodBefore);
    pisteArrHoldDoorOpen = norm(pisteArrHoldDoorOpen);
    offloadBagsStart = norm(offloadBagsStart);
    offloadBagsEnd = norm(offloadBagsEnd);
    lavatoryArrFrom = norm(lavatoryArrFrom);
    lavatoryArrTo = norm(lavatoryArrTo);
    firstBagBelt = norm(firstBagBelt);
    lastBagBelt = norm(lastBagBelt);
    pisteArrHoldDoorClosed = norm(pisteArrHoldDoorClosed);
    gpuArrTime = norm(gpuArrTime);
    gpuArrTo = norm(gpuArrTo);
    asuArrTime = norm(asuArrTime);
    asuArrTo = norm(asuArrTo);
    for (final dl in delays) {
      if (dl.minutes.trim().isNotEmpty) {
        dl.minutes = formatDelayMinutes(dl.minutes);
      }
    }
  }

  Map<String, dynamic> toJson() => {
        'opMode': opMode.name,
        'ville': ville,
        'isLocked': isLocked,
        'lockedBy': lockedBy,
        'isArchived': isArchived,
        'archivedBy': archivedBy,
        'submittedByPassage': submittedByPassage,
        'submittedByOps': submittedByOps,
        'submittedByPiste': submittedByPiste,
        'flightNumber': flightNumber,
        'aircraftType': aircraftType,
        'registration': registration,
        'flightDate': flightDate,
        'routing': routing,
        'parkingStand': parkingStand,
        'std': std,
        'atdOffBlock': atdOffBlock,
        'takeoff': takeoff,
        'sta': sta,
        'ataOnBlock': ataOnBlock,
        'paxReserved': paxReserved,
        'paxDep': paxDep,
        'bagsDepCount': bagsDepCount,
        'bagsDepWeight': bagsDepWeight,
        'noShow': noShow,
        'ssrCount': ssrCount,
        'ssrCode': ssrCode,
        'weapCount': weapCount,
        'weapCode': weapCode,
        'vipCount': vipCount,
        'vipCode': vipCode,
        'cargoWeight': cargoWeight,
        'mailWeight': mailWeight,
        'comatWeight': comatWeight,
        'zfw': zfw,
        'tow': tow,
        'notocRequired': notocRequired,
        'apisCrew': apisCrew,
        'gendecSigned': gendecSigned,
        'intlAudits': intlAudits.map((e) => e.toJson()).toList(),
        'chkAgentsSetup': chkAgentsSetup,
        'chkOpen': chkOpen,
        'chkOpenObs': chkOpenObs,
        'chkClose': chkClose,
        'chkCloseObs': chkCloseObs,
        'jetbridgeSetup': jetbridgeSetup,
        'flightClosureSent': flightClosureSent,
        'topBoardingCabinReady': topBoardingCabinReady,
        'paxCobusFirst': paxCobusFirst,
        'paxCobusLast': paxCobusLast,
        'paxAcFirst': paxAcFirst,
        'paxAcLast': paxAcLast,
        'pilHanded': pilHanded,
        'pilHandedObs': pilHandedObs,
        'depBagsHoldPcs': depBagsHoldPcs,
        'depBagsHoldKg': depBagsHoldKg,
        'boardingDoorClosed': boardingDoorClosed,
        'passageDepRmk': passageDepRemarks.isNotEmpty
            ? passageDepRemarks.where((e) => e.trim().isNotEmpty).join(' ; ')
            : passageDepRmk,
        'passageDepRemarks': passageDepRemarks,
        'passageDepAgents': passageDepAgents,
        'arrAgentsSetup': arrAgentsSetup,
        'paxDeboardFirst': paxDeboardFirst,
        'cabinBagFirst': cabinBagFirst,
        'cabinBagLast': cabinBagLast,
        'paxDeboardLast': paxDeboardLast,
        'passageArrRmk': passageArrRemarks.isNotEmpty
            ? passageArrRemarks.where((e) => e.trim().isNotEmpty).join(' ; ')
            : passageArrRmk,
        'passageArrRemarks': passageArrRemarks,
        'passageArrAgents': passageArrAgents,
        'opsDepAgentOnGround': opsDepAgentOnGround,
        'opsDepSetupTime': opsDepSetupTime,
        'opsDepCrewArrAirport': opsDepCrewArrAirport,
        'opsDepFirstContactCrew': opsDepFirstContactCrew,
        'opsDepFuelRequired': opsDepFuelRequired,
        'opsDepFuelRequest': opsDepFuelRequest,
        'opsDepSnpcSent': opsDepSnpcSent,
        'opsDepSnpcArrivalTime': opsDepSnpcArrivalTime,
        'opsFlightClosureReceived': opsFlightClosureReceived,
        'opsFlightClosureToCrew': opsFlightClosureToCrew,
        'opsWeatherToCrew': opsWeatherToCrew,
        'opsTopBoardingCrew': opsTopBoardingCrew,
        'opsBoardingToGateReader': opsBoardingToGateReader,
        'loadsheetOnboard': loadsheetOnboard,
        'opsCabinDoorClosedDep': opsCabinDoorClosedDep,
        'opsDepOffBlock': opsDepOffBlock,
        'opsDepTakeoff': opsDepTakeoff,
        'opsDepRmk': opsDepRemarks.isNotEmpty
            ? opsDepRemarks.where((e) => e.trim().isNotEmpty).join(' ; ')
            : opsDepRmk,
        'opsDepRemarks': opsDepRemarks,
        'opsDepAgents': opsDepAgents,
        'opsArrAgentOnGround': opsArrAgentOnGround,
        'opsArrSetupTime': opsArrSetupTime,
        'opsArrOnBlock': opsArrOnBlock,
        'opsArrFirstContactCrew': opsArrFirstContactCrew,
        'paxArr': paxArr,
        'opsArrFuelRequired': opsArrFuelRequired,
        'opsArrFuelRequest': opsArrFuelRequest,
        'opsArrSnpcSent': opsArrSnpcSent,
        'snpcArrivalTime': snpcArrivalTime,
        'cabinDoorClosedArr': cabinDoorClosedArr,
        'opsArrRmk': opsArrRemarks.isNotEmpty
            ? opsArrRemarks.where((e) => e.trim().isNotEmpty).join(' ; ')
            : opsArrRmk,
        'opsArrRemarks': opsArrRemarks,
        'pisteDepEqptPos': pisteDepEqptPos,
        'pisteDepAgentsOnGround': pisteDepAgentsOnGround,
        'pisteDepHoldDoorOpen': pisteDepHoldDoorOpen,
        'baggageLoadingStart': baggageLoadingStart,
        'baggageLoadingEnd': baggageLoadingEnd,
        'pisteDepBagHoldCount': pisteDepBagHoldCount,
        'pisteDepBagCabinCount': pisteDepBagCabinCount,
        'bagSearchRequired': bagSearchRequired,
        'bagSearchTime': bagSearchTime,
        'gpuRequired': gpuRequired,
        'gpuConnected': gpuConnected,
        'gpuDepTo': gpuDepTo,
        'lavatoryDepRequired': lavatoryDepRequired,
        'lavatoryDepTime': lavatoryDepTime,
        'lavatoryDepTo': lavatoryDepTo,
        'asuDepRequired': asuDepRequired,
        'asuDepTime': asuDepTime,
        'asuDepTo': asuDepTo,
        'pisteDepHoldDoorClosed': pisteDepHoldDoorClosed,
        'pisteDepFodAfter': pisteDepFodAfter,
        'pisteDepRmk': pisteDepRemarks.isNotEmpty
            ? pisteDepRemarks.where((e) => e.trim().isNotEmpty).join(' ; ')
            : pisteDepRmk,
        'pisteDepRemarks': pisteDepRemarks,
        'pisteDepAgents': pisteDepAgents,
        'pisteArrAgentsOnGround': pisteArrAgentsOnGround,
        'pisteArrEqptPos': pisteArrEqptPos,
        'pisteArrFodBefore': pisteArrFodBefore,
        'pisteArrHoldDoorOpen': pisteArrHoldDoorOpen,
        'offloadBagsStart': offloadBagsStart,
        'offloadBagsEnd': offloadBagsEnd,
        'bagsArrCount': bagsArrCount,
        'lavatoryArrRequired': lavatoryArrRequired,
        'lavatoryArrFrom': lavatoryArrFrom,
        'lavatoryArrTo': lavatoryArrTo,
        'firstBagBelt': firstBagBelt,
        'lastBagBelt': lastBagBelt,
        'pisteArrHoldDoorClosed': pisteArrHoldDoorClosed,
        'gpuArrRequired': gpuArrRequired,
        'gpuArrTime': gpuArrTime,
        'gpuArrTo': gpuArrTo,
        'asuArrRequired': asuArrRequired,
        'asuArrTime': asuArrTime,
        'asuArrTo': asuArrTo,
        'pisteArrRmk': pisteArrRemarks.isNotEmpty
            ? pisteArrRemarks.where((e) => e.trim().isNotEmpty).join(' ; ')
            : pisteArrRmk,
        'pisteArrRemarks': pisteArrRemarks,
        'pisteArrAgents': pisteArrAgents,
        'delays': delays.map((e) => e.toJson()).toList(),
      };

  static bool _hasAnyStr(Map<String, dynamic> j, List<String> keys) =>
      keys.any((k) {
        final t = (j[k] ?? '').toString().trim().toUpperCase();
        return t.isNotEmpty && t != 'N/A';
      });

  static String _legacyRemarksToText(dynamic raw) {
    if (raw is! List) return '';
    return raw
        .map((e) {
          if (e is Map) {
            final t = (e['text'] ?? '').toString().trim();
            final svc = (e['service'] ?? '').toString().trim();
            if (t.isEmpty) return '';
            return svc.isEmpty ? t : '$svc: $t';
          }
          return e.toString().trim();
        })
        .where((e) => e.isNotEmpty)
        .join(' ; ');
  }

  factory FlightReportData.fromJson(Map<String, dynamic> j) {
    final modeStr = (j['opMode'] ?? 'turnaround').toString();
    final mode = FlightOpMode.values.firstWhere(
      (e) => e.name == modeStr,
      orElse: () => FlightOpMode.turnaround,
    );
    String s(String k, [String def = '']) => (j[k] ?? def).toString();

    final rmkDep = s('passageDepRmk').isNotEmpty
        ? s('passageDepRmk')
        : _legacyRemarksToText(j['remarksPassageDep']);
    final rmkArr = s('passageArrRmk').isNotEmpty
        ? s('passageArrRmk')
        : _legacyRemarksToText(j['remarksArr']);
    final rmkOpsDep = s('opsDepRmk').isNotEmpty
        ? s('opsDepRmk')
        : _legacyRemarksToText(j['opsDepRemarks']);
    final rmkOpsArr = s('opsArrRmk').isNotEmpty
        ? s('opsArrRmk')
        : _legacyRemarksToText(j['opsArrRemarks']);
    final rmkPisteDep = s('pisteDepRmk').isNotEmpty
        ? s('pisteDepRmk')
        : _legacyRemarksToText(j['pisteDepRemarks']);
    final rmkPisteArr = s('pisteArrRmk').isNotEmpty
        ? s('pisteArrRmk')
        : _legacyRemarksToText(j['pisteArrRemarks']);

    final paxArrVal =
        s('paxArr').isNotEmpty ? s('paxArr') : s('paxArrTotal');

    final lavArrFrom = s('lavatoryArrFrom');
    final lavArrTo = s('lavatoryArrTo');
    final lavArrReq = s('lavatoryArrRequired').isNotEmpty
        ? s('lavatoryArrRequired')
        : ((lavArrFrom.isNotEmpty && lavArrFrom != 'N/A') ||
                (lavArrTo.isNotEmpty && lavArrTo != 'N/A')
            ? 'YES'
            : 'NO');

    List<String> parseRmkList(String listKey, String legacyText) {
      final out = <String>[];
      if (j[listKey] is List) {
        for (final item in (j[listKey] as List)) {
          final t = item.toString();
          if (t.trim().toUpperCase() != 'N/A') out.add(t);
        }
      } else if (legacyText.trim().isNotEmpty &&
          legacyText.trim().toUpperCase() != 'N/A') {
        out.add(legacyText);
      }
      return out;
    }

    final parsedDepRmks = parseRmkList('passageDepRemarks', rmkDep);
    final parsedArrRmks = parseRmkList('passageArrRemarks', rmkArr);
    final parsedOpsDepRmks = parseRmkList('opsDepRemarks', rmkOpsDep);
    final parsedOpsArrRmks = parseRmkList('opsArrRemarks', rmkOpsArr);
    final parsedPisteDepRmks = parseRmkList('pisteDepRemarks', rmkPisteDep);
    final parsedPisteArrRmks = parseRmkList('pisteArrRemarks', rmkPisteArr);

    final arrFuelReqRaw = s('opsArrFuelRequired');
    final hasLegacyArrFuel =
        (s('opsArrFuelRequest').trim().isNotEmpty &&
                s('opsArrFuelRequest').trim().toUpperCase() != 'N/A') ||
            (s('opsArrSnpcSent').trim().isNotEmpty &&
                s('opsArrSnpcSent').trim().toUpperCase() != 'N/A');
    final arrFuelReq = arrFuelReqRaw.isNotEmpty
        ? arrFuelReqRaw
        : (hasLegacyArrFuel ? 'YES' : 'NO');

    return FlightReportData(
      opMode: mode,
      ville: s('ville', 'PNR'),
      isLocked: j['isLocked'] == true,
      lockedBy: j['lockedBy']?.toString(),
      isArchived: j['isArchived'] == true,
      archivedBy: j['archivedBy']?.toString(),
      submittedByPassage: j['submittedByPassage'] == true ||
          _hasAnyStr(j, ['paxReserved', 'paxDep', 'chkOpen', 'arrAgentsSetup', 'paxDeboardFirst']),
      submittedByOps: j['submittedByOps'] == true ||
          _hasAnyStr(j, ['cargoWeight', 'mailWeight', 'opsDepFuelRequest', 'opsArrAgentOnGround', 'opsArrOnBlock']),
      submittedByPiste: j['submittedByPiste'] == true ||
          _hasAnyStr(j, ['pisteDepEqptPos', 'pisteDepAgentsOnGround', 'pisteArrAgentsOnGround', 'pisteArrEqptPos']),
      flightNumber: s('flightNumber'),
      aircraftType: s('aircraftType'),
      registration: s('registration'),
      flightDate: normalizeFlightDate(s('flightDate')),
      routing: s('routing'),
      parkingStand: s('parkingStand'),
      std: s('std'),
      atdOffBlock: s('atdOffBlock'),
      takeoff: s('takeoff'),
      sta: s('sta'),
      ataOnBlock: s('ataOnBlock'),
      paxReserved: s('paxReserved'),
      paxDep: s('paxDep'),
      bagsDepCount: s('bagsDepCount'),
      bagsDepWeight: s('bagsDepWeight'),
      noShow: s('noShow'),
      ssrCount: s('ssrCount', 'NIL'),
      ssrCode: s('ssrCode', 'NIL'),
      weapCount: s('weapCount', 'NIL'),
      weapCode: s('weapCode', 'NIL'),
      vipCount: s('vipCount', 'NIL'),
      vipCode: s('vipCode', 'NIL'),
      cargoWeight: s('cargoWeight'),
      mailWeight: s('mailWeight'),
      comatWeight: s('comatWeight'),
      zfw: s('zfw'),
      tow: s('tow'),
      notocRequired: s('notocRequired', 'NIL'),
      apisCrew: s('apisCrew', 'YES'),
      gendecSigned: s('gendecSigned', 'YES'),
      intlAudits: (j['intlAudits'] as List? ?? [])
          .map((e) => AuditLine.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      chkAgentsSetup: s('chkAgentsSetup'),
      chkOpen: s('chkOpen'),
      chkOpenObs: s('chkOpenObs'),
      chkClose: s('chkClose'),
      chkCloseObs: s('chkCloseObs'),
      jetbridgeSetup: s('jetbridgeSetup'),
      flightClosureSent: s('flightClosureSent'),
      topBoardingCabinReady: s('topBoardingCabinReady'),
      paxCobusFirst: s('paxCobusFirst'),
      paxCobusLast: s('paxCobusLast'),
      paxAcFirst: s('paxAcFirst'),
      paxAcLast: s('paxAcLast'),
      pilHanded: s('pilHanded', 'YES'),
      pilHandedObs: s('pilHandedObs'),
      depBagsHoldPcs: s('depBagsHoldPcs'),
      depBagsHoldKg: s('depBagsHoldKg'),
      boardingDoorClosed: s('boardingDoorClosed'),
      passageDepRmk: rmkDep,
      passageDepRemarks: parsedDepRmks,
      passageDepAgents: s('passageDepAgents'),
      arrAgentsSetup: s('arrAgentsSetup'),
      paxDeboardFirst: s('paxDeboardFirst'),
      cabinBagFirst: s('cabinBagFirst'),
      cabinBagLast: s('cabinBagLast'),
      paxDeboardLast: s('paxDeboardLast'),
      passageArrRmk: rmkArr,
      passageArrRemarks: parsedArrRmks,
      passageArrAgents: s('passageArrAgents'),
      opsDepAgentOnGround: s('opsDepAgentOnGround'),
      opsDepSetupTime: s('opsDepSetupTime'),
      opsDepCrewArrAirport: s('opsDepCrewArrAirport'),
      opsDepFirstContactCrew: s('opsDepFirstContactCrew'),
      opsDepFuelRequired: s('opsDepFuelRequired', 'NO'),
      opsDepFuelRequest: s('opsDepFuelRequest'),
      opsDepSnpcSent: s('opsDepSnpcSent'),
      opsDepSnpcArrivalTime: s('opsDepSnpcArrivalTime'),
      opsFlightClosureReceived: s('opsFlightClosureReceived'),
      opsFlightClosureToCrew: s('opsFlightClosureToCrew'),
      opsWeatherToCrew: s('opsWeatherToCrew'),
      opsTopBoardingCrew: s('opsTopBoardingCrew'),
      opsBoardingToGateReader: s('opsBoardingToGateReader'),
      loadsheetOnboard: s('loadsheetOnboard'),
      opsCabinDoorClosedDep: s('opsCabinDoorClosedDep'),
      opsDepOffBlock: s('opsDepOffBlock'),
      opsDepTakeoff: s('opsDepTakeoff'),
      opsDepRmk: rmkOpsDep,
      opsDepRemarks: parsedOpsDepRmks,
      opsDepAgents: s('opsDepAgents'),
      opsArrAgentOnGround: s('opsArrAgentOnGround'),
      opsArrSetupTime: s('opsArrSetupTime'),
      opsArrOnBlock: s('opsArrOnBlock'),
      opsArrFirstContactCrew: s('opsArrFirstContactCrew'),
      paxArr: paxArrVal,
      opsArrFuelRequired: arrFuelReq,
      opsArrFuelRequest: s('opsArrFuelRequest'),
      opsArrSnpcSent: s('opsArrSnpcSent'),
      snpcArrivalTime: s('snpcArrivalTime'),
      cabinDoorClosedArr: s('cabinDoorClosedArr'),
      opsArrRmk: rmkOpsArr,
      opsArrRemarks: parsedOpsArrRmks,
      pisteDepEqptPos: s('pisteDepEqptPos'),
      pisteDepAgentsOnGround: s('pisteDepAgentsOnGround'),
      pisteDepHoldDoorOpen: s('pisteDepHoldDoorOpen'),
      baggageLoadingStart: s('baggageLoadingStart'),
      baggageLoadingEnd: s('baggageLoadingEnd'),
      pisteDepBagHoldCount: s('pisteDepBagHoldCount'),
      pisteDepBagCabinCount: s('pisteDepBagCabinCount'),
      bagSearchRequired: s('bagSearchRequired', 'NO'),
      bagSearchTime: s('bagSearchTime'),
      gpuRequired: s('gpuRequired', 'NO'),
      gpuConnected: s('gpuConnected'),
      gpuDepTo: s('gpuDepTo'),
      lavatoryDepRequired: s('lavatoryDepRequired', 'NO'),
      lavatoryDepTime: s('lavatoryDepTime'),
      lavatoryDepTo: s('lavatoryDepTo'),
      asuDepRequired: s('asuDepRequired', 'NO'),
      asuDepTime: s('asuDepTime'),
      asuDepTo: s('asuDepTo'),
      pisteDepHoldDoorClosed: s('pisteDepHoldDoorClosed'),
      pisteDepFodAfter: s('pisteDepFodAfter'),
      pisteDepRmk: rmkPisteDep,
      pisteDepRemarks: parsedPisteDepRmks,
      pisteDepAgents: s('pisteDepAgents'),
      pisteArrAgentsOnGround: s('pisteArrAgentsOnGround'),
      pisteArrEqptPos: s('pisteArrEqptPos'),
      pisteArrFodBefore: s('pisteArrFodBefore'),
      pisteArrHoldDoorOpen: s('pisteArrHoldDoorOpen'),
      offloadBagsStart: s('offloadBagsStart'),
      offloadBagsEnd: s('offloadBagsEnd'),
      bagsArrCount: s('bagsArrCount'),
      lavatoryArrRequired: lavArrReq,
      lavatoryArrFrom: lavArrFrom,
      lavatoryArrTo: lavArrTo,
      firstBagBelt: s('firstBagBelt'),
      lastBagBelt: s('lastBagBelt'),
      pisteArrHoldDoorClosed: s('pisteArrHoldDoorClosed'),
      gpuArrRequired: s('gpuArrRequired', 'NO'),
      gpuArrTime: s('gpuArrTime'),
      gpuArrTo: s('gpuArrTo'),
      asuArrRequired: s('asuArrRequired', 'NO'),
      asuArrTime: s('asuArrTime'),
      asuArrTo: s('asuArrTo'),
      pisteArrRmk: rmkPisteArr,
      pisteArrRemarks: parsedPisteArrRmks,
      pisteArrAgents: s('pisteArrAgents'),
      delays: (j['delays'] as List? ?? [])
          .map((e) => DelayLine.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}
