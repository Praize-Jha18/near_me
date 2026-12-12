import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/place.dart';

class FavoritesService {
  static const _storageKey = 'saved_places_v1';

  Future<List<Place>> load() async {
    final preferences = await SharedPreferences.getInstance();
    final savedPlaces = preferences.getStringList(_storageKey) ?? const [];
    return savedPlaces
        .map((savedPlace) =>
            Place.fromJson(jsonDecode(savedPlace) as Map<String, dynamic>))
        .toList();
  }

  Future<void> save(List<Place> places) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setStringList(
      _storageKey,
      places.map((place) => jsonEncode(place.toJson())).toList(),
    );
    if (!saved) throw StateError('Saved places could not be stored.');
  }
}
