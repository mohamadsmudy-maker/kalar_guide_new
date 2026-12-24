import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:kalar_guide_new/widgets/maps/adaptive_google_map.dart';

void main() {
  const kalar = LatLng(34.6316, 45.3172);

  testWidgets('Windows draws an OpenStreetMap with markers and forwards taps',
      (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    LatLng? tapped;
    var markerTaps = 0;
    await t.pumpWidget(MaterialApp(
      home: Center(
        child: SizedBox(
          width: 400,
          height: 600,
          child: AdaptiveGoogleMap(
            initialCameraPosition:
                const CameraPosition(target: kalar, zoom: 14),
            markers: {
              Marker(
                markerId: const MarkerId('a'),
                position: kalar,
                infoWindow: const InfoWindow(title: 'بەنزینخانە'),
                onTap: () => markerTaps++,
              ),
            },
            circles: {
              const Circle(circleId: CircleId('c'), center: kalar, radius: 200)
            },
            onTap: (p) => tapped = p,
          ),
        ),
      ),
    ));
    await t.pump();

    expect(AdaptiveGoogleMap.useOpenStreetMap, isTrue);
    expect(find.byType(fm.FlutterMap), findsOneWidget);
    expect(find.byType(GoogleMap), findsNothing);
    expect(t.getSize(find.byType(fm.FlutterMap)).width, 400);

    await t.tap(find.byIcon(Icons.location_on));
    expect(markerTaps, 1);

    await t.tapAt(
        t.getTopLeft(find.byType(fm.FlutterMap)) + const Offset(40, 500));
    await t.pump(const Duration(milliseconds: 400));
    expect(tapped, isNotNull);

    debugDefaultTargetPlatformOverride = null;
    await t.pumpWidget(const SizedBox());
  });

  test('phones and web keep Google Maps', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(AdaptiveGoogleMap.useOpenStreetMap, isFalse);
    debugDefaultTargetPlatformOverride = null;
  });

  test('iOS: OpenStreetMap تا کلیلی Google Maps ی iOS دانەنرێت', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(AdaptiveGoogleMap.useOpenStreetMap, isTrue);
    debugDefaultTargetPlatformOverride = null;
  });
}
