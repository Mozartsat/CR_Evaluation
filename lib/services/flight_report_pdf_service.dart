import 'dart:math' as math;
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/flight_report_model.dart';

class _PdfItem {
  final String label;
  final String value;
  final bool highlight;
  final bool incidentHighlight;
  const _PdfItem(
    this.label,
    this.value, {
    this.highlight = false,
    this.incidentHighlight = false,
  });
}

class _PdfSectionSpec {
  final String title;
  final PdfColor color;
  final List<_PdfItem> items;
  final String? footerLabel;
  final String? footerValue;
  final bool footerHighlight;
  final bool twoSubCols;

  const _PdfSectionSpec({
    required this.title,
    required this.color,
    required this.items,
    this.footerLabel,
    this.footerValue,
    this.footerHighlight = false,
    this.twoSubCols = false,
  });

  int get verticalRowCount {
    final itemRows = twoSubCols ? (items.length / 2).ceil() : items.length;
    final hasFooter =
        footerLabel != null && footerValue != null && footerValue!.trim().isNotEmpty;
    return itemRows + (hasFooter ? 2 : 0);
  }
}

class _PdfDensity {
  final double labelSize;
  final double valueSize;
  final double headerSize;
  final double rowVPad;
  final double boxPadH;
  final double boxPadV;
  final double boxMarginBottom;
  final double bannerTitle;
  final double bannerSub;
  final double pageMargin;

  const _PdfDensity({
    required this.labelSize,
    required this.valueSize,
    required this.headerSize,
    required this.rowVPad,
    required this.boxPadH,
    required this.boxPadV,
    required this.boxMarginBottom,
    required this.bannerTitle,
    required this.bannerSub,
    required this.pageMargin,
  });
}

class FlightReportPdfService {
  static bool _isNaOrEmpty(String? raw) {
    if (raw == null) return true;
    final t = raw.trim().toUpperCase();
    return t.isEmpty || t == 'N/A';
  }

  static Future<Uint8List> buildPdf(FlightReportData d) async {
    final doc = pw.Document();
    final modeLabel = switch (d.opMode) {
      FlightOpMode.turnaround => 'TURNAROUND (ARR + DEP)',
      FlightOpMode.departureOnly => 'DEPARTURE ONLY',
      FlightOpMode.arrivalOnly => 'ARRIVAL ONLY',
    };

    String? valIfActive(String v, bool active) {
      if (!active) return null;
      final t = v.trim();
      if (t.isEmpty || t.toUpperCase() == 'N/A') return null;
      return t;
    }

    String? dep(String v) => valIfActive(v, d.isDepartureActive);
    String? arr(String v) => valIfActive(v, d.isArrivalActive);

    String? pairVal(String v1, String v2, bool active) {
      if (!active) return null;
      final a = valIfActive(v1, true);
      final b = valIfActive(v2, true);
      if (a == null && b == null) return null;
      return '${a ?? "-"} -> ${b ?? "-"}';
    }

    String? slashPair(
      String v1,
      String v2,
      bool active, {
      String suffix1 = '',
      String suffix2 = '',
    }) {
      if (!active) return null;
      final a = valIfActive(v1, true);
      final b = valIfActive(v2, true);
      if (a == null && b == null) return null;
      return '${a ?? "-"}$suffix1 / ${b ?? "-"}$suffix2';
    }

    String? rng(String req, String from, String to, bool active) {
      if (!active) return null;
      final cleanReq = FlightReportData.normalizeOuiNon(req).trim().toUpperCase();
      if (cleanReq == 'N/A' || cleanReq.isEmpty) return null;
      if (cleanReq != 'OUI') return 'NON';
      final f = valIfActive(from, true);
      final t = valIfActive(to, true);
      if (f == null && t == null) return 'OUI';
      return 'OUI (${f ?? "-"} -> ${t ?? "-"})';
    }

    void addOpt(
      List<_PdfItem> list,
      String label,
      String? val, {
      bool highlight = false,
    }) {
      if (_isNaOrEmpty(val)) return;
      list.add(_PdfItem(label, val!.trim(), highlight: highlight));
    }

    bool isAmber(String v) {
      final n = v.trim().toUpperCase();
      return n.isNotEmpty && n != 'NIL' && n != '0' && n != 'ZERO' && n != 'N/A';
    }

    final navy = PdfColor.fromHex('#0F2942');
    final steelBlue = PdfColor.fromHex('#1E3A5F');
    final passageBlue = PdfColor.fromHex('#0C4A6E');
    final opsTeal = PdfColor.fromHex('#134E4A');
    final pisteIndigo = PdfColor.fromHex('#312E81');
    final dlSlate = PdfColor.fromHex('#1E293B');

    String? joinRemarks(List<String> list, String legacy, bool active) {
      if (!active) return null;
      final cleaned = list
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty && e.toUpperCase() != 'N/A')
          .toList();
      if (cleaned.isNotEmpty) return cleaned.join(' ; ');
      return valIfActive(legacy, true);
    }

    void addIncident(
      List<_PdfItem> list,
      String req,
      String desc,
      bool active,
    ) {
      if (!active) return;
      final r = FlightReportData.normalizeOuiNon(req).trim().toUpperCase();
      if (r == 'N/A' || r.isEmpty) return;
      if (r == 'OUI') {
        final dText = valIfActive(desc, true);
        list.add(
          _PdfItem(
            'INCIDENT',
            dText != null ? 'OUI — $dText' : 'OUI',
            incidentHighlight: true,
          ),
        );
      } else {
        list.add(const _PdfItem('Incidents', 'NON'));
      }
    }

    String? fmtVipMinibus(
      String req,
      String rot,
      String reason,
      bool active,
    ) {
      if (!active) return null;
      final r = FlightReportData.normalizeOuiNon(req).trim().toUpperCase();
      if (r == 'N/A' || r.isEmpty) return null;
      if (r != 'OUI') return 'NON';
      final rt = valIfActive(rot, true);
      final rs = valIfActive(reason, true);
      if (rt == null) return 'OUI';
      return 'OUI ($rt rot.${rs != null ? " - $rs" : ""})';
    }

    final taxi = d.taxiMinutes();
    final snpcWait = d.snpcWaitMinutes();
    final depSnpcWait = d.depSnpcWaitMinutes();
    final chkDur = d.checkInDurationMin();
    final arrGround = d.arrivalGroundTimeMinutes();
    final blockLate = d.isBlockDepartureLate;
    final blockDelayMin = d.blockDepartureDelayMinutes();
    final bagMismatch = d.hasDepartureBagsMismatch;

    final ssrText = [
      if (d.ssrCode != 'NIL' || d.ssrCount != 'NIL')
        'SSR:${d.ssrCount} ${d.ssrCode}',
      if (d.weapCode != 'NIL' || d.weapCount != 'NIL')
        'WEAP:${d.weapCount} ${d.weapCode}',
      if (d.vipCode != 'NIL' || d.vipCount != 'NIL')
        'VIP:${d.vipCount} ${d.vipCode}',
    ].join(' | ');
    final hasSpecialPax =
        isAmber(d.ssrCode) || isAmber(d.weapCode) || isAmber(d.vipCode);

    final statusTags = [
      if (d.isLocked) 'VERROUILLE (${d.lockedBy ?? "REP"})',
      if (d.isArchived) 'ARCHIVE (${d.archivedBy ?? "REP"})',
    ].join(' | ');

    // PART 1 - INFOS VOL & HORAIRES
    final p1Items = <_PdfItem>[];
    addOpt(p1Items, 'Vol', valIfActive(d.flightNumber, true));
    addOpt(p1Items, 'Date', valIfActive(d.flightDate, true));
    addOpt(p1Items, 'Type avion', valIfActive(d.aircraftType, true));
    addOpt(p1Items, 'Immat', valIfActive(d.registration, true));
    addOpt(p1Items, 'Routing', valIfActive(d.routing, true));
    addOpt(p1Items, 'Parking', valIfActive(d.parkingStand, true));
    if (d.isArrivalActive) {
      addOpt(p1Items, 'STA', arr(d.sta));
      addOpt(p1Items, 'ATA Bloc', arr(d.ataOnBlock));
    }
    if (d.isDepartureActive) {
      addOpt(p1Items, 'STD', dep(d.std));
      final p1Atd = dep(d.atdOffBlock);
      if (p1Atd != null) {
        addOpt(
          p1Items,
          'ATD Bloc',
          blockLate && blockDelayMin != null
              ? '$p1Atd (+$blockDelayMin mn)'
              : p1Atd,
          highlight: blockLate,
        );
      }
      final p1Tk = dep(d.takeoff);
      if (p1Tk != null) {
        addOpt(
          p1Items,
          'Decollage',
          '$p1Tk${taxi != null ? " ($taxi min Taxi)" : ""}',
        );
      }
    }
    final part1Spec = p1Items.isEmpty
        ? null
        : _PdfSectionSpec(
            title: '01. INFOS VOL & HORAIRES',
            color: navy,
            items: p1Items,
            twoSubCols: p1Items.length >= 4,
          );

    // PART 2 - PASSAGERS, FRET & DOCUMENTS
    final p2Items = <_PdfItem>[];
    if (d.isDepartureActive) {
      addOpt(p2Items, 'Pax Res / Dep', slashPair(d.paxReserved, d.paxDep, true));
      final bagDepStr = slashPair(
        d.bagsDepCount,
        d.bagsDepWeight,
        true,
        suffix1: ' pcs',
        suffix2: ' kg',
      );
      if (bagDepStr != null) {
        addOpt(
          p2Items,
          'Bag Dep',
          bagMismatch ? '$bagDepStr [Divergent piste]' : bagDepStr,
          highlight: bagMismatch,
        );
      }
      addOpt(p2Items, 'No-Show', dep(d.noShow));
    }
    if (d.isDepartureActive || ssrText.isNotEmpty) {
      addOpt(
        p2Items,
        'SSR / WEAP / VIP',
        ssrText.isEmpty ? 'NIL' : ssrText,
        highlight: hasSpecialPax,
      );
    }
    final cVal = valIfActive(d.cargoWeight, true);
    final mVal = valIfActive(d.mailWeight, true);
    final coVal = valIfActive(d.comatWeight, true);
    if (cVal != null || mVal != null || coVal != null) {
      addOpt(
        p2Items,
        'Fret / Poste / Comat (kg)',
        '${cVal ?? "-"} / ${mVal ?? "-"} / ${coVal ?? "-"}',
      );
    }
    if (d.isDepartureActive) {
      addOpt(p2Items, 'ZFW / TOW', slashPair(d.zfw, d.tow, true));
    }
    addOpt(p2Items, 'NOTOC', valIfActive(d.notocRequired, true),
        highlight: isAmber(d.notocRequired));
    addOpt(p2Items, 'APIS Crew', valIfActive(d.apisCrew, true));
    addOpt(p2Items, 'GENDEC Signe', valIfActive(d.gendecSigned, true));
    if (d.intlAudits.isNotEmpty) {
      addOpt(
        p2Items,
        'Audits',
        d.intlAudits
            .map((a) => a.item)
            .where((s) => !_isNaOrEmpty(s))
            .join(', '),
      );
    }
    final part2Spec = p2Items.isEmpty
        ? null
        : _PdfSectionSpec(
            title: '02- PASSAGERS, FRET & DOCUMENTS (DEPART)',
            color: steelBlue,
            items: p2Items,
            twoSubCols: p2Items.length >= 4,
          );

    // PART 4 - PASSAGE ARRIVEE
    _PdfSectionSpec? part4Spec;
    if (d.isArrivalActive) {
      final items = <_PdfItem>[];
      addOpt(items, 'Mise en place Agents', arr(d.arrAgentsSetup));
      addOpt(items, '1er Pax debarque', arr(d.paxDeboardFirst));
      addOpt(items, 'Livraison 1er / Dernier bag cabine',
          pairVal(d.cabinBagFirst, d.cabinBagLast, true));
      addOpt(items, 'Dernier Pax debarque', arr(d.paxDeboardLast));
      final cobArrVal = arr(d.cobusRotationsArr);
      if (cobArrVal != null) {
        final cobArrReason = !_isNaOrEmpty(d.cobusRotationsArrReason)
            ? ' (${d.cobusRotationsArrReason.trim()})'
            : '';
        addOpt(
          items,
          'Rotations Cobus (deb.)',
          '$cobArrVal$cobArrReason',
          highlight: d.isCobusRotationsArrExceeded,
        );
      }
      addOpt(
        items,
        'Utilisation minibus VIP / Nbre de rotations',
        fmtVipMinibus(
          d.vipMinibusArrRequired,
          d.vipMinibusArrRotations,
          d.vipMinibusArrReason,
          true,
        ),
        highlight: d.isVipMinibusArrExceeded,
      );
      addIncident(
        items,
        d.passageArrIncidentRequired,
        d.passageArrIncidentDesc,
        true,
      );
      addOpt(items, 'Agent(s)', arr(d.passageArrAgents));
      final rmkFooter = joinRemarks(d.passageArrRemarks, d.passageArrRmk, true);
      if (items.isNotEmpty || !_isNaOrEmpty(rmkFooter)) {
        part4Spec = _PdfSectionSpec(
          title: '04. PASSAGE ARRIVEE',
          color: passageBlue,
          items: items,
          footerLabel: 'Autre remarque arrivee',
          footerValue: rmkFooter,
          footerHighlight: !_isNaOrEmpty(rmkFooter) && isAmber(rmkFooter!),
        );
      }
    }

    // PART 3 - PASSAGE DEPART
    _PdfSectionSpec? part3Spec;
    if (d.isDepartureActive) {
      final items = <_PdfItem>[];
      addOpt(items, 'Mise en place comptoir', dep(d.chkAgentsSetup));
      final chkOpenVal = dep(d.chkOpen);
      if (chkOpenVal != null) {
        addOpt(
          items,
          'Ouverture comptoir',
          '$chkOpenVal (${d.checkInOpenStatus()})',
        );
      }
      if (!_isNaOrEmpty(d.chkOpenObs)) {
        addOpt(items, 'Obs. retard ouverture', d.chkOpenObs, highlight: true);
      }
      final chkCloseVal = dep(d.chkClose);
      if (chkCloseVal != null) {
        addOpt(
          items,
          'Fermeture comptoir',
          '$chkCloseVal${chkDur != null ? " ($chkDur mn)" : ""}',
          highlight: d.isCheckInCloseLate(),
        );
      }
      if (!_isNaOrEmpty(d.chkCloseObs)) {
        addOpt(items, 'Obs. fermeture tardive', d.chkCloseObs, highlight: true);
      }
      addOpt(items, 'Transmission arret de vol', dep(d.flightClosureSent));
      addOpt(items, 'Top embarquement / Cabin ready',
          dep(d.topBoardingCabinReady));
      addOpt(items, '1er / Dernier Pax Cobus',
          pairVal(d.paxCobusFirst, d.paxCobusLast, true));
      final cobDepVal = dep(d.cobusRotationsDep);
      if (cobDepVal != null) {
        final cobDepReason = !_isNaOrEmpty(d.cobusRotationsDepReason)
            ? ' (${d.cobusRotationsDepReason.trim()})'
            : '';
        addOpt(
          items,
          'Rotations Cobus (emb.)',
          '$cobDepVal$cobDepReason',
          highlight: d.isCobusRotationsDepExceeded,
        );
      }
      addOpt(
        items,
        'Utilisation minibus VIP / Nbre de rotations',
        fmtVipMinibus(
          d.vipMinibusDepRequired,
          d.vipMinibusDepRotations,
          d.vipMinibusDepReason,
          true,
        ),
        highlight: d.isVipMinibusDepExceeded,
      );
      addOpt(items, '1er / Dernier Pax Avion',
          pairVal(d.paxAcFirst, d.paxAcLast, true));
      final pilRaw = dep(d.pilHanded);
      if (pilRaw != null) {
        final pilVal = FlightReportData.normalizeOuiNon(pilRaw, pilRaw);
        addOpt(
          items,
          'Remise PIL equipage',
          pilVal == 'NON' && !_isNaOrEmpty(d.pilHandedObs)
              ? 'NON (${d.pilHandedObs.trim()})'
              : pilVal,
          highlight: pilVal == 'NON',
        );
      }
      addIncident(
        items,
        d.passageDepIncidentRequired,
        d.passageDepIncidentDesc,
        true,
      );
      addOpt(items, 'Agent(s)', dep(d.passageDepAgents));
      final rmkDep = joinRemarks(d.passageDepRemarks, d.passageDepRmk, true);
      if (items.isNotEmpty || !_isNaOrEmpty(rmkDep)) {
        part3Spec = _PdfSectionSpec(
          title: '03. PASSAGE DEPART',
          color: passageBlue,
          items: items,
          footerLabel: 'RMK Passage Dep',
          footerValue: rmkDep,
          footerHighlight: !_isNaOrEmpty(rmkDep) && isAmber(rmkDep!),
        );
      }
    }

    // PART 6 - OPERATIONS ARRIVEE
    _PdfSectionSpec? part6Spec;
    if (d.isArrivalActive) {
      final items = <_PdfItem>[];
      addOpt(items, 'Nom agent operations', arr(d.opsArrAgentOnGround));
      addOpt(items, 'Mise en place terrain', arr(d.opsArrSetupTime));
      addOpt(items, 'BLOCK Arrivee', arr(d.opsArrOnBlock));
      addOpt(items, '1er contact avec crew', arr(d.opsArrFirstContactCrew));
      if (d.opMode == FlightOpMode.turnaround) {
        addOpt(items, 'Remise dossier vol crew',
            arr(d.opsArrFlightFolderToCrew));
      }
      addOpt(items, 'Nbre pax arrivee', arr(d.paxArr));
      final arrFuelRaw = arr(d.opsArrFuelRequired);
      if (arrFuelRaw != null) {
        final arrFuelFlag = FlightReportData.normalizeOuiNon(arrFuelRaw, arrFuelRaw);
        if (arrFuelFlag == 'OUI') {
          addOpt(items, 'Demande fuel', 'OUI (${arr(d.opsArrFuelRequest) ?? "-"})');
          addOpt(items, 'Transmission message SNPC', arr(d.opsArrSnpcSent));
          final snpcVal = arr(d.snpcArrivalTime);
          if (snpcVal != null) {
            addOpt(
              items,
              'Heure arrivee SNPC',
              '$snpcVal${snpcWait != null ? " (Temps mis : $snpcWait mn)" : ""}',
            );
          }
        } else {
          addOpt(items, 'Demande fuel', 'NON');
        }
      }
      if (d.opMode == FlightOpMode.arrivalOnly) {
        final cdcArrVal = arr(d.cabinDoorClosedArr);
        if (cdcArrVal != null) {
          addOpt(
            items,
            'Fermeture porte cabine',
            '$cdcArrVal${arrGround != null ? " ($arrGround mn)" : ""}',
          );
        }
      }
      addIncident(
        items,
        d.opsArrIncidentRequired,
        d.opsArrIncidentDesc,
        true,
      );
      final rmkOpsArr = joinRemarks(d.opsArrRemarks, d.opsArrRmk, true);
      if (items.isNotEmpty || !_isNaOrEmpty(rmkOpsArr)) {
        part6Spec = _PdfSectionSpec(
          title: '06. OPERATIONS ARRIVEE',
          color: opsTeal,
          items: items,
          footerLabel: 'RMK Operations Arr',
          footerValue: rmkOpsArr,
          footerHighlight: !_isNaOrEmpty(rmkOpsArr) && isAmber(rmkOpsArr!),
        );
      }
    }

    // PART 5 - OPERATIONS DEPART
    _PdfSectionSpec? part5Spec;
    if (d.isDepartureActive) {
      final items = <_PdfItem>[];
      if (d.opMode == FlightOpMode.departureOnly) {
        addOpt(items, 'Nom agent operations', dep(d.opsDepAgentOnGround));
        addOpt(items, 'Mise en place terrain', dep(d.opsDepSetupTime));
        addOpt(items, 'Arrivee crew', dep(d.opsDepCrewArrAirport));
        addOpt(items, '1er contact avec crew', dep(d.opsDepFirstContactCrew));
        addOpt(items, 'Remise dossier vol crew',
            dep(d.opsDepFlightFolderToCrew));
        final fuelReqRaw = dep(d.opsDepFuelRequired);
        if (fuelReqRaw != null) {
          final fuelReqFlag = FlightReportData.normalizeOuiNon(fuelReqRaw, fuelReqRaw);
          if (fuelReqFlag == 'OUI') {
            addOpt(items, 'Demande fuel crew',
                'OUI (${dep(d.opsDepFuelRequest) ?? "-"})');
            addOpt(items, 'Transmission message SNPC', dep(d.opsDepSnpcSent));
            final depSnpcVal = dep(d.opsDepSnpcArrivalTime);
            if (depSnpcVal != null) {
              addOpt(
                items,
                'Heure arrivee SNPC',
                '$depSnpcVal${depSnpcWait != null ? " (Temps mis : $depSnpcWait mn)" : ""}',
              );
            }
          } else {
            addOpt(items, 'Demande fuel crew', 'NON');
          }
        }
      }
      addOpt(items, 'Reception arret de vol', dep(d.opsFlightClosureReceived));
      addOpt(items, 'Remise arret de vol crew', dep(d.opsFlightClosureToCrew));
      addOpt(items, 'Remise dossier meteo crew', dep(d.opsWeatherToCrew));
      addOpt(items, 'Top embarquement par crew', dep(d.opsTopBoardingCrew));
      addOpt(items, 'Transmission top lecteur', dep(d.opsBoardingToGateReader));
      addOpt(items, 'Loadsheet a bord', dep(d.loadsheetOnboard));
      addOpt(items, 'Fermeture porte cabine', dep(d.opsCabinDoorClosedDep));
      final bDep = dep(d.opsDepOffBlock);
      if (bDep != null) {
        addOpt(
          items,
          'Block Depart',
          blockLate && blockDelayMin != null
              ? '$bDep (+$blockDelayMin mn)'
              : bDep,
          highlight: blockLate,
        );
      }
      final tkVal = dep(d.opsDepTakeoff);
      if (tkVal != null) {
        addOpt(
          items,
          'Decollage',
          '$tkVal${taxi != null ? " ($taxi min Taxi)" : ""}',
        );
      }
      addIncident(
        items,
        d.opsDepIncidentRequired,
        d.opsDepIncidentDesc,
        true,
      );
      addOpt(items, 'Agent(s)', dep(d.opsDepAgents));
      final rmkOpsDep = joinRemarks(d.opsDepRemarks, d.opsDepRmk, true);
      if (items.isNotEmpty || !_isNaOrEmpty(rmkOpsDep)) {
        part5Spec = _PdfSectionSpec(
          title: '05. OPERATIONS DEPART',
          color: opsTeal,
          items: items,
          footerLabel: 'RMK Operations Dep',
          footerValue: rmkOpsDep,
          footerHighlight: !_isNaOrEmpty(rmkOpsDep) && isAmber(rmkOpsDep!),
        );
      }
    }

    // PART 8 - PISTE ARRIVEE
    _PdfSectionSpec? part8Spec;
    if (d.isArrivalActive) {
      final items = <_PdfItem>[];
      addOpt(items, 'Positionnement agent piste terrain',
          arr(d.pisteArrAgentsOnGround));
      addOpt(items, 'Positionnement materiel apparaux', arr(d.pisteArrEqptPos));
      addOpt(items, "Fouille FOD avant l'arrivee", arr(d.pisteArrFodBefore));
      addOpt(items, 'Ouverture porte soute', arr(d.pisteArrHoldDoorOpen));
      addOpt(items, 'Dechargement 1er->Dernier bag soute',
          pairVal(d.offloadBagsStart, d.offloadBagsEnd, true));
      addOpt(items, 'Nbre Bagages ARR', arr(d.bagsArrCount));
      addOpt(
        items,
        'Vidange toilette',
        rng(d.lavatoryArrRequired, d.lavatoryArrFrom, d.lavatoryArrTo, true),
      );
      addOpt(items, 'Livraison 1er->Dernier bagage',
          pairVal(d.firstBagBelt, d.lastBagBelt, true));
      if (d.opMode == FlightOpMode.arrivalOnly) {
        addOpt(items, 'Fermeture porte soute', arr(d.pisteArrHoldDoorClosed));
      }
      addOpt(items, 'Utilisation GPU',
          rng(d.gpuArrRequired, d.gpuArrTime, d.gpuArrTo, true));
      addOpt(items, 'Utilisation ASU',
          rng(d.asuArrRequired, d.asuArrTime, d.asuArrTo, true));
      addIncident(
        items,
        d.pisteArrIncidentRequired,
        d.pisteArrIncidentDesc,
        true,
      );
      addOpt(items, 'Agents', arr(d.pisteArrAgents));
      final rmkPisteArr = joinRemarks(d.pisteArrRemarks, d.pisteArrRmk, true);
      if (items.isNotEmpty || !_isNaOrEmpty(rmkPisteArr)) {
        part8Spec = _PdfSectionSpec(
          title: '08. PISTE ARRIVEE',
          color: pisteIndigo,
          items: items,
          footerLabel: 'RMK Piste Arr',
          footerValue: rmkPisteArr,
          footerHighlight: !_isNaOrEmpty(rmkPisteArr) && isAmber(rmkPisteArr!),
        );
      }
    }

    // PART 7 - PISTE DEPART
    _PdfSectionSpec? part7Spec;
    if (d.isDepartureActive) {
      final items = <_PdfItem>[];
      if (d.opMode == FlightOpMode.departureOnly) {
        addOpt(items, 'Positionnement materiel apparaux', dep(d.pisteDepEqptPos));
        addOpt(items, 'Positionnement agent piste terrain',
            dep(d.pisteDepAgentsOnGround));
        addOpt(items, 'Ouverture porte de soute', dep(d.pisteDepHoldDoorOpen));
      }
      addOpt(items, 'Chargement 1er->Dernier bag',
          pairVal(d.baggageLoadingStart, d.baggageLoadingEnd, true));
      final pisteBagsStr =
          slashPair(d.pisteDepBagHoldCount, d.pisteDepBagCabinCount, true);
      if (pisteBagsStr != null) {
        addOpt(
          items,
          'Bag Dep Soute / Cabine',
          bagMismatch ? '$pisteBagsStr [Divergent passage]' : pisteBagsStr,
          highlight: bagMismatch,
        );
      }
      addOpt(
        items,
        'Recherche bagage(s)',
        rng(d.bagSearchRequired, d.bagSearchTime, d.bagSearchTo, true),
        highlight:
            FlightReportData.normalizeOuiNon(dep(d.bagSearchRequired) ?? '') ==
                'OUI',
      );
      addOpt(items, 'Utilisation GPU',
          rng(d.gpuRequired, d.gpuConnected, d.gpuDepTo, true));
      addOpt(
        items,
        'Vidange toilette',
        rng(d.lavatoryDepRequired, d.lavatoryDepTime, d.lavatoryDepTo, true),
      );
      addOpt(items, 'Utilisation ASU',
          rng(d.asuDepRequired, d.asuDepTime, d.asuDepTo, true));
      addOpt(items, 'Fermeture porte soute', dep(d.pisteDepHoldDoorClosed));
      addOpt(items, 'Fouille FOD apres depart', dep(d.pisteDepFodAfter));
      addIncident(
        items,
        d.pisteDepIncidentRequired,
        d.pisteDepIncidentDesc,
        true,
      );
      addOpt(items, 'Agents', dep(d.pisteDepAgents));
      final rmkPisteDep = joinRemarks(d.pisteDepRemarks, d.pisteDepRmk, true);
      if (items.isNotEmpty || !_isNaOrEmpty(rmkPisteDep)) {
        part7Spec = _PdfSectionSpec(
          title: '07. PISTE DEPART',
          color: pisteIndigo,
          items: items,
          footerLabel: 'RMK Piste Dep',
          footerValue: rmkPisteDep,
          footerHighlight: !_isNaOrEmpty(rmkPisteDep) && isAmber(rmkPisteDep!),
        );
      }
    }

    // PART 9 - RETARDS (DL) UNIQUEMENT SI DEPART ACTIF
    final validDelays = d.delays
        .where((dl) =>
            dl.code.trim().isNotEmpty ||
            dl.reason.trim().isNotEmpty)
        .toList();
    final part9Spec = d.isDepartureActive
        ? _PdfSectionSpec(
            title: '09. RETARDS (DL)',
            color: dlSlate,
            items: validDelays.isEmpty
                ? [const _PdfItem('Retards (DL)', 'NIL')]
                : [
                    for (var i = 0; i < validDelays.length; i++)
                      _PdfItem(
                        'DL ${validDelays[i].code.trim().isEmpty ? "-" : validDelays[i].code} (${validDelays[i].minutes})',
                        validDelays[i].reason,
                        highlight: true,
                      ),
                  ],
            twoSubCols: validDelays.length >= 4,
          )
        : null;

    // Estimer hauteur totale pour adapter la police et les espacements à toute la feuille A4
    final leftStack = <_PdfSectionSpec>[
      if (part4Spec != null) part4Spec,
      if (part6Spec != null) part6Spec,
      if (part8Spec != null) part8Spec,
    ];
    final rightStack = <_PdfSectionSpec>[
      if (part3Spec != null) part3Spec,
      if (part5Spec != null) part5Spec,
      if (part7Spec != null) part7Spec,
    ];

    final hasLeft = leftStack.isNotEmpty;
    final hasRight = rightStack.isNotEmpty;

    int serviceRows = 0;
    int cardHeaders = (part1Spec != null ? 1 : 0) +
        (part2Spec != null ? 1 : 0) +
        (part9Spec != null ? 1 : 0);

    if (hasLeft && hasRight) {
      final lRows = leftStack.fold<int>(0, (s, c) => s + c.verticalRowCount);
      final rRows = rightStack.fold<int>(0, (s, c) => s + c.verticalRowCount);
      serviceRows = math.max(lRows, rRows);
      cardHeaders += math.max(leftStack.length, rightStack.length);
    } else {
      final singleStack = hasLeft ? leftStack : rightStack;
      // En mode Arrival Only ou Departure Only : 2 colonnes équilibrées
      if (singleStack.length == 3) {
        final c1Rows = singleStack[0].verticalRowCount + singleStack[1].verticalRowCount;
        final c2Rows = singleStack[2].verticalRowCount;
        serviceRows = math.max(c1Rows, c2Rows);
        cardHeaders += 2;
      } else {
        serviceRows = singleStack.fold<int>(0, (s, c) => s + c.verticalRowCount);
        cardHeaders += singleStack.length;
      }
    }

    final topRows = (part1Spec?.verticalRowCount ?? 0) +
        (part2Spec?.verticalRowCount ?? 0) +
        (part9Spec?.verticalRowCount ?? 0);
    final totalUnits = topRows + serviceRows + (cardHeaders * 2);

    final density = _pickDensity(totalUnits);

    pw.Widget buildVerticalLine(_PdfItem it) => pw.Container(
          padding: pw.EdgeInsets.symmetric(
            vertical: it.incidentHighlight ? density.rowVPad + 0.8 : density.rowVPad,
            horizontal: it.incidentHighlight ? 4 : 0,
          ),
          decoration: it.incidentHighlight
              ? pw.BoxDecoration(
                  color: PdfColor.fromHex('#FCE7F3'),
                  border: pw.Border.all(
                    color: PdfColor.fromHex('#DB2777'),
                    width: 0.65,
                  ),
                )
              : pw.BoxDecoration(
                  border: pw.Border(
                    bottom: pw.BorderSide(
                      color: PdfColor.fromHex('#E2E8F0'),
                      width: 0.35,
                    ),
                  ),
                ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                it.incidentHighlight ? '! ' : '• ',
                style: pw.TextStyle(
                  fontSize: density.labelSize,
                  fontWeight: pw.FontWeight.bold,
                  color: it.incidentHighlight
                      ? PdfColor.fromHex('#BE185D')
                      : PdfColor.fromHex('#64748B'),
                ),
              ),
              pw.Expanded(
                child: pw.RichText(
                  text: pw.TextSpan(
                    children: [
                      pw.TextSpan(
                        text: '${it.label} : ',
                        style: pw.TextStyle(
                          fontSize: density.labelSize,
                          fontWeight: it.incidentHighlight
                              ? pw.FontWeight.bold
                              : pw.FontWeight.normal,
                          color: it.incidentHighlight
                              ? PdfColor.fromHex('#9D174D')
                              : PdfColor.fromHex('#334155'),
                        ),
                      ),
                      pw.TextSpan(
                        text: it.value,
                        style: pw.TextStyle(
                          fontSize: density.valueSize,
                          fontWeight: pw.FontWeight.bold,
                          color: it.incidentHighlight
                              ? PdfColor.fromHex('#831843')
                              : (it.highlight
                                  ? PdfColor.fromHex('#B45309')
                                  : PdfColor.fromHex('#0F172A')),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );

    pw.Widget buildSectionCard(_PdfSectionSpec spec) {
      final hasFooter =
          spec.footerLabel != null && !_isNaOrEmpty(spec.footerValue);

      pw.Widget body;
      if (spec.twoSubCols && spec.items.length >= 2) {
        final mid = (spec.items.length / 2).ceil();
        final colA = spec.items.sublist(0, mid);
        final colB = spec.items.sublist(mid);
        body = pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: colA.map(buildVerticalLine).toList(),
              ),
            ),
            pw.SizedBox(width: 10),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: colB.map(buildVerticalLine).toList(),
              ),
            ),
          ],
        );
      } else {
        body = pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: spec.items.map(buildVerticalLine).toList(),
        );
      }

      return pw.Container(
        margin: pw.EdgeInsets.only(bottom: density.boxMarginBottom),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: spec.color, width: 0.75),
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(2.5)),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Container(
              color: spec.color,
              padding: pw.EdgeInsets.symmetric(
                horizontal: density.boxPadH,
                vertical: density.boxPadV * 0.7,
              ),
              child: pw.Text(
                spec.title,
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: density.headerSize,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.Padding(
              padding: pw.EdgeInsets.symmetric(
                horizontal: density.boxPadH,
                vertical: density.boxPadV,
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  if (spec.items.isNotEmpty) body,
                  if (hasFooter) ...[
                    if (spec.items.isNotEmpty)
                      pw.SizedBox(height: density.rowVPad + 1.5),
                    pw.Container(
                      padding: pw.EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: density.rowVPad + 0.5,
                      ),
                      decoration: pw.BoxDecoration(
                        color: spec.footerHighlight
                            ? PdfColor.fromHex('#FEF3C7')
                            : PdfColor.fromHex('#F8FAFC'),
                        border: pw.Border.all(
                          color: spec.footerHighlight
                              ? PdfColor.fromHex('#F59E0B')
                              : PdfColor.fromHex('#CBD5E1'),
                          width: 0.5,
                        ),
                      ),
                      child: pw.RichText(
                        text: pw.TextSpan(
                          children: [
                            pw.TextSpan(
                              text: '${spec.footerLabel} : ',
                              style: pw.TextStyle(
                                fontSize: density.labelSize,
                                fontWeight: pw.FontWeight.bold,
                                color: spec.footerHighlight
                                    ? PdfColor.fromHex('#B45309')
                                    : PdfColor.fromHex('#334155'),
                              ),
                            ),
                            pw.TextSpan(
                              text: spec.footerValue!.trim(),
                              style: pw.TextStyle(
                                fontSize: density.valueSize,
                                color: PdfColor.fromHex('#0F172A'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    pw.Widget buildServiceArea() {
      if (hasLeft && hasRight) {
        return pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: leftStack.map(buildSectionCard).toList(),
              ),
            ),
            pw.SizedBox(width: 7),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: rightStack.map(buildSectionCard).toList(),
              ),
            ),
          ],
        );
      }

      final activeStack = hasLeft ? leftStack : rightStack;
      if (activeStack.isEmpty) return pw.SizedBox();
      if (activeStack.length >= 2) {
        final leftPart = activeStack.sublist(0, activeStack.length - 1);
        final rightPart = [activeStack.last];
        return pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: leftPart.map(buildSectionCard).toList(),
              ),
            ),
            pw.SizedBox(width: 7),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: rightPart.map(buildSectionCard).toList(),
              ),
            ),
          ],
        );
      }
      return buildSectionCard(activeStack.first);
    }

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.all(density.pageMargin),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Container(
              color: navy,
              padding: pw.EdgeInsets.symmetric(
                horizontal: 10,
                vertical: density.boxPadV + 1.5,
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'FLIGHT REPORT — ${d.ville}${statusTags.isNotEmpty ? "  [$statusTags]" : ""}',
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: density.bannerTitle,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        [
                          'Vol : ${d.flightNumber.isEmpty ? "-" : d.flightNumber}',
                          if (!_isNaOrEmpty(d.aircraftType) ||
                              !_isNaOrEmpty(d.registration))
                            'Avion : ${d.aircraftType.isEmpty ? "-" : d.aircraftType}${d.registration.isEmpty ? "" : " (${d.registration})"}',
                          if (!_isNaOrEmpty(d.routing)) 'Routing : ${d.routing}',
                        ].join('  |  '),
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: density.bannerSub,
                        ),
                      ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        modeLabel,
                        style: pw.TextStyle(
                          color: PdfColor.fromHex('#FBBF24'),
                          fontSize: density.bannerSub + 0.5,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        [
                          'Date : ${d.flightDate}',
                          if (!_isNaOrEmpty(d.parkingStand))
                            'Parking : ${d.parkingStand}',
                        ].join('  |  '),
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: density.bannerSub,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: density.boxMarginBottom),
            if (part1Spec != null) buildSectionCard(part1Spec),
            if (part2Spec != null) buildSectionCard(part2Spec),
            buildServiceArea(),
            if (part9Spec != null) buildSectionCard(part9Spec),
            pw.Spacer(),
            pw.Container(
              padding: const pw.EdgeInsets.only(top: 4),
              decoration: pw.BoxDecoration(
                border: pw.Border(
                  top: pw.BorderSide(
                    color: PdfColor.fromHex('#CBD5E1'),
                    width: 0.5,
                  ),
                ),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'Escale ${d.ville} · Vol ${d.flightNumber.isEmpty ? "-" : d.flightNumber} · ${d.flightDate}',
                    style: pw.TextStyle(
                      fontSize: 7.2,
                      color: PdfColor.fromHex('#64748B'),
                    ),
                  ),
                  pw.Text(
                    modeLabel,
                    style: pw.TextStyle(
                      fontSize: 7.2,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColor.fromHex('#475569'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return doc.save();
  }

  static _PdfDensity _pickDensity(int totalUnits) {
    if (totalUnits <= 26) {
      return const _PdfDensity(
        labelSize: 9.0,
        valueSize: 9.2,
        headerSize: 9.5,
        rowVPad: 3.2,
        boxPadH: 7.0,
        boxPadV: 5.5,
        boxMarginBottom: 7.0,
        bannerTitle: 11.5,
        bannerSub: 8.6,
        pageMargin: 16.0,
      );
    }
    if (totalUnits <= 38) {
      return const _PdfDensity(
        labelSize: 8.3,
        valueSize: 8.5,
        headerSize: 8.8,
        rowVPad: 2.3,
        boxPadH: 6.5,
        boxPadV: 4.5,
        boxMarginBottom: 5.5,
        bannerTitle: 11.0,
        bannerSub: 8.2,
        pageMargin: 14.0,
      );
    }
    if (totalUnits <= 52) {
      return const _PdfDensity(
        labelSize: 7.6,
        valueSize: 7.8,
        headerSize: 8.0,
        rowVPad: 1.5,
        boxPadH: 6.0,
        boxPadV: 3.6,
        boxMarginBottom: 4.2,
        bannerTitle: 10.5,
        bannerSub: 7.8,
        pageMargin: 12.0,
      );
    }
    return const _PdfDensity(
      labelSize: 6.9,
      valueSize: 7.1,
      headerSize: 7.4,
      rowVPad: 1.0,
      boxPadH: 5.0,
      boxPadV: 2.8,
      boxMarginBottom: 3.2,
      bannerTitle: 10.0,
      bannerSub: 7.3,
      pageMargin: 10.5,
    );
  }
}
