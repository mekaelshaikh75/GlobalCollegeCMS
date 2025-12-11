import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:universal_io/io.dart' as uio;
import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions;

import '../../core/services/sb.dart';
import '../../core/models/admissions.dart';
import '../../core/models/admissions_providers.dart';

class AdmissionDetailPage extends ConsumerStatefulWidget {
  const AdmissionDetailPage({super.key});
  @override
  ConsumerState<AdmissionDetailPage> createState() => _AdmissionDetailPageState();
}

class _AdmissionDetailPageState extends ConsumerState<AdmissionDetailPage> {
  final _form = GlobalKey<FormState>();

  // student info
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _guardian = TextEditingController();
  final _cnic = TextEditingController();

  // uploads (required ones enforced in _save)
  String? _studentPhotoUrl;
  String? _cnicFrontUrl, _cnicBackUrl;
  String? _sscMarksheetUrl, _sscCertificateUrl;
  String? _hsscMarksheetUrl, _hsscCertificateUrl;
  String? _schoolLeavingCertificateUrl;

  // campus + mode
  String? _campusId;
  String _campusType = 'School';           // 'School' | 'Academy' | 'Both'
  String _admissionMode = 'School';        // officer choice when campus == Both

  // placement (used for both School & Academy)
  String? _classLabel;                     // "PG","Nursery","1".."12"
  String? _section;
  String? _programCode = 'pre_medical';    // enum program_track for class >= 9 (school only)

  // Academy subjects
  final Set<String> _selectedSubjectIds = {};
  Future<List<Map<String, dynamic>>>? _academySubjectsFuture;

  // NEW: academy subject mode + cached list + loading flag
  String _academySubjectMode = 'all';      // 'all' | 'pick'
  List<Map<String, dynamic>> _academySubjects = [];
  bool _loadingSubjects = false;

  bool _saving = false;

  @override
  void dispose() {
    _first.dispose(); _last.dispose(); _email.dispose(); _phone.dispose();
    _address.dispose(); _guardian.dispose(); _cnic.dispose();
    super.dispose();
  }

  bool get _canPickProgram {
    if (_admissionMode != 'School') return false;
    final n = int.tryParse(_classLabel ?? '');
    return n != null && n >= 9;
  }

  @override
  Widget build(BuildContext context) {
    final campuses = ref.watch(campusesBasicProvider);
    // Seats for BOTH School & Academy (academy works same way)
    final seatsAsync = (_campusId == null)
        ? null
        : ref.watch(seatsByCampusProvider(_campusId!));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Admission', style: TextStyle(fontFamily: 'Poppins')),
        backgroundColor: Colors.white, elevation: 0, surfaceTintColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header row + avatar
              Row(
                children: [
                  const Expanded(
                    child: Text('Student Information',
                        style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600)),
                  ),
                  _AvatarPhoto(
                    url: _studentPhotoUrl,
                    onPick: () async {
                      final url = await _pickAndUpload('student_photo');
                      if (url != null) {
                        setState(() => _studentPhotoUrl = url);
                        _toast('Uploaded: Student Photo');
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),

              Row(children: [
                Expanded(child: _txt(_first, 'First name', Icons.person_outline, required: true)),
                const SizedBox(width: 12),
                Expanded(child: _txt(_last, 'Last name', Icons.badge_outlined, required: true)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: _txt(_email, 'Email', Icons.email_outlined)),
                const SizedBox(width: 12),
                Expanded(child: _txt(_phone, 'Phone', Icons.call_outlined)),
              ]),
              const SizedBox(height: 10),
              _txt(_address, 'Address', Icons.place_outlined),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: _txt(_guardian, 'Father/Guardian name', Icons.family_restroom_outlined)),
                const SizedBox(width: 12),
                Expanded(child: _txt(_cnic, 'CNIC (optional)', Icons.credit_card_outlined)),
              ]),
              const SizedBox(height: 18),

              const Text('Documents', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),

              Row(children: [
                Expanded(
                  child: _uploadTile(
                    label: 'CNIC (Front) (required)',
                    icon: Icons.credit_card,
                    uploaded: _cnicFrontUrl != null,
                    onPick: () async {
                      final url = await _pickAndUpload('cnic_front');
                      if (url != null) setState(() => _cnicFrontUrl = url);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _uploadTile(
                    label: 'CNIC (Back) (required)',
                    icon: Icons.credit_card_outlined,
                    uploaded: _cnicBackUrl != null,
                    onPick: () async {
                      final url = await _pickAndUpload('cnic_back');
                      if (url != null) setState(() => _cnicBackUrl = url);
                    },
                  ),
                ),
              ]),
              const SizedBox(height: 10),

              _uploadTile(
                label: 'School Leaving Certificate (required)',
                icon: Icons.assignment_turned_in_outlined,
                uploaded: _schoolLeavingCertificateUrl != null,
                onPick: () async {
                  final url = await _pickAndUpload('school_leaving_certificate');
                  if (url != null) setState(() => _schoolLeavingCertificateUrl = url);
                },
              ),
              const SizedBox(height: 10),

              Row(children: [
                Expanded(
                  child: _uploadTile(
                    label: 'SSC Marksheet (optional)',
                    icon: Icons.upload_file_outlined,
                    uploaded: _sscMarksheetUrl != null,
                    onPick: () async {
                      final url = await _pickAndUpload('ssc_marksheet');
                      if (url != null) setState(() => _sscMarksheetUrl = url);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _uploadTile(
                    label: 'SSC Certificate (optional)',
                    icon: Icons.file_present_outlined,
                    uploaded: _sscCertificateUrl != null,
                    onPick: () async {
                      final url = await _pickAndUpload('ssc_certificate');
                      if (url != null) setState(() => _sscCertificateUrl = url);
                    },
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: _uploadTile(
                    label: 'HSSC Marksheet (optional)',
                    icon: Icons.upload_file_outlined,
                    uploaded: _hsscMarksheetUrl != null,
                    onPick: () async {
                      final url = await _pickAndUpload('hssc_marksheet');
                      if (url != null) setState(() => _hsscMarksheetUrl = url);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _uploadTile(
                    label: 'HSSC Certificate (optional)',
                    icon: Icons.file_present_outlined,
                    uploaded: _hsscCertificateUrl != null,
                    onPick: () async {
                      final url = await _pickAndUpload('hssc_certificate');
                      if (url != null) setState(() => _hsscCertificateUrl = url);
                    },
                  ),
                ),
              ]),
              const SizedBox(height: 22),

              const Text('Placement', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),

              // Campus
              campuses.when(
                loading: () => const LinearProgressIndicator(minHeight: 2),
                error: (e, _) => Text('Failed to load campuses: $e', style: const TextStyle(color: Colors.red)),
                data: (list) {
                  return DropdownButtonFormField<String>(
                    value: _campusId,
                    decoration: const InputDecoration(
                      labelText: 'Campus',
                      prefixIcon: Icon(Icons.apartment_outlined),
                    ),
                    items: list
                        .map((r) => DropdownMenuItem(value: r['id'].toString(), child: Text(r['name'].toString())))
                        .toList(),
                    onChanged: (v) async {
                      setState(() {
                        _campusId = v;
                        _classLabel = null;
                        _section = null;
                        _selectedSubjectIds.clear();
                        _academySubjectMode = 'all';
                        _academySubjects = [];
                      });

                      // Prefer provider's 'type' if available
                      String? t;
                      try { final r = list.firstWhere((e) => e['id'] == v, orElse: () => {}); t = (r['type'] ?? '')?.toString(); } catch (_) {}
                      t ??= await _fetchCampusType(v!);

                      setState(() {
                        _campusType = (t?.isNotEmpty == true) ? t! : 'School';
                        _admissionMode = _campusType == 'Academy' ? 'Academy' : 'School';
                      });

                      if (_admissionMode == 'Academy' && _campusId != null) {
                        await _loadAcademySubjects(_campusId!);
                      } else {
                        _academySubjectsFuture = null;
                      }
                    },
                    validator: (v) => v == null ? 'Required' : null,
                  );
                },
              ),
              const SizedBox(height: 10),

              // Admission type chooser (only when campus supports Both)
              if (_campusId != null && _campusType == 'Both') ...[
                DropdownButtonFormField<String>(
                  value: _admissionMode,
                  decoration: const InputDecoration(
                    labelText: 'Admission Type',
                    prefixIcon: Icon(Icons.merge_type_outlined),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'School', child: Text('School')),
                    DropdownMenuItem(value: 'Academy', child: Text('Academy')),
                  ],
                  onChanged: (v) async {
                    setState(() {
                      _admissionMode = v ?? 'School';
                      _classLabel = null;
                      _section = null;
                      _selectedSubjectIds.clear();
                      _academySubjectMode = 'all';
                      _academySubjects = [];
                    });
                    if (_admissionMode == 'Academy' && _campusId != null) {
                      await _loadAcademySubjects(_campusId!);
                    }
                  },
                ),
                const SizedBox(height: 10),
              ],

              // Class/Section (for both School & Academy)
              if (_campusId != null) ...[
                seatsAsync!.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: LinearProgressIndicator(minHeight: 2),
                  ),
                  error: (e, _) =>
                      Text('Failed to load sections: $e', style: const TextStyle(color: Colors.red)),
                  data: (sm) {
                    final labels = sm.classSections.keys.toList()
                      ..sort((a, b) {
                        int ord(String k) {
                          if (k == 'PG') return -3;
                          if (k == 'Nursery') return -2;
                          if (k == 'Montessori') return -1;
                          final n = int.tryParse(k);
                          return n ?? 1000;
                        }
                        return ord(a).compareTo(ord(b));
                      });

                    final sections = (_classLabel == null)
                        ? const <String>[]
                        : (sm.classSections[_classLabel!] ?? const <String>[]);

                    return Row(children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _classLabel,
                          items: labels.map((l) => DropdownMenuItem(value: l, child: Text('Class $l'))).toList(),
                          onChanged: (v) => setState(() {
                            _classLabel = v;
                            _section = null;
                          }),
                          decoration: const InputDecoration(
                            labelText: 'Class',
                            prefixIcon: Icon(Icons.class_outlined),
                          ),
                          validator: (v) => v == null ? 'Required' : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _section,
                          items: sections
                              .map((s) {
                                final left = _classLabel == null ? 0 : sm.left(_classLabel!, s);
                                return DropdownMenuItem(
                                  value: s,
                                  child: Row(children: [
                                    Text('Section $s'),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: left > 0 ? const Color(0xFFE6F4EA) : const Color(0xFFFCE8E6),
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        '${sm.used(_classLabel!, s)}/${sm.cap(_classLabel!, s)}  left:${left < 0 ? 0 : left}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: left > 0 ? const Color(0xFF1E7A3D) : const Color(0xFFB3261E),
                                        ),
                                      ),
                                    ),
                                  ]),
                                );
                              })
                              .toList(),
                          onChanged: (v) => setState(() => _section = v),
                          decoration: const InputDecoration(
                            labelText: 'Section',
                            prefixIcon: Icon(Icons.view_week_outlined),
                          ),
                          validator: (v) => v == null ? 'Required' : null,
                        ),
                      ),
                    ]);
                  },
                ),
                const SizedBox(height: 10),
              ],

              // Track (School + class >= 9)
              if (_campusId != null && _admissionMode == 'School') ...[
                DropdownButtonFormField<String>(
                  value: _programCode,
                  decoration: const InputDecoration(
                    labelText: 'Program / Track',
                    prefixIcon: Icon(Icons.menu_book_outlined),
                  ),
                  items: programTracks
                      .map((t) => DropdownMenuItem(value: t['code']!, child: Text(t['label']!)))
                      .toList(),
                  onChanged: !_canPickProgram ? null : (v) => setState(() => _programCode = v ?? 'pre_medical'),
                ),
                if (!_canPickProgram)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'Program selection is enabled only for Class 9 and above.',
                      style: TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                  ),
              ],

              // ACADEMY: All vs Pick + subject chips
              if (_campusId != null && _admissionMode == 'Academy') ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Text('Subjects (Academy)',
                        style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600)),
                    const Spacer(),
                    ChoiceChip(
                      label: const Text('All subjects'),
                      selected: _academySubjectMode == 'all',
                      onSelected: (on) => setState(() => _academySubjectMode = 'all'),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('Pick subjects'),
                      selected: _academySubjectMode == 'pick',
                      onSelected: (on) => setState(() => _academySubjectMode = 'pick'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                if (_loadingSubjects)
                  const LinearProgressIndicator(minHeight: 2)
                else if (_academySubjects.isEmpty)
                  const Text('No academy subjects configured for this campus.',
                      style: TextStyle(color: Colors.black54))
                else if (_academySubjectMode == 'all')
                  Text('${_academySubjects.length} subjects will be assigned.',
                      style: const TextStyle(color: Colors.black54))
                else ...[
                  Row(
                    children: [
                      TextButton(
                        onPressed: () => setState(() {
                          _selectedSubjectIds
                            ..clear()
                            ..addAll(_academySubjects.map((e) => e['id'].toString()));
                        }),
                        child: const Text('Select all'),
                      ),
                      TextButton(
                        onPressed: () => setState(() => _selectedSubjectIds.clear()),
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: -6,
                    children: _academySubjects.map((s) {
                      final id = s['id'].toString();
                      final label = s['name']?.toString() ?? s['code']?.toString() ?? id;
                      final selected = _selectedSubjectIds.contains(id);
                      return FilterChip(
                        label: Text(label),
                        selected: selected,
                        onSelected: (on) {
                          setState(() {
                            if (on) _selectedSubjectIds.add(id);
                            else _selectedSubjectIds.remove(id);
                          });
                        },
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 10),
              ],

              const SizedBox(height: 24),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
                const SizedBox(width: 12),
                FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Saving...' : 'Save')),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  // ───────────── helpers ─────────────

  Widget _txt(TextEditingController c, String label, IconData ic, {bool required = false}) {
    return TextFormField(
      controller: c,
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(ic)),
      validator: required ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null : null,
    );
  }

  Widget _uploadTile({
    required String label,
    required IconData icon,
    required bool uploaded,
    required Future<void> Function() onPick,
  }) {
    return InkWell(
      onTap: onPick,
      child: Container(
        height: 56,
        margin: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFF7F7F7),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(children: [
          Icon(icon),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              uploaded ? '$label — uploaded' : label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontFamily: 'Poppins'),
            ),
          ),
          const Icon(Icons.upload_outlined),
        ]),
      ),
    );
  }

  /// Upload with detailed debug (keeps your earlier logs)
  Future<String?> _pickAndUpload(String baseName) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: false,
        withData: kIsWeb,
      );
      if (result == null) {
        _toast('Picker canceled', error: true);
        debugPrint('[UPLOAD] picker returned null for "$baseName"');
        return null;
      }

      final f = result.files.single;
      final ext = (f.extension != null && f.extension!.isNotEmpty) ? '.${f.extension}' : '';
      final safe = baseName.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
      final path = 'admissions/${safe}_${DateTime.now().millisecondsSinceEpoch}$ext';
      debugPrint('[UPLOAD] start: name=$baseName, ext=$ext, path=$path, kIsWeb=$kIsWeb');

      if (kIsWeb) {
        final bytes = f.bytes;
        if (bytes == null) {
          _toast('Upload failed: no file bytes.', error: true);
          debugPrint('[UPLOAD][ERR] bytes is null for "$baseName"');
          return null;
        }
        await SB.I.storage
            .from('docs')
            .uploadBinary(path, bytes, fileOptions: const FileOptions(upsert: true));
      } else {
        final filePath = f.path;
        if (filePath == null) {
          _toast('Upload failed: file path not found.', error: true);
          debugPrint('[UPLOAD][ERR] file path is null for "$baseName"');
          return null;
        }
        final file = uio.File(filePath);
        await SB.I.storage
            .from('docs')
            .upload(path, file, fileOptions: const FileOptions(upsert: true));
      }

      final url = SB.I.storage.from('docs').getPublicUrl(path);
      debugPrint('[UPLOAD] success: $url');
      _toast('Uploaded: $baseName');
      return url;
    } catch (e, st) {
      _toast('Upload failed: $baseName\n$e', error: true);
      debugPrint('[UPLOAD][EXC] $baseName -> $e');
      debugPrintStack(stackTrace: st);
      return null;
    }
  }

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: error ? Colors.red[700] : null),
    );
  }

  Future<String?> _fetchCampusType(String campusId) async {
    try {
      final r = await SB.I.from('campus').select('type').eq('id', campusId).single();
      return (r['type'] ?? 'School').toString();
    } catch (_) {
      return 'School';
    }
  }

  // Load and cache academy subjects for campus
  Future<void> _loadAcademySubjects(String campusId) async {
    setState(() { _loadingSubjects = true; });
    try {
      final rows = await SB.I
          .from('subject_offering_academy')
          .select('subject:subject_id(id, code, name)')
          .eq('campus_id', campusId)
          .eq('is_active', true);

      final out = <Map<String, dynamic>>[];
      for (final r in (rows as List)) {
        final s = r['subject'] as Map?;
        if (s == null) continue;
        out.add({'id': s['id'], 'code': s['code'], 'name': s['name']});
      }
      setState(() => _academySubjects = out);

      // Drop any stale selections
      _selectedSubjectIds.removeWhere((id) => !_academySubjects.any((s) => s['id'].toString() == id));
    } finally {
      if (mounted) setState(() { _loadingSubjects = false; });
    }
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    if (_campusId == null) { _toast('Please choose campus.', error: true); return; }

    // Required images
    if (_studentPhotoUrl == null)  { _toast('Student photo is required.', error: true);  return; }
    if (_cnicFrontUrl == null)     { _toast('CNIC (Front) is required.', error: true);   return; }
    if (_cnicBackUrl == null)      { _toast('CNIC (Back) is required.', error: true);    return; }
    if (_schoolLeavingCertificateUrl == null) {
      _toast('School Leaving Certificate is required.', error: true); return;
    }

    // Class/Section required for both School & Academy
    if (_classLabel == null || _section == null) {
      _toast('Please select Class and Section.', error: true);
      return;
    }

    // Prevent overbooking
    final seats = await ref.read(seatsByCampusProvider(_campusId!).future).catchError((_) => null);
    if (seats != null) {
      final left = seats.left(_classLabel!, _section!);
      if (left <= 0) {
        _toast('Selected section is full. Choose another.', error: true);
        return;
      }
    }

    // Build model
    final adm = Admission(
      campusId: _campusId!,
      firstName: _first.text,
      lastName: _last.text,
      email: _email.text,
      phone: _phone.text,
      address: _address.text,
      guardianName: _guardian.text,
      cnic: _cnic.text,
      studentphotoUrl: _studentPhotoUrl,
      cnicFrontUrl: _cnicFrontUrl,
      cnicBackUrl: _cnicBackUrl,
      sscMarksheetUrl: _sscMarksheetUrl,
      sscCertificateUrl: _sscCertificateUrl,
      hsscMarksheetUrl: _hsscMarksheetUrl,
      hsscCertificateUrl: _hsscCertificateUrl,
      schoolLeavingCertificateUrl: _schoolLeavingCertificateUrl,
      classLabel: _classLabel!,
      section: _section!,
      programTrack: _admissionMode == 'School' && _canPickProgram ? _programCode : null,
    );

    // Determine chosen subjects for academy
    List<String> chosenSubjects = [];
    if (_admissionMode == 'Academy') {
      if (_academySubjectMode == 'all') {
        chosenSubjects = _academySubjects.map((e) => e['id'].toString()).toList();
      } else {
        if (_selectedSubjectIds.isEmpty) {
          _toast('Please pick at least one subject for Academy.', error: true);
          return;
        }
        chosenSubjects = _selectedSubjectIds.toList();
      }
    }

    // Merge program_type and track value
    final payload = adm.toJson()
      ..['program_type'] = (_admissionMode == 'Academy') ? 'academy' : 'school'
      ..['program_track'] = (_admissionMode == 'School' && _canPickProgram) ? _programCode : null;

    setState(() => _saving = true);
    try {
      // insert + get id back
      final inserted = await SB.I
          .from('admission_application')
          .insert(payload)
          .select('id')
          .single();

      // Persist Academy subjects if any (safe to skip if table not present)
      if (_admissionMode == 'Academy' && chosenSubjects.isNotEmpty) {
        try {
          final appId = inserted['id'].toString();
          final rows = chosenSubjects
              .map((sid) => {'application_id': appId, 'campus_id': _campusId, 'subject_id': sid})
              .toList();
          await SB.I.from('admission_academy_subject').insert(rows);
        } catch (e) {
          debugPrint('[ADMISSION][ACADEMY] could not save subjects -> $e');
        }
      }

      if (!mounted) return;
      Navigator.pop(context);
      _toast('Admission saved');
    } catch (e, st) {
      _toast('Save failed: $e', error: true);
      debugPrint('[ADMISSION][SAVE][ERR] $e');
      debugPrintStack(stackTrace: st);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

/// Round avatar with camera button (top-right)
class _AvatarPhoto extends StatelessWidget {
  const _AvatarPhoto({required this.url, required this.onPick});
  final String? url;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        CircleAvatar(
          radius: 34,
          backgroundColor: const Color(0xFFEFF3FF),
          backgroundImage: (url != null && url!.isNotEmpty) ? NetworkImage(url!) : null,
          child: (url == null || url!.isEmpty)
              ? const Icon(Icons.person_outline, size: 32, color: Colors.black54)
              : null,
        ),
        Positioned(
          right: -2,
          bottom: -2,
          child: Material(
            color: Colors.white,
            shape: const CircleBorder(),
            child: IconButton(
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              onPressed: onPick,
              icon: const Icon(Icons.photo_camera_outlined),
              tooltip: 'Upload student photo',
            ),
          ),
        ),
      ],
    );
  }
}

// Track mapping (School, class ≥ 9)
const programTracks = [
  {'code': 'pre_medical', 'label': 'Pre-Medical'},
  {'code': 'pre_engineering', 'label': 'Pre-Engineering'},
  {'code': 'ics', 'label': 'ICS'},
  {'code': 'commerce', 'label': 'Commerce'},
  {'code': 'humanities', 'label': 'Humanities'},
];
