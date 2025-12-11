// lib/features/campuses/campuses_page.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:global_college/features/dashboard/dashboard_page.dart';
import '../../core/services/sb.dart';
import 'campus_detail_page.dart';

final campusesProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final rows = await SB.I
      .from('campus')
      .select('id,name,type,address,phone,is_active,rooms_count,created_at')
      .order('name');
  return (rows as List).cast<Map<String, dynamic>>();
});

class CampusesPage extends ConsumerStatefulWidget {
  const CampusesPage({super.key});
  @override
  ConsumerState<CampusesPage> createState() => _CampusesPageState();
}

class _CampusesPageState extends ConsumerState<CampusesPage> {
  final TextEditingController _search = TextEditingController();
  final Set<String> _selected = {};
  String _searchText = '';

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() => _searchText = _search.text.trim().toLowerCase()));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  // One place to handle “back to dashboard”
  void _goToDashboard(BuildContext context) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const DashboardPage()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(campusesProvider);

    return WillPopScope(
      // Android system back → Dashboard (clear stack)
      onWillPop: () async {
        _goToDashboard(context);
        return false; // we've handled it
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF9F9F9),
        appBar: AppBar(
          // App-bar back → Dashboard (clear stack)
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Back',
            onPressed: () => _goToDashboard(context),
          ),
          title: const Text('Campuses', style: TextStyle(fontFamily: 'Poppins')),
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          elevation: 0,
        ),
        body: data.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(16),
            child: SelectableText('Failed: $e', style: const TextStyle(color: Colors.red)),
          ),
          data: (rows) {
            final filtered = rows.where((r) {
              if (_searchText.isEmpty) return true;
              bool hit(String k) => (r[k] ?? '').toString().toLowerCase().contains(_searchText);
              return hit('name') || hit('type') || hit('address') || hit('phone') || hit('id');
            }).toList();

            final total = rows.length;
            final totalSchools = rows.where((r) => r['type'] == 'School').length;
            final totalAcademies = rows.where((r) => r['type'] == 'Academy').length;

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
              child: Column(
                children: [
                  Row(
                    children: [
                      _StatCard(title: 'Total Campuses', value: '$total', icon: Icons.apartment_outlined),
                      const SizedBox(width: 16),
                      _StatCard(title: 'Total Schools', value: '$totalSchools', icon: Icons.school_outlined),
                      const SizedBox(width: 16),
                      _StatCard(title: 'Total Academies', value: '$totalAcademies', icon: Icons.account_balance_outlined),
                      const Spacer(),
                      _StatCard(title: 'Selections', value: '${_selected.length}', icon: Icons.check_box_outlined),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Toolbar
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: _card(),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 460,
                          child: TextField(
                            controller: _search,
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.search),
                              hintText: 'Search by Text or ID',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              filled: true,
                              fillColor: Colors.white,
                            ),
                          ),
                        ),
                        const Spacer(),
                        OutlinedButton.icon(
                          onPressed: _selected.isEmpty ? null : () => _confirmDeleteMany(context),
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: const Text('Delete'),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          onPressed: () => _openUpsert(context),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Add'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1F2A61),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            elevation: 0,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Table
                  Container(
                    width: double.infinity,
                    decoration: _card(),
                    child: Column(
                      children: [
                        const SizedBox(height: 8),
                        const _HeaderRow(),
                        const Divider(height: 1),
                        ...filtered.map((r) => _CampusRow(
                              row: r,
                              selected: _selected.contains(r['id']),
                              onToggle: (v) =>
                                  setState(() => v ? _selected.add(r['id']) : _selected.remove(r['id'])),
                              onView: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => CampusDetailPage(
                                    campusId: r['id'] as String,
                                    campusName: r['name'] ?? '',
                                    campusType: r['type'] ?? 'School',
                                  ),
                                ),
                              ),
                              onEdit: () => _openUpsert(context, existing: r),
                            )),
                        if (filtered.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(24),
                            child: Text('No campuses found',
                                style: TextStyle(fontFamily: 'Poppins', color: Colors.black54)),
                          ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _openUpsert(BuildContext context, {Map<String, dynamic>? existing}) {
    showDialog(
      context: context,
      builder: (_) => _UpsertCampusDialog(
        existing: existing,
        onSaved: () {
          ref.invalidate(campusesProvider);
          setState(() => _selected.clear());
        },
      ),
    );
  }

  Future<void> _confirmDeleteMany(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete selected?'),
        content: Text('This will delete ${_selected.length} campus(es). This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      for (final id in _selected) {
        await SB.I.from('campus').delete().eq('id', id);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Deleted ${_selected.length} campus(es).')),
        );
      }
      ref.invalidate(campusesProvider);
      setState(() => _selected.clear());
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Delete failed: $e')));
      }
    }
  }

  BoxDecoration _card() => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 12, offset: Offset(0, 4))],
      );
}

// ========== list UI bits ==========

class _StatCard extends StatelessWidget {
  const _StatCard({required this.title, required this.value, required this.icon});
  final String title;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        height: 84,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 12, offset: Offset(0, 4))],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Container(
              height: 48, width: 48,
              decoration: BoxDecoration(color: const Color(0xFFEFF3FF), borderRadius: BorderRadius.circular(10)),
              child: Icon(icon),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value, style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 18)),
                  const SizedBox(height: 2),
                  Text(title, style: const TextStyle(fontFamily: 'Poppins', color: Colors.black54, fontSize: 12.5)),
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
    const s = TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600, color: Color(0xFF111827));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Row(
        children: const [
          SizedBox(width: 40),
          _Cell(width: 120, child: Text('ID', style: s)),
          _Cell(width: 220, child: Text('Campus Name', style: s)),
          _Cell(width: 110, child: Text('Type', style: s)),
          _Cell(width: 170, child: Text('Address', style: s)),
          _Cell(width: 150, child: Text('Phone', style: s)),
          _Cell(width: 110, child: Text('Rooms', style: s)),
          _Cell(width: 170, child: Text('Created At', style: s)),
          _Cell(width: 120, child: Text('Status', style: s)),
          Expanded(child: Align(alignment: Alignment.center, child: Text('Actions', style: s))),
        ],
      ),
    );
  }
}

class _CampusRow extends StatelessWidget {
  const _CampusRow({
    required this.row, required this.selected, required this.onToggle, required this.onView, required this.onEdit,
  });

  final Map<String, dynamic> row;
  final bool selected;
  final ValueChanged<bool> onToggle;
  final VoidCallback onView;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final fullId = (row['id'] as String?) ?? '—';
    final idDisplay = _shortId(fullId);
    final createdAt = _fmtTs(row['created_at']);
    final status = (row['is_active'] == true) ? 'Active' : 'Inactive';

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              SizedBox(width: 40, child: Checkbox(value: selected, onChanged: (v) => onToggle(v ?? false))),
              _Cell(
                width: 120,
                child: Tooltip(
                  message: fullId,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(idDisplay, maxLines: 1, overflow: TextOverflow.ellipsis, softWrap: false),
                      ),
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: const Icon(Icons.copy, size: 16),
                        tooltip: 'Copy ID',
                        onPressed: fullId == '—' ? null : () => _copyToClipboard(context, fullId, label: 'Campus ID copied'),
                      ),
                    ],
                  ),
                ),
              ),
              _Cell(width: 220, child: Text(row['name'] ?? '')),
              _Cell(width: 110, child: Text(row['type'] ?? '—')),
              _Cell(width: 170, child: Text((row['address'] ?? '—').toString())),
              _Cell(width: 150, child: Text((row['phone'] ?? '—').toString())),
              _Cell(width: 110, child: Text('${row['rooms_count'] ?? 0}')),
              _Cell(width: 170, child: Text(createdAt)),
              _Cell(width: 120, child: _StatusBadge(status)),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: onView,
                        icon: const Icon(Icons.visibility_outlined, size: 18),
                        label: const Text('View'),
                        style: _rowBtnStyle(),
                      ),
                      OutlinedButton.icon(
                        onPressed: onEdit,
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Edit'),
                        style: _rowBtnStyle(),
                      ),
                    ],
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

  ButtonStyle _rowBtnStyle() => OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFF1F2A61),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        side: const BorderSide(color: Color(0xFFE5E7EB)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      );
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

class _StatusBadge extends StatelessWidget {
  const _StatusBadge(this.v, {super.key});
  final String v;
  @override
  Widget build(BuildContext context) {
    final vv = v.toLowerCase();
    Color bg, fg;
    if (vv.contains('active')) { bg = const Color(0xFFE6F4EA); fg = const Color(0xFF1E7A3D); }
    else { bg = const Color(0xFFFCE8E6); fg = const Color(0xFFB3261E); }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(v, style: const TextStyle(color: Colors.black87, fontFamily: 'Poppins', fontSize: 12.5, fontWeight: FontWeight.w600)),
    );
  }
}

// ========== Upsert dialog (with per-class sections + per-section capacities) ==========

class _UpsertCampusDialog extends ConsumerStatefulWidget {
  final Map<String, dynamic>? existing;
  final VoidCallback? onSaved;
  const _UpsertCampusDialog({this.existing, this.onSaved});

  @override
  ConsumerState<_UpsertCampusDialog> createState() => _UpsertCampusDialogState();
}

// helper model for the dialog
class _ClassCfg {
  _ClassCfg(this.label, {String? sections})
      : controller = TextEditingController(text: sections ?? '');
  final String label; // "PG", "Nursery", "Montessori", "1".."12"
  final TextEditingController controller;

  List<String> get parsed {
    final parts = controller.text
        .split(',')
        .map((s) => s.trim().toUpperCase())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();
    parts.sort();
    return parts;
  }
}

class _UpsertCampusDialogState extends ConsumerState<_UpsertCampusDialog> {
  final _form = GlobalKey<FormState>();
  late TextEditingController _name, _rooms, _address, _phone, _sections, _sectionCap;
  String _type = 'School';
  bool _active = true;

  bool _pg = false, _nursery = false, _montessori = false;
  int _from = 1;
  int _to = 12;

  final List<_ClassCfg> _classRows = [];

  /// per-section capacities {class: {section: cap}}
  final Map<String, Map<String, int>> _caps = {};

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;

    _name    = TextEditingController(text: ex?['name'] ?? '');
    _rooms   = TextEditingController(text: '${ex?['rooms_count'] ?? 0}');
    _address = TextEditingController(text: ex?['address'] ?? '');
    _phone   = TextEditingController(text: ex?['phone'] ?? '');
    _type    = ex?['type'] ?? 'School';
    _active  = ex?['is_active'] ?? true;

    _from = (ex?['classes_from'] as int?) ?? 1;
    _to   = (ex?['classes_to'] as int?) ?? 12;

    _sections   = TextEditingController(text: 'A,B,C');
    _sectionCap = TextEditingController(text: '${ex?['section_capacity'] ?? 30}');

    final cs = ex?['class_sections'];
    if (cs is Map) {
      _pg         = cs.containsKey('PG');
      _nursery    = cs.containsKey('Nursery');
      _montessori = cs.containsKey('Montessori');

      final nums = cs.keys
          .where((k) => int.tryParse(k.toString()) != null)
          .map((k) => int.parse(k.toString()))
          .toList()
        ..sort();
      if (nums.isNotEmpty) {
        _from = nums.first;
        _to   = nums.last;
      }
    }

    final exCaps = ex?['section_capacities'];
    if (exCaps is Map) {
      exCaps.forEach((k, v) {
        final cl = k.toString();
        final map = <String, int>{};
        if (v is Map) {
          v.forEach((sk, sv) {
            final sec = sk.toString();
            final val = int.tryParse(sv.toString()) ?? 0;
            map[sec] = val;
          });
        }
        _caps[cl] = map;
      });
    }

    _rebuildClassRows(initial: cs);
  }

  void _rebuildClassRows({Map<dynamic, dynamic>? initial}) {
    _classRows.clear();

    final labels = <String>[];
    if (_pg) labels.add('PG');
    if (_nursery) labels.add('Nursery');
    if (_montessori) labels.add('Montessori');
    if (_to >= _from) {
      for (var i = _from; i <= _to; i++) {
        labels.add('$i');
      }
    }

    for (final l in labels) {
      String? preset;
      if (initial != null && initial[l] != null) {
        final v = initial[l];
        if (v is List) {
          preset = v.map((e) => e.toString()).join(',');
        } else if (v is String) {
          preset = v;
        }
      } else {
        preset = 'A,B,C';
      }
      _classRows.add(_ClassCfg(l, sections: preset));
    }

    _syncCapsWithSections();
    setState(() {});
  }

  void _syncCapsWithSections() {
    final defaultCap = int.tryParse(_sectionCap.text.trim()) ?? 0;

    for (final cfg in _classRows) {
      final cls = cfg.label;
      final secs = cfg.parsed;
      final map = _caps.putIfAbsent(cls, () => <String, int>{});
      map.removeWhere((k, _) => !secs.contains(k));
      for (final s in secs) {
        map.putIfAbsent(s, () => defaultCap);
      }
    }

    final currentLabels = _classRows.map((c) => c.label).toSet();
    _caps.removeWhere((k, _) => !currentLabels.contains(k));
  }

  @override
  Widget build(BuildContext context) {
    final rooms = int.tryParse(_rooms.text.trim()) ?? 0;
    final requiredRooms = _classRows.fold<int>(0, (sum, c) => sum + c.parsed.length);

    int totalCapacity = 0;
    if (_caps.isNotEmpty) {
      for (final m in _caps.values) {
        for (final v in m.values) {
          totalCapacity += v;
        }
      }
    } else {
      final maxPerSection = int.tryParse(_sectionCap.text.trim()) ?? 0;
      totalCapacity = requiredRooms * maxPerSection;
    }

    return AlertDialog(
      title: Text(widget.existing == null ? 'Add Campus' : 'Edit Campus'),
      content: SizedBox(
        width: 680,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Name', prefixIcon: Icon(Icons.apartment_outlined)),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: _type,
                decoration: const InputDecoration(labelText: 'Type', prefixIcon: Icon(Icons.category_outlined)),
                items: const [
                  DropdownMenuItem(value: 'School', child: Text('School')),
                  DropdownMenuItem(value: 'Academy', child: Text('Academy')),
                  DropdownMenuItem(value: 'Both', child: Text('Both')),
                ],
                onChanged: (v) => setState(() => _type = v ?? 'School'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _rooms,
                decoration: const InputDecoration(labelText: 'Rooms Count', prefixIcon: Icon(Icons.meeting_room_outlined)),
                keyboardType: TextInputType.number,
                validator: (v) {
                  final n = int.tryParse((v ?? '').trim());
                  if (n == null || n < 0) return 'Invalid number';
                  return null;
                },
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),

              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 10, runSpacing: 4,
                  children: [
                    FilterChip(
                      label: const Text('Playgroup'),
                      selected: _pg,
                      onSelected: (v) { _pg = v; _rebuildClassRows(); },
                    ),
                    FilterChip(
                      label: const Text('Nursery'),
                      selected: _nursery,
                      onSelected: (v) { _nursery = v; _rebuildClassRows(); },
                    ),
                    FilterChip(
                      label: const Text('Montessori'),
                      selected: _montessori,
                      onSelected: (v) { _montessori = v; _rebuildClassRows(); },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: _from,
                      decoration: const InputDecoration(labelText: 'Classes From'),
                      items: _classItems(),
                      onChanged: (v) { _from = v ?? 1; _rebuildClassRows(); },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: _to,
                      decoration: const InputDecoration(labelText: 'Classes To'),
                      items: _classItems(),
                      onChanged: (v) { _to = v ?? 12; _rebuildClassRows(); },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              Align(
                alignment: Alignment.centerLeft,
                child: Text('Sections per class (edit capacities per section)', style: Theme.of(context).textTheme.bodyMedium),
              ),
              const SizedBox(height: 8),
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F7F7),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: _classRows.isEmpty
                      ? [const Text('Select classes (PG/Nursery/Montessori and/or numeric range)')]
                      : _classRows.map((cfg) {
                          final secs = cfg.parsed;
                          final count = secs.length;
                          final capSum = _caps[cfg.label]?.values.fold<int>(0, (s, v) => s + v) ?? 0;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                SizedBox(width: 110, child: Text(cfg.label, style: const TextStyle(fontFamily: 'Poppins'))),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: cfg.controller,
                                    decoration: const InputDecoration(
                                      hintText: 'e.g., A,B,C',
                                      prefixIcon: Icon(Icons.view_week_outlined),
                                      isDense: true,
                                    ),
                                    onChanged: (_) {
                                      _syncCapsWithSections();
                                      setState(() {});
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE8F0FE),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text('$count sec.'),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton.icon(
                                  onPressed: secs.isEmpty ? null : () => _editCapsForClass(context, cfg.label, secs),
                                  icon: const Icon(Icons.speed_outlined, size: 18),
                                  label: Text('Capacities • $capSum'),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                ),
              ),

              const SizedBox(height: 10),

              TextFormField(
                controller: _sectionCap,
                decoration: const InputDecoration(
                  labelText: 'Default Max Students per Section',
                  helperText: 'Used when creating new sections or where a per-section value is not set.',
                  prefixIcon: Icon(Icons.people_alt_outlined),
                ),
                keyboardType: TextInputType.number,
                validator: (v) {
                  final n = int.tryParse((v ?? '').trim());
                  if (n == null || n <= 0) return 'Enter a positive number';
                  return null;
                },
                onChanged: (_) {
                  _syncCapsWithSections();
                  setState(() {});
                },
              ),
              const SizedBox(height: 6),

              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Requires $requiredRooms room(s) • Total capacity: $totalCapacity',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12.5,
                    color: (requiredRooms > rooms) ? Colors.red : Colors.black54,
                  ),
                ),
              ),
              const SizedBox(height: 10),

              TextFormField(
                controller: _address,
                decoration: const InputDecoration(labelText: 'Address', prefixIcon: Icon(Icons.place_outlined)),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _phone,
                decoration: const InputDecoration(labelText: 'Phone', prefixIcon: Icon(Icons.call_outlined)),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                title: const Text('Active'),
                value: _active,
                onChanged: (v) => setState(() => _active = v),
                contentPadding: EdgeInsets.zero,
              ),
            ]),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _saving ? null : () => _saveWithCheck(context), child: Text(_saving ? 'Saving...' : 'Save')),
      ],
    );
  }

  List<DropdownMenuItem<int>> _classItems() =>
      List.generate(12, (i) => i + 1).map((v) => DropdownMenuItem(value: v, child: Text('$v'))).toList();

  Future<void> _editCapsForClass(BuildContext context, String classLabel, List<String> sections) async {
    final defaultCap = int.tryParse(_sectionCap.text.trim()) ?? 0;
    final map = _caps.putIfAbsent(classLabel, () => <String, int>{});
    for (final s in sections) {
      map.putIfAbsent(s, () => defaultCap);
    }
    final ctrls = <String, TextEditingController>{
      for (final s in sections) s: TextEditingController(text: '${map[s] ?? defaultCap}')
    };

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Capacities • Class $classLabel'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: sections.map((s) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextField(
                  controller: ctrls[s],
                  decoration: InputDecoration(
                    labelText: 'Section $s',
                    prefixIcon: const Icon(Icons.people_outline),
                  ),
                  keyboardType: TextInputType.number,
                ),
              );
            }).toList(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );

    if (ok == true) {
      for (final s in sections) {
        final n = int.tryParse((ctrls[s]?.text ?? '').trim());
        map[s] = (n == null || n <= 0) ? defaultCap : n;
      }
      setState(() {});
    }
  }

  Future<void> _saveWithCheck(BuildContext context) async {
    if (!(_form.currentState?.validate() ?? false)) return;

    final rooms = int.tryParse(_rooms.text.trim()) ?? 0;

    final Map<String, List<String>> classSections = {};
    for (final cfg in _classRows) {
      final arr = cfg.parsed;
      if (arr.isNotEmpty) classSections[cfg.label] = arr;
    }

    final requiredRooms = classSections.values.fold<int>(0, (s, arr) => s + arr.length);
    if (requiredRooms > rooms) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Not enough rooms: need $requiredRooms but only $rooms available')),
      );
      return;
    }

    _syncCapsWithSections();

    final payload = {
      'name': _name.text.trim(),
      'type': _type,
      'rooms_count': rooms,
      'address': _address.text.trim(),
      'phone': _phone.text.trim(),
      'is_active': _active,
      'classes_from': _from,
      'classes_to': _to,
      'sections': _sections.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
      'section_capacity': int.tryParse(_sectionCap.text.trim()) ?? 0,
      'class_sections': classSections,
      'section_capacities': _caps,
    };

    _saving = true;
    setState(() {});
    try {
      if (widget.existing == null) {
        await SB.I.from('campus').insert(payload);
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Campus added')));
      } else {
        await SB.I.from('campus').update(payload).eq('id', widget.existing!['id']);
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Campus updated')));
      }
      widget.onSaved?.call();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Save failed: $e')));
      }
    } finally {
      if (mounted) { _saving = false; setState(() {}); }
    }
  }
}

// ========== helpers ==========

String _shortId(String? id) {
  if (id == null || id.isEmpty) return '—';
  final s = id.replaceAll('-', '');
  if (s.length <= 12) return id;
  return '${s.substring(0, 8)}…${s.substring(s.length - 4)}';
}

Future<void> _copyToClipboard(BuildContext context, String text, {String label = 'Copied'}) async {
  await Clipboard.setData(ClipboardData(text: text));
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(label)));
}

String _fmtTs(dynamic ts) {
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
