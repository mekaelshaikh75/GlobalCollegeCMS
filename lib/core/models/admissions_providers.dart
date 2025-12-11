import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/services/sb.dart';
import 'package:universal_io/io.dart' show File;

// ── Stats
final admissionsStatsProvider = FutureProvider<Map<String, int>>((ref) async {
  Future<int> _count(String s) async {
    try {
      final r = await SB.I.from('admission_application').select('id').eq('status', s);
      return (r as List).length;
    } catch (_) {
      return 0;
    }
  }

  final all = await SB.I.from('admission_application').select('id');
  return {
    'total': (all as List).length,
    'approved': await _count('Approved'),
    'pending': await _count('Pending'),
    'hold': await _count('On Hold'),
  };
});

// ── Admissions list (with campus name + program_track)
final admissionsListProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final rows = await SB.I
      .from('admission_application')
      .select('id,first_name,last_name,email,phone,status,campus:campus_id(name),program_track,created_at')
      .order('created_at', ascending: false);
  return (rows as List).cast<Map<String, dynamic>>();
});

// ── Campuses (id, name, classes_to, class_sections, section_capacities)
final campusesBasicProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final r = await SB.I
      .from('campus')
      .select('id,name,classes_to,class_sections,section_capacities,type')
      .order('name');
  return (r as List).cast<Map<String, dynamic>>();
});

// Seats model
class SeatsModel {
  SeatsModel({required this.classSections, required this.sectionCaps, required this.taken});
  final Map<String, List<String>> classSections;
  final Map<String, Map<String, int>> sectionCaps;
  final Map<String, Map<String, int>> taken;
  int cap(String c, String s)  => sectionCaps[c]?[s] ?? 0;
  int used(String c, String s) => taken[c]?[s] ?? 0;
  int left(String c, String s) => (cap(c, s) - used(c, s)).clamp(0, 9999);
}

// Seats by campus
final seatsByCampusProvider = FutureProvider.family<SeatsModel, String>((ref, campusId) async {
  final c = await SB.I.from('campus')
      .select('class_sections, section_capacities')
      .eq('id', campusId).single();

  // normalize
  final cls = <String, List<String>>{};
  if (c['class_sections'] is Map) {
    (c['class_sections'] as Map).forEach((k, v) {
      final key = k.toString();
      cls[key] = v is List
          ? v.map((e) => e.toString()).toList()
          : v.toString().split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    });
  }
  final caps = <String, Map<String, int>>{};
  if (c['section_capacities'] is Map) {
    (c['section_capacities'] as Map).forEach((k, v) {
      final key = k.toString();
      final m = <String, int>{};
      if (v is Map) v.forEach((sk, sv) => m[sk.toString()] = int.tryParse(sv.toString()) ?? 0);
      caps[key] = m;
    });
  }

  // taken from apps (Pending+Approved) + enrollments
  Future<Map<String, Map<String, int>>> _count(String table, {bool apps = false}) async {
    final out = <String, Map<String, int>>{};
    try {
      final rows = await SB.I.from(table).select('*').eq('campus_id', campusId);
      for (final r in (rows as List)) {
        if (apps) {
          final st = (r['status'] ?? '').toString();
          if (!['Pending', 'Approved'].contains(st)) continue;
        }
        final cl = (r['class_label'] ?? '').toString();
        final se = (r['section'] ?? '').toString();
        if (cl.isEmpty || se.isEmpty) continue;
        out.putIfAbsent(cl, () => {});
        out[cl]![se] = (out[cl]![se] ?? 0) + 1;
      }
    } catch (_) {}
    return out;
  }

  final taken = <String, Map<String, int>>{};
  void addAll(Map<String, Map<String, int>> src) {
    src.forEach((k, v) {
      final m = taken.putIfAbsent(k, () => {});
      v.forEach((sk, sv) => m[sk] = (m[sk] ?? 0) + sv);
    });
  }
  addAll(await _count('admission_application', apps: true));
  addAll(await _count('enrollment'));

  return SeatsModel(classSections: cls, sectionCaps: caps, taken: taken);
});

// ── Upload helper (web & mobile/desktop)
Future<String?> pickAndUploadToDocs(String filenameBase) async {
  final res = await FilePicker.platform.pickFiles(allowMultiple: false, withData: kIsWeb);
  if (res == null) return null;

  final f = res.files.single;
  final ext = (f.extension != null && f.extension!.isNotEmpty) ? '.${f.extension}' : '';
  final path = 'admissions/$filenameBase$ext';

  try {
    if (kIsWeb) {
      final bytes = f.bytes as Uint8List?;
      if (bytes == null) throw 'no-bytes';
      await SB.I.storage.from('docs')
          .uploadBinary(path, bytes, fileOptions: const FileOptions(upsert: true));
    } else {
      final filePath = f.path;
      if (filePath == null) throw 'no-path';
      await SB.I.storage.from('docs')
          .upload(path, File(filePath), fileOptions: const FileOptions(upsert: true));
    }
    return SB.I.storage.from('docs').getPublicUrl(path);
  } catch (_) {
    return null;
  }
}

// Pretty labels for enum program_track
const programTracks = [
  {'code': 'pre_medical',     'label': 'Pre-Medical'},
  {'code': 'pre_engineering', 'label': 'Pre-Engineering'},
  {'code': 'ics',             'label': 'ICS'},
  {'code': 'commerce',        'label': 'Commerce'},
  {'code': 'humanities',      'label': 'Humanities'},
];
String labelForTrack(String code) =>
    programTracks.firstWhere((t) => t['code'] == code, orElse: () => {'label': code})['label']!;

