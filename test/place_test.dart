import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:nearby_places/models/place.dart';

void main() {
  const place = Place(
    id: 'node/123',
    name: 'Hidden Garden',
    type: PlaceType.park,
    location: LatLng(51.5, -0.12),
    distanceMeters: 420,
    tags: {
      'addr:street': 'Garden Lane',
      'addr:city': 'London',
      'opening_hours': 'Mo-Su 08:00-20:00',
    },
  );

  test('saved place data round-trips with its OSM details', () {
    final restored = Place.fromJson(place.toJson());

    expect(restored.id, place.id);
    expect(restored.type, place.type);
    expect(restored.location, place.location);
    expect(restored.distanceMeters, place.distanceMeters);
    expect(restored.address, 'Garden Lane, London');
    expect(restored.openingHours, place.openingHours);
  });

  test('address is absent when OSM has no address tags', () {
    const placeWithoutAddress = Place(
      id: 'way/456',
      name: 'Riverside Viewpoint',
      type: PlaceType.park,
      location: LatLng(51.5, -0.12),
      distanceMeters: 800,
      tags: {},
    );

    expect(placeWithoutAddress.address, isNull);
  });

  test('hotel category matches the OSM tourism tag', () {
    expect(PlaceType.hotel.matches({'tourism': 'hotel'}), isTrue);
    expect(PlaceType.hotel.matches({'tourism': 'hostel'}), isFalse);
  });

  test('every category matches its canonical OpenStreetMap tag', () {
    const canonicalTags = {
      PlaceType.restaurant: MapEntry('amenity', 'restaurant'),
      PlaceType.cafe: MapEntry('amenity', 'cafe'),
      PlaceType.church: MapEntry('amenity', 'place_of_worship'),
      PlaceType.playground: MapEntry('leisure', 'playground'),
      PlaceType.bar: MapEntry('amenity', 'bar'),
      PlaceType.club: MapEntry('amenity', 'nightclub'),
      PlaceType.pharmacy: MapEntry('amenity', 'pharmacy'),
      PlaceType.fuel: MapEntry('amenity', 'fuel'),
      PlaceType.park: MapEntry('leisure', 'park'),
      PlaceType.supermarket: MapEntry('shop', 'supermarket'),
      PlaceType.toilet: MapEntry('amenity', 'toilets'),
      PlaceType.hotel: MapEntry('tourism', 'hotel'),
    };

    for (final entry in canonicalTags.entries) {
      expect(
        entry.key.matches({entry.value.key: entry.value.value}),
        isTrue,
        reason: entry.key.label,
      );
    }
  });
}
