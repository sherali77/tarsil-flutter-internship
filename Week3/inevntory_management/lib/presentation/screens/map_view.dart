import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:inevntory_management/models/handover_model.dart';
import 'package:inevntory_management/presentation/providers/item_provider.dart';
import 'package:inevntory_management/presentation/screens/detail_Item.dart';
import 'package:provider/provider.dart';

class MapView extends StatefulWidget {
  const MapView({super.key});

  @override
  State<MapView> createState() => _MapViewState();
}

class _MapViewState extends State<MapView> {
  static const _defaultCenter = LatLng(31.47588, 74.34265);

  bool _loading = true;
  String? _loadError;
  bool _tilesOffline = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    final provider = context.read<ItemProvider>();
    await provider.loadHandOver();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _loadError = provider.errormsg;
    });
  }

  void _onTileError(TileImage tile, Object error, StackTrace? stackTrace) {
    debugPrint('Failed to load tile ${tile.coordinates}: $error');
    if (_tilesOffline || !mounted) return;
    setState(() => _tilesOffline = true);
  }

  bool _isValid(double? lat, double? lng) {
    if (lat == null || lng == null) return false;
    return lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180;
  }

  MapOptions _options(List<LatLng> points) {
    if (points.isEmpty) {
      return const MapOptions(initialCenter: _defaultCenter, initialZoom: 13);
    }
    if (points.length == 1) {
      return MapOptions(initialCenter: points.first, initialZoom: 15);
    }
    return MapOptions(
      initialCameraFit: CameraFit.coordinates(
        coordinates: points,
        padding: const EdgeInsets.all(48),
        maxZoom: 16,
      ),
    );
  }

  void _showDetails(HandOverModel h) {
    final item = context.read<ItemProvider>().getItemById(h.itemLocalId);
    showModalBottomSheet(
      context: context,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item?.name ?? 'Item not found',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            if (item != null)
              Text('SKU: ${item.sku}  •  Stock: ${item.stock}'),
            const SizedBox(height: 10),
            Text('Handed over to: ${h.recepientName}'),
            Text(
              'Lat ${h.latitude!.toStringAsFixed(5)}, '
              'Lng ${h.longitude!.toStringAsFixed(5)}'
              '${h.acuracymeters != null ? '  (±${h.acuracymeters!.toStringAsFixed(0)} m)' : ''}',
            ),
            Text('Status: ${h.syncStatus}'),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.open_in_new),
                label: const Text('Open item'),
                onPressed: item == null
                    ? null
                    : () {
                        Navigator.pop(sheetContext);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => DetailItem(item: item),
                          ),
                        );
                      },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _banner(String text, IconData icon) {
    return Material(
      color: Colors.orange.shade100,
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Icon(icon, size: 18, color: Colors.orange.shade900),
            const SizedBox(width: 8),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final handovers = context.watch<ItemProvider>().handoverList;

    final located = handovers
        .where((h) => _isValid(h.latitude, h.longitude))
        .toList();
    final points = located.map((h) => LatLng(h.latitude!, h.longitude!)).toList();

    final markers = [
      for (final h in located)
        Marker(
          point: LatLng(h.latitude!, h.longitude!),
          width: 50,
          height: 50,
          alignment: Alignment.topCenter,
          child: GestureDetector(
            onTap: () => _showDetails(h),
            child: const Icon(Icons.location_pin, color: Colors.red, size: 40),
          ),
        ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Handover map',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Reload',
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      body: _buildBody(markers, points),
    );
  }

  Widget _buildBody(List<Marker> markers, List<LatLng> points) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_loadError != null && _loadError!.isNotEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_loadError!),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    return Stack(
      children: [
        FlutterMap(
          options: _options(points),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.inevntory_management',
              errorTileCallback: _onTileError,
            ),
            MarkerLayer(markers: markers),
            SimpleAttributionLayer(
              builder: (context) => GestureDetector(
                onTap: () => launchUrl(
                  Uri.parse('https://www.openstreetmap.org/copyright'),
                ),
                child: const Text('© OpenStreetMap contributors'),
              ),
            ),
          ],
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Column(
            children: [
              if (_tilesOffline)
                _banner(
                  'Map offline. Markers still work.',
                  Icons.wifi_off,
                ),
              if (markers.isEmpty)
                _banner(
                  'No handovers with a location yet.',
                  Icons.info_outline,
                ),
            ],
          ),
        ),
      ],
    );
  }
}