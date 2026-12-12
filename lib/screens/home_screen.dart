import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/place.dart';
import '../services/favorites_service.dart';
import '../services/location_service.dart';
import '../services/overpass_service.dart';
import '../utils/format.dart';

const double kMaxSliderMeters = 5000;
const _ink = Color(0xFF19233D);
const _muted = Color(0xFF6C758C);
const _accent = Color(0xFF4F63D9);
const _line = Color(0xFFE4E8F1);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _mapController = MapController();
  final _overpass = OverpassService();
  final _favoritesService = FavoritesService();
  Timer? _debounce;
  bool _mapReady = false;

  LatLng? _origin;
  bool _locating = false;
  String? _locationError;
  final Set<PlaceType> _types = {PlaceType.restaurant};
  RangeValues _range = const RangeValues(0, 1500);

  List<Place> _places = [];
  List<Place> _savedPlaces = [];
  bool _searching = false;
  bool _loadingSaved = true;
  bool _showSaved = false;
  String? _searchError;
  String? _savedError;
  Place? _selected;
  int _searchToken = 0;

  List<Place> get _visiblePlaces {
    final places = _showSaved ? _savedPlaces : _places;
    return [...places]..sort(
        (a, b) => a.distanceMeters.compareTo(b.distanceMeters),
      );
  }

  @override
  void initState() {
    super.initState();
    unawaited(_loadSavedPlaces());
    _locate();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedPlaces() async {
    try {
      final places = await _favoritesService.load();
      if (!mounted) return;
      setState(() {
        _savedPlaces = places;
        _loadingSaved = false;
        _savedError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingSaved = false;
        _savedError = 'Saved places could not be loaded: $error';
      });
    }
  }

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _locationError = null;
    });
    try {
      final position = await LocationService.getCurrentPosition();
      if (!mounted) return;
      final origin = LatLng(position.latitude, position.longitude);
      setState(() {
        _origin = origin;
        _locating = false;
      });
      if (_mapReady) _mapController.move(origin, _zoomFor(_range.end));
      _search();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _locationError = error.toString();
        _locating = false;
      });
    }
  }

  void _scheduleSearch() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), _search);
  }

  Future<void> _search() async {
    final origin = _origin;
    if (origin == null) return;
    if (_types.isEmpty) {
      _searchToken++;
      setState(() {
        _places = [];
        _selected = null;
        _searchError = null;
        _searching = false;
      });
      return;
    }

    final token = ++_searchToken;
    setState(() {
      _searching = true;
      _searchError = null;
    });
    try {
      final results = await _overpass.search(
        origin: origin,
        types: Set.of(_types),
        maxMeters: _range.end,
        minMeters: _range.start,
      );
      if (!mounted || token != _searchToken) return;
      setState(() {
        _places = results;
        _selected = null;
        _searching = false;
      });
    } catch (error) {
      if (!mounted || token != _searchToken) return;
      setState(() {
        _searchError = error is OverpassException
            ? error.userMessage
            : 'Places could not be loaded. Check your connection and try again.';
        _searching = false;
      });
    }
  }

  Future<void> _toggleSaved(Place place) async {
    final isSaved = _savedPlaces.any((saved) => saved.id == place.id);
    final updated = [..._savedPlaces]
      ..removeWhere((saved) => saved.id == place.id);
    if (!isSaved) updated.add(place);
    updated.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));

    try {
      await _favoritesService.save(updated);
      if (!mounted) return;
      setState(() {
        _savedPlaces = updated;
        _savedError = null;
      });
      _showMessage(isSaved ? 'Removed from saved places' : 'Place saved');
    } catch (error) {
      if (!mounted) return;
      _showMessage('Could not update saved places: $error');
    }
  }

  void _showPlaceDetails(Place place) {
    setState(() => _selected = place);
    if (_mapReady) _mapController.move(place.location, 16);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) => _buildPlaceDetails(sheetContext, place),
    );
  }

  Widget _buildPlaceDetails(BuildContext sheetContext, Place place) {
    final saved = _savedPlaces.any((item) => item.id == place.id);
    final coordinates =
        '${place.location.latitude.toStringAsFixed(5)}, ${place.location.longitude.toStringAsFixed(5)}';
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.black26,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 22),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _categoryIcon(place.type, size: 52, iconSize: 24),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      place.name,
                      style: Theme.of(sheetContext)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(
                            color: _ink,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${place.type.label} · ${formatDistance(place.distanceMeters)} away',
                      style: const TextStyle(color: _muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _directions(place),
                  icon: const Icon(Icons.directions),
                  label: const Text('Directions'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    _toggleSaved(place);
                  },
                  icon: Icon(
                      saved ? Icons.bookmark : Icons.bookmark_add_outlined),
                  label: Text(saved ? 'Saved' : 'Save place'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'PLACE INFORMATION',
            style: Theme.of(sheetContext).textTheme.labelLarge?.copyWith(
                  color: _muted,
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 8),
          if (place.address != null)
            _infoRow(Icons.location_on_outlined, 'Address', place.address!),
          if (place.openingHours != null)
            _infoRow(Icons.schedule, 'Opening hours', place.openingHours!),
          if (place.cuisine != null)
            _infoRow(Icons.restaurant_menu, 'Cuisine', place.cuisine!),
          if (place.wheelchair != null)
            _infoRow(Icons.accessible, 'Wheelchair access', place.wheelchair!),
          if (place.phone != null)
            _infoRow(
              Icons.phone_outlined,
              'Call',
              place.phone!,
              onTap: () => _openLink(Uri(scheme: 'tel', path: place.phone)),
            ),
          if (place.website != null)
            _infoRow(
              Icons.language,
              'Website',
              place.website!,
              onTap: () => _openLink(_websiteUri(place.website!)),
            ),
          _infoRow(
            Icons.my_location,
            'Coordinates',
            coordinates,
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: coordinates));
              if (sheetContext.mounted) {
                _showMessage('Coordinates copied');
              }
            },
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => _openLink(
              Uri.https('www.openstreetmap.org', '/${place.id}'),
            ),
            icon: const Icon(Icons.open_in_new, size: 18),
            label: const Text('View this place on OpenStreetMap'),
          ),
          const SizedBox(height: 8),
          const Text(
            'Place details come from OpenStreetMap contributors and may be incomplete.',
            style: TextStyle(color: _muted, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(
    IconData icon,
    String title,
    String value, {
    VoidCallback? onTap,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: _muted),
      title: Text(title, style: const TextStyle(fontSize: 12, color: _muted)),
      subtitle: Text(value, style: const TextStyle(color: _ink)),
      trailing: onTap == null ? null : const Icon(Icons.open_in_new, size: 18),
      onTap: onTap,
    );
  }

  Uri _websiteUri(String website) {
    final normalized =
        website.startsWith('http://') || website.startsWith('https://')
            ? website
            : 'https://$website';
    return Uri.parse(normalized);
  }

  Future<void> _directions(Place place) async {
    final origin = _origin;
    if (origin == null) {
      _showMessage('Your location is needed to get directions.');
      return;
    }
    final uri = Uri.https('www.openstreetmap.org', '/directions', {
      'engine': 'fossgis_osrm_car',
      'route':
          '${origin.latitude},${origin.longitude};${place.location.latitude},${place.location.longitude}',
    });
    await _openLink(uri);
  }

  Future<void> _openLink(Uri uri) async {
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) _showMessage('Could not open this link.');
    } catch (error) {
      if (mounted) _showMessage('Could not open this link: $error');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  double _zoomFor(double maxMeters) {
    if (maxMeters <= 500) return 16;
    if (maxMeters <= 1000) return 15;
    if (maxMeters <= 2000) return 14;
    if (maxMeters <= 4000) return 13;
    return 12;
  }

  Widget _categoryIcon(PlaceType type,
      {double size = 42, double iconSize = 20}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: type.color.withAlpha(28),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(type.icon, color: type.color, size: iconSize),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 18,
        title: const Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [_accent, Color(0xFF7384F0)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.all(Radius.circular(12)),
              ),
              child: SizedBox(
                width: 40,
                height: 40,
                child: Icon(Icons.explore, color: Colors.white, size: 22),
              ),
            ),
            SizedBox(width: 11),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Near Me',
                  style: TextStyle(
                    color: _ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                Text(
                  'LOCAL DISCOVERY',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _line),
              ),
              child: IconButton(
                icon: _locating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location_rounded),
                color: _accent,
                tooltip: 'Update my location',
                onPressed: _locating ? null : _locate,
              ),
            ),
          ),
        ],
      ),
      body: _origin == null ? _buildLocationState() : _buildMain(),
    );
  }

  Widget _buildLocationState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: _locating
            ? const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 18),
                  Text('Finding your location…'),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.location_off_outlined,
                      size: 52, color: _muted),
                  const SizedBox(height: 16),
                  Text(
                    _locationError ?? 'Your location is unavailable.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: _locate,
                    icon: const Icon(Icons.my_location),
                    label: const Text('Try again'),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildMain() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _buildIntro()),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
                child: _buildMap(),
              ),
            ),
            SliverToBoxAdapter(child: _buildCategories()),
            SliverToBoxAdapter(child: _buildDistanceFilter()),
            SliverToBoxAdapter(child: _buildResultsHeader()),
            if (_savedError != null && _showSaved)
              SliverToBoxAdapter(
                child: _messagePanel(
                  _savedError!,
                  icon: Icons.error_outline,
                ),
              )
            else if (_searchError != null && !_showSaved)
              SliverToBoxAdapter(
                child: _messagePanel(
                  _searchError!,
                  icon: Icons.cloud_off_outlined,
                  action: FilledButton.tonal(
                    onPressed: _search,
                    child: const Text('Retry'),
                  ),
                ),
              )
            else if (_showSaved && _loadingSaved)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(34),
                  child: Center(child: CircularProgressIndicator()),
                ),
              )
            else if (_showSaved && _savedPlaces.isEmpty)
              SliverToBoxAdapter(
                child: _messagePanel(
                  'Save places you want to find again. They’ll be waiting here.',
                  icon: Icons.bookmark_border,
                ),
              )
            else if (!_showSaved && _types.isEmpty)
              SliverToBoxAdapter(
                child: _messagePanel(
                  'Choose a category above to start exploring.',
                  icon: Icons.tune,
                ),
              )
            else if (!_showSaved && _places.isEmpty && !_searching)
              SliverToBoxAdapter(
                child: _messagePanel(
                  'Nothing found in this range. Try a wider distance or another category.',
                  icon: Icons.travel_explore,
                ),
              )
            else if (_visiblePlaces.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 2, 18, 28),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => _placeCard(_visiblePlaces[index]),
                    childCount: _visiblePlaces.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildIntro() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(24, 22, 18, 22),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF182644), Color(0xFF3549A9)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(26),
          boxShadow: const [
            BoxShadow(
              color: Color(0x253448A8),
              blurRadius: 22,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              right: 2,
              top: 3,
              child: Container(
                width: 86,
                height: 86,
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(18),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Positioned(
              right: 22,
              top: 23,
              child: Icon(
                Icons.explore_rounded,
                size: 48,
                color: Colors.white.withAlpha(210),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 92),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'EXPLORE THE EVERYDAY',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: const Color(0xFFBFCBFF),
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Find your next\\nfavorite place.',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          color: Colors.white,
                          height: 1.05,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.8,
                        ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    'Local places, even without a street address.',
                    style: TextStyle(
                      color: Colors.white.withAlpha(220),
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMap() {
    final origin = _origin!;
    final places = _visiblePlaces;
    return Container(
      height: MediaQuery.sizeOf(context).width >= 900 ? 330 : 250,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x160F1B3C),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: origin,
              initialZoom: _zoomFor(_range.end),
              onMapReady: () => _mapReady = true,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.nearby_places',
              ),
              CircleLayer(
                circles: [
                  CircleMarker(
                    point: origin,
                    radius: _range.end,
                    useRadiusInMeter: true,
                    color: const Color(0x224F63D9),
                    borderColor: const Color(0xAA4F63D9),
                    borderStrokeWidth: 1.5,
                  ),
                  if (_range.start > 0)
                    CircleMarker(
                      point: origin,
                      radius: _range.start,
                      useRadiusInMeter: true,
                      color: Colors.transparent,
                      borderColor: const Color(0xAAE36C52),
                      borderStrokeWidth: 1.5,
                    ),
                ],
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: origin,
                    width: 24,
                    height: 24,
                    child: Container(
                      decoration: BoxDecoration(
                        color: _accent,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: const [
                          BoxShadow(blurRadius: 5, color: Colors.black38),
                        ],
                      ),
                    ),
                  ),
                  for (final place in places)
                    Marker(
                      point: place.location,
                      width: place.id == _selected?.id ? 46 : 38,
                      height: place.id == _selected?.id ? 46 : 38,
                      child: GestureDetector(
                        onTap: () => _showPlaceDetails(place),
                        child: Container(
                          decoration: BoxDecoration(
                            color: place.type.color,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                            boxShadow: const [
                              BoxShadow(blurRadius: 4, color: Colors.black38),
                            ],
                          ),
                          child: Icon(
                            place.type.icon,
                            color: Colors.white,
                            size: place.id == _selected?.id ? 22 : 19,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              RichAttributionWidget(
                attributions: [
                  TextSourceAttribution(
                    'OpenStreetMap contributors',
                    onTap: () => _openLink(
                      Uri.https('www.openstreetmap.org', '/copyright'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          Positioned(
            top: 12,
            left: 12,
            child: _mapPill(
              icon: Icons.place_outlined,
              text: _showSaved
                  ? '${places.length} saved'
                  : '${places.length} nearby',
            ),
          ),
          Positioned(
            right: 12,
            bottom: 12,
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              elevation: 3,
              child: IconButton(
                tooltip: 'Center map on me',
                onPressed: () =>
                    _mapController.move(origin, _zoomFor(_range.end)),
                icon: const Icon(Icons.my_location, color: _ink),
              ),
            ),
          ),
          if (_searching)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(minHeight: 3),
            ),
        ],
      ),
    );
  }

  Widget _mapPill({required IconData icon, required String text}) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: _accent),
            const SizedBox(width: 5),
            Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }

  Widget _buildCategories() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(
            'EXPLORE BY CATEGORY',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: _muted,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            scrollDirection: Axis.horizontal,
            children: [
              for (final type in PlaceType.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    avatar: Icon(type.icon, size: 17, color: type.color),
                    label: Text(type.label),
                    selected: _types.contains(type),
                    showCheckmark: false,
                    backgroundColor: Colors.white,
                    selectedColor: _accent.withAlpha(22),
                    side: BorderSide(
                      color: _types.contains(type) ? _accent : _line,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    labelStyle: TextStyle(
                      color: _types.contains(type) ? _accent : _ink,
                      fontSize: 13,
                      fontWeight: _types.contains(type)
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    onSelected: (selected) {
                      setState(() {
                        selected ? _types.add(type) : _types.remove(type);
                        _showSaved = false;
                      });
                      _scheduleSearch();
                    },
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDistanceFilter() {
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x090F1B3C),
            blurRadius: 16,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.radar, color: _accent, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Search radius',
                  style: TextStyle(color: _ink, fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                '${formatDistance(_range.start)} – ${formatDistance(_range.end)}',
                style: const TextStyle(color: _muted, fontSize: 13),
              ),
            ],
          ),
          RangeSlider(
            values: _range,
            min: 0,
            max: kMaxSliderMeters,
            divisions: 50,
            labels: RangeLabels(
              formatDistance(_range.start),
              formatDistance(_range.end),
            ),
            onChanged: (value) => setState(() => _range = value),
            onChangeEnd: (value) {
              if (_mapReady) {
                _mapController.move(_origin!, _zoomFor(value.end));
              }
              _scheduleSearch();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildResultsHeader() {
    final count = _showSaved ? _savedPlaces.length : _places.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 18, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _showSaved ? 'Your saved places' : 'Nearby places',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: _ink,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  _searching && !_showSaved
                      ? 'Finding places around you…'
                      : '$count ${count == 1 ? 'place' : 'places'} to explore',
                  style: const TextStyle(color: _muted, fontSize: 13),
                ),
              ],
            ),
          ),
          OutlinedButton.icon(
            onPressed: _loadingSaved
                ? null
                : () => setState(() {
                      _showSaved = !_showSaved;
                      _selected = null;
                    }),
            icon: Icon(
                _showSaved ? Icons.explore_outlined : Icons.bookmark_border),
            label:
                Text(_showSaved ? 'Explore' : 'Saved (${_savedPlaces.length})'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _ink,
              backgroundColor: Colors.white,
              side: const BorderSide(color: _line),
            ),
          ),
        ],
      ),
    );
  }

  Widget _messagePanel(
    String message, {
    required IconData icon,
    Widget? action,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 36),
      child: Column(
        children: [
          Icon(icon, size: 34, color: const Color(0xFF7F9690)),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, height: 1.4),
          ),
          if (action != null) ...[
            const SizedBox(height: 12),
            action,
          ],
        ],
      ),
    );
  }

  Widget _placeCard(Place place) {
    final saved = _savedPlaces.any((item) => item.id == place.id);
    final coordinates =
        '${place.location.latitude.toStringAsFixed(5)}, ${place.location.longitude.toStringAsFixed(5)}';
    return Card(
      elevation: 1,
      shadowColor: const Color(0x0C19233D),
      margin: const EdgeInsets.only(bottom: 12),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: _line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _showPlaceDetails(place),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          child: Row(
            children: [
              _categoryIcon(place.type),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      place.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        place.type.label,
                        _showSaved
                            ? 'Saved place'
                            : formatDistance(place.distanceMeters),
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: _muted, fontSize: 12),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      place.address ?? 'No street address · $coordinates',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: place.address == null ? _accent : _muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: saved ? 'Remove saved place' : 'Save place',
                onPressed: () => _toggleSaved(place),
                icon: Icon(
                  saved ? Icons.bookmark : Icons.bookmark_border,
                  color: saved ? _accent : _muted,
                ),
              ),
              IconButton(
                tooltip: 'Directions',
                onPressed: () => _directions(place),
                icon: const Icon(Icons.directions, color: _accent),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
