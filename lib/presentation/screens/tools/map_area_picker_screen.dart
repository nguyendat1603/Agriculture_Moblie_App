import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../core/utils/vietnamese_text.dart';
import '../../../data/datasources/remote/agro_api_client.dart';
import '../../../data/models/farm_plot_models.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';

typedef MapAreaPickerResult = ({
  List<LatLngPoint> polygon,
  double areaM2,
  double lat,
  double lng,
  String locationLabel,
});

class _RegionPreset {
  final String label;
  final String locationLabel;
  final double lat;
  final double lng;

  const _RegionPreset({
    required this.label,
    required this.locationLabel,
    required this.lat,
    required this.lng,
  });
}

/// Công cụ khoanh vùng thửa ruộng trên bản đồ vệ tinh / đường phố (flutter_map).
class MapAreaPickerScreen extends StatefulWidget {
  final List<LatLngPoint> initialPolygon;
  final double? initialLat;
  final double? initialLng;
  final String? initialLocationLabel;

  const MapAreaPickerScreen({
    super.key,
    this.initialPolygon = const [],
    this.initialLat,
    this.initialLng,
    this.initialLocationLabel,
  });

  @override
  State<MapAreaPickerScreen> createState() => _MapAreaPickerScreenState();
}

class _MapAreaPickerScreenState extends State<MapAreaPickerScreen> {
  static const String _satelliteUrl =
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
  static const String _streetUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  static const List<_RegionPreset> _regions = [
    _RegionPreset(
      label: 'Đà Lạt',
      locationLabel: 'Đà Lạt, Lâm Đồng',
      lat: 11.9404,
      lng: 108.4583,
    ),
    _RegionPreset(
      label: 'Đồng Nai',
      locationLabel: 'Long Khánh, Đồng Nai',
      lat: 10.9356,
      lng: 107.2429,
    ),
    _RegionPreset(
      label: 'Cần Thơ',
      locationLabel: 'Phong Điền, Cần Thơ',
      lat: 10.0085,
      lng: 105.6675,
    ),
    _RegionPreset(
      label: 'Hà Nội',
      locationLabel: 'Đông Anh, Hà Nội',
      lat: 21.1376,
      lng: 105.8477,
    ),
  ];

  static const List<PlaceSearchResult> _vnDirectory = [
    PlaceSearchResult(
      name: 'Đà Lạt',
      formattedAddress: 'Thành phố Đà Lạt, Lâm Đồng',
      lat: 11.9404,
      lng: 108.4583,
      placeType: 'city',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Đức Trọng',
      formattedAddress: 'Huyện Đức Trọng, Lâm Đồng',
      lat: 11.7335,
      lng: 108.3742,
      placeType: 'district',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Đơn Dương',
      formattedAddress: 'Huyện Đơn Dương, Lâm Đồng',
      lat: 11.8056,
      lng: 108.5458,
      placeType: 'district',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Bảo Lộc',
      formattedAddress: 'Thành phố Bảo Lộc, Lâm Đồng',
      lat: 11.5480,
      lng: 107.8077,
      placeType: 'city',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Lâm Đồng',
      formattedAddress: 'Tỉnh Lâm Đồng, Tây Nguyên',
      lat: 11.5753,
      lng: 108.1429,
      placeType: 'province',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Long Khánh',
      formattedAddress: 'Thành phố Long Khánh, Đồng Nai',
      lat: 10.9356,
      lng: 107.2429,
      placeType: 'city',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Đồng Nai',
      formattedAddress: 'Tỉnh Đồng Nai, Đông Nam Bộ',
      lat: 10.9574,
      lng: 106.8427,
      placeType: 'province',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Xuân Lộc',
      formattedAddress: 'Huyện Xuân Lộc, Đồng Nai',
      lat: 10.9270,
      lng: 107.4024,
      placeType: 'district',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Cần Thơ',
      formattedAddress: 'Phong Điền, TP. Cần Thơ',
      lat: 10.0085,
      lng: 105.6675,
      placeType: 'city',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Củ Chi',
      formattedAddress: 'Huyện Củ Chi, TP. Hồ Chí Minh',
      lat: 11.0067,
      lng: 106.5132,
      placeType: 'district',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'TP. Hồ Chí Minh',
      formattedAddress: 'Bình Chánh / Hóc Môn, TP. Hồ Chí Minh',
      lat: 10.8231,
      lng: 106.6297,
      placeType: 'city',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Hà Nội',
      formattedAddress: 'Đông Anh, TP. Hà Nội',
      lat: 21.1376,
      lng: 105.8477,
      placeType: 'city',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Đường Tạ Quang Bửu',
      formattedAddress: 'Phường Bách Khoa, Quận Hai Bà Trưng, Hà Nội',
      lat: 21.0046,
      lng: 105.8466,
      placeType: 'street',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Mê Linh',
      formattedAddress: 'Huyện Mê Linh, TP. Hà Nội',
      lat: 21.1823,
      lng: 105.7166,
      placeType: 'district',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Đắk Lắk',
      formattedAddress: 'Buôn Ma Thuột, Đắk Lắk',
      lat: 12.6667,
      lng: 108.0500,
      placeType: 'province',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Gia Lai',
      formattedAddress: 'Pleiku, Tỉnh Gia Lai',
      lat: 13.9833,
      lng: 108.0000,
      placeType: 'province',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Tiền Giang',
      formattedAddress: 'Cai Lậy / Mỹ Tho, Tiền Giang',
      lat: 10.4050,
      lng: 106.1180,
      placeType: 'province',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Bến Tre',
      formattedAddress: 'Chợ Lách, Tỉnh Bến Tre',
      lat: 10.2434,
      lng: 106.1782,
      placeType: 'province',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Sơn La',
      formattedAddress: 'Thành phố Sơn La, Tỉnh Sơn La',
      lat: 21.3256,
      lng: 103.9188,
      placeType: 'province',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Mộc Châu',
      formattedAddress: 'Thị xã Mộc Châu, Sơn La',
      lat: 20.8467,
      lng: 104.6400,
      placeType: 'district',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Tây Ninh',
      formattedAddress: 'Tỉnh Tây Ninh, Đông Nam Bộ',
      lat: 11.3352,
      lng: 106.1099,
      placeType: 'province',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Bình Thuận',
      formattedAddress: 'Hàm Thuận Nam, Bình Thuận',
      lat: 10.8758,
      lng: 107.9324,
      placeType: 'province',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Ninh Thuận',
      formattedAddress: 'Phan Rang - Tháp Chàm, Ninh Thuận',
      lat: 11.5643,
      lng: 108.9886,
      placeType: 'province',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Đồng Tháp',
      formattedAddress: 'Sa Đéc / Cao Lãnh, Đồng Tháp',
      lat: 10.2925,
      lng: 105.7565,
      placeType: 'province',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Long An',
      formattedAddress: 'Bến Lức / Tân An, Long An',
      lat: 10.5359,
      lng: 106.4137,
      placeType: 'province',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Vĩnh Long',
      formattedAddress: 'Bình Minh, Tỉnh Vĩnh Long',
      lat: 10.2537,
      lng: 105.9722,
      placeType: 'province',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Bắc Giang',
      formattedAddress: 'Lục Ngạn, Tỉnh Bắc Giang',
      lat: 21.3802,
      lng: 106.5656,
      placeType: 'province',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Hưng Yên',
      formattedAddress: 'Khoái Châu, Tỉnh Hưng Yên',
      lat: 20.8226,
      lng: 105.9756,
      placeType: 'province',
      provider: 'offline_fallback',
    ),
    PlaceSearchResult(
      name: 'Đà Nẵng',
      formattedAddress: 'Hòa Vang, TP. Đà Nẵng',
      lat: 16.0175,
      lng: 108.1333,
      placeType: 'city',
      provider: 'offline_fallback',
    ),
  ];

  final AgroApiClient _apiClient = const AgroApiClient();
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  Timer? _searchDebounce;
  Timer? _reverseDebounce;
  int _searchEpoch = 0;
  int _reverseEpoch = 0;

  late List<LatLngPoint> _vertices;
  bool _isSatellite = true;
  late String _locationLabel;
  late LatLng _initialCenter;
  List<PlaceSearchResult> _searchResults = const [];
  bool _isSearchingRemote = false;
  bool _showSearchDropdown = false;
  bool _hasExplicitSearchLabel = false;
  bool _isConfirming = false;
  String? _resolvedCentroidKey;
  LatLng? _focusPin;
  String? _focusPinLabel;

  @override
  void initState() {
    super.initState();
    _vertices = List<LatLngPoint>.from(widget.initialPolygon);
    _locationLabel = widget.initialLocationLabel ?? _regions.first.locationLabel;

    if (_vertices.isNotEmpty) {
      final centroid = computePolygonCentroid(_vertices);
      _initialCenter = LatLng(centroid.$1, centroid.$2);
    } else if (widget.initialLat != null && widget.initialLng != null) {
      _initialCenter = LatLng(widget.initialLat!, widget.initialLng!);
    } else {
      _initialCenter = LatLng(_regions.first.lat, _regions.first.lng);
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _reverseDebounce?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  double get _areaM2 => computeGeodesicAreaM2(_vertices);

  (double, double) get _centroid {
    if (_vertices.isEmpty) {
      return (_initialCenter.latitude, _initialCenter.longitude);
    }
    return computePolygonCentroid(_vertices);
  }

  String _centroidKey((double, double) c) =>
      '${c.$1.toStringAsFixed(4)},${c.$2.toStringAsFixed(4)}';

  void _onTapMap(TapPosition tapPosition, LatLng point) {
    if (_showSearchDropdown || _searchFocusNode.hasFocus) {
      _searchFocusNode.unfocus();
      setState(() => _showSearchDropdown = false);
      return;
    }
    setState(() {
      _vertices.add(LatLngPoint(point.latitude, point.longitude));
    });
    if (_vertices.length >= 3 && !_hasExplicitSearchLabel) {
      _scheduleCentroidReverseGeocode();
    }
  }

  void _scheduleCentroidReverseGeocode() {
    _reverseDebounce?.cancel();
    _reverseDebounce = Timer(const Duration(milliseconds: 420), () async {
      if (!mounted || _vertices.length < 3 || _hasExplicitSearchLabel) return;
      final centroid = _centroid;
      final key = _centroidKey(centroid);
      if (_resolvedCentroidKey == key) return;
      final epoch = ++_reverseEpoch;
      final resolved = await _apiClient.reverseGeocode(centroid.$1, centroid.$2);
      if (!mounted || epoch != _reverseEpoch || _hasExplicitSearchLabel) return;
      if (resolved != null && resolved.trim().isNotEmpty) {
        setState(() {
          _locationLabel = resolved.trim();
          _resolvedCentroidKey = key;
        });
      }
    });
  }

  void _onSearchChanged(String rawQuery) {
    _searchDebounce?.cancel();
    final query = rawQuery.trim();
    if (query.isEmpty) {
      setState(() {
        _searchResults = const [];
        _showSearchDropdown = false;
        _isSearchingRemote = false;
      });
      return;
    }

    final localMatches = _filterLocalDirectory(query);
    setState(() {
      _searchResults = localMatches;
      _showSearchDropdown = true;
    });

    if (query.length >= 2) {
      _searchDebounce = Timer(
        const Duration(milliseconds: 320),
        () => _fetchPlaceResults(query, localMatches),
      );
    }
  }

  List<PlaceSearchResult> _filterLocalDirectory(String rawQuery) {
    final normQuery = normalizeVietnamese(rawQuery);
    if (normQuery.isEmpty) return const [];
    final scored = <(PlaceSearchResult, int)>[];
    for (final item in _vnDirectory) {
      final normTitle = normalizeVietnamese(item.name);
      final normSub = normalizeVietnamese(item.formattedAddress);
      if (normTitle == normQuery) {
        scored.add((item, 0));
      } else if (normTitle.startsWith(normQuery)) {
        scored.add((item, 1));
      } else if (normTitle.contains(normQuery)) {
        scored.add((item, 2));
      } else if (normSub.contains(normQuery)) {
        scored.add((item, 3));
      }
    }
    scored.sort((a, b) => a.$2.compareTo(b.$2));
    return scored.take(6).map((e) => e.$1).toList();
  }

  Future<void> _fetchPlaceResults(
    String query,
    List<PlaceSearchResult> localMatches,
  ) async {
    final epoch = ++_searchEpoch;
    if (!mounted) return;
    setState(() => _isSearchingRemote = true);

    try {
      final remote = await _apiClient.searchPlaces(query);
      if (!mounted || epoch != _searchEpoch) return;

      // Ưu tiên kết quả trực tuyến cấp đường/phường (Google Maps / Photon / Nominatim),
      // sau đó bổ sung danh bạ nội bộ nếu chưa trùng tọa độ.
      final merged = <PlaceSearchResult>[...remote];
      for (final local in localMatches) {
        final duplicate = merged.any(
          (m) =>
              (m.lat - local.lat).abs() < 0.012 &&
              (m.lng - local.lng).abs() < 0.012,
        );
        if (!duplicate) {
          merged.add(local);
        }
      }

      setState(() {
        _searchResults = merged.take(7).toList();
        _isSearchingRemote = false;
      });
    } catch (_) {
      if (!mounted || epoch != _searchEpoch) return;
      setState(() => _isSearchingRemote = false);
    }
  }

  void _selectSearchResult(PlaceSearchResult result) {
    _searchDebounce?.cancel();
    _reverseDebounce?.cancel();
    _searchFocusNode.unfocus();

    final formatted = result.formattedAddress.trim();
    final label = formatted.isNotEmpty ? formatted : result.name;
    final target = LatLng(result.lat, result.lng);

    setState(() {
      _locationLabel = label;
      _hasExplicitSearchLabel = true;
      _initialCenter = target;
      _focusPin = target;
      _focusPinLabel = result.name;
      _searchController.text = result.name;
      _showSearchDropdown = false;
    });
    _mapController.move(target, 17.5);
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {
      _searchResults = const [];
      _showSearchDropdown = false;
      _isSearchingRemote = false;
      _focusPin = null;
      _focusPinLabel = null;
    });
  }

  void _undoLastVertex() {
    if (_vertices.isEmpty) return;
    setState(() {
      _vertices.removeLast();
    });
    if (_vertices.length >= 3 && !_hasExplicitSearchLabel) {
      _scheduleCentroidReverseGeocode();
    }
  }

  void _clearVertices() {
    if (_vertices.isEmpty) return;
    _reverseDebounce?.cancel();
    setState(() {
      _vertices.clear();
      _resolvedCentroidKey = null;
    });
  }

  void _jumpToRegion(_RegionPreset region) {
    _searchFocusNode.unfocus();
    _reverseDebounce?.cancel();
    setState(() {
      _locationLabel = region.locationLabel;
      _hasExplicitSearchLabel = false;
      _resolvedCentroidKey = null;
      _initialCenter = LatLng(region.lat, region.lng);
      _focusPin = null;
      _focusPinLabel = null;
      _showSearchDropdown = false;
    });
    _mapController.move(LatLng(region.lat, region.lng), 16.0);
  }

  Future<void> _confirmSelection() async {
    if (_isConfirming) return;
    if (_vertices.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng chấm ít nhất 3 điểm để tạo vùng thửa ruộng.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final centroid = _centroid;
    String finalLabel = _locationLabel;

    if (!_hasExplicitSearchLabel) {
      final key = _centroidKey(centroid);
      if (_resolvedCentroidKey != key) {
        setState(() => _isConfirming = true);
        try {
          final resolved = await _apiClient
              .reverseGeocode(centroid.$1, centroid.$2)
              .timeout(const Duration(milliseconds: 1400), onTimeout: () => null);
          if (resolved != null && resolved.trim().isNotEmpty) {
            finalLabel = resolved.trim();
            _resolvedCentroidKey = key;
          }
        } catch (_) {
          // Giữ nguyên _locationLabel nếu ngoại tuyến
        }
        if (!mounted) return;
        setState(() {
          _locationLabel = finalLabel;
          _isConfirming = false;
        });
      }
    }

    if (!mounted) return;
    final MapAreaPickerResult result = (
      polygon: List<LatLngPoint>.unmodifiable(_vertices),
      areaM2: _areaM2,
      lat: centroid.$1,
      lng: centroid.$2,
      locationLabel: finalLabel,
    );
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final areaM2 = _areaM2;
    final areaHa = areaM2 / 10000.0;
    final mauBacBo = areaM2 / 3600.0;
    final mauNamBo = areaM2 / 10000.0;
    final centroid = _centroid;
    final latLngPoints = _vertices.map((p) => LatLng(p.lat, p.lng)).toList();

    return Scaffold(
      backgroundColor: PlantixTheme.background,
      appBar: AppBar(
        backgroundColor: PlantixTheme.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Đo bản đồ',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Tactile3DPillChip(
                label: _isSatellite ? 'Vệ tinh' : 'Đường phố',
                icon: _isSatellite
                    ? Icons.satellite_alt_rounded
                    : Icons.map_outlined,
                selected: _isSatellite,
                compact: true,
                onTap: () => setState(() => _isSatellite = !_isSatellite),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Soft 3D region preset pills bar
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              color: PlantixTheme.surface,
              border: Border(
                bottom: BorderSide(color: PlantixTheme.border, width: 1),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(
                children: _regions.map((region) {
                  final selected = _locationLabel == region.locationLabel;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Tactile3DPillChip(
                      label: region.label,
                      selected: selected,
                      compact: true,
                      onTap: () => _jumpToRegion(region),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),

          // Interactive Map Area
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _initialCenter,
                    initialZoom: 16.5,
                    onTap: _onTapMap,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: _isSatellite ? _satelliteUrl : _streetUrl,
                      userAgentPackageName: 'com.mamxanh.agro_ot_mobile',
                    ),
                    if (latLngPoints.length >= 3)
                      PolygonLayer(
                        polygons: [
                          Polygon(
                            points: latLngPoints,
                            color: PlantixTheme.primary.withValues(alpha: 0.24),
                            borderColor: PlantixTheme.primary,
                            borderStrokeWidth: 2.5,
                          ),
                        ],
                      ),
                    if (_focusPin != null)
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _focusPin!,
                            width: 150,
                            height: 66,
                            alignment: Alignment.topCenter,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_focusPinLabel != null &&
                                    _focusPinLabel!.isNotEmpty)
                                  Container(
                                    constraints:
                                        const BoxConstraints(maxWidth: 146),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: PlantixTheme.surface,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: PlantixTheme.coral,
                                        width: 1,
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Color(0x2E000000),
                                          blurRadius: 6,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Text(
                                      _focusPinLabel!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: PlantixTheme.textPrimary,
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 2),
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: PlantixTheme.coral,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 2.5,
                                    ),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color(0x40000000),
                                        blurRadius: 8,
                                        offset: Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.location_on_rounded,
                                    size: 18,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    if (latLngPoints.isNotEmpty)
                      MarkerLayer(
                        markers: List.generate(latLngPoints.length, (index) {
                          return Marker(
                            point: latLngPoints[index],
                            width: 28,
                            height: 28,
                            child: Container(
                              decoration: BoxDecoration(
                                color: PlantixTheme.primary,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x33000000),
                                    blurRadius: 6,
                                    offset: Offset(0, 2),
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '${index + 1}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                  ],
                ),

                // Soft 3D Floating Google Maps Location Search Bar
                Positioned(
                  top: 12,
                  left: 12,
                  right: 12,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        decoration: PlantixTheme.soft3DDecoration(
                          radius: 28,
                          elevated: true,
                        ),
                        child: TextField(
                          controller: _searchController,
                          focusNode: _searchFocusNode,
                          textInputAction: TextInputAction.search,
                          onTap: () {
                            if (_searchResults.isNotEmpty) {
                              setState(() => _showSearchDropdown = true);
                            }
                          },
                          onChanged: _onSearchChanged,
                          onSubmitted: (q) {
                            _searchDebounce?.cancel();
                            final trimmed = q.trim();
                            if (trimmed.isEmpty) return;
                            final local = _filterLocalDirectory(trimmed);
                            setState(() {
                              _searchResults = local;
                              _showSearchDropdown = true;
                            });
                            _fetchPlaceResults(trimmed, local);
                          },
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: PlantixTheme.textPrimary,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Tìm đường, phường, xã...',
                            hintStyle: const TextStyle(
                              fontSize: 13,
                              color: PlantixTheme.textMuted,
                              fontWeight: FontWeight.w400,
                            ),
                            isDense: true,
                            filled: true,
                            fillColor: Colors.transparent,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            prefixIcon: _isSearchingRemote
                                ? const Padding(
                                    padding: EdgeInsets.all(13),
                                    child: SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: PlantixTheme.primary,
                                      ),
                                    ),
                                  )
                                : const Icon(
                                    Icons.search_rounded,
                                    size: 20,
                                    color: PlantixTheme.primary,
                                  ),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    tooltip: 'Xóa tìm kiếm',
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: PlantixTheme.textMuted,
                                    ),
                                    onPressed: _clearSearch,
                                  )
                                : null,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(28),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(28),
                              borderSide: BorderSide.none,
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(28),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      if (_showSearchDropdown && _searchResults.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Container(
                          decoration: PlantixTheme.soft3DDecoration(
                            radius: PlantixTheme.radiusCard,
                            elevated: true,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Material(
                            type: MaterialType.transparency,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 220),
                              child: ListView.separated(
                              shrinkWrap: true,
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              itemCount: _searchResults.length,
                              separatorBuilder: (_, __) => const Divider(
                                height: 1,
                                color: PlantixTheme.border,
                              ),
                              itemBuilder: (context, index) {
                                final item = _searchResults[index];
                                final isGoogle = item.provider == 'google_maps';
                                final providerBadge =
                                    isGoogle ? 'Google Maps' : 'Bản đồ VN';
                                final subtitle =
                                    item.formattedAddress.isNotEmpty &&
                                            item.formattedAddress != item.name
                                        ? item.formattedAddress
                                        : 'Việt Nam';
                                return ListTile(
                                  dense: true,
                                  visualDensity: VisualDensity.compact,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 3,
                                  ),
                                  leading: Container(
                                    width: 30,
                                    height: 30,
                                    decoration: BoxDecoration(
                                      color: isGoogle
                                          ? PlantixTheme.primaryTint
                                          : PlantixTheme.surfaceSubtle,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      isGoogle
                                          ? Icons.location_on_rounded
                                          : Icons.map_outlined,
                                      size: 16,
                                      color: PlantixTheme.primary,
                                    ),
                                  ),
                                  title: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: PlantixTheme.textPrimary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isGoogle
                                              ? PlantixTheme.primaryTint
                                              : PlantixTheme.surfaceSubtle,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                          border: Border.all(
                                            color: isGoogle
                                                ? PlantixTheme.primaryBorder
                                                : PlantixTheme.border,
                                            width: 0.8,
                                          ),
                                        ),
                                        child: Text(
                                          providerBadge,
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            color: isGoogle
                                                ? PlantixTheme.primary
                                                : PlantixTheme.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      subtitle,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: PlantixTheme.textMuted,
                                        height: 1.25,
                                      ),
                                    ),
                                  ),
                                  onTap: () => _selectSearchResult(item),
                                );
                              },
                            ),
                            ),
                          ),
                        ),
                      ] else if (_showSearchDropdown &&
                          !_isSearchingRemote &&
                          _searchController.text.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Container(
                          decoration: PlantixTheme.soft3DDecoration(
                            radius: 16,
                            elevated: true,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: const Text(
                            'Không tìm thấy địa điểm khớp.',
                            style: TextStyle(
                              fontSize: 12,
                              color: PlantixTheme.textMuted,
                            ),
                          ),
                        ),
                      ] else ...[
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: PlantixTheme.textPrimary
                                  .withValues(alpha: 0.80),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _vertices.length < 3
                                  ? 'Chấm góc ruộng (${_vertices.length}/3)'
                                  : '${_vertices.length} điểm · Chạm để mở rộng',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Soft 3D Undo / Clear floating controls
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Tactile3DIconButton(
                        icon: Icons.undo_rounded,
                        size: 42,
                        iconSize: 19,
                        circular: true,
                        variant: TactileButtonVariant.surface,
                        enabled: _vertices.isNotEmpty,
                        tooltip: 'Hoàn tác điểm cuối',
                        onPressed: _vertices.isEmpty ? null : _undoLastVertex,
                      ),
                      const SizedBox(height: 8),
                      Tactile3DIconButton(
                        icon: Icons.delete_outline_rounded,
                        size: 42,
                        iconSize: 19,
                        circular: true,
                        variant: TactileButtonVariant.surface,
                        customIconColor: PlantixTheme.coral,
                        enabled: _vertices.isNotEmpty,
                        tooltip: 'Xóa tất cả điểm',
                        onPressed: _vertices.isEmpty ? null : _clearVertices,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Soft 3D Clay bottom area sheet (m² / ha / mẫu) + Tactile3DButton confirm CTA
          ColoredBox(
            color: PlantixTheme.background,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Clay3DCard(
                  elevated: true,
                  borderRadius: 22,
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: PlantixTheme.surfaceSubtle,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: PlantixTheme.border),
                        ),
                        child: IntrinsicHeight(
                          child: Row(
                            children: [
                              Expanded(
                                child: _AreaMetricColumn(
                                  label: 'Diện tích',
                                  value: '${areaM2.toStringAsFixed(0)} m²',
                                  highlight: true,
                                ),
                              ),
                              const VerticalDivider(
                                width: 14,
                                thickness: 1,
                                color: PlantixTheme.border,
                              ),
                              Expanded(
                                child: _AreaMetricColumn(
                                  label: 'Hecta',
                                  value: '${areaHa.toStringAsFixed(3)} ha',
                                ),
                              ),
                              const VerticalDivider(
                                width: 14,
                                thickness: 1,
                                color: PlantixTheme.border,
                              ),
                              Expanded(
                                child: _AreaMetricColumn(
                                  label: 'Mẫu BB / NB',
                                  value:
                                      '${mauBacBo.toStringAsFixed(2)} / ${mauNamBo.toStringAsFixed(2)}',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 9),
                      Row(
                        children: [
                          const Icon(
                            Icons.my_location_rounded,
                            size: 14,
                            color: PlantixTheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${centroid.$1.toStringAsFixed(5)}, ${centroid.$2.toStringAsFixed(5)} · $_locationLabel',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PlantixTheme.tabularValueStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: PlantixTheme.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 11),
                      Tactile3DButton(
                        label: _isConfirming
                            ? 'Đang xác định địa chỉ...'
                            : 'Xác nhận diện tích',
                        icon: Icons.check_rounded,
                        variant: TactileButtonVariant.primary,
                        fullWidth: true,
                        isLoading: _isConfirming,
                        enabled: _vertices.length >= 3 && !_isConfirming,
                        onPressed: _confirmSelection,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AreaMetricColumn extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;

  const _AreaMetricColumn({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 10.5,
            color: PlantixTheme.textMuted,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: SmoothMetricText(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: highlight ? PlantixTheme.primary : PlantixTheme.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
