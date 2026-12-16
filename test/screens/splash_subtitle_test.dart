import 'package:flutter_test/flutter_test.dart';
import 'package:kalar_guide_new/screens/splash/splash_screen.dart';
import 'package:kalar_guide_new/services/app_control.dart';

void main() {
  test('not official → plain city guide subtitle (no official claim)', () {
    expect(
        SplashScreen.subtitleFor(const AppControlState()), 'ڕێبەری شاری کەلار');
    expect(SplashScreen.subtitleFor(const AppControlState(official: true)),
        'ڕێبەری شاری کەلار');
  });

  test('official with org → official subtitle', () {
    expect(
      SplashScreen.subtitleFor(
          const AppControlState(official: true, officialOrg: 'شارەوانی کەلار')),
      'ئەپی فەرمیی شارەوانی کەلار',
    );
  });
}
