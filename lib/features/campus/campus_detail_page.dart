// lib/features/campuses/campus_detail_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/sb.dart';

class CampusDetailPage extends ConsumerStatefulWidget {
  final String campusId;
  final String campusName;
  final String campusType; // "School" | "Academy" | "Both"

  const CampusDetailPage({
    super.key,
    required this.campusId,
    required this.campusName,
    required this.campusType,
  });

  @override
  ConsumerState<CampusDetailPage> createState() => _CampusDetailPageState();
}

class _CampusDetailPageState extends ConsumerState<CampusDetailPage> {
  // When campus type is "Both", user can switch between School/Academy
  String _segment = 'All';

  @override
  void initState() {
    super.initState();
    _segment = widget.campusType == 'Both' ? 'School' : widget.campusType;
  }

  @override
  Widget build(BuildContext context) {
    final metrics = ref.watch(campusMetricsProvider((widget.campusId, _segment)));

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(widget.campusName, style: const TextStyle(fontFamily: 'Poppins')),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.campusType == 'Both')
              Row(
                children: [
                  _SegmentChip(
                    label: 'School',
                    selected: _segment == 'School',
                    onTap: () => setState(() => _segment = 'School'),
                  ),
                  const SizedBox(width: 10),
                  _SegmentChip(
                    label: 'Academy',
                    selected: _segment == 'Academy',
                    onTap: () => setState(() => _segment = 'Academy'),
                  ),
                ],
              ),
            if (widget.campusType == 'Both') const SizedBox(height: 16),

            metrics.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Container(
                padding: const EdgeInsets.all(16),
                decoration: _card(),
                child: Text(
                  'Failed to load metrics: $e',
                  style: const TextStyle(fontFamily: 'Poppins', color: Colors.red),
                ),
              ),
              data: (m) => Column(
                children: [
                  // KPI row
                  Row(
                    children: [
                      _MetricCard(icon: Icons.school_outlined, title: 'Students', value: m.students.toString()),
                      const SizedBox(width: 16),
                      _MetricCard(icon: Icons.how_to_reg_outlined, title: 'Admissions', value: m.admissions.toString()),
                      const SizedBox(width: 16),
                      _MetricCard(icon: Icons.group_outlined, title: 'Faculty', value: m.faculty.toString()),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Money row
                  Row(
                    children: [
                      _BigMoneyCard(title: 'Revenue', value: m.revenue),
                      const SizedBox(width: 16),
                      _BigMoneyCard(title: 'Expenses', value: m.expenses, dark: true),
                    ],
                  ),
                  const SizedBox(height: 24),

                  _CapacityStrip(rooms: m.roomsCount, students: m.students),
                  const SizedBox(height: 16),

                  _AboutCampus(campusId: widget.campusId),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static BoxDecoration _card() => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 12, offset: Offset(0, 4))],
      );
}

// ================== Metrics ==================

class CampusMetrics {
  final int students;
  final int admissions;
  final int faculty;
  final num revenue;
  final num expenses;
  final int roomsCount;

  CampusMetrics({
    required this.students,
    required this.admissions,
    required this.faculty,
    required this.revenue,
    required this.expenses,
    required this.roomsCount,
  });
}

// We avoid SDK-specific count helpers and do defensive parsing instead.
final campusMetricsProvider =
    FutureProvider.family<CampusMetrics, (String campusId, String segment)>((ref, key) async {
  final campusId = key.$1;
  final segment = key.$2; // "School" | "Academy" | "All"

  Future<int> _count(String table) async {
    try {
      var q = SB.I.from(table).select('id').eq('campus_id', campusId);
      // Try both 'division' and 'type' if they exist
      if (segment != 'All') {
        try {
          q = q.eq('division', segment);
        } catch (_) {}
        try {
          q = q.eq('type', segment);
        } catch (_) {}
      }
      final rows = await q;
      return (rows as List).length;
    } catch (_) {
      return 0;
    }
  }

  Future<num> _sum(String table, String amountCol) async {
    try {
      var q = SB.I.from(table).select(amountCol).eq('campus_id', campusId);
      if (segment != 'All') {
        try {
          q = q.eq('division', segment);
        } catch (_) {}
        try {
          q = q.eq('type', segment);
        } catch (_) {}
      }
      final rows = await q;
      num s = 0;
      for (final r in (rows as List)) {
        final v = r[amountCol];
        if (v is num) s += v;
      }
      return s;
    } catch (_) {
      return 0;
    }
  }

  Future<int> _rooms() async {
    try {
      final r = await SB.I.from('campus').select('rooms_count').eq('id', campusId).single();
      return (r['rooms_count'] as int?) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  final students = await _count('student');
  final admissions = await _count('admission_application');
  final faculty = await _count('teacher');
  final revenue = await _sum('payment', 'amount');
  final expenses = await _sum('expense', 'amount');
  final roomsCount = await _rooms();

  return CampusMetrics(
    students: students,
    admissions: admissions,
    faculty: faculty,
    revenue: revenue,
    expenses: expenses,
    roomsCount: roomsCount,
  );
});

// ================== Detail UI bits ==================

class _SegmentChip extends StatelessWidget {
  const _SegmentChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontFamily: 'Poppins')),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: const Color(0xFF1F2A61),
      labelStyle: TextStyle(color: selected ? Colors.white : const Color(0xFF111827)),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.icon, required this.title, required this.value});
  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        height: 120,
        decoration: _card(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon),
            const SizedBox(height: 8),
            Text(value, style: const TextStyle(fontFamily: 'Poppins', fontSize: 24, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(title, style: const TextStyle(fontFamily: 'Poppins', color: Colors.black54)),
          ],
        ),
      ),
    );
  }

  static BoxDecoration _card() => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 12, offset: Offset(0, 4))],
      );
}

class _BigMoneyCard extends StatelessWidget {
  const _BigMoneyCard({required this.title, required this.value, this.dark = false});
  final String title;
  final num value;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        height: 160,
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF1F2A61) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 12, offset: Offset(0, 4))],
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Icon(Icons.attach_money),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  color: dark ? Colors.white70 : Colors.black54,
                ),
              ),
            ]),
            const SizedBox(height: 6),
            Text(
              '\$${value.toStringAsFixed(0)}',
              style: TextStyle(
                fontFamily: 'Poppins',
                color: dark ? Colors.white : const Color(0xFF111827),
                fontSize: 28,
                fontWeight: FontWeight.w800,
              ),
            ),
            const Spacer(),
            Text(
              'This month',
              style: TextStyle(
                fontFamily: 'Poppins',
                color: dark ? Colors.white70 : Colors.black45,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CapacityStrip extends StatelessWidget {
  const _CapacityStrip({required this.rooms, required this.students});
  final int rooms;
  final int students;

  @override
  Widget build(BuildContext context) {
    final ratio = (rooms > 0) ? (students / rooms).clamp(0, 1).toDouble() : 0.0;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 12, offset: Offset(0, 4))],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Room Utilization',
              style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: ratio, minHeight: 10, backgroundColor: const Color(0xFFE5E7EB)),
          const SizedBox(height: 8),
          Text('$students students across $rooms rooms',
              style: const TextStyle(fontFamily: 'Poppins', color: Colors.black54)),
        ],
      ),
    );
  }
}

// ================== About/Capacity by Section ==================

class _AboutCampus extends ConsumerWidget {
  const _AboutCampus({required this.campusId});
  final String campusId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fut = _loadCampusBlock(campusId);
    return FutureBuilder<_CampusBlock>(
      future: fut,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return Container(
            height: 160,
            alignment: Alignment.center,
            decoration: _card(),
            child: const CircularProgressIndicator(),
          );
        }
        if (snap.hasError) {
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: _card(),
            child: Text(
              'Failed to load campus info: ${snap.error}',
              style: const TextStyle(fontFamily: 'Poppins', color: Colors.red),
            ),
          );
        }

        final b = snap.data!;

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: _card(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Campus Information',
                  style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),

              _kv('Type', b.type ?? '—'),
              _kv('Address', b.address ?? '—'),
              _kv('Phone', b.phone ?? '—'),
              _kv('Rooms', '${b.rooms ?? 0}'),

              const SizedBox(height: 8),
              const Text('Class Sections',
                  style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),

              if (b.classSections.isEmpty)
                const Text('—', style: TextStyle(fontFamily: 'Poppins'))
              else
                ...(b.classSections.keys
                    .toList()
                    ..sort((a, b2) {
                      // sort PG/Nursery/Montessori first, then numeric
                      int ord(String k) {
                        if (k == 'PG') return -3;
                        if (k == 'Nursery') return -2;
                        if (k == 'Montessori') return -1;
                        final n = int.tryParse(k);
                        return n ?? 1000;
                      }
                      return ord(a).compareTo(ord(b2));
                    }))
                    .map((cls) {
                  final secs = b.classSections[cls] ?? const <String>[];
                  final caps = b.sectionCapacities[cls] ?? const <String, int>{};
                  final used = b.usedSeats[cls] ?? const <String, int>{};

                  final row = secs.map((s) {
                    final cap = caps[s];
                    final u = used[s] ?? 0;
                    final left = (cap != null) ? (cap - u) : null;

                    if (cap == null && left == null) return s;                // just the section label
                    if (left == null) return '$s $cap';                        // capacity only
                    final color = (left > 0) ? Colors.black87 : Colors.red;   // highlight full
                    return RichText(
                      text: TextSpan(
                        style: const TextStyle(fontFamily: 'Poppins', color: Colors.black87),
                        children: [
                          TextSpan(text: '$s $cap '),
                          TextSpan(text: '(left $left)', style: TextStyle(color: color)),
                        ],
                      ),
                    );
                  }).toList();

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 140,
                          child: Text(cls, style: const TextStyle(fontFamily: 'Poppins', color: Colors.black54)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Wrap(
                            spacing: 14,
                            runSpacing: 6,
                            children: row
                                .map((w) => (w is Widget)
                                    ? w
                                    : Text(w.toString(), style: const TextStyle(fontFamily: 'Poppins')))
                                .toList(),
                          ),
                        ),
                      ],
                    ),
                  );
                }),

              _kv('Created', _fmtTsLocal(b.createdAt)),
              _kv('Status', (b.active == true) ? 'Active' : 'Inactive'),
            ],
          ),
        );
      },
    );
  }

  // ---------------- data loader ----------------

  Future<_CampusBlock> _loadCampusBlock(String campusId) async {
    // IMPORTANT: select the correct column name: section_capacities (jsonb)
    final r = await SB.I
        .from('campus')
        .select(
          'name,type,address,phone,is_active,rooms_count,created_at,'
          'class_sections,section_capacities,sections,section_capacity'
        )
        .eq('id', campusId)
        .single();

    // class_sections: Map<String, List<String>>
    final Map<String, List<String>> classSections = {};
    final rawCS = r['class_sections'];
    if (rawCS is Map) {
      rawCS.forEach((k, v) {
        final key = k.toString();
        if (v is List) {
          classSections[key] = v.map((e) => e.toString()).toList();
        } else if (v is String) {
          final cleaned = v.replaceAll(RegExp(r'^\{|\}$'), '');
          classSections[key] =
              cleaned.split(',').map((x) => x.trim()).where((x) => x.isNotEmpty).toList();
        }
      });
    }

    // section_capacities: Map<String, Map<String, int>>
    final Map<String, Map<String, int>> sectionCaps = {};
    final rawCaps = r['section_capacities']; // <-- correct column
    if (rawCaps is Map) {
      rawCaps.forEach((cls, v) {
        final inner = <String, int>{};
        if (v is Map) {
          v.forEach((sec, cap) {
            final n = (cap is num) ? cap.toInt() : int.tryParse(cap.toString());
            if (n != null) inner[sec.toString()] = n;
          });
        }
        sectionCaps[cls.toString()] = inner;
      });
    }

    // optional live usage from campus_capacity_plan (if you have it)
    final used = <String, Map<String, int>>{};
    try {
      final rows = await SB.I
          .from('campus_capacity_plan')
          .select('class_label,section,used,capacity')
          .eq('campus_id', campusId);
      for (final row in (rows as List)) {
        final cls = (row['class_label'] ?? '').toString();
        final sec = (row['section'] ?? '').toString();
        final u = (row['used'] as num?)?.toInt() ?? 0;
        if (cls.isEmpty || sec.isEmpty) continue;
        used.putIfAbsent(cls, () => <String, int>{});
        used[cls]![sec] = u;
        // If capacity exists here and missing in JSON, fill it
        final capHere = (row['capacity'] as num?)?.toInt();
        if (capHere != null) {
          sectionCaps.putIfAbsent(cls, () => <String, int>{});
          sectionCaps[cls]!.putIfAbsent(sec, () => capHere);
        }
      }
    } catch (_) {
      // table might not exist — ignore
    }

    return _CampusBlock(
      type: r['type']?.toString(),
      address: r['address']?.toString(),
      phone: r['phone']?.toString(),
      active: r['is_active'] == true,
      rooms: (r['rooms_count'] as int?) ?? 0,
      createdAt: r['created_at'],
      classSections: classSections,
      sectionCapacities: sectionCaps,
      usedSeats: used,
    );
  }

  static BoxDecoration _card() => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 12, offset: Offset(0, 4))],
      );

  static Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(k, style: const TextStyle(fontFamily: 'Poppins', color: Colors.black54)),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(v, style: const TextStyle(fontFamily: 'Poppins'))),
        ],
      ),
    );
  }

  static String _fmtTsLocal(dynamic ts) {
    try {
      final d = ts is String ? DateTime.parse(ts) : (ts as DateTime);
      final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
      final ampm = d.hour >= 12 ? 'PM' : 'AM';
      final mm = d.minute.toString().padLeft(2, '0');
      const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
      return '${d.day.toString().padLeft(2, '0')}-${months[d.month - 1]}-${d.year} $h:$mm $ampm';
    } catch (_) {
      return '—';
    }
  }
}

// data holder for the about block
class _CampusBlock {
  _CampusBlock({
    required this.type,
    required this.address,
    required this.phone,
    required this.active,
    required this.rooms,
    required this.createdAt,
    required this.classSections,
    required this.sectionCapacities,
    required this.usedSeats,
  });

  final String? type, address, phone;
  final bool active;
  final int rooms;
  final dynamic createdAt;

  // {"1":["A","B","C"], "PG":["A"]}
  final Map<String, List<String>> classSections;

  // {"1":{"A":30,"B":30},"2":{"A":28}}  (from campus.section_capacities)
  final Map<String, Map<String, int>> sectionCapacities;

  // {"1":{"A":23,"B":30}}  (optional, from campus_capacity_plan.used)
  final Map<String, Map<String, int>> usedSeats;
}
