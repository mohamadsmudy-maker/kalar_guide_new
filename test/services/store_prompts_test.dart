import 'package:flutter_test/flutter_test.dart';
import 'package:kalar_guide_new/services/store_prompts_service.dart';

void main() {
  final first = DateTime(2026, 12, 1);
  bool ask(int launches, int days, {bool asked = false}) => StorePromptsService.shouldAsk(
      launches: launches, firstSeen: first, now: first.add(Duration(days: days)), asked: asked);

  test('review is requested only after enough launches and days', () {
    expect(ask(3, 10), isFalse);
    expect(ask(20, 1), isFalse);
    expect(ask(StorePromptsService.minLaunches, StorePromptsService.minDays), isTrue);
  });

  test('review is never requested twice', () {
    expect(ask(50, 50, asked: true), isFalse);
  });
}
