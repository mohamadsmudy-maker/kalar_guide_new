// lib/screens/admin/admin_today_card.dart
import 'package:flutter/material.dart';

import '../../config/app_colors.dart';
import '../../l10n/tr.dart';
import '../../services/admin_today_service.dart';
import '../../services/app_control.dart';
import 'admin_complaints.dart';
import 'admin_control_center.dart';
import 'admin_currency_stations.dart';
import 'admin_fuel_stations.dart';
import 'admin_incomplete_places.dart';
import 'admin_news.dart';
import 'admin_pharmacy_duty.dart';

/// ✅ «کاری ئەمڕۆ» لە سەرەوەی پانێڵی بەڕێوەبەر: چی کۆنە، چی ناتەواوە،
/// و هەر دێڕێک ڕاستەوخۆ شاشەی خۆی دەکاتەوە.
class AdminTodayCard extends StatefulWidget {
  const AdminTodayCard({super.key, required this.onOpen, this.refreshToken = 0, this.loader, this.now});

  final Future<void> Function(Widget screen) onOpen;

  /// هەر کاتێک بگۆڕێت، لیستەکە دووبارە دەهێنرێتەوە
  final int refreshToken;

  // بۆ تاقیکردنەوە
  final Future<TodaySnapshot> Function()? loader;
  final DateTime? now;

  @override
  State<AdminTodayCard> createState() => _AdminTodayCardState();
}

class _AdminTodayCardState extends State<AdminTodayCard> {
  TodaySnapshot? _data;
  bool _loading = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(AdminTodayCard old) {
    super.didUpdateWidget(old);
    if (old.refreshToken != widget.refreshToken) _load();
  }

  Future<void> _load() async {
    final id = ++_request;
    setState(() => _loading = true);
    TodaySnapshot data;
    try {
      data = await (widget.loader ?? AdminToday.load)();
    } catch (e) {
      debugPrint('⚠️ admin today: $e');
      data = const TodaySnapshot();
    }
    if (!mounted || id != _request) return;
    setState(() {
      _data = data;
      _loading = false;
    });
  }

  static ({IconData icon, String title}) _look(TodayTaskId id) => switch (id) {
        TodayTaskId.pharmacy => (icon: Icons.local_pharmacy_rounded, title: tr('دەرمانخانەی ئێشکگر')),
        TodayTaskId.fuel => (icon: Icons.local_gas_station_rounded, title: tr('نرخی سووتەمەنی')),
        TodayTaskId.currency => (icon: Icons.currency_exchange_rounded, title: tr('نرخی دراو')),
        TodayTaskId.complaints => (icon: Icons.assignment_late_rounded, title: tr('سکاڵاکان')),
        TodayTaskId.news => (icon: Icons.newspaper_rounded, title: tr('هەواڵەکان')),
        TodayTaskId.places => (icon: Icons.storefront_rounded, title: tr('زانیاری شوێنەکان')),
      };

  static Widget _screen(TodayTask t) => t.state == TodayTaskState.off
      ? const AdminControlCenterScreen(initialTab: 1)
      : switch (t.id) {
          TodayTaskId.pharmacy => const AdminPharmacyDutyScreen(),
          TodayTaskId.fuel => const AdminFuelStationsScreen(),
          TodayTaskId.currency => const AdminCurrencyStationsScreen(),
          TodayTaskId.complaints => const AdminComplaintsProScreen(),
          TodayTaskId.news => const AdminNewsScreen(),
          TodayTaskId.places => const AdminIncompletePlacesScreen(),
        };

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fg = dark ? Colors.white : AppColors.textPrimary;
    final sub = dark ? const Color(0xFFB4B7C3) : AppColors.textSecondary;
    final green = dark ? const Color(0xFF4ADE9F) : AppColors.green;
    final data = _data;
    final tasks = data == null
        ? const <TodayTask>[]
        : buildTodayTasks(data, feature: AppControl.state.value.feature, now: widget.now ?? DateTime.now());
    final counted = tasks
        .where((t) => t.state != TodayTaskState.off && t.state != TodayTaskState.unknown)
        .toList();
    final left = counted.where((t) => t.state == TodayTaskState.due).length;
    final unknown = tasks.any((t) => t.state == TodayTaskState.unknown);
    final failed = data != null && data.isEmpty;

    final String headline;
    if (data == null) {
      headline = tr('زانیارییەکان دەپشکنرێن...');
    } else if (failed) {
      headline = tr('زانیارییەکان نەهاتن. ئینتەرنێتەکەت بپشکنە');
    } else if (left > 0) {
      headline = trf('{0} کار ماوە', [left]);
    } else {
      headline = unknown ? tr('هەندێک زانیاری نەهات') : tr('هەموو کارەکانی ئەمڕۆ تەواون');
    }

    return Material(
      key: const ValueKey('admin-today'),
      color: dark ? const Color(0xFF1A1A22) : Colors.white,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 10),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Semantics(
                    header: true,
                    child: Text(tr('کاری ئەمڕۆ'),
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, height: 1.4, color: fg)),
                  ),
                  Text(headline,
                      key: const ValueKey('today-headline'),
                      style: TextStyle(
                          fontSize: 12.5,
                          height: 1.5,
                          fontWeight: FontWeight.w700,
                          color: data != null && !failed && left == 0 && !unknown ? green : sub)),
                ]),
              ),
              IconButton(
                tooltip: tr('نوێکردنەوە'),
                onPressed: _loading ? null : _load,
                icon: _loading
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2))
                    : Icon(Icons.refresh_rounded, color: sub),
              ),
            ]),
          ),
          if (!failed && counted.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (counted.length - left) / counted.length,
                  minHeight: 6,
                  color: green,
                  backgroundColor: dark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE8ECF2),
                ),
              ),
            ),
          if (!failed)
            for (final t in tasks) _TaskRow(task: t, look: _look(t.id), onTap: () => widget.onOpen(_screen(t))),
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.task, required this.look, required this.onTap});

  final TodayTask task;
  final ({IconData icon, String title}) look;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final grey = dark ? const Color(0xFFB4B7C3) : AppColors.textSecondary;
    final (Color color, IconData mark, String label) = switch (task.state) {
      TodayTaskState.due => (
          dark ? const Color(0xFFFF8A8A) : const Color(0xFFC62838),
          Icons.error_rounded,
          tr('پێویستە')
        ),
      TodayTaskState.soon => (
          dark ? const Color(0xFFFFC65C) : AppColors.orange,
          Icons.schedule_rounded,
          tr('بەم زووانە')
        ),
      TodayTaskState.done => (
          dark ? const Color(0xFF4ADE9F) : AppColors.green,
          Icons.check_circle_rounded,
          tr('تەواو')
        ),
      TodayTaskState.off => (grey, Icons.visibility_off_rounded, tr('کوژاوە')),
      TodayTaskState.unknown => (grey, Icons.cloud_off_rounded, tr('نەزانراو')),
    };
    return ListTile(
      key: ValueKey('today-${task.id.name}'),
      onTap: onTap,
      minTileHeight: 60,
      contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 0, 14, 0),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: color.withValues(alpha: dark ? 0.16 : 0.10),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(look.icon, color: color, size: 22),
      ),
      title: Text(look.title,
          style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              height: 1.4,
              color: dark ? Colors.white : AppColors.textPrimary)),
      subtitle: Text(task.detail, style: TextStyle(fontSize: 12, height: 1.5, color: grey)),
      trailing: Icon(mark, color: color, size: 22, semanticLabel: label),
    );
  }
}
