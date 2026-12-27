import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/gadek_theme.dart';

class LocationMapScreen extends StatefulWidget {
  const LocationMapScreen({super.key});

  @override
  State<LocationMapScreen> createState() => _LocationMapScreenState();
}

class _LocationMapScreenState extends State<LocationMapScreen> {
  // Gadek Nursery (Cheras Branch) default coordinates
  static const LatLng _branchLocation = LatLng(3.1068, 101.7259);

  final MapController _mapController = MapController();
  final TextEditingController _searchCtrl = TextEditingController();
  final Distance _distance = const Distance();

  LatLng? _deliveryPin;
  String _selectedAddress =
      'Tap on the map or search an address to pin delivery.';
  bool _isSearching = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _searchAddress() async {
    final query = _searchCtrl.text.trim();
    if (query.isEmpty) return;

    setState(() => _isSearching = true);
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(query)}&format=json&limit=1',
      );
      final res = await http.get(
        uri,
        headers: {'User-Agent': 'GadekMobilePOS/1.0'},
      );

      if (res.statusCode != 200) {
        throw Exception('Geocoding service unavailable');
      }

      final data = jsonDecode(res.body) as List<dynamic>;
      if (data.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Location not found. Try a more specific address.'),
          ),
        );
        return;
      }

      final first = data.first as Map<String, dynamic>;
      final lat = double.parse(first['lat'].toString());
      final lon = double.parse(first['lon'].toString());
      final displayName = first['display_name'].toString();
      final target = LatLng(lat, lon);

      setState(() {
        _deliveryPin = target;
        _selectedAddress = displayName;
      });
      _mapController.move(target, 15);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          content: Text('Search failed: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSearching = false);
    }
  }

  Future<void> _openInGoogleMaps(LatLng target) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&origin=${_branchLocation.latitude},${_branchLocation.longitude}&destination=${target.latitude},${target.longitude}&travelmode=driving',
    );
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.red,
          content: Text('Could not open Google Maps.'),
        ),
      );
    }
  }

  void _resetToBranch() {
    _mapController.move(_branchLocation, 14);
  }

  @override
  Widget build(BuildContext context) {
    final double? distanceKm = _deliveryPin != null
        ? _distance.as(LengthUnit.Kilometer, _branchLocation, _deliveryPin!)
        : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Branch & Delivery Map'),
        actions: [
          IconButton(
            tooltip: 'Center on Cheras Branch',
            icon: const Icon(Icons.my_location),
            onPressed: _resetToBranch,
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onSubmitted: (_) => _searchAddress(),
                    decoration: const InputDecoration(
                      hintText: 'Search delivery address or area...',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                  ),
                  onPressed: _isSearching ? null : _searchAddress,
                  child: _isSearching
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Go'),
                ),
              ],
            ),
          ),

          // Interactive OpenStreetMap
          Expanded(
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: _branchLocation,
                initialZoom: 13.5,
                onTap: (_, point) {
                  setState(() {
                    _deliveryPin = point;
                    _selectedAddress =
                        'Pinned: ${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}';
                  });
                },
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.gadek.mobile_pos',
                ),
                MarkerLayer(
                  markers: [
                    // Cheras Branch Marker
                    const Marker(
                      point: _branchLocation,
                      width: 44,
                      height: 44,
                      child: Icon(
                        Icons.store_mall_directory,
                        color: GadekTheme.forestDark,
                        size: 38,
                      ),
                    ),
                    // Optional Delivery Pin
                    if (_deliveryPin != null)
                      Marker(
                        point: _deliveryPin!,
                        width: 44,
                        height: 44,
                        child: const Icon(
                          Icons.location_pin,
                          color: Colors.red,
                          size: 42,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // Bottom Info Panel
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 8,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Image.asset(
                      'assets/images/logo.png',
                      height: 22,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Gadek Nursery — Cheras Branch',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                        color: GadekTheme.forestDark,
                      ),
                    ),
                    const Spacer(),
                    if (distanceKm != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: GadekTheme.limeAccent.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${distanceKm.toStringAsFixed(1)} km away',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: GadekTheme.forestDark,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _selectedAddress,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                ),
                if (_deliveryPin != null) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => _openInGoogleMaps(_deliveryPin!),
                      icon: const Icon(Icons.directions),
                      label: const Text('GET DIRECTIONS IN GOOGLE MAPS'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
