import 'dart:typed_data'; // 👉 Nécessaire pour Uint8List
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import '../../models/conges_models.dart';

class TitreCongePdfScreen extends StatelessWidget {
  final DemandeConge demande;

  const TitreCongePdfScreen({super.key, required this.demande});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Titre de Congé Officiel (PDF)'),
        backgroundColor: const Color(0xFF16122D),
      ),
      body: PdfPreview(
        build: (format) => _genererPdf(format, demande),
      ),
    );
  }

  // 👉 Notez bien Uint8List ici au lieu de List<u8> :
  Future<Uint8List> _genererPdf(PdfPageFormat format, DemandeConge d) async {
    final pdf = pw.Document();
    final df = DateFormat('dd/MM/yyyy');

    pdf.addPage(
      pw.Page(
        pageFormat: format,
        build: (pw.Context context) {
          return pw.Container(
            padding: const pw.EdgeInsets.all(24),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('CR EVALUATION', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
                        pw.Text('DIRECTION DE L\'EXPLOITATION (DEX)', style: const pw.TextStyle(fontSize: 10)),
                        pw.Text('Assistance au Sol - Agences PNR & BZV', style: const pw.TextStyle(fontSize: 9)),
                      ],
                    ),
                    pw.Text('RÉF: RH-CONGE-${DateTime.now().year}', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                  ],
                ),
                pw.Divider(thickness: 1.5),
                pw.SizedBox(height: 16),
                pw.Center(
                  child: pw.Text(
                    'TITRE DE CONGÉ & DÉPART EN MISSION',
                    style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
                  ),
                ),
                pw.SizedBox(height: 16),
                pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey400)),
                  child: pw.Column(
                    children: [
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text('Agent : ${d.agentNom} ${d.agentPrenom}', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                          pw.Text('Service : ${d.service} (${d.ville})'),
                        ],
                      ),
                      pw.SizedBox(height: 6),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text('Type : ${d.typeCongeLibelle} (Prise ${d.numeroPrise})'),
                          pw.Text('Statut : ${d.statut}'),
                        ],
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 16),
                pw.TableHelper.fromTextArray(
                  headers: ['Date de Départ', 'Date de Reprise', 'Jours Ouvrés', 'Solde Restant'],
                  data: [
                    [
                      df.format(d.dateDepart),
                      df.format(d.dateRetour),
                      '${d.joursNets} jours',
                      '${d.soldeApres} jours',
                    ]
                  ],
                ),
                pw.SizedBox(height: 30),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(children: [pw.Text('L\'Agent'), pw.SizedBox(height: 30), pw.Text('Signature')]),
                    pw.Column(children: [pw.Text('Le Responsable'), pw.SizedBox(height: 30), pw.Text('Visé')]),
                    pw.Column(children: [pw.Text('Le DEX'), pw.SizedBox(height: 30), pw.Text('[ Approuvé ]')]),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );

    return pdf.save();
  }
}