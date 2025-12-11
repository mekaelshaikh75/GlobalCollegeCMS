// lib/features/dashboard/dashboard_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/sb.dart';
import '../../core/models/dashboard_providers.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Auth/User helpers
// ─────────────────────────────────────────────────────────────────────────────

/// Signed-in Supabase user
final currentUserProvider = Provider<User?>((ref) {
  return SB.I.auth.currentUser;
});

/// Pull a friendly name to show in the sidebar (from public.app_user or auth.email fallback)
final displayNameProvider = FutureProvider<String>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return 'Guest';
  // Try app_user.full_name; otherwise use email prefix
  try {
    final r = await SB.I
        .from('app_user')
        .select('full_name')
        .eq('auth_user_id', user.id)
        .maybeSingle();
    final name = (r?['full_name'] as String?)?.trim();
    if (name != null && name.isNotEmpty) return name;
  } catch (_) {}
  return user.email?.split('@').first ?? 'User';
});

// ─────────────────────────────────────────────────────────────────────────────
// Page
// ─────────────────────────────────────────────────────────────────────────────

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Sidebar(),
            VerticalDivider(width: 1, color: cs.outlineVariant),
            // Main content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top app title bar
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    child: Row(
                      children: [
                        Text(
                          'Global College Admin',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const Spacer(),
                        const Icon(Icons.account_circle_outlined, size: 26),
                      ],
                    ),
                  ),

                  // Filters row
                  const _FiltersRow(),

                  // 2×2 grid that fills the page from here down
                  const Expanded(child: _MetricsGrid()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Sidebar  (only Super Admin sees "Campuses")
// ─────────────────────────────────────────────────────────────────────────────
class _Sidebar extends ConsumerWidget {
  const _Sidebar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final name = ref.watch(displayNameProvider);
    final loc  = GoRouterState.of(context).uri.toString();
    final isSuperAV = ref.watch(superAdminCachedProvider); // still used for badge only

    Widget navItem(IconData icon, String label, {bool selected=false, VoidCallback? onTap, bool disabled=false}) {
      final fg = selected ? cs.primary : cs.onSurfaceVariant;
      final bg = selected ? cs.primary.withOpacity(0.08) : Colors.transparent;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: disabled ? null : onTap,
          child: Opacity(
            opacity: disabled ? 0.45 : 1,
            child: Container(
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(children: [
                Icon(icon, size: 20, color: fg),
                const SizedBox(width: 12),
                Expanded(child: Text(label, style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: fg, fontWeight: selected ? FontWeight.w600 : FontWeight.w500))),
              ]),
            ),
          ),
        ),
      );
    }

    return Container(
      width: 240,
      color: cs.surface,
      child: Column(
        children: [
          // user panel
          Padding(
            padding: const EdgeInsets.fromLTRB(16,16,16,12),
            child: Row(children: [
              CircleAvatar(radius: 18, backgroundColor: cs.primary.withOpacity(0.12),
                child: Icon(Icons.person, color: cs.primary)),
              const SizedBox(width:10),
              Expanded(child: name.when(
                data: (n)=>Text(n, maxLines:1, overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                loading: ()=>const SizedBox(height:16,width:16,child: CircularProgressIndicator(strokeWidth:2)),
                error: (_,__)=>const Text('User'),
              )),
              Padding(
                padding: const EdgeInsets.only(left:6),
                child: isSuperAV.when(
                  data: (ok)=>Icon(ok?Icons.verified_user:Icons.lock_outline, size:18, color: ok?cs.primary:cs.outline),
                  loading: ()=>const SizedBox(height:16,width:16,child: CircularProgressIndicator(strokeWidth:2)),
                  error: (_,__)=>const Icon(Icons.error_outline, size:18),
                ),
              ),
            ]),
          ),
          const Divider(height:1),

          Expanded(
            child: ListView(padding: const EdgeInsets.symmetric(vertical:8), children: [
              navItem(Icons.dashboard_customize_rounded,'Overview', selected: loc=='/', onTap: ()=>context.go('/')),
              navItem(Icons.holiday_village_outlined,'Admissions', selected: loc.startsWith('/admissions'), onTap: ()=>context.go('/admissions')),

              // Campuses: always visible now
              navItem(
                Icons.apartment_outlined,
                'Campuses',
                selected: loc.startsWith('/campuses'),
                onTap: () => context.go('/campuses'),
              ),

              navItem(Icons.school_outlined,'Students'),
              navItem(Icons.badge_outlined,'Faculty'),
              navItem(Icons.attach_money_outlined,'Accounts'),
              navItem(Icons.receipt_long_outlined,'Expenses'),
              navItem(Icons.account_tree_outlined,'Programs'),
              navItem(Icons.view_agenda_outlined,'Sections'),
              navItem(Icons.group_outlined,'Teachers'),
            ]),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(12,6,12,16),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.logout, size:18),
                label: const Text('Logout'),
                onPressed: () async {
                  await SB.I.auth.signOut();
                  if (context.mounted) context.go('/login');
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//— Filters row (Campus dropdown + program chips)
// ─────────────────────────────────────────────────────────────────────────────

class _FiltersRow extends ConsumerWidget {
  const _FiltersRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;

    final isSuper = ref.watch(isSuperAdminProvider);
    final campuses = ref.watch(campusListProvider);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          // Campus dropdown
          campuses.when(
            data: (list) {
              final selected = ref.watch(selectedCampusIdProvider);
              final items = <DropdownMenuItem<String?>>[];

              final superOk = true;
              if (superOk) {
                items.add(const DropdownMenuItem(
                    value: null, child: Text('All campuses')));
              }
              for (final c in list) {
                items.add(DropdownMenuItem(
                  value: c['id'] as String,
                  child: Text(c['name'] as String),
                ));
              }

              return ConstrainedBox(
                constraints:
                    const BoxConstraints.tightFor(width: 260, height: 44),
                child: DropdownButtonFormField<String?>(
                  value: selected,
                  items: items,
                  onChanged: (v) =>
                      ref.read(selectedCampusIdProvider.notifier).state = v,
                  borderRadius: BorderRadius.circular(12),
                  icon: const Icon(Icons.keyboard_arrow_down_rounded),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.location_city_outlined),
                    labelText: 'Campus',
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              );
            },
            loading: () => const SizedBox(
              width: 260,
              height: 44,
              child: Center(child: LinearProgressIndicator(minHeight: 2)),
            ),
            error: (e, _) =>
                Text('Campuses: $e', style: TextStyle(color: cs.error)),
          ),

          // Program chips
          const _ProgramChips(),
        ],
      ),
    );
  }
}

class _ProgramChips extends ConsumerWidget {
  const _ProgramChips();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sel = ref.watch(selectedProgramProvider);
    void pick(ProgramFilter v) =>
        ref.read(selectedProgramProvider.notifier).state = v;

    Widget chip(String label, ProgramFilter v) {
      return ChoiceChip(
        label: Text(label),
        selected: sel == v,
        onSelected: (_) => pick(v),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        chip('All', ProgramFilter.all),
        const SizedBox(width: 8),
        chip('School', ProgramFilter.school),
        const SizedBox(width: 8),
        chip('Academy', ProgramFilter.academy),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 2×2 metrics grid that fills all remaining vertical space
// ─────────────────────────────────────────────────────────────────────────────

class _MetricsGrid extends ConsumerWidget {
  const _MetricsGrid();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metrics = ref.watch(dashboardMetricsProvider);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: metrics.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Failed to load metrics: $e')),
        data: (m) {
          final admissions = m['admissions'] as num? ?? 0;
          final students = m['students'] as num? ?? 0;
          final faculty = m['faculty'] as num? ?? 0;
          final revenue = m['revenue'] as num? ?? 0;

          // Compute aspect so we get exactly 2 rows filling the height
          return LayoutBuilder(
            builder: (context, c) {
              const hGap = 16.0;
              const vGap = 16.0;
              final w = c.maxWidth;
              final h = c.maxHeight;
              final tileW = (w - hGap) / 2;
              final tileH = (h - vGap) / 2;
              final aspect = tileW / tileH;

              return GridView(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: hGap,
                  mainAxisSpacing: vGap,
                  childAspectRatio: aspect,
                ),
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _MetricTile(
                    icon: Icons.account_balance,
                    title: 'Admissions',
                    value: _fmt(admissions),
                    dark: false,
                  ),
                  _MetricTile(
                    icon: Icons.school,
                    title: 'Students',
                    value: _fmt(students),
                    dark: true,
                  ),
                  _MetricTile(
                    icon: Icons.badge,
                    title: 'Faculty',
                    value: _fmt(faculty),
                    dark: false,
                  ),
                  _MetricTile(
                    icon: Icons.attach_money,
                    title: 'Revenue',
                    value: _currency(revenue),
                    dark: true,
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  String _fmt(num n) => n.toStringAsFixed(0);
  String _currency(num n) {
    if (n >= 1e6) return '\$${(n / 1e6).toStringAsFixed(1)}M';
    if (n >= 1e3) return '\$${(n / 1e3).toStringAsFixed(1)}K';
    return '\$${n.toStringAsFixed(0)}';
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.title,
    required this.value,
    this.dark = false,
  });

  final IconData icon;
  final String title;
  final String value;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = dark ? const Color(0xFF1D2A6C) : cs.primary.withOpacity(0.10);
    final fg = dark ? Colors.white : cs.onSurface;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg),
          const SizedBox(height: 10),
          Text(
            value,
            style: Theme.of(context)
                .textTheme
                .headlineMedium
                ?.copyWith(color: fg, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: fg.withOpacity(0.9)),
          ),
        ],
      ),
    );
  }
}
