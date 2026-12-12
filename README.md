# Nearby Places (Flutter + OpenStreetMap)

Discover local places around your current location—even when they have no
street address. Browse OSM categories, inspect available place information,
copy exact coordinates, get directions, and save places for later. No API keys.

## Setup

This zip contains the Dart source only (`lib/`, `pubspec.yaml`, `test/`).
Generate the native Android/iOS folders around it:

```bash
cd nearby_places
flutter create . --project-name nearby_places --org com.yourname
flutter pub get
```

(`flutter create .` will not overwrite the existing files.)

### Android permissions
In `android/app/src/main/AndroidManifest.xml`, inside `<manifest>` (above `<application>`):

```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
```

Also add this inside `<manifest>` so `url_launcher` can open links on Android 11+:

```xml
<queries>
  <intent>
    <action android:name="android.intent.action.VIEW"/>
    <data android:scheme="https"/>
  </intent>
</queries>
```

### iOS permissions
In `ios/Runner/Info.plist`, inside the top-level `<dict>`:

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>We use your location to find places near you.</string>
```

Then run: `flutter run`

## Project layout

```
lib/
  main.dart                      app entry + theme
  models/place.dart              PlaceType enum (OSM tag mapping) + Place model
  services/location_service.dart GPS + permission handling
  services/overpass_service.dart Overpass API query + parsing + min/max filtering
  services/favorites_service.dart Saved-place persistence
  screens/home_screen.dart       discovery map, filters, place details and results
  utils/format.dart              distance formatting
test/format_test.dart
test/place_test.dart
test/overpass_service_test.dart
```

## Features

- Search OSM restaurants, cafes, hotels, places of worship, playgrounds, bars,
  clubs, pharmacies, fuel stations, parks, supermarkets and public toilets nearby.
- Filter results by category and minimum/maximum distance.
- View places on the map or in a nearest-first list.
- Open place details with any available address, opening hours, cuisine,
  accessibility, phone and website information. Copy a place's coordinates when
  there is no usable address.
- Open an OpenStreetMap driving-directions route from your current location.
- Save places on-device and revisit them from the Saved list.
- Search requests send your current coordinates and selected categories to a
  public Overpass service; no account or API key is required.

OSM place information is volunteer-maintained and may be incomplete or out of
date. The app only shows fields present in the map data; it does not claim
opening status or verify business details.

## How it works

1. `LocationService` gets the device position.
2. `OverpassService` sends one Overpass query covering all selected categories
   within the max radius (`around:`), parses nodes/ways/relations, computes the
   distance to each result, and drops anything closer than the min distance
   (Overpass has no native min).
3. `HomeScreen` shows the results on a `flutter_map` map and in a list sorted by distance.

## Adding a category

Add one line to the `PlaceType` enum in `lib/models/place.dart`, e.g.:

```dart
cafe('Cafes', 'amenity', 'cafe', Icons.local_cafe, Colors.brown),
```

Find tags at https://wiki.openstreetmap.org/wiki/Map_features

## Before you ship (important)

- **Tiles:** `tile.openstreetmap.org` is for light/dev use only. For production use a
  tile provider (MapTiler, Stadia, Thunderforest...) or host your own. Set a real
  `userAgentPackageName`.
- **Overpass:** searches use a regional, daily updated public instance when
  available, then a global fallback. Public capacity and policies can change;
  for production, use a service with an explicit usage agreement or host your
  own Overpass instance.
- **Attribution:** keep the "OpenStreetMap contributors" credit visible (already included).
- **Data quality:** OSM is volunteer-maintained; names, hours and phone numbers are
  often missing. "Places of worship" uses `amenity=place_of_worship`, which includes
  churches, mosques, temples, etc. It also searches common worship-building tags
  such as `building=church` and `building=chapel`; results can include a building
  footprint without a separate tagged place.

## Ideas to build next

- Open-now filter (parse `opening_hours`)
- Search by name/address with Nominatim
- Recent searches
- Result caching by area + category
- State management (Riverpod / Bloc) once the screen grows
- Dark mode + custom map style
- Offline map tiles
