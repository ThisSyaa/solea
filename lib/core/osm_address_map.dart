import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'app_theme.dart';

class _OsmPlaceSuggestion {
  final String displayName;
  final double lat;
  final double lon;

  const _OsmPlaceSuggestion({
    required this.displayName,
    required this.lat,
    required this.lon,
  });
}

class OsmAddressMap extends StatefulWidget {
  final double? latitude;
  final double? longitude;
  final String? initialSearchText;
  final void Function(String address, double lat, double lng) onLocationPicked;

  const OsmAddressMap({
    super.key,
    this.latitude,
    this.longitude,
    this.initialSearchText,
    required this.onLocationPicked,
  });

  @override
  State<OsmAddressMap> createState() => _OsmAddressMapState();
}

class _OsmAddressMapState extends State<OsmAddressMap> {
  static const LatLng _defaultCenter = LatLng(-6.2088, 106.8456);

  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: kIsWeb
          ? null
          : const {'User-Agent': 'SOLEA-Store-App/1.0'},
    ),
  );

  late LatLng _selectedPoint;
  bool _hasPin = false;
  bool _isSearching = false;
  bool _isResolvingAddress = false;
  String? _statusMessage;
  List<_OsmPlaceSuggestion> _suggestions = const [];

  @override
  void initState() {
    super.initState();
    if (widget.latitude != null && widget.longitude != null) {
      _selectedPoint = LatLng(widget.latitude!, widget.longitude!);
      _hasPin = true;
    } else {
      _selectedPoint = _defaultCenter;
      _hasPin = false;
    }
  }

  @override
  void didUpdateWidget(covariant OsmAddressMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.latitude != null &&
        widget.longitude != null &&
        (widget.latitude != oldWidget.latitude ||
            widget.longitude != oldWidget.longitude)) {
      final target = LatLng(widget.latitude!, widget.longitude!);
      _selectedPoint = target;
      _hasPin = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        try {
          _mapController.move(target, 16);
        } catch (_) {}
      });
    } else if (widget.latitude == null &&
        widget.longitude == null &&
        (oldWidget.latitude != null || oldWidget.longitude != null)) {
      _selectedPoint = _defaultCenter;
      _hasPin = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        try {
          _mapController.move(_defaultCenter, 13);
        } catch (_) {}
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _mapController.dispose();
    _dio.close();
    super.dispose();
  }

  Future<void> _searchLocation([String? customQuery]) async {
    final query = (customQuery ?? _searchController.text).trim();
    if (query.isEmpty) {
      setState(() {
        _suggestions = const [];
        _statusMessage = 'Masukkan nama jalan, kecamatan, atau kota.';
      });
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isSearching = true;
      _statusMessage = null;
      _suggestions = const [];
    });

    try {
      final response = await _dio.get<dynamic>(
        'https://nominatim.openstreetmap.org/search',
        queryParameters: <String, dynamic>{
          'q': query,
          'format': 'json',
          'limit': 5,
          'countrycodes': 'id',
          'addressdetails': 1,
          'accept-language': 'id',
        },
      );

      if (!mounted) return;

      final raw = response.data;
      final parsed = <_OsmPlaceSuggestion>[];

      if (raw is List) {
        for (final item in raw) {
          if (item is! Map) continue;
          final lat = double.tryParse(item['lat']?.toString() ?? '');
          final lon = double.tryParse(item['lon']?.toString() ?? '');
          final name = item['display_name']?.toString().trim() ?? '';
          if (lat != null && lon != null && name.isNotEmpty) {
            parsed.add(
              _OsmPlaceSuggestion(
                displayName: name,
                lat: lat,
                lon: lon,
              ),
            );
          }
        }
      }

      setState(() {
        _isSearching = false;
        _suggestions = parsed;
        _statusMessage = parsed.isEmpty
            ? 'Lokasi tidak ditemukan. Coba kata kunci yang lebih umum.'
            : null;
      });

      if (parsed.length == 1) {
        _selectSuggestion(parsed.first);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _statusMessage =
            'Gagal mencari lokasi dari OpenStreetMap. Periksa koneksi internet.';
      });
    }
  }

  void _selectSuggestion(_OsmPlaceSuggestion place) {
    final target = LatLng(place.lat, place.lon);
    setState(() {
      _selectedPoint = target;
      _hasPin = true;
      _suggestions = const [];
      _statusMessage = null;
    });

    try {
      _mapController.move(target, 16);
    } catch (_) {}

    widget.onLocationPicked(place.displayName, place.lat, place.lon);
  }

  Future<void> _handleMapTap(LatLng point) async {
    setState(() {
      _selectedPoint = point;
      _hasPin = true;
      _suggestions = const [];
      _isResolvingAddress = true;
      _statusMessage = null;
    });

    try {
      final response = await _dio.get<dynamic>(
        'https://nominatim.openstreetmap.org/reverse',
        queryParameters: <String, dynamic>{
          'lat': point.latitude.toStringAsFixed(6),
          'lon': point.longitude.toStringAsFixed(6),
          'format': 'json',
          'addressdetails': 1,
          'accept-language': 'id',
        },
      );

      if (!mounted) return;

      String resolved = '';
      final data = response.data;
      if (data is Map) {
        resolved = data['display_name']?.toString().trim() ?? '';
      }

      setState(() {
        _isResolvingAddress = false;
        if (resolved.isEmpty) {
          _statusMessage =
              'Titik ditandai, tetapi detail jalan tidak ditemukan. Lengkapi alamat secara manual.';
        }
      });

      if (resolved.isNotEmpty) {
        widget.onLocationPicked(resolved, point.latitude, point.longitude);
      } else {
        widget.onLocationPicked('', point.latitude, point.longitude);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isResolvingAddress = false;
        _statusMessage =
            'Titik ditandai, gagal mengambil nama alamat otomatis.';
      });
      widget.onLocationPicked('', point.latitude, point.longitude);
    }
  }

  void _zoomBy(double delta) {
    try {
      final camera = _mapController.camera;
      final nextZoom = (camera.zoom + delta).clamp(4.0, 18.0);
      _mapController.move(camera.center, nextZoom);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final helperBg = context.pick(
      const Color(0xFFF5F3EE),
      const Color(0xFF242A27),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Pin lokasi peta',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: context.ink,
                ),
              ),
            ),
            if (widget.initialSearchText != null &&
                widget.initialSearchText!.trim().isNotEmpty)
              TextButton.icon(
                onPressed: _isSearching
                    ? null
                    : () {
                        final text = widget.initialSearchText!.trim();
                        _searchController.text = text;
                        _searchLocation(text);
                      },
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(
                  Icons.my_location_rounded,
                  size: 14,
                  color: context.forest,
                ),
                label: Text(
                  'Cari dari alamat',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: context.forest,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _searchLocation(),
                style: TextStyle(fontSize: 13, color: context.ink),
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  hintText: 'Cari jalan, kelurahan, atau kota...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 19),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          tooltip: 'Hapus pencarian',
                          icon: const Icon(Icons.close_rounded, size: 17),
                          onPressed: () {
                            setState(() {
                              _searchController.clear();
                              _suggestions = const [];
                              _statusMessage = null;
                            });
                          },
                        )
                      : null,
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 44,
              child: ElevatedButton(
                onPressed: _isSearching ? null : () => _searchLocation(),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  minimumSize: const Size(0, 44),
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
                    : const Text('Cari'),
              ),
            ),
          ],
        ),
        if (_suggestions.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: context.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.line),
            ),
            child: Column(
              children: [
                for (int i = 0; i < _suggestions.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: context.line),
                  InkWell(
                    onTap: () => _selectSuggestion(_suggestions[i]),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.place_outlined,
                            size: 17,
                            color: context.forest,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _suggestions[i].displayName,
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.4,
                                color: context.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        Container(
          height: 230,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: context.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: _selectedPoint,
                  initialZoom: _hasPin ? 16 : 13,
                  onTap: (_, point) => _handleMapTap(point),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.solea.app',
                  ),
                  if (_hasPin)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: _selectedPoint,
                          width: 44,
                          height: 44,
                          alignment: Alignment.topCenter,
                          child: const Icon(
                            Icons.location_pin,
                            size: 42,
                            color: Color(0xFFD93025),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              Positioned(
                top: 10,
                left: 10,
                right: 54,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: context.card.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: context.line),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_isResolvingAddress) ...[
                          SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: context.forest,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Mengambil alamat...',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: context.ink,
                            ),
                          ),
                        ] else ...[
                          Icon(
                            Icons.touch_app_outlined,
                            size: 13,
                            color: context.forest,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              _hasPin
                                  ? '${_selectedPoint.latitude.toStringAsFixed(5)}, ${_selectedPoint.longitude.toStringAsFixed(5)}'
                                  : 'Ketuk peta untuk pilih lokasi',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: context.ink,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 10,
                bottom: 28,
                child: Column(
                  children: [
                    _MapZoomButton(
                      icon: Icons.add_rounded,
                      tooltip: 'Perbesar',
                      onTap: () => _zoomBy(1),
                    ),
                    const SizedBox(height: 6),
                    _MapZoomButton(
                      icon: Icons.remove_rounded,
                      tooltip: 'Perkecil',
                      onTap: () => _zoomBy(-1),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 8,
                bottom: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: context.card.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '© OpenStreetMap contributors',
                    style: TextStyle(
                      fontSize: 9.5,
                      color: context.muted,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_statusMessage != null) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            decoration: BoxDecoration(
              color: helperBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              _statusMessage!,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: context.muted,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _MapZoomButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _MapZoomButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.card.withValues(alpha: 0.94),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: context.line),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(icon, size: 18, color: context.ink),
          ),
        ),
      ),
    );
  }
}
