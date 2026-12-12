import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:nearby_places/models/place.dart';
import 'package:nearby_places/services/overpass_service.dart';

void main() {
  const endpoints = [
    'https://first.example/api',
    'https://second.example/api',
    'https://third.example/api',
  ];
  const origin = LatLng(6.52, 3.38);

  test('retries another endpoint when a 200 response contains an error',
      () async {
    var requests = 0;
    final client = MockClient((request) async {
      requests++;
      expect(request.headers['user-agent'], 'NearMe/1.0');
      if (request.url.host == 'first.example') {
        return http.Response(
          jsonEncode({'error': 'Service unavailable'}),
          200,
        );
      }
      if (request.url.host == 'second.example') {
        return http.Response(
          jsonEncode({'remark': 'Service temporarily unavailable'}),
          200,
        );
      }
      return http.Response(
        jsonEncode({
          'elements': [
            {
              'type': 'node',
              'id': 42,
              'lat': origin.latitude,
              'lon': origin.longitude,
              'tags': {'amenity': 'restaurant', 'name': 'Nearby Kitchen'},
            },
          ],
        }),
        200,
      );
    });
    addTearDown(client.close);

    final places = await OverpassService(
      client: client,
      endpoints: endpoints,
    ).search(
      origin: origin,
      types: {PlaceType.restaurant},
      maxMeters: 1000,
    );

    expect(requests, 3);
    expect(places, hasLength(1));
    expect(places.single.name, 'Nearby Kitchen');
  });

  test('rejects non-JSON success responses from every endpoint', () async {
    final client = MockClient(
      (_) async => http.Response('<html>service unavailable</html>', 200),
    );
    addTearDown(client.close);

    await expectLater(
      OverpassService(client: client, endpoints: endpoints).search(
        origin: origin,
        types: {PlaceType.restaurant},
        maxMeters: 1000,
      ),
      throwsA(isA<OverpassException>()),
    );
  });

  test('searches and matches worship buildings without amenity tags', () async {
    String? query;
    final client = MockClient((request) async {
      query = request.bodyFields['data'];
      return http.Response(
        jsonEncode({
          'elements': [
            {
              'type': 'way',
              'id': 84,
              'center': {'lat': origin.latitude, 'lon': origin.longitude},
              'tags': {'building': 'chapel', 'name': 'Hilltop Chapel'},
            },
          ],
        }),
        200,
      );
    });
    addTearDown(client.close);

    final places = await OverpassService(
      client: client,
      endpoints: [endpoints.first],
    ).search(
      origin: origin,
      types: {PlaceType.church},
      maxMeters: 1000,
    );

    expect(query, contains('nwr["amenity"="place_of_worship"]'));
    expect(query, endsWith('out center tags;'));
    expect(
      query,
      contains(
        'nwr["building"~"^(church|chapel|cathedral|mosque|synagogue|temple|shrine|pagoda|monastery|religious)\$"]',
      ),
    );
    expect(places, hasLength(1));
    expect(places.single.name, 'Hilltop Chapel');
    expect(places.single.type, PlaceType.church);
  });

  test(
      'uses the regional dataset and tries the global API after an empty result',
      () async {
    final paths = <String>[];
    final client = MockClient((request) async {
      paths.add(request.url.path);
      if (request.url.host == 'ovp.dresel.systems') {
        return http.Response(jsonEncode({'elements': []}), 200);
      }
      return http.Response(
        jsonEncode({
          'elements': [
            {
              'type': 'node',
              'id': 42,
              'lat': origin.latitude,
              'lon': origin.longitude,
              'tags': {'amenity': 'restaurant', 'name': 'Nearby Kitchen'},
            },
          ],
        }),
        200,
      );
    });
    addTearDown(client.close);

    final places = await OverpassService(client: client).search(
      origin: origin,
      types: {PlaceType.restaurant},
      maxMeters: 1000,
    );

    expect(paths, [
      '/api-af/interpreter',
      '/osm/tools/overpass/api/interpreter',
    ]);
    expect(places, hasLength(1));
    expect(places.single.name, 'Nearby Kitchen');
  });
}
