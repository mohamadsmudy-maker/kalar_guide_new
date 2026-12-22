// lib/screens/admin/admin_vendor_requests.dart
import '../../utils/db_errors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../l10n/tr.dart';

/// 👑 شاشەی داواکارییەکانی ئەدمین (Vendor Requests) — ULTRA PRO MAX
class AdminVendorRequestsScreen extends StatefulWidget {
  const AdminVendorRequestsScreen({super.key});

  @override
  State<AdminVendorRequestsScreen> createState() =>
      _AdminVendorRequestsScreenState();
}

class _AdminVendorRequestsScreenState extends State<AdminVendorRequestsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  List<Map<String, dynamic>> _pendingRequests = [];
  List<Map<String, dynamic>> _approvedRequests = [];

  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _fetchData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ═══════════════════════════════════════════════════════════
  // 📡 هێنانی داتا لە Supabase
  // ═══════════════════════════════════════════════════════════
  /// 🔐 بە ناو، نەک `*`: هاشی پاسۆرد هەرگیز نایەتە مۆبایل
  static const String _columns = 'id, name, phone, role, is_approved, store_id, created_at';

  Future<void> _fetchData() async {
    // نوێکردنەوەی بێدەنگ: لیستەکە لە شوێنی خۆی دەمێنێت (نایەتەوە سەرەتا).
    // شاشەی چاوەڕوانی تەنها یەکەم جار (_isLoading بە true دەست پێدەکات).
    try {
      // ١. هێنانی ئەو داواکاریانەی چاوەڕوانی پەسەندکردنن
      // ⭐ گۆڕدرا بۆ is_approved و role = 'vendor'
      final pendingRes = await Supabase.instance.client
          .from('app_users')
          .select(_columns)
          .eq('is_approved', false)
          .inFilter('role', ['vendor', 'vendor_pending'])
          .order('created_at', ascending: false);

      // ٢. هێنانی ئەو ئەدمنانەی پەسەند کراون
      // پەسەندکراوەکان + ئەوانەی ڕاگیراون (role = vendor_suspended)
      final approvedRes = (await Supabase.instance.client
              .from('app_users')
              .select(_columns)
              .inFilter('role', ['vendor', vendorSuspended])
              .order('created_at', ascending: false) as List)
          .where((u) => u['is_approved'] == true || u['role'] == vendorSuspended)
          .toList();

      if (mounted) {
        setState(() {
          _pendingRequests = List<Map<String, dynamic>>.from(pendingRes);
          _approvedRequests = List<Map<String, dynamic>>.from(approvedRes);
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Fetch requests error: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        _showSnackBar(trf('هەڵە لە هێنانی داتا: {0}', [e]), const Color(0xFFDC3545));
      }
    }
  }

  // ═══════════════════════════════════════════════════════════
  // ✅ پەسەندکردن (Approve)
  // ═══════════════════════════════════════════════════════════
  Future<void> _approveRequest(int userId, String name) async {
    try {
      expectChanged(await Supabase.instance.client.from('app_users').update({
        'is_approved': true, // ⭐ چارەسەرکرا: ناوی کۆلۆمەکە گۆڕدرا
        'role': 'vendor',
      }).eq('id', userId).select('id'));

      if (mounted) {
        _showSnackBar(trf('بەڕێوبەرایەتی {0} پەسەند کرا ✅', [name]), const Color(0xFF0C8466));
        _fetchData(); // نوێکردنەوەی لیستەکە بۆ ئەوەی بچێتە تابی دووەم
      }
    } catch (e) {
      if (mounted) _showSnackBar(trf('هەڵە لە پەسەندکردن: {0}', [e]), const Color(0xFFDC3545));
    }
  }

  // ═══════════════════════════════════════════════════════════
  // ⏸️ ڕاگرتن / چالاککردنەوە
  // ═══════════════════════════════════════════════════════════
  /// ڕاگیراو: هیچ مافێکی ڤێندەری نییە (نە هەواڵ، نە نرخ). دانیشتنە کراوەکانی
  /// خۆکار دادەبەزێنرێن (trigger ـی app_sessions_sync).
  static const String vendorSuspended = 'vendor_suspended';

  Future<void> _setActive(Map<String, dynamic> user, bool active) async {
    final name = '${user['name'] ?? ''}';
    if (!active) {
      final ok = await _showConfirmDialog(
        'ڕاگرتنی ئەکاونت',
        trf('«{0}» ناتوانێت هیچ هەواڵ و زانیارییەک بڵاو بکاتەوە تا دووبارە چالاکی دەکەیتەوە. دڵنیایت؟', [name]),
      );
      if (!ok) return;
    }
    try {
      expectChanged(await Supabase.instance.client.from('app_users').update({
        'role': active ? 'vendor' : vendorSuspended,
        'is_approved': active,
      }).eq('id', user['id']).select('id'));
      if (!mounted) return;
      _showSnackBar(
        active ? trf('«{0}» چالاک کرایەوە ✅', [name]) : trf('«{0}» ڕاگیرا ⏸️', [name]),
        active ? const Color(0xFF0C8466) : const Color(0xFFAD5F1C),
      );
      _fetchData();
    } catch (e) {
      if (mounted) _showSnackBar(trf('هەڵەیەک ڕوویدا: {0}', [e]), const Color(0xFFDC3545));
    }
  }

  Future<void> _deleteUser(Map<String, dynamic> user) async {
    final name = '${user['name'] ?? ''}';
    final ok = await _showConfirmDialog(
      'سڕینەوەی ئەکاونت',
      trf('ئەکاونتی «{0}» بە تەواوی دەسڕێتەوە و دەبێت دووبارە تۆمار بکاتەوە. هەواڵە بڵاوکراوەکانی نەسڕێنەوە. دڵنیایت؟', [name]),
    );
    if (!ok) return;
    try {
      expectChanged(await Supabase.instance.client.from('app_users').delete().eq('id', user['id']).select('id'));
      if (!mounted) return;
      _showSnackBar(trf('ئەکاونتی «{0}» سڕایەوە', [name]), const Color(0xFFDC3545));
      _fetchData();
    } catch (e) {
      if (mounted) _showSnackBar(trf('هەڵەیەک ڕوویدا: {0}', [e]), const Color(0xFFDC3545));
    }
  }

  // ═══════════════════════════════════════════════════════════
  // ❌ ڕەتکردنەوە (Reject)
  // ═══════════════════════════════════════════════════════════
  Future<void> _rejectRequest(int userId, String name) async {
    bool confirm = await _showConfirmDialog(
      'ڕەتکردنەوەی داواکاری',
      trf('ئایا دڵنیایت لە ڕەتکردنەوە یان سڕینەوەی داواکاری {0}؟', [name]),
    );
    if (!confirm) return;

    try {
      expectChanged(await Supabase.instance.client
          .from('app_users')
          .delete()
          .eq('id', userId).select('id'));

      if (mounted) {
        _showSnackBar(trf('داواکاری {0} ڕەتکرایەوە ❌', [name]), const Color(0xFFDC3545));
        _fetchData();
      }
    } catch (e) {
      if (mounted) _showSnackBar(trf('هەڵە لە ڕەتکردنەوە: {0}', [e]), const Color(0xFFDC3545));
    }
  }

  // ═══════════════════════════════════════════════════════════
  // 🎨 ڕووکار (UI)
  // ═══════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: AppLang.direction,
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF0F0F14) : const Color(0xFFF4F6F9),
        appBar: AppBar(
          title: Text(
            tr('داواکاری ئەدمینەکان'),
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
          ),
          backgroundColor: const Color(0xFF1A1A2E),
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
        ),
        body: Column(
          children: [
            // ── تابی سەرەوە ──
            Container(
              color: const Color(0xFF1A1A2E),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Container(
                height: 45,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: TabBar(
                  controller: _tabController,
                  indicator: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  labelColor: const Color(0xFF1A1A2E),
                  unselectedLabelColor: Colors.white70,
                  labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  indicatorSize: TabBarIndicatorSize.tab,
                  tabs: [
                    Tab(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.hourglass_empty, size: 16),
                          const SizedBox(width: 6),
                          Text(trf('چاوەڕوانکراوەکان ({0})', [_pendingRequests.length])),
                        ],
                      ),
                    ),
                    Tab(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.verified, size: 16),
                          const SizedBox(width: 6),
                          Text(trf('پەسەندکراوەکان ({0})', [_approvedRequests.length])),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ── ناوەڕۆک ──
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(
                controller: _tabController,
                children: [
                  _buildRequestList(_pendingRequests, isPending: true, isDark: isDark),
                  _buildRequestList(_approvedRequests, isPending: false, isDark: isDark),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── دروستکردنی لیستی داواکارییەکان ──
  Widget _buildRequestList(List<Map<String, dynamic>> requests, {required bool isPending, required bool isDark}) {
    if (requests.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isPending ? Icons.check_circle_outline : Icons.inbox_rounded,
              size: 80,
              color: isPending ? const Color(0xFF0C8466) : Colors.grey,
            ),
            const SizedBox(height: 16),
            Text(
              tr(isPending ? 'هیچ داواکارییەکی چاوەڕوانکراو نییە' : 'هیچ ئەدمینێکی پەسەندکراو نییە'),
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : Colors.black87),
            ),
            const SizedBox(height: 8),
            Text(
              tr(isPending ? 'هەموو داواکارییەکان پشکنین کراون' : 'لەم لیستەدا هیچ ئەدمینێک نییە'),
              style: TextStyle(fontSize: 13, color: isDark ? Colors.white54 : Colors.grey.shade600),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchData,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: requests.length,
        itemBuilder: (context, index) {
          final req = requests[index];
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1A1A22) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isPending ? Colors.amber.shade200 : Colors.green.shade200,
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 4)),
              ],
            ),
            child: Column(
              children: [
                // ── سەرەوەی کارت ──
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isPending ? Colors.amber.shade50 : Colors.green.shade50,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.person_add_alt_1_rounded,
                        color: isPending ? Colors.amber.shade700 : Colors.green.shade700,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr(req['name'] ?? 'بێ ناو'),
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: isDark ? Colors.white : Colors.black87),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(Icons.phone, size: 14, color: Colors.grey.shade500),
                              const SizedBox(width: 4),
                              Text(
                                tr(req['phone'] ?? 'بێ ژمارە'),
                                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: isPending ? Colors.amber.shade100 : Colors.green.shade100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        tr(isPending ? 'چاوەڕوان' : req['role'] == vendorSuspended ? 'ڕاگیراو' : 'پەسەندکراو'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: isPending ? Colors.amber.shade800 : Colors.green.shade800,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),
                Divider(height: 1, color: Colors.grey.shade200),
                const SizedBox(height: 12),

                // ── دوگمەکان ──
                if (isPending)
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _rejectRequest(req['id'], req['name'] ?? ''),
                          icon: const Icon(Icons.close_rounded, size: 18),
                          label: Text(tr('ڕەتکردنەوە'), style: const TextStyle(fontWeight: FontWeight.bold)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFDC3545),
                            side: const BorderSide(color: Color(0xFFDC3545)),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          onPressed: () => _approveRequest(req['id'], req['name'] ?? ''),
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: Text(tr('پەسەندکردن'), style: const TextStyle(fontWeight: FontWeight.bold)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green.shade600,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  _approvedActions(req, isDark),
              ],
            ),
          );
        },
      ),
    );
  }

  /// چالاک/ڕاگیراو + سڕینەوە بۆ ئەدمینە پەسەندکراوەکان
  Widget _approvedActions(Map<String, dynamic> req, bool isDark) {
    final active = req['role'] != vendorSuspended;
    return Row(
      children: [
        Expanded(
          child: Container(
            key: ValueKey('vendor-active-${req['id']}'),
            padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
            decoration: BoxDecoration(
              color: (active ? const Color(0xFF0C8466) : const Color(0xFFAD5F1C)).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(active ? Icons.verified_user_rounded : Icons.pause_circle_rounded,
                    size: 18, color: active ? const Color(0xFF0C8466) : const Color(0xFFAD5F1C)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tr(active ? 'چالاکە' : 'ڕاگیراوە'),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: active ? const Color(0xFF0C8466) : const Color(0xFFB45309),
                    ),
                  ),
                ),
                Switch(
                  value: active,
                  activeThumbColor: const Color(0xFF0C8466),
                  onChanged: (v) => _setActive(req, v),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filledTonal(
          key: ValueKey('vendor-delete-${req['id']}'),
          tooltip: tr('سڕینەوە'),
          style: IconButton.styleFrom(
            backgroundColor: const Color(0xFFDC3545).withValues(alpha: 0.1),
            foregroundColor: const Color(0xFFDC3545),
          ),
          onPressed: () => _deleteUser(req),
          icon: const Icon(Icons.delete_outline_rounded),
        ),
      ],
    );
  }

  // ── دیالۆگی دڵنیابوونەوە ──
  Future<bool> _showConfirmDialog(String title, String content) async {
    return await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr(title)),
        content: Text(tr(content)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('نەخێر'))),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFDC3545)),
            child: Text(tr('بەڵێ'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    ) ??
        false;
  }

  void _showSnackBar(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(tr(message), style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}