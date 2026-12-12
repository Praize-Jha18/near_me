import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

/// Each category maps to an OpenStreetMap tag (key=value).
/// Add a new category here and it shows up in the UI automatically.
enum PlaceType {
  restaurant(
      'Restaurants', 'amenity', 'restaurant', Icons.restaurant, Colors.orange),
  cafe('Cafes', 'amenity', 'cafe', Icons.local_cafe, Colors.brown),
  church(
    'Places of worship',
    'amenity',
    'place_of_worship',
    Icons.church,
    Colors.indigo,
    additionalOsmTags: [
      MapEntry('building', 'church'),
      MapEntry('building', 'chapel'),
      MapEntry('building', 'cathedral'),
      MapEntry('building', 'mosque'),
      MapEntry('building', 'synagogue'),
      MapEntry('building', 'temple'),
      MapEntry('building', 'shrine'),
      MapEntry('building', 'pagoda'),
      MapEntry('building', 'monastery'),
      MapEntry('building', 'religious'),
    ],
  ),
  playground(
      'Playgrounds', 'leisure', 'playground', Icons.child_care, Colors.green),
  bar('Bars', 'amenity', 'bar', Icons.local_bar, Colors.purple),
  club('Clubs', 'amenity', 'nightclub', Icons.nightlife, Colors.pink),
  pharmacy(
      'Pharmacies', 'amenity', 'pharmacy', Icons.local_pharmacy, Colors.teal),
  fuel('Fuel', 'amenity', 'fuel', Icons.local_gas_station, Colors.blueGrey),
  park('Parks', 'leisure', 'park', Icons.park, Colors.lightGreen),
  supermarket(
      'Groceries', 'shop', 'supermarket', Icons.storefront, Colors.deepOrange),
  toilet('Public toilets', 'amenity', 'toilets', Icons.wc, Colors.cyan),
  hotel('Hotels', 'tourism', 'hotel', Icons.hotel, Colors.blue);

  final String label;
  final String osmKey;
  final String osmValue;
  final IconData icon;
  final Color color;
  final List<MapEntry<String, String>> additionalOsmTags;

  const PlaceType(
    this.label,
    this.osmKey,
    this.osmValue,
    this.icon,
    this.color, {
    this.additionalOsmTags = const [],
  });

  Iterable<MapEntry<String, String>> get osmTags => [
        MapEntry(osmKey, osmValue),
        ...additionalOsmTags,
      ];

  bool matches(Map<String, String> tags) =>
      osmTags.any((tag) => tags[tag.key] == tag.value);
}

class Place {
  final String id;
  final String name;
  final PlaceType type;
  final LatLng location;
  final double distanceMeters;
  final Map<String, String> tags;

  const Place({
    required this.id,
    required this.name,
    required this.type,
    required this.location,
    required this.distanceMeters,
    required this.tags,
  });

  String? get openingHours => tags['opening_hours'];
  String? get phone => tags['phone'] ?? tags['contact:phone'];
  String? get website => tags['website'] ?? tags['contact:website'];
  String? get cuisine => tags['cuisine'];
  String? get wheelchair => tags['wheelchair'];

  String? get address {
    final parts = [
      [
        tags['addr:housenumber'],
        tags['addr:street'],
      ].whereType<String>().where((s) => s.isNotEmpty).join(' '),
      tags['addr:suburb'],
      tags['addr:city'],
      tags['addr:postcode'],
    ].whereType<String>().where((s) => s.isNotEmpty).toList();
    return parts.isEmpty ? null : parts.join(', ');
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'latitude': location.latitude,
        'longitude': location.longitude,
        'distanceMeters': distanceMeters,
        'tags': tags,
      };

  factory Place.fromJson(Map<String, dynamic> json) {
    final type = PlaceType.values.firstWhere(
      (value) => value.name == json['type'],
    );
    final tags = (json['tags'] as Map<String, dynamic>).map(
      (key, value) => MapEntry(key, value.toString()),
    );
    return Place(
      id: json['id'] as String,
      name: json['name'] as String,
      type: type,
      location: LatLng(
        (json['latitude'] as num).toDouble(),
        (json['longitude'] as num).toDouble(),
      ),
      distanceMeters: (json['distanceMeters'] as num).toDouble(),
      tags: tags,
    );
  }
}
