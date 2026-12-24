// lib/widgets/maps/adaptive_google_map.dart
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:latlong2/latlong.dart' as ll;

import '../../config/env.dart';

/// 🗺️ نەخشەی Google لە ئەندرۆید/iOS/وێب، و نەخشەی OpenStreetMap لە Windows/Linux.
///
/// `google_maps_flutter` لە Windows هیچ ناکێشێت (شوێنەکەی بەتاڵ دەمێنێتەوە)،
/// بۆیە لەوێ هەمان مارکەر، ناوچە، هێڵ و بازنەکان بە `flutter_map` دەکێشرێن.
/// هەمان پارامیتەرەکانی `GoogleMap` وەردەگرێت تا شاشەکان تەنها ناوەکە بگۆڕن.
/// لە Windows `onMapCreated` بانگ ناکرێت (کۆنترۆڵەری Google نییە)، بۆیە ئەو
/// دوگمانەی کامێرا دەجووڵێنن لەوێ هیچ ناکەن — نەخشەکە خۆی بە دەست دەجووڵێت.
class AdaptiveGoogleMap extends StatelessWidget {
  const AdaptiveGoogleMap({
    super.key,
    required this.initialCameraPosition,
    this.markers = const <Marker>{},
    this.polygons = const <Polygon>{},
    this.polylines = const <Polyline>{},
    this.circles = const <Circle>{},
    this.onMapCreated,
    this.onCameraMove,
    this.onCameraIdle,
    this.onTap,
    this.mapType = MapType.normal,
    this.style,
    this.padding = EdgeInsets.zero,
    this.myLocationEnabled = false,
    this.myLocationButtonEnabled = true,
    this.compassEnabled = true,
    this.zoomControlsEnabled = true,
    this.mapToolbarEnabled = true,
    this.buildingsEnabled = true,
    this.indoorViewEnabled = false,
    this.trafficEnabled = false,
    this.rotateGesturesEnabled = true,
    this.tiltGesturesEnabled = true,
    this.scrollGesturesEnabled = true,
    this.zoomGesturesEnabled = true,
  });

  final CameraPosition initialCameraPosition;
  final Set<Marker> markers;
  final Set<Polygon> polygons;
  final Set<Polyline> polylines;
  final Set<Circle> circles;
  final MapCreatedCallback? onMapCreated;
  final CameraPositionCallback? onCameraMove;
  final VoidCallback? onCameraIdle;
  final ArgumentCallback<LatLng>? onTap;
  final MapType mapType;
  final String? style;
  final EdgeInsets padding;
  final bool myLocationEnabled;
  final bool myLocationButtonEnabled;
  final bool compassEnabled;
  final bool zoomControlsEnabled;
  final bool mapToolbarEnabled;
  final bool buildingsEnabled;
  final bool indoorViewEnabled;
  final bool trafficEnabled;
  final bool rotateGesturesEnabled;
  final bool tiltGesturesEnabled;
  final bool scrollGesturesEnabled;
  final bool zoomGesturesEnabled;

  /// Windows و Linux ـی دێسکتۆپ نەخشەی Google یان نییە. iOS کلیلی جیای
  /// دەوێت؛ تا دانەنرێت (GOOGLE_MAPS_IOS) OpenStreetMap بەکاردێت.
  static bool get useOpenStreetMap =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux ||
          (defaultTargetPlatform == TargetPlatform.iOS && !AppEnv.googleMapsIos));

  @override
  Widget build(BuildContext context) {
    if (!useOpenStreetMap) {
      return GoogleMap(
        initialCameraPosition: initialCameraPosition,
        markers: markers,
        polygons: polygons,
        polylines: polylines,
        circles: circles,
        onMapCreated: onMapCreated,
        onCameraMove: onCameraMove,
        onCameraIdle: onCameraIdle,
        onTap: onTap,
        mapType: mapType,
        style: style,
        padding: padding,
        myLocationEnabled: myLocationEnabled,
        myLocationButtonEnabled: myLocationButtonEnabled,
        compassEnabled: compassEnabled,
        zoomControlsEnabled: zoomControlsEnabled,
        mapToolbarEnabled: mapToolbarEnabled,
        buildingsEnabled: buildingsEnabled,
        indoorViewEnabled: indoorViewEnabled,
        trafficEnabled: trafficEnabled,
        rotateGesturesEnabled: rotateGesturesEnabled,
        tiltGesturesEnabled: tiltGesturesEnabled,
        scrollGesturesEnabled: scrollGesturesEnabled,
        zoomGesturesEnabled: zoomGesturesEnabled,
      );
    }
    return OsmMapView(map: this);
  }
}

ll.LatLng _ll(LatLng p) => ll.LatLng(p.latitude, p.longitude);

/// بەشی OpenStreetMap ـی [AdaptiveGoogleMap] — بە جیا تا تاقیکردنەوە بکرێت.
@visibleForTesting
class OsmMapView extends StatelessWidget {
  const OsmMapView({super.key, required this.map});
  final AdaptiveGoogleMap map;

  @override
  Widget build(BuildContext context) {
    final m = map;
    var flags = fm.InteractiveFlag.all & ~fm.InteractiveFlag.rotate;
    if (!m.scrollGesturesEnabled)
      flags &= ~(fm.InteractiveFlag.drag | fm.InteractiveFlag.flingAnimation);
    if (!m.zoomGesturesEnabled) {
      flags &= ~(fm.InteractiveFlag.pinchZoom |
          fm.InteractiveFlag.doubleTapZoom |
          fm.InteractiveFlag.scrollWheelZoom);
    }
    return fm.FlutterMap(
      options: fm.MapOptions(
        initialCenter: _ll(m.initialCameraPosition.target),
        initialZoom: m.initialCameraPosition.zoom,
        interactionOptions: fm.InteractionOptions(flags: flags),
        onTap: m.onTap == null
            ? null
            : (_, p) => m.onTap!(LatLng(p.latitude, p.longitude)),
        onPositionChanged: m.onCameraMove == null
            ? null
            : (cam, _) => m.onCameraMove!(CameraPosition(
                target: LatLng(cam.center.latitude, cam.center.longitude),
                zoom: cam.zoom)),
        onMapEvent: m.onCameraIdle == null
            ? null
            : (e) {
                if (e is fm.MapEventMoveEnd ||
                    e is fm.MapEventFlingAnimationEnd ||
                    e is fm.MapEventDoubleTapZoomEnd) {
                  m.onCameraIdle!();
                }
              },
      ),
      children: [
        fm.TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.muhammad.kalar.kalar_guide',
        ),
        if (m.polygons.isNotEmpty)
          fm.PolygonLayer(polygons: [
            for (final p
                in m.polygons.where((p) => p.visible && p.points.length > 2))
              fm.Polygon(
                points: p.points.map(_ll).toList(),
                color: p.fillColor,
                borderColor: p.strokeColor,
                borderStrokeWidth: p.strokeWidth.toDouble(),
              ),
          ]),
        if (m.polylines.isNotEmpty)
          fm.PolylineLayer(polylines: [
            for (final l
                in m.polylines.where((l) => l.visible && l.points.length > 1))
              fm.Polyline(
                  points: l.points.map(_ll).toList(),
                  color: l.color,
                  strokeWidth: l.width.toDouble()),
          ]),
        if (m.circles.isNotEmpty)
          fm.CircleLayer(circles: [
            for (final c in m.circles.where((c) => c.visible))
              fm.CircleMarker(
                point: _ll(c.center),
                radius: c.radius,
                useRadiusInMeter: true,
                color: c.fillColor,
                borderColor: c.strokeColor,
                borderStrokeWidth: c.strokeWidth.toDouble(),
              ),
          ]),
        if (m.markers.isNotEmpty)
          fm.MarkerLayer(markers: [
            for (final mk in m.markers.where((mk) => mk.visible))
              fm.Marker(
                point: _ll(mk.position),
                width: 40,
                height: 40,
                alignment: Alignment.topCenter,
                child: _Pin(marker: mk),
              ),
          ]),
        // مافی OpenStreetMap (پێویستە دیار بێت)
        const Align(
          alignment: AlignmentDirectional.bottomEnd,
          child: ColoredBox(
            color: Color(0xCCFFFFFF),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Text('© OpenStreetMap',
                  style: TextStyle(fontSize: 11, color: Color(0xFF333333))),
            ),
          ),
        ),
      ],
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin({required this.marker});
  final Marker marker;

  @override
  Widget build(BuildContext context) {
    final title = marker.infoWindow.title;
    final tap = marker.onTap ?? marker.infoWindow.onTap;
    Widget pin = const Icon(Icons.location_on,
        size: 40,
        color: Color(0xFFD93025),
        shadows: [
          Shadow(color: Color(0x55000000), blurRadius: 4, offset: Offset(0, 2))
        ]);
    if (title != null && title.isNotEmpty)
      pin = Tooltip(message: title, child: pin);
    if (tap == null) return pin;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(onTap: tap, child: pin),
    );
  }
}
