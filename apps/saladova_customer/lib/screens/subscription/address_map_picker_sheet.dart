import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:saladova_core/saladova_core.dart';
import 'package:saladova_design_system/saladova_design_system.dart';

class MapAddressSelectionResult {
  final double latitude;
  final double longitude;
  final String area;
  final String streetLandmark;
  final String city;
  final String state;
  final String postalCode;
  final bool isEligible;
  final double distanceKm;

  const MapAddressSelectionResult({
    required this.latitude,
    required this.longitude,
    required this.area,
    required this.streetLandmark,
    required this.city,
    required this.state,
    required this.postalCode,
    this.isEligible = true,
    this.distanceKm = 0.0,
  });
}

/// Interactive OpenStreetMap slippy-tile + Nominatim geocoding picker sheet.
/// Supports:
/// - Viewing current location marker & recentering
/// - Searching real locations via Nominatim forward geocoding
/// - Dragging the map smoothly to position the center delivery pin
/// - Reverse geocoding the confirmed coordinates into editable address fields
class AddressMapPickerSheet extends StatefulWidget {
  final double initialLatitude;
  final double initialLongitude;
  final SaladovaApiClient? apiClient;
  final DeliveryConfig deliveryConfig;

  const AddressMapPickerSheet({
    super.key,
    required this.initialLatitude,
    required this.initialLongitude,
    this.apiClient,
    this.deliveryConfig = const DeliveryConfig(),
  });

  @override
  State<AddressMapPickerSheet> createState() => _AddressMapPickerSheetState();
}

class _AddressMapPickerSheetState extends State<AddressMapPickerSheet> {
  final SaladovaApiClient _fallbackClient = SaladovaApiClient();
  final TextEditingController _searchController = TextEditingController();

  late double _centerLat;
  late double _centerLng;
  int _zoom = 16;

  bool _isDragging = false;
  bool _isSearching = false;
  bool _isReverseGeocoding = false;
  String? _searchError;
  List<Map<String, dynamic>> _searchResults = [];

  String _resolvedArea = '';
  String _resolvedStreet = '';
  String _resolvedCity = 'Bengaluru';
  String _resolvedState = 'Karnataka';
  String _resolvedPostalCode = '';
  String _resolvedDisplayName = '';
  bool _isEligible = true;
  double _distanceKm = 0.0;

  Timer? _debounceTimer;

  SaladovaApiClient get _client => widget.apiClient ?? _fallbackClient;

  @override
  void initState() {
    super.initState();
    _centerLat = widget.initialLatitude;
    _centerLng = widget.initialLongitude;
    _resolveCurrentCenter();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  // Web Mercator projection helpers (256px standard OSM tile size)
  static const double _tileSize = 256.0;

  double _lngToWorldX(double lng, int zoom) {
    final n = math.pow(2, zoom).toDouble();
    return (lng + 180.0) / 360.0 * n;
  }

  double _latToWorldY(double lat, int zoom) {
    final clamped = lat.clamp(-85.0511, 85.0511);
    final latRad = clamped * math.pi / 180.0;
    final n = math.pow(2, zoom).toDouble();
    return (1.0 -
            math.log(math.tan(latRad) + 1.0 / math.cos(latRad)) / math.pi) /
        2.0 *
        n;
  }

  double _worldXToLng(double worldX, int zoom) {
    final n = math.pow(2, zoom).toDouble();
    final wrapped = ((worldX % n) + n) % n;
    return wrapped / n * 360.0 - 180.0;
  }

  double _worldYToLat(double worldY, int zoom) {
    final n = math.pow(2, zoom).toDouble();
    final clampedY = worldY.clamp(0.0, n - 0.0001);
    final nPi = math.pi - 2.0 * math.pi * clampedY / n;
    final sinhVal = 0.5 * (math.exp(nPi) - math.exp(-nPi));
    return (180.0 / math.pi) * math.atan(sinhVal);
  }

  void _onPanUpdate(DragUpdateDetails details) {
    final wx = _lngToWorldX(_centerLng, _zoom) - details.delta.dx / _tileSize;
    final wy = _latToWorldY(_centerLat, _zoom) - details.delta.dy / _tileSize;

    setState(() {
      _isDragging = true;
      _searchResults = [];
      _centerLng = _worldXToLng(wx, _zoom);
      _centerLat = _worldYToLat(wy, _zoom);
    });
  }

  void _onPanEnd(DragEndDetails _) {
    setState(() => _isDragging = false);
    _scheduleReverseGeocode();
  }

  void _scheduleReverseGeocode() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 450), () {
      _resolveCurrentCenter();
    });
  }

  void _changeZoom(int delta) {
    final nextZoom = (_zoom + delta).clamp(13, 18);
    if (nextZoom == _zoom) return;
    setState(() => _zoom = nextZoom);
  }

  void _recenterToCurrentLocation() {
    setState(() {
      _centerLat = widget.initialLatitude;
      _centerLng = widget.initialLongitude;
      _searchResults = [];
      _searchError = null;
    });
    _resolveCurrentCenter();
  }

  Future<void> _performSearch() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _isSearching = true;
      _searchError = null;
    });

    try {
      final results = await _client.searchAddressLocations(query);
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _searchResults = results;
        if (results.isEmpty) {
          _searchError = 'No locations found for "$query".';
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _searchError = 'Unable to reach location search. Check internet connection.';
      });
    }
  }

  void _selectSearchResult(Map<String, dynamic> item) {
    FocusScope.of(context).unfocus();
    final lat = (item['latitude'] as num?)?.toDouble() ?? _centerLat;
    final lng = (item['longitude'] as num?)?.toDouble() ?? _centerLng;

    setState(() {
      _centerLat = lat;
      _centerLng = lng;
      _zoom = 16;
      _searchResults = [];
      _searchError = null;
      _resolvedArea = item['area']?.toString() ?? '';
      _resolvedStreet = item['streetLandmark']?.toString() ?? '';
      _resolvedCity = item['city']?.toString() ?? 'Bengaluru';
      _resolvedState = item['state']?.toString() ?? 'Karnataka';
      _resolvedPostalCode = item['postalCode']?.toString() ?? '';
      _resolvedDisplayName = item['displayName']?.toString() ?? '';
    });

    _checkKitchenEligibility(lat, lng);
  }

  Future<void> _resolveCurrentCenter() async {
    final targetLat = _centerLat;
    final targetLng = _centerLng;

    setState(() => _isReverseGeocoding = true);

    try {
      final resolved = await _client.reverseGeocodeLocation(targetLat, targetLng);
      if (!mounted) return;
      // Ignore stale responses if pin moved further
      if ((targetLat - _centerLat).abs() > 0.0005 ||
          (targetLng - _centerLng).abs() > 0.0005) {
        return;
      }

      if (resolved != null) {
        setState(() {
          _resolvedArea = resolved['area']?.toString() ?? '';
          _resolvedStreet = resolved['streetLandmark']?.toString() ?? '';
          _resolvedCity = resolved['city']?.toString() ?? 'Bengaluru';
          _resolvedState = resolved['state']?.toString() ?? 'Karnataka';
          _resolvedPostalCode = resolved['postalCode']?.toString() ?? '';
          _resolvedDisplayName = resolved['displayName']?.toString() ?? '';
          _isReverseGeocoding = false;
        });
      } else {
        setState(() => _isReverseGeocoding = false);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isReverseGeocoding = false);
      }
    }

    _checkKitchenEligibility(targetLat, targetLng);
  }

  Future<void> _checkKitchenEligibility(double lat, double lng) async {
    try {
      final res = await _client.validateEligibility(lat, lng);
      final data = (res['data'] is Map<String, dynamic>) ? res['data'] : res;
      if (!mounted) return;
      setState(() {
        _isEligible = !widget.deliveryConfig.deliveryRadiusEnabled
            ? true
            : (data['isEligible'] == true);
        _distanceKm = (data['distanceKm'] as num?)?.toDouble() ?? _distanceKm;
      });
    } catch (_) {}
  }

  void _confirmSelection() {
    final fallbackTitle = _resolvedArea.isNotEmpty
        ? _resolvedArea
        : '${_centerLat.toStringAsFixed(4)}, ${_centerLng.toStringAsFixed(4)}';

    Navigator.pop(
      context,
      MapAddressSelectionResult(
        latitude: _centerLat,
        longitude: _centerLng,
        area: fallbackTitle,
        streetLandmark: _resolvedStreet,
        city: _resolvedCity.isNotEmpty ? _resolvedCity : 'Bengaluru',
        state: _resolvedState.isNotEmpty ? _resolvedState : 'Karnataka',
        postalCode: _resolvedPostalCode,
        isEligible: _isEligible,
        distanceKm: _distanceKm,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final sheetHeight = media.size.height * 0.90;

    return Container(
      height: sheetHeight,
      decoration: const BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Top Header & Handle
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
            child: Column(
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCD7E6),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_rounded,
                          color: AppColors.darkCharcoal),
                      onPressed: () => Navigator.pop(context),
                    ),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Select Delivery Location',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.darkCharcoal,
                            ),
                          ),
                          Text(
                            'Drag map to position the pin accurately',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 11.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Real Location Search Input
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _performSearch(),
                        style: const TextStyle(
                            fontFamily: 'Poppins', fontSize: 13),
                        decoration: InputDecoration(
                          hintText: 'Search area, street, or landmark...',
                          hintStyle: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12.5,
                            color: AppColors.textMuted,
                          ),
                          prefixIcon: const Icon(Icons.search_rounded,
                              color: AppColors.brandPurple, size: 20),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 18),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {
                                      _searchResults = [];
                                      _searchError = null;
                                    });
                                  },
                                )
                              : null,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 11),
                          filled: true,
                          fillColor: const Color(0xFFF8F6FB),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: AppColors.borderSubtle),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: AppColors.borderSubtle),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                const BorderSide(color: AppColors.brandPurple),
                          ),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _isSearching ? null : _performSearch,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.brandPurple,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(52, 44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isSearching
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Find',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Interactive OpenStreetMap Tile Viewport + Search Overlay
          Expanded(
            child: Stack(
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    return GestureDetector(
                      onPanUpdate: _onPanUpdate,
                      onPanEnd: _onPanEnd,
                      child: ClipRect(
                        child: Container(
                          color: const Color(0xFFEEEAF4),
                          child: Stack(
                            children: [
                              ..._buildVisibleTiles(
                                constraints.maxWidth,
                                constraints.maxHeight,
                              ),
                              _buildCurrentLocationMarker(
                                constraints.maxWidth,
                                constraints.maxHeight,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),

                // Center Delivery Pin
                Center(
                  child: IgnorePointer(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 120),
                          transform: Matrix4.translationValues(
                              0, _isDragging ? -10 : 0, 0),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppColors.brandPurple,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2.5),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.25),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.location_on_rounded,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                        ),
                        Container(
                          margin: const EdgeInsets.only(top: 2),
                          width: 10,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 22),
                      ],
                    ),
                  ),
                ),

                // Zoom & Current Location Controls
                Positioned(
                  right: 14,
                  bottom: 16,
                  child: Column(
                    children: [
                      _mapControlButton(
                        icon: Icons.my_location_rounded,
                        tooltip: 'Current Location',
                        iconColor: AppColors.brandPurple,
                        onTap: _recenterToCurrentLocation,
                      ),
                      const SizedBox(height: 10),
                      _mapControlButton(
                        icon: Icons.add_rounded,
                        tooltip: 'Zoom In',
                        onTap: () => _changeZoom(1),
                      ),
                      const SizedBox(height: 6),
                      _mapControlButton(
                        icon: Icons.remove_rounded,
                        tooltip: 'Zoom Out',
                        onTap: () => _changeZoom(-1),
                      ),
                    ],
                  ),
                ),

                // OSM Attribution
                Positioned(
                  left: 10,
                  bottom: 10,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      '© OpenStreetMap',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 9.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ),

                // Search Results Overlay
                if (_searchResults.isNotEmpty || _searchError != null)
                  Positioned(
                    top: 8,
                    left: 14,
                    right: 14,
                    child: Material(
                      elevation: 6,
                      borderRadius: BorderRadius.circular(14),
                      color: AppColors.pureWhite,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 240),
                        child: _searchError != null
                            ? Padding(
                                padding: const EdgeInsets.all(14),
                                child: Text(
                                  _searchError!,
                                  style: const TextStyle(
                                    fontFamily: 'Poppins',
                                    fontSize: 12.5,
                                    color: AppColors.coral,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                shrinkWrap: true,
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                itemCount: _searchResults.length,
                                separatorBuilder: (_, __) => const Divider(
                                  height: 1,
                                  color: Color(0xFFECE7F4),
                                ),
                                itemBuilder: (_, idx) {
                                  final item = _searchResults[idx];
                                  return ListTile(
                                    dense: true,
                                    leading: const Icon(
                                      Icons.place_outlined,
                                      color: AppColors.brandPurple,
                                      size: 20,
                                    ),
                                    title: Text(
                                      item['area']?.toString() ?? '',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.darkCharcoal,
                                      ),
                                    ),
                                    subtitle: Text(
                                      item['displayName']?.toString() ?? '',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: 'Poppins',
                                        fontSize: 11,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                    onTap: () => _selectSearchResult(item),
                                  );
                                },
                              ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Bottom Resolved Address Confirmation Panel
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(
              18,
              14,
              18,
              16 + media.padding.bottom,
            ),
            decoration: BoxDecoration(
              color: AppColors.pureWhite,
              border: const Border(top: BorderSide(color: Color(0xFFECE7F4))),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF272139).withValues(alpha: 0.06),
                  blurRadius: 12,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.pin_drop_rounded,
                      color: AppColors.brandPurple,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _isReverseGeocoding
                            ? 'Resolving address...'
                            : (_resolvedArea.isNotEmpty
                                ? _resolvedArea
                                : 'Pinned Location'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.darkCharcoal,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: _isEligible
                            ? const Color(0xFF0F8A43).withValues(alpha: 0.1)
                            : AppColors.coral.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _isEligible ? 'Serviceable' : 'Check Radius',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: _isEligible
                              ? const Color(0xFF0F8A43)
                              : AppColors.coral,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _resolvedDisplayName.isNotEmpty
                      ? _resolvedDisplayName
                      : 'Lat ${_centerLat.toStringAsFixed(5)}, Lng ${_centerLng.toStringAsFixed(5)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 12),
                SaladovaPrimaryButton(
                  label: 'Confirm Location',
                  fullWidth: true,
                  onPressed: _isReverseGeocoding ? null : _confirmSelection,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildVisibleTiles(double viewWidth, double viewHeight) {
    final n = math.pow(2, _zoom).toInt();
    final centerWx = _lngToWorldX(_centerLng, _zoom);
    final centerWy = _latToWorldY(_centerLat, _zoom);

    final minTx = (centerWx - (viewWidth / 2) / _tileSize).floor();
    final maxTx = (centerWx + (viewWidth / 2) / _tileSize).floor();
    final minTy = (centerWy - (viewHeight / 2) / _tileSize).floor();
    final maxTy = (centerWy + (viewHeight / 2) / _tileSize).floor();

    final widgets = <Widget>[];
    for (int ty = minTy; ty <= maxTy; ty++) {
      if (ty < 0 || ty >= n) continue;
      for (int tx = minTx; tx <= maxTx; tx++) {
        final wrappedX = ((tx % n) + n) % n;
        final left = viewWidth / 2 + (tx - centerWx) * _tileSize;
        final top = viewHeight / 2 + (ty - centerWy) * _tileSize;
        final tileUrl =
            'https://tile.openstreetmap.org/$_zoom/$wrappedX/$ty.png';

        widgets.add(
          Positioned(
            left: left,
            top: top,
            width: _tileSize + 0.5,
            height: _tileSize + 0.5,
            child: Image.network(
              tileUrl,
              fit: BoxFit.cover,
              headers: kIsWeb
                  ? null
                  : const {
                      'User-Agent': 'SaladovaCustomerApp/1.0',
                    },
              errorBuilder: (_, __, ___) => Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF3EFF8),
                  border: Border.all(
                    color: const Color(0xFFE3DCEB),
                    width: 0.5,
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }
    return widgets;
  }

  Widget _buildCurrentLocationMarker(double viewWidth, double viewHeight) {
    final centerWx = _lngToWorldX(_centerLng, _zoom);
    final centerWy = _latToWorldY(_centerLat, _zoom);
    final curWx = _lngToWorldX(widget.initialLongitude, _zoom);
    final curWy = _latToWorldY(widget.initialLatitude, _zoom);

    final left = viewWidth / 2 + (curWx - centerWx) * _tileSize - 10;
    final top = viewHeight / 2 + (curWy - centerWy) * _tileSize - 10;

    return Positioned(
      left: left,
      top: top,
      child: IgnorePointer(
        child: Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: const Color(0xFF2563EB).withValues(alpha: 0.22),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(
                color: const Color(0xFF2563EB),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _mapControlButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    Color iconColor = AppColors.darkCharcoal,
  }) {
    return Material(
      color: AppColors.pureWhite,
      elevation: 4,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Icon(icon, color: iconColor, size: 20),
          ),
        ),
      ),
    );
  }
}
