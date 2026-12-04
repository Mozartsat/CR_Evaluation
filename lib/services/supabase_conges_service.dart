import 'package:supabase_flutter/supabase_flutter.dart';
//import '../models/conges_models.dart';

class SupabaseCongesService {

  final supabase = Supabase.instance.client;
  // Récupérer les demandes en appliquant les restrictions Rep / DEX
  Future<List<Map<String, dynamic>>> fetchDemandesPourUtilisateur({
    required String role,      // 'rep', 'dex', 'admin'
    required String? serviceRep,// ex: 'Passage' (si rôle == 'rep')
    required String ville,     // 'PNR', 'BZV', 'ALL'
    String? filtreServiceDex,  // 'Tous' ou un service spécifique
  }) async {
    var query = supabase.from('demandes_conges').select('*');

    // 1. Restriction Rep : uniquement les agents de son service
    if (role == 'rep' && serviceRep != null) {
      query = query.eq('service', serviceRep);
    }

    // 2. Restriction Ville (sauf pour Super Admin)
    if (ville != 'ALL' && role != 'admin') {
      query = query.eq('ville', ville);
    }

    // 3. Filtre par service pour le DEX / Admin
    if (role != 'rep' && filtreServiceDex != null && filtreServiceDex != 'Tous' && filtreServiceDex != 'ALL') {
      query = query.eq('service', filtreServiceDex);
    }

    final response = await query.order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }
}