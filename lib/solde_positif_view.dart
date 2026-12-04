// ============================================================================
// FICHIER : lib/solde_positif_view.dart
// ============================================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'conges_models.dart';
import 'conges_repository.dart';
import 'auth_manager.dart';

class SoldePositifView extends StatefulWidget {
  final String ville;
  final int annee;
  final String? serviceInitiale;
  final ValueChanged<String>? onPoserPourAgent;
  final VoidCallback? onImprimerCampagne;

  const SoldePositifView({
    super.key,
    required this.ville,
    required this.annee,
    this.serviceInitiale,
    this.onPoserPourAgent,
    this.onImprimerCampagne,
  });

  @override
  State<SoldePositifView> createState() => _SoldePositifViewState();
}

class _SoldePositifViewState extends State<SoldePositifView> {
  late final bool _isDEX;
  late String _selectedService;
  String _selectedUrgence = 'Tous les niveaux';
  String _recherche = '';

  List<AgentModel> _agents = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _isDEX = AuthManager.currentUserRole == 'dex';
    _selectedService = widget.serviceInitiale ??
        (_isDEX ? 'Tous les services' : (AuthManager.currentUserServices.firstOrNull ?? 'Passage'));
    _loadAgents();
  }

  Future<void> _loadAgents() async {
    setState(() => _loading = true);
    final list = await CongesRepository.instance.getAgentsAvecDemandes(widget.ville, widget.annee);
    if (mounted) {
      setState(() {
        _agents = list;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Colors.greenAccent));
    }

    final agentsPositifs = _agents.where((a) {
      final metrics = CongesRepository.calculerMetrics(a);
      if (metrics.soldeDisponible <= 0) return false;

      if (_selectedService != 'Tous les services' && a.service != _selectedService) return false;

      if (_selectedUrgence == 'Urgent (> 15 j)' && metrics.soldeDisponible <= 15) return false;
      if (_selectedUrgence == 'Modéré (8 - 15 j)' && (metrics.soldeDisponible < 8 || metrics.soldeDisponible > 15)) return false;
      if (_selectedUrgence == 'Faible (< 8 j)' && metrics.soldeDisponible >= 8) return false;

      if (_recherche.isNotEmpty) {
        final q = _recherche.toLowerCase();
        if (!"${a.nom} ${a.prenom}".toLowerCase().contains(q)) return false;
      }

      return true;
    }).toList();

    final totalJoursRestants = agentsPositifs.fold(0, (acc, a) => acc + CongesRepository.calculerMetrics(a).soldeDisponible);
    final nbUrgents = agentsPositifs.where((a) => CongesRepository.calculerMetrics(a).soldeDisponible > 15).length;

    return Scaffold(
      backgroundColor: const Color(0xFF0D0A1A),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF064E3B), Color(0xFF0F172A)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF10B981).withOpacity(0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.campaign, color: Color(0xFF34D399), size: 28),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                "Campagne d'Incitation aux Départs en Congé",
                                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              Text(
                                "Périmètre: ${_isDEX ? 'Direction DEX (Tous Services)' : 'Responsable Service $_selectedService'}",
                                style: const TextStyle(color: Colors.white70, fontSize: 12),
                              ),
                            ],
                          ),
                        ],
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.print, size: 18),
                        label: const Text("Imprimer Rapport A4", style: TextStyle(fontWeight: FontWeight.bold)),
                        onPressed: widget.onImprimerCampagne,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _buildStatBox("Agents à Relancer", "${agentsPositifs.length}", const Color(0xFF34D399)),
                      _buildStatBox("Total Jours Restants", "$totalJoursRestants j", const Color(0xFF34D399)),
                      _buildStatBox("Priorité Haute (> 15 j)", "$nbUrgents", Colors.redAccent),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                if (_isDEX) ...[
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _selectedService,
                      dropdownColor: const Color(0xFF16122D),
                      style: const TextStyle(color: Colors.white),
                      decoration: const InputDecoration(labelText: "Service", border: OutlineInputBorder()),
                      items: ['Tous les services', 'Passage', 'Exploitation']
                          .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                          .toList(),
                      onChanged: (val) => setState(() => _selectedService = val!),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _selectedUrgence,
                    dropdownColor: const Color(0xFF16122D),
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(labelText: "Urgence", border: OutlineInputBorder()),
                    items: ['Tous les niveaux', 'Urgent (> 15 j)', 'Modéré (8 - 15 j)', 'Faible (< 8 j)']
                        .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                        .toList(),
                    onChanged: (val) => setState(() => _selectedUrgence = val!),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            ...agentsPositifs.map((agent) {
              final m = CongesRepository.calculerMetrics(agent);
              final isUrgent = m.soldeDisponible > 15;

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF16122D),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isUrgent ? Colors.red.shade900.withOpacity(0.6) : Colors.white10,
                  ),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: isUrgent ? Colors.red.shade900 : const Color(0xFF064E3B),
                      child: Text(agent.nom.isNotEmpty ? agent.nom[0] : '?', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("${agent.nom} ${agent.prenom}", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                          Text("${agent.service} • ${agent.fonction}", style: const TextStyle(color: Colors.white60, fontSize: 11)),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text("${m.soldeDisponible} jours restants", style: const TextStyle(color: Color(0xFF34D399), fontWeight: FontWeight.bold, fontSize: 15)),
                        Text("${m.dejaConsommes} j consommés sur ${m.droitsAnnuels} j", style: const TextStyle(color: Colors.white38, fontSize: 10)),
                      ],
                    ),
                    const SizedBox(width: 16),
                    IconButton(
                      icon: const Icon(Icons.mail_outline, color: Color(0xFF34D399)),
                      tooltip: "Générer note de relance",
                      onPressed: () => _afficherNoteIncitation(agent, m),
                    ),
                    IconButton(
                      icon: const Icon(Icons.calendar_today, color: Colors.purpleAccent),
                      tooltip: "Poser pour cet agent",
                      onPressed: () => widget.onPoserPourAgent?.call(agent.id),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildStatBox(String label, String value, Color color) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF0F0A25),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(label, style: const TextStyle(color: Colors.white60, fontSize: 10)),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  void _afficherNoteIncitation(AgentModel agent, AgentMetrics m) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF16122D),
        title: Row(
          children: [
            const Icon(Icons.mark_email_read, color: Color(0xFF34D399)),
            const SizedBox(width: 10),
            Text("Note d'Incitation - ${agent.nom}", style: const TextStyle(color: Colors.white, fontSize: 15)),
          ],
        ),
        content: Text(
          "Madame / Monsieur ${agent.nom},\n\nVous disposez actuellement de ${m.soldeDisponible} jours de congés annuels non planifiés. Nous vous invitons à soumettre vos dates prévisionnelles.",
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            child: const Text("Copier le texte", style: TextStyle(color: Colors.white54)),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: "Rappel congé - ${agent.nom} : ${m.soldeDisponible} jours restants."));
              Navigator.pop(context);
            },
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981)),
            child: const Text("Envoyer Notification", style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text("Relance officielle transmise à ${agent.nom} ${agent.prenom} !")),
              );
            },
          ),
        ],
      ),
    );
  }
}