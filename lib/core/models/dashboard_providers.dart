// lib/core/models/dashboard_providers.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/services/sb.dart';

/// ─────────────────────────────────────────────────────────────────────────────
/// Program filter (UI)
/// ─────────────────────────────────────────────────────────────────────────────
enum ProgramFilter { all, school, academy }

extension ProgramFilterSql on ProgramFilter {
  /// Maps to DB values. `null` means "no filter"
  String? toSql() {
    switch (this) {
      case ProgramFilter.school:
        return 'school';
      case ProgramFilter.academy:
        return 'academy';
      case ProgramFilter.all:
        return null;
    }
  }
}

/// ─────────────────────────────────────────────────────────────────────────────
/// Access control
/// ─────────────────────────────────────────────────────────────────────────────

/// Raw RPC check (kept for compatibility). Uses keepAlive to reduce flicker.
final isSuperAdminProvider = FutureProvider<bool>((ref) async {
  final link = ref.keepAlive();
  try {
    final result = await SB.I.rpc('is_superadmin'); // bool or null
    return (result as bool?) ?? false;
  } finally {
    // You can optionally close the cache after some idle time:
    // Timer(const Duration(minutes: 30), link.close);
  }
});

/// Session-cached variant to avoid "appears then vanishes" during rebuilds.
/// Use THIS in your sidebar: `ref.watch(superAdminCachedProvider)`.
final superAdminCachedProvider = FutureProvider<bool>((ref) async {
  final link = ref.keepAlive(); // keep the result alive across rebuilds
  ref.onDispose(link.close);

  // Re-evaluate when auth state changes (login/logout)
  final sub = Supabase.instance.client.auth.onAuthStateChange.listen((_) {
    // Riverpod will refresh dependents automatically when this provider is re-read
  });
  ref.onDispose(sub.cancel);

  // If we already computed TRUE once this session, keep it (prevents UI vanishing)
  if (_superFlagCache.value == true) return true;

  try {
    final result = await SB.I.rpc('is_superadmin');
    final ok = (result as bool?) ?? false;
    if (ok) _superFlagCache.value = true; // one-way cache to true
    return ok;
  } catch (_) {
    // If RPC fails (e.g., transient), keep prior positive cache if any
    return _superFlagCache.value ?? false;
  }
});

class _SuperFlagCache {
  bool? value;
}
final _superFlagCache = _SuperFlagCache();

/// ─────────────────────────────────────────────────────────────────────────────
/// Campus data + UI state
/// ─────────────────────────────────────────────────────────────────────────────

/// Campus options available to the current user.
/// Expects RPC: `list_campuses_for_user()` → SETOF (id uuid, name text)
final campusListProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  try {
    final result = await SB.I.rpc('list_campuses_for_user');
    return (result as List).cast<Map<String, dynamic>>();
  } on PostgrestException catch (e) {
    throw Exception(e.message);
  } catch (e) {
    rethrow;
  }
});

/// Currently selected campus in UI (null = "All campuses" for Super Admin)
final selectedCampusIdProvider = StateProvider<String?>((ref) => null);

/// Currently selected program type in UI
final selectedProgramProvider =
    StateProvider<ProgramFilter>((ref) => ProgramFilter.all);

/// ─────────────────────────────────────────────────────────────────────────────
//— Dashboard metrics (RPC-backed)
/// ─────────────────────────────────────────────────────────────────────────────
/// Expects RPC:
///   dashboard_metrics(p_campus uuid, p_program text)
/// Returns one row with:
///   admissions_count, students_count, faculty_count, revenue_total
final dashboardMetricsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final campusId = ref.watch(selectedCampusIdProvider);
  final programSql = ref.watch(selectedProgramProvider).toSql(); // text or null

  try {
    final result = await SB.I.rpc('dashboard_metrics', params: {
      'p_campus': campusId,   // uuid (string) or null
      'p_program': programSql // 'school' | 'academy' | null
    });

    final rows = (result as List);
    final row = rows.isNotEmpty
        ? (rows.first as Map<String, dynamic>)
        : const <String, dynamic>{};

    return <String, dynamic>{
      'admissions': row['admissions_count'] ?? 0,
      'students':   row['students_count']   ?? 0,
      'faculty':    row['faculty_count']    ?? 0,
      'revenue':    row['revenue_total']    ?? 0,
    };
  } on PostgrestException catch (e) {
    throw Exception(e.message);
  } catch (e) {
    rethrow;
  }
});
