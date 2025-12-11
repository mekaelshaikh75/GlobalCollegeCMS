// lib/features/admissions/admissions_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/sb.dart';

/// ---------- Pretty labels for enum-backed program_track ----------
const _tracks = <String, String>{
  'pre_medical': 'Pre-Medical',
  'pre_engineering': 'Pre-Engineering',
  'ics': 'ICS',
  'commerce': 'Commerce',
  'humanities': 'Humanities',
};

String _trackLabel(String? code) => _tracks[code] ?? (code ?? '—');

/// ================== KPIs ==================
final _statsProvider = FutureProvider<Map<String, int>>((ref) async {
  Future<int> _countWhere(String status) async {
    try {
      final rows =
          await SB.I.from('admission_application').select('id').eq('status', status);
      return (rows as List).length;
    } catch (_) {
      return 0;
    }
  }

  final totalRows = await SB.I.from('admission_application').select('id');
  final total = (totalRows as List).length;

  final approved = await _countWhere('Approved');
  final pending = await _countWhere('Pending');
  final hold = await _countWhere('On Hold');

  return {
    'total': total,
    'approved': approved,
    'pending': pending,
    'hold': hold,
  };
});

/// ================== LIST ==================
final _appsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final rows = await SB.I
      .from('admission_application')
      .select(
          'id, first_name, last_name, email, phone, status, campus_id, campus:campus_id(name), program_track, created_at')
      .order('created_at', ascending: false);
  return (rows as List).cast<Map<String, dynamic>>();
});

/// ================== PAGE ==================
class AdmissionsPage extends ConsumerStatefulWidget {
  const AdmissionsPage({super.key});
  @override
  ConsumerState<AdmissionsPage> createState() => _AdmissionsPageState();
}

class _AdmissionsPageState extends ConsumerState<AdmissionsPage> {
  final _search = TextEditingController();
  String _needle = '';

  @override
  void initState() {
    super.initState();
    _search.addListener(
      () => setState(() => _needle = _search.text.trim().toLowerCase()),
    );
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(_statsProvider);
    final apps = ref.watch(_appsProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        title: const Text('Admissions', style: TextStyle(fontFamily: 'Poppins')),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        actions: [
          // Route to the NEW page (no popup)
          IconButton(
            tooltip: 'Add admission',
            icon: const Icon(Icons.add),
            onPressed: () => context.pushNamed('admissionsNew'),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        child: Column(
          children: [
            // KPI Row
            stats.when(
              loading: () => const _StatRowSkeleton(),
              error: (_, __) => const _StatRowSkeleton(),
              data: (m) => Row(
                children: [
                  _StatCard(title: 'Total', value: '${m['total'] ?? 0}'),
                  const SizedBox(width: 16),
                  _StatCard(title: 'Approved', value: '${m['approved'] ?? 0}'),
                  const SizedBox(width: 16),
                  _StatCard(title: 'Pending', value: '${m['pending'] ?? 0}'),
                  const SizedBox(width: 16),
                  _StatCard(title: 'On Hold/Rejected', value: '${m['hold'] ?? 0}'),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Toolbar
            Container(
              padding: const EdgeInsets.all(16),
              decoration: _card(),
              child: Row(
                children: [
                  SizedBox(
                    width: 520,
                    child: TextField(
                      controller: _search,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: 'Search by Text or ID',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                    ),
                  ),
                  const Spacer(),
                  ElevatedButton.icon(
                    onPressed: () => context.pushNamed('admissionsNew'),
                    icon: const Icon(Icons.add),
                    label: const Text('Add'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1F2A61),
                      foregroundColor: Colors.white,
                      elevation: 0,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Table
            apps.when(
              loading: () => Container(
                height: 240,
                alignment: Alignment.center,
                decoration: _card(),
                child: const CircularProgressIndicator(),
              ),
              error: (e, _) => Container(
                padding: const EdgeInsets.all(16),
                decoration: _card(),
                child: Text(
                  'Failed to load: $e',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    color: Colors.red,
                  ),
                ),
              ),
              data: (rows) {
                final filtered = rows.where((r) {
                  if (_needle.isEmpty) return true;
                  bool hit(String k) =>
                      (r[k] ?? '').toString().toLowerCase().contains(_needle);
                  return hit('id') ||
                      hit('first_name') ||
                      hit('last_name') ||
                      hit('email') ||
                      hit('phone') ||
                      (r['campus']?['name'] ?? '')
                          .toString()
                          .toLowerCase()
                          .contains(_needle) ||
                      (r['program_track'] ?? '')
                          .toString()
                          .toLowerCase()
                          .contains(_needle);
                }).toList();

                return Container(
                  decoration: _card(),
                  child: Column(
                    children: [
                      const SizedBox(height: 8),
                      const _HeaderRow(),
                      const Divider(height: 1),
                      ...filtered.map((r) => _RowItem(row: r)),
                      if (filtered.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'No admissions found',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              color: Colors.black54,
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  BoxDecoration _card() => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 12, offset: Offset(0, 4))
        ],
      );
}

/// ================== Small bits ==================
class _StatRowSkeleton extends StatelessWidget {
  const _StatRowSkeleton();
  @override
  Widget build(BuildContext context) {
    return Row(
      children: const [
        _StatCard(title: 'Total', value: '—'),
        SizedBox(width: 16),
        _StatCard(title: 'Approved', value: '—'),
        SizedBox(width: 16),
        _StatCard(title: 'Pending', value: '—'),
        SizedBox(width: 16),
        _StatCard(title: 'On Hold/Rejected', value: '—'),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.title, required this.value});
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        height: 84,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: const [
            BoxShadow(color: Colors.black12, blurRadius: 12, offset: Offset(0, 4))
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Container(
              height: 48,
              width: 48,
              decoration: BoxDecoration(
                color: const Color(0xFFEFF3FF),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.group_outlined),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    title,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      color: Colors.black54,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow();
  @override
  Widget build(BuildContext context) {
    const s = TextStyle(
      fontFamily: 'Poppins',
      fontWeight: FontWeight.w600,
      color: Color(0xFF111827),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Row(
        children: const [
          _Cell(width: 70, child: Text('ID', style: s)),
          _Cell(width: 200, child: Text('Student', style: s)),
          _Cell(width: 240, child: Text('Email', style: s)),
          _Cell(width: 140, child: Text('Contact No.', style: s)),
          _Cell(width: 120, child: Text('Status', style: s)),
          _Cell(width: 200, child: Text('Campus', style: s)),
          _Cell(width: 160, child: Text('Program', style: s)),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: Text('Actions', style: s),
            ),
          ),
        ],
      ),
    );
  }
}

class _RowItem extends StatelessWidget {
  const _RowItem({required this.row});
  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    final name = '${row['first_name'] ?? ''} ${row['last_name'] ?? ''}'.trim();
    final campus = (row['campus']?['name'] ?? '—').toString();
    final status = (row['status'] ?? 'Pending').toString();
    final programLabel = _trackLabel(row['program_track']?.toString());

    Color bg, fg;
    if (status == 'Approved') {
      bg = const Color(0xFFE6F4EA);
      fg = const Color(0xFF1E7A3D);
    } else if (status == 'On Hold' || status == 'Rejected') {
      bg = const Color(0xFFFCE8E6);
      fg = const Color(0xFFB3261E);
    } else {
      bg = const Color(0xFFFFF4E5);
      fg = const Color(0xFF8A5300);
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              const _Cell(width: 70, child: Text('•')),
              _Cell(width: 200, child: Text(name.isEmpty ? '—' : name)),
              _Cell(width: 240, child: Text((row['email'] ?? '—').toString())),
              _Cell(width: 140, child: Text((row['phone'] ?? '—').toString())),
              _Cell(
                width: 120,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      color: fg,
                      fontFamily: 'Poppins',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              _Cell(width: 200, child: Text(campus)),
              _Cell(width: 160, child: Text(programLabel)),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.visibility_outlined, size: 18),
                    label: const Text('View'),
                    onPressed: () => showDialog(
                      context: context,
                      builder: (_) => _ViewAdmissionDialog(row: row),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
      ],
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.child, this.width});
  final Widget child;
  final double? width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: DefaultTextStyle.merge(
        style: const TextStyle(fontFamily: 'Poppins'),
        child: child,
      ),
    );
  }
}

/// ============ VIEW (quick) ============
class _ViewAdmissionDialog extends StatelessWidget {
  const _ViewAdmissionDialog({required this.row});
  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) {
    String kv(String k) => (row[k] ?? '—').toString();

    return AlertDialog(
      title: const Text('Admission'),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _line('Name', '${kv('first_name')} ${kv('last_name')}'),
            _line('Email', kv('email')),
            _line('Phone', kv('phone')),
            _line('Address', kv('address')),
            _line('Guardian', kv('guardian_name')),
            _line('CNIC', kv('cnic')),
            _line('Program', _trackLabel(row['program_track']?.toString())),
            _line('Campus', row['campus']?['name']?.toString() ?? '—'),
            _line('Class', kv('class_label')),
            _line('Section', kv('section')),
            _line('Status', kv('status')),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        )
      ],
    );
  }

  Widget _line(String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            SizedBox(
              width: 140,
              child: Text(
                k,
                style: const TextStyle(
                  color: Colors.black54,
                  fontFamily: 'Poppins',
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                v,
                style: const TextStyle(fontFamily: 'Poppins'),
              ),
            ),
          ],
        ),
      );
}
