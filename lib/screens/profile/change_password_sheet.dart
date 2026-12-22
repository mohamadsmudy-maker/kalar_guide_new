import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/app_colors.dart';
import '../../l10n/tr.dart';

/// 🔑 گۆڕینی پاسۆرد (RPC: app_change_password).
///
/// سێرڤەر پاسۆردی کۆن پشکنین دەکات، پاسۆردە نوێیەکە هاش دەکات و هەژمارەکە لە
/// هەموو مۆبایلەکانی تر دەباتە دەرەوە. `true` دەگەڕێنێتەوە ئەگەر گۆڕدرا.
Future<bool> showChangePasswordSheet(BuildContext context) async {
  final changed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => Directionality(
      textDirection: AppLang.direction,
      child: const ChangePasswordSheet(),
    ),
  );
  return changed ?? false;
}

class ChangePasswordSheet extends StatefulWidget {
  const ChangePasswordSheet({super.key, this.sender});

  /// بۆ تاقیکردنەوە؛ بە بنەڕەت RPC ـەکە
  final Future<String> Function(String oldPassword, String newPassword)? sender;

  static const int minLength = 8;

  @override
  State<ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<ChangePasswordSheet> {
  final _form = GlobalKey<FormState>();
  final _old = TextEditingController();
  final _new = TextEditingController();
  final _again = TextEditingController();
  bool _hidden = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _old.dispose();
    _new.dispose();
    _again.dispose();
    super.dispose();
  }

  static Future<String> _rpc(String oldPassword, String newPassword) async =>
      '${await Supabase.instance.client.rpc('app_change_password', params: {
            'p_old': oldPassword,
            'p_new': newPassword,
          })}';

  String _message(String status) => switch (status) {
        'wrong_password' => tr('پاسۆردی ئێستا هەڵەیە'),
        'too_many_attempts' => tr('زۆر جار پاسۆرد بە هەڵە نووسرا. ١٥ خولەکی تر هەوڵ بدەرەوە'),
        'no_password' => tr('ئەم هەژمارە بە Google دەچێتە ژوورەوە و پاسۆردی نییە'),
        'not_logged_in' => tr('تکایە دەربچۆ و دووبارە بچۆرە ژوورەوە، پاشان هەوڵ بدەرەوە'),
        'invalid' => tr('پاسۆردی نوێ دەبێت لانیکەم ٨ پیت بێت'),
        _ => tr('پاسۆرد نەگۆڕدرا. ئینتەرنێتەکەت بپشکنە و دووبارە هەوڵ بدەرەوە'),
      };

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    var status = 'failed';
    try {
      // وەک شاشەی چوونەژوورەوە: بۆشایی سەرەتا و کۆتایی ناژمێردرێت
      status = await (widget.sender ?? _rpc)(_old.text.trim(), _new.text.trim());
    } catch (e) {
      debugPrint('❌ app_change_password: $e');
    }
    if (!mounted) return;
    if (status == 'ok') {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = _message(status);
    });
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    required String? Function(String value) validator,
    required Iterable<String> autofill,
    bool last = false,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextFormField(
          controller: controller,
          obscureText: _hidden,
          enabled: !_busy,
          autocorrect: false,
          enableSuggestions: false,
          autofillHints: autofill,
          textInputAction: last ? TextInputAction.done : TextInputAction.next,
          onFieldSubmitted: last ? (_) => _submit() : null,
          validator: (v) => validator((v ?? '').trim()),
          decoration: InputDecoration(
            labelText: label,
            errorMaxLines: 2,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _form,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(tr('گۆڕینی پاسۆرد'),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  ),
                  IconButton(
                    onPressed: () => setState(() => _hidden = !_hidden),
                    tooltip: _hidden ? tr('پیشاندانی پاسۆرد') : tr('شاردنەوەی پاسۆرد'),
                    icon: Icon(_hidden ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                tr('دوای گۆڕین، هەژمارەکەت لە مۆبایلەکانی تر دەچێتە دەرەوە.'),
                style: TextStyle(fontSize: 13, height: 1.5, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 18),
              _field(
                _old,
                tr('پاسۆردی ئێستا'),
                autofill: const [AutofillHints.password],
                validator: (v) => v.isEmpty ? tr('پاسۆردی ئێستا بنووسە') : null,
              ),
              _field(
                _new,
                tr('پاسۆردی نوێ (لانیکەم ٨ پیت)'),
                autofill: const [AutofillHints.newPassword],
                validator: (v) {
                  if (v.length < ChangePasswordSheet.minLength) {
                    return tr('پاسۆردی نوێ دەبێت لانیکەم ٨ پیت بێت');
                  }
                  if (v == _old.text.trim()) return tr('پاسۆردی نوێ وەک کۆنەکەیە');
                  return null;
                },
              ),
              _field(
                _again,
                tr('دووبارە پاسۆردی نوێ'),
                autofill: const [AutofillHints.newPassword],
                last: true,
                validator: (v) => v == _new.text.trim() ? null : tr('پاسۆردەکان وەک یەک نین ⚠'),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(_error!,
                        style: TextStyle(color: scheme.error, fontWeight: FontWeight.w700, height: 1.5)),
                  ),
                ),
              SizedBox(
                height: 52,
                child: FilledButton(
                  onPressed: _busy ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                        )
                      : Text(tr('گۆڕینی پاسۆرد'),
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
