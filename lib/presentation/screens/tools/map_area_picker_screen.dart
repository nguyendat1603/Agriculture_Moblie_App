import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../core/utils/vietnamese_text.dart';
import '../../../data/datasources/remote/http_transport.dart';
import '../../../data/models/farm_plot_models.dart';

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

class _LocationSearchResult {
  final String title;
  final String subtitle;
  final double lat;
  final double lng;
  final bool isOnline;

  const _LocationSearchResult({
    required this.title,
    required this.subtitle,
    required this.lat,
    required this.lng,
    this.isOnline = false,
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

  static const List<_LocationSearchResult> _vnDirectory = [
    _LocationSearchResult(
      title: 'Đà Lạt',
      subtitle: 'Thành phố Đà Lạt, Lâm Đồng',
      lat: 11.9404,
      lng: 108.4583,
    ),
    _LocationSearchResult(
      title: 'Đức Trọng',
      subtitle: 'Huyện Đức Trọng, Lâm Đồng',
      lat: 11.7335,
      lng: 108.3742,
    ),
    _LocationSearchResult(
      title: 'Đơn Dương',
      subtitle: 'Huyện Đơn Dương, Lâm Đồng',
      lat: 11.8056,
      lng: 108.5458,
    ),
    _LocationSearchResult(
      title: 'Bảo Lộc',
      subtitle: 'Thành phố Bảo Lộc, Lâm Đồng',
      lat: 11.5480,
      lng: 107.8077,
    ),
    _LocationSearchResult(
      title: 'Lâm Đồng',
      subtitle: 'Tỉnh Lâm Đồng, Tây Nguyên',
      lat: 11.5753,
      lng: 108.1429,
    ),
    _LocationSearchResult(
      title: 'Long Khánh',
      subtitle: 'Thành phố Long Khánh, Đồng Nai',
      lat: 10.9356,
      lng: 107.2429,
    ),
    _LocationSearchResult(
      title: 'Đồng Nai',
      subtitle: 'Tỉnh Đồng Nai, Đông Nam Bộ',
      lat: 10.9574,
      lng: 106.8427,
    ),
    _LocationSearchResult(
      title: 'Xuân Lộc',
      subtitle: 'Huyện Xuân Lộc, Đồng Nai',
      lat: 10.9270,
      lng: 107.4024,
    ),
    _LocationSearchResult(
      title: 'Cần Thơ',
      subtitle: 'Phong Điền, TP. Cần Thơ',
      lat: 10.0085,
      lng: 105.6675,
    ),
    _LocationSearchResult(
      title: 'Củ Chi',
      subtitle: 'Huyện Củ Chi, TP. Hồ Chí Minh',
      lat: 11.0067,
      lng: 106.5132,
    ),
    _LocationSearchResult(
      title: 'TP. Hồ Chí Minh',
      subtitle: 'Bình Chánh / Hóc Môn, TP. Hồ Chí Minh',
      lat: 10.8231,
      lng: 106.6297,
    ),
    _LocationSearchResult(
      title: 'Hà Nội',
      subtitle: 'Đông Anh, TP. Hà Nội',
      lat: 21.1376,
      lng: 105.8477,
    ),
    _LocationSearchResult(
      title: 'Mê Linh',
      subtitle: 'Huyện Mê Linh, TP. Hà Nội',
      lat: 21.1823,
      lng: 105.7166,
    ),
    _LocationSearchResult(
      title: 'Đắk Lắk',
      subtitle: 'Buôn Ma Thuột, Đắk Lắk',
      lat: 12.6667,
      lng: 108.0500,
    ),
    _LocationSearchResult(
      title: 'Gia Lai',
      subtitle: 'Pleiku, Tỉnh Gia Lai',
      lat: 13.9833,
      lng: 108.0000,
    ),
    _LocationSearchResult(
      title: 'Tiền Giang',
      subtitle: 'Cai Lậy / Mỹ Tho, Tiền Giang',
      lat: 10.4050,
      lng: 106.1180,
    ),
    _LocationSearchResult(
      title: 'Bến Tre',
      subtitle: 'Chợ Lách, Tỉnh Bến Tre',
      lat: 10.2434,
      lng: 106.1782,
    ),
    _LocationSearchResult(
      title: 'Sơn La',
      subtitle: 'Thành phố Sơn La, Tỉnh Sơn La',
      lat: 21.3256,
      lng: 103.9188,
    ),
    _LocationSearchResult(
      title: 'Mộc Châu',
      subtitle: 'Thị xã Mộc Châu, Sơn La',
      lat: 20.8467,
      lng: 104.6400,
    ),
    _LocationSearchResult(
      title: 'Tây Ninh',
      subtitle: 'Tỉnh Tây Ninh, Đông Nam Bộ',
      lat: 11.3352,
      lng: 106.1099,
    ),
    _LocationSearchResult(
      title: 'Bình Thuận',
      subtitle: 'Hàm Thuận Nam, Bình Thuận',
      lat: 10.8758,
      lng: 107.9324,
    ),
    _LocationSearchResult(
      title: 'Ninh Thuận',
      subtitle: 'Phan Rang - Tháp Chàm, Ninh Thuận',
      lat: 11.5643,
      lng: 108.9886,
    ),
    _LocationSearchResult(
      title: 'Đồng Tháp',
      subtitle: 'Sa Đéc / Cao Lãnh, Đồng Tháp',
      lat: 10.2925,
      lng: 105.7565,
    ),
    _LocationSearchResult(
      title: 'Long An',
      subtitle: 'Bến Lức / Tân An, Long An',
      lat: 10.5359,
      lng: 106.4137,
    ),
    _LocationSearchResult(
      title: 'Vĩnh Long',
      subtitle: 'Bình Minh, Tỉnh Vĩnh Long',
      lat: 10.2537,
      lng: 105.9722,
    ),
    _LocationSearchResult(
      title: 'Bắc Giang',
      subtitle: 'Lục Ngạn, Tỉnh Bắc Giang',
      lat: 21.3802,
      lng: 106.5656,
    ),
    _LocationSearchResult(
      title: 'Hưng Yên',
      subtitle: 'Khoái Châu, Tỉnh Hưng Yên',
      lat: 20.8226,
      lng: 105.9756,
    ),
    _LocationSearchResult(
      title: 'Đà Nẵng',
      subtitle: 'Hòa Vang, TP. Đà Nẵng',
      lat: 16.0175,
      lng: 108.1333,
    ),
  ];

  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  Timer? _searchDebounce;
  int _searchEpoch = 0;

  late List<LatLngPoint> _vertices;
  bool _isSatellite = true;
  late String _locationLabel;
  late LatLng _initialCenter;
  List<_LocationSearchResult> _searchResults = const [];
  bool _isSearchingRemote = false;
  bool _showSearchDropdown = false;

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

  void _onTapMap(TapPosition tapPosition, LatLng point) {
    if (_showSearchDropdown || _searchFocusNode.hasFocus) {
      _searchFocusNode.unfocus();
      setState(() => _showSearchDropdown = false);
      return;
    }
    setState(() {
      _vertices.add(LatLngPoint(point.latitude, point.longitude));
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
        const Duration(milliseconds: 380),
        () => _fetchNominatimResults(query, localMatches),
      );
    }
  }

  List<_LocationSearchResult> _filterLocalDirectory(String rawQuery) {
    final normQuery = normalizeVietnamese(rawQuery);
    if (normQuery.isEmpty) return const [];
    final scored = <(_LocationSearchResult, int)>[];
    for (final item in _vnDirectory) {
      final normTitle = normalizeVietnamese(item.title);
      final normSub = normalizeVietnamese(item.subtitle);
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

  Future<void> _fetchNominatimResults(
    String query,
    List<_LocationSearchResult> localMatches,
  ) async {
    final epoch = ++_searchEpoch;
    if (!mounted) return;
    setState(() => _isSearchingRemote = true);

    try {
      final uri = Uri.https(
        'nominatim.openstreetmap.org',
        '/search',
        {
          'format': 'geojson',
          'countrycodes': 'vn',
          'limit': '5',
          'q': query,
        },
      );
      final data = await httpRequestJson(
        method: 'GET',
        url: uri.toString(),
        timeout: const Duration(milliseconds: 4000),
      );
      if (!mounted || epoch != _searchEpoch) return;

      final remote = <_LocationSearchResult>[];
      final features = data?['features'];
      if (features is List) {
        for (final feat in features) {
          if (feat is! Map<String, dynamic>) continue;
          final geom = feat['geometry'];
          final props = feat['properties'];
          if (geom is! Map<String, dynamic> || props is! Map<String, dynamic>) {
            continue;
          }
          final coords = geom['coordinates'];
          if (coords is! List || coords.length < 2) continue;
          final lng = (coords[0] as num?)?.toDouble();
          final lat = (coords[1] as num?)?.toDouble();
          if (lat == null || lng == null) continue;

          final displayName = (props['display_name'] as String?)?.trim() ?? '';
          final name = (props['name'] as String?)?.trim() ?? '';
          final parts = displayName
              .split(',')
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty)
              .toList();
          final title = name.isNotEmpty
              ? name
              : (parts.isNotEmpty ? parts.first : query);
          final subtitle = parts.length > 1
              ? parts.skip(1).take(3).join(', ')
              : (displayName.isNotEmpty ? displayName : 'Việt Nam');

          remote.add(
            _LocationSearchResult(
              title: title,
              subtitle: subtitle,
              lat: lat,
              lng: lng,
              isOnline: true,
            ),
          );
        }
      }

      // Merge local instant matches + remote Nominatim results without close duplicates
      final merged = <_LocationSearchResult>[...localMatches];
      for (final r in remote) {
        final duplicate = merged.any(
          (m) =>
              (m.lat - r.lat).abs() < 0.015 && (m.lng - r.lng).abs() < 0.015,
        );
        if (!duplicate) {
          merged.add(r);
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

  void _selectSearchResult(_LocationSearchResult result) {
    _searchDebounce?.cancel();
    _searchFocusNode.unfocus();
    final label = result.subtitle.isNotEmpty &&
            !result.subtitle.toLowerCase().startsWith(result.title.toLowerCase())
        ? '${result.title}, ${result.subtitle.split(',').first.trim()}'
        : result.title;
    setState(() {
      _locationLabel = label;
      _initialCenter = LatLng(result.lat, result.lng);
      _searchController.text = result.title;
      _showSearchDropdown = false;
    });
    _mapController.move(LatLng(result.lat, result.lng), 16.0);
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {
      _searchResults = const [];
      _showSearchDropdown = false;
      _isSearchingRemote = false;
    });
  }

  void _undoLastVertex() {
    if (_vertices.isEmpty) return;
    setState(() {
      _vertices.removeLast();
    });
  }

  void _clearVertices() {
    if (_vertices.isEmpty) return;
    setState(() {
      _vertices.clear();
    });
  }

  void _jumpToRegion(_RegionPreset region) {
    _searchFocusNode.unfocus();
    setState(() {
      _locationLabel = region.locationLabel;
      _initialCenter = LatLng(region.lat, region.lng);
      _showSearchDropdown = false;
    });
    _mapController.move(LatLng(region.lat, region.lng), 16.0);
  }

  void _confirmSelection() {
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
    final MapAreaPickerResult result = (
      polygon: List<LatLngPoint>.unmodifiable(_vertices),
      areaM2: _areaM2,
      lat: centroid.$1,
      lng: centroid.$2,
      locationLabel: _locationLabel,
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
        title: const Text(
          'Đo diện tích bản đồ',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Material(
              color: PlantixTheme.primaryTint,
              shape: const StadiumBorder(
                side: BorderSide(color: PlantixTheme.primaryBorder, width: 1),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => setState(() => _isSatellite = !_isSatellite),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _isSatellite
                            ? Icons.satellite_alt_rounded
                            : Icons.map_outlined,
                        size: 15,
                        color: PlantixTheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _isSatellite ? 'Vệ tinh' : 'Đường phố',
                        style: const TextStyle(
                          color: PlantixTheme.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Minimal region chips bar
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
              child: Row(
                children: _regions.map((region) {
                  final selected = _locationLabel == region.locationLabel;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Material(
                      color: selected
                          ? PlantixTheme.primary
                          : PlantixTheme.background,
                      shape: StadiumBorder(
                        side: BorderSide(
                          color: selected
                              ? PlantixTheme.primary
                              : PlantixTheme.border,
                          width: 1,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _jumpToRegion(region),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Text(
                            region.label,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w600,
                              color: selected
                                  ? Colors.white
                                  : PlantixTheme.textSecondary,
                            ),
                          ),
                        ),
                      ),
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

                // Floating Google Maps-style Location Search Bar (#FFFFFF, radius: 28, whisper shadow)
                Positioned(
                  top: 12,
                  left: 12,
                  right: 12,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: PlantixTheme.surface,
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: PlantixTheme.border,
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF122118)
                                  .withValues(alpha: 0.09),
                              blurRadius: 16,
                              offset: const Offset(0, 4),
                            ),
                          ],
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
                            final trimmed = q.trim();
                            if (trimmed.isEmpty) return;
                            final local = _filterLocalDirectory(trimmed);
                            setState(() {
                              _searchResults = local;
                              _showSearchDropdown = true;
                            });
                            _fetchNominatimResults(trimmed, local);
                          },
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: PlantixTheme.textPrimary,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Tìm vị trí (Đà Lạt, Đức Trọng, Củ Chi...)',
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
                                    color: PlantixTheme.textSecondary,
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
                          decoration: BoxDecoration(
                            color: PlantixTheme.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: PlantixTheme.border,
                              width: 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF122118)
                                    .withValues(alpha: 0.10),
                                blurRadius: 18,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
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
                                return ListTile(
                                  dense: true,
                                  visualDensity: VisualDensity.compact,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 2,
                                  ),
                                  leading: Container(
                                    width: 30,
                                    height: 30,
                                    decoration: const BoxDecoration(
                                      color: PlantixTheme.surfaceSubtle,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      item.isOnline
                                          ? Icons.public_rounded
                                          : Icons.location_on_outlined,
                                      size: 16,
                                      color: PlantixTheme.primary,
                                    ),
                                  ),
                                  title: Text(
                                    item.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: PlantixTheme.textPrimary,
                                    ),
                                  ),
                                  subtitle: Text(
                                    item.subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: PlantixTheme.textMuted,
                                    ),
                                  ),
                                  onTap: () => _selectSearchResult(item),
                                );
                              },
                            ),
                          ),
                        ),
                      ] else if (_showSearchDropdown &&
                          !_isSearchingRemote &&
                          _searchController.text.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Container(
                          decoration: BoxDecoration(
                            color: PlantixTheme.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: PlantixTheme.border,
                              width: 1,
                            ),
                            boxShadow: PlantixTheme.cardShadow,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: const Text(
                            'Không tìm thấy địa điểm khớp. Thử nhập tên tỉnh/huyện (VD: Đà Lạt, Đức Trọng, Củ Chi).',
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
                                  .withValues(alpha: 0.78),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _vertices.length < 3
                                  ? 'Chạm bản đồ để chấm góc ruộng (${_vertices.length}/3 điểm)'
                                  : 'Đã khoanh ${_vertices.length} điểm • Chạm tiếp để mở rộng',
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

                // Undo / Clear floating controls
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FloatingActionButton.small(
                        heroTag: 'map_undo',
                        elevation: 2,
                        shape: const CircleBorder(
                          side: BorderSide(
                            color: PlantixTheme.border,
                            width: 1,
                          ),
                        ),
                        onPressed: _vertices.isEmpty ? null : _undoLastVertex,
                        backgroundColor: PlantixTheme.surface,
                        foregroundColor: PlantixTheme.textPrimary,
                        tooltip: 'Hoàn tác điểm cuối',
                        child: const Icon(Icons.undo_rounded, size: 19),
                      ),
                      const SizedBox(height: 8),
                      FloatingActionButton.small(
                        heroTag: 'map_clear',
                        elevation: 2,
                        shape: const CircleBorder(
                          side: BorderSide(
                            color: PlantixTheme.border,
                            width: 1,
                          ),
                        ),
                        onPressed: _vertices.isEmpty ? null : _clearVertices,
                        backgroundColor: PlantixTheme.surface,
                        foregroundColor: PlantixTheme.coral,
                        tooltip: 'Xóa tất cả điểm',
                        child: const Icon(
                          Icons.delete_outline_rounded,
                          size: 19,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Clean white bottom sheet area readout (m² / ha / mẫu) + solid #1F5E3B confirm pill CTA
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            decoration: BoxDecoration(
              color: PlantixTheme.surface,
              border: const Border(
                top: BorderSide(color: PlantixTheme.border, width: 1),
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF122118).withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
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
                            width: 16,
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
                            width: 16,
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
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.my_location_rounded,
                        size: 14,
                        color: PlantixTheme.textMuted,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${centroid.$1.toStringAsFixed(5)}, ${centroid.$2.toStringAsFixed(5)} • $_locationLabel',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PlantixTheme.tabularValueStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: PlantixTheme.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: PlantixTheme.primary,
                        foregroundColor: Colors.white,
                        shape: const StadiumBorder(),
                      ),
                      onPressed:
                          _vertices.length >= 3 ? _confirmSelection : null,
                      icon: const Icon(
                        Icons.check_rounded,
                        size: 18,
                      ),
                      label: const Text('Xác nhận diện tích & vị trí'),
                    ),
                  ),
                ],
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
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: PlantixTheme.tabularValueStyle(
              fontSize: 13.5,
              color: highlight ? PlantixTheme.primary : PlantixTheme.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
