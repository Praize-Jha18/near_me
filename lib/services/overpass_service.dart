import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../models/place.dart';

class OverpassException implements Exception {
  const OverpassException(this.details);

  final String details;

  String get userMessage =>
      'Nearby search services are temporarily unavailable. Please try again shortly.';

  @override
  String toString() => 'OverpassException: $details';
}

/// Queries OpenStreetMap through the Overpass API.
///
/// Overpass supports a max radius natively (`around`). It has no "min distance",
/// so we fetch everything up to max and drop the too-close results on the device.
class OverpassService {
  OverpassService({http.Client? client, List<String>? endpoints})
      : _client = client,
        _endpoints = endpoints;

  static const _vkEndpoint =
      'https://maps.vk.com/osm/tools/overpass/api/interpreter';
  static const _dreselBase = 'https://ovp.dresel.systems';

  final http.Client? _client;
  final List<String>? _endpoints;

  static const _distance = Distance();

  Future<List<Place>> search({
    required LatLng origin,
    required Set<PlaceType> types,
    required double maxMeters,
    double minMeters = 0,
  }) async {
    if (types.isEmpty) return [];

    final json = await _post(
      _buildQuery(origin, types, maxMeters),
      _endpoints ?? [_dreselEndpointFor(origin), _vkEndpoint],
    );
    final elements = (json['elements'] as List?) ?? [];
    final places = <Place>[];

    for (final e in elements) {
      // Nodes have lat/lon; ways and relations have a "center".
      final lat = (e['lat'] ?? e['center']?['lat']) as num?;
      final lon = (e['lon'] ?? e['center']?['lon']) as num?;
      if (lat == null || lon == null) continue;

      final tags = ((e['tags'] as Map?) ?? {})
          .map((k, v) => MapEntry(k.toString(), v.toString()));

      final type = types.where((t) => t.matches(tags)).firstOrNull;
      if (type == null) continue;

      final point = LatLng(lat.toDouble(), lon.toDouble());
      final d = _distance(origin, point);
      if (d < minMeters || d > maxMeters) continue;

      places.add(Place(
        id: '${e['type']}/${e['id']}',
        name: tags['name'] ??
            'Unnamed ${type.label.toLowerCase().replaceAll(RegExp(r's$'), '')}',
        type: type,
        location: point,
        distanceMeters: d,
        tags: tags,
      ));
    }

    places.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
    return places;
  }

  String _buildQuery(LatLng origin, Set<PlaceType> types, double maxMeters) {
    final around =
        'around:${maxMeters.round()},${origin.latitude},${origin.longitude}';
    final clauses = types.expand((type) {
      final valuesByKey = <String, Set<String>>{};
      for (final tag in type.additionalOsmTags) {
        valuesByKey.putIfAbsent(tag.key, () => {}).add(tag.value);
      }

      final selectors = [
        '["${type.osmKey}"="${type.osmValue}"]',
        for (final entry in valuesByKey.entries)
          '["${entry.key}"~"^(${entry.value.join('|')})\$"]',
      ];
      return selectors.map((selector) => '  nwr$selector($around);');
    }).join('\n');
    return '[out:json][timeout:25];\n(\n$clauses\n);\nout center tags;';
  }

  String _dreselEndpointFor(LatLng origin) {
    final latitude = origin.latitude;
    final longitude = origin.longitude;
    final inAfrica = latitude >= -35 &&
        latitude <= 37 &&
        ((longitude >= -20 && longitude < 34) ||
            (longitude >= 34 && longitude <= 52 && latitude < 15));

    late final String region;
    if (inAfrica) {
      region = 'api-af';
    } else if (longitude >= 110 && latitude <= -10) {
      region = 'api-oc';
    } else if (longitude >= -120 &&
        longitude <= -60 &&
        latitude >= 5 &&
        latitude <= 33) {
      region = 'api-ca';
    } else if (longitude >= -85 &&
        longitude <= -30 &&
        latitude >= -60 &&
        latitude <= 15) {
      region = 'api-sa';
    } else if (longitude >= -170 && longitude <= -50 && latitude > 15) {
      region = 'api-na';
    } else if (longitude >= 45 || (longitude >= 25 && latitude < 35)) {
      region = 'api-as';
    } else {
      region = 'api';
    }

    return '$_dreselBase/$region/interpreter';
  }

  Future<Map<String, dynamic>> _post(
    String query,
    List<String> endpoints,
  ) async {
    final failures = <String>[];
    Map<String, dynamic>? emptyResponse;
    for (final endpoint in endpoints) {
      try {
        final request = _client?.post ?? http.post;
        final res = await request(
          Uri.parse(endpoint),
          headers: {
            'Accept': 'application/json',
            if (!kIsWeb) 'User-Agent': 'NearMe/1.0',
          },
          body: {'data': query},
        ).timeout(const Duration(seconds: 30));

        if (res.statusCode != 200) {
          failures.add('$endpoint returned HTTP ${res.statusCode}');
          continue;
        }

        final decoded =
            jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        final remark = decoded['remark'];
        if (remark != null) {
          failures.add('$endpoint returned an Overpass error: $remark');
          continue;
        }
        if (decoded['elements'] is! List) {
          failures.add('$endpoint returned no place data');
          continue;
        }

        if ((decoded['elements'] as List).isEmpty) {
          emptyResponse ??= decoded;
          continue;
        }

        return decoded;
      } catch (e) {
        failures.add('$endpoint failed: $e');
      }
    }
    if (emptyResponse != null) return emptyResponse;
    throw OverpassException(failures.join('\n'));
  }
}
