import 'package:flutter_test/flutter_test.dart';
import 'package:kalar_guide_new/utils/db_errors.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('expectChanged: ڕیز گۆڕا → بەردەوام', () {
    expect(expectChanged([{'id': 1}]), hasLength(1));
  });

  test('expectChanged: هیچ نەگۆڕا (RLS) → هەڵە', () {
    expect(() => expectChanged(const []), throwsA(isA<NoRowsChanged>()));
    expect(() => expectChanged(null), throwsA(isA<NoRowsChanged>()));
  });

  test('friendlyDbError: دەسەڵات نییە → پەیامی ڕوون', () {
    const rls = PostgrestException(message: 'new row violates row-level security policy', code: '42501');
    for (final e in [const NoRowsChanged(), rls]) {
      final m = friendlyDbError(e);
      expect(m, contains('دەسەڵات'));
      expect(m, isNot(contains('Postgrest')));
    }
  });
}
