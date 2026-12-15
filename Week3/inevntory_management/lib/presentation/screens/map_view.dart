import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:inevntory_management/models/handover_model.dart';
import 'package:inevntory_management/presentation/providers/item_provider.dart';
import 'package:provider/provider.dart';

class MapView extends StatefulWidget {
  const MapView({super.key});

  @override
  State<MapView> createState() => _MapViewState();
}

class _MapViewState extends State<MapView> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      context.read<ItemProvider>().loadHandOver();
    });
  }

  void _showDetails(HandOverModel h) {
    final item = context.read<ItemProvider>().getItemById(h.itemLocalId);
    showModalBottomSheet(
      context: context,
      builder: (_) => Padding(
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
              Text(
                'Sku: ${item.sku}  --  Stock: ${item.stock}  --  \$ ${item.price}',
              ),
            const SizedBox(height: 10),
            Text('Handover to: ${h.recepientName}'),
            Text('Lat: ${h.latitude}, Lng: ${h.longitude}'),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final markers = <Marker>[];
    for (final i in context.watch<ItemProvider>().handoverList) {
      final lat = i.latitude;
      final lng = i.longitude;
      if (lat == null || lng == null) continue;
      markers.add(
        Marker(
          point: LatLng(lat, lng),
          width: 50,
          height: 50,
          child: GestureDetector(
            onTap: () => _showDetails(i),
            child: const Icon(Icons.location_pin, color: Colors.red, size: 40),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          "Map screen",
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
      ),
      body: Padding(
        padding: EdgeInsets.all(16),
        child: FlutterMap(
          options: MapOptions(
            initialCenter: LatLng(31.47588, 74.34265),
            initialZoom: 13,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.inevntory_management',
              errorTileCallback: (tile, error, stackTrace) {
                Text("failed to load data");
                debugPrint('Failed to load tile ${tile.coordinates}: $error');
              },
            ),

            ExpandableAttributionLayer(
              expandedBuilder: (BuildContext context) {
                return InkWell(
                  onTap: () {
                    launchUrl(
                      Uri.parse('https://www.openstreetmap.org/copyright'),
                    );
                  },
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Text('© OpenStreetMap contributors'),
                  ),
                );
              },
            ),
            MarkerLayer(markers: markers),
          ],
        ),
      ),
    );
  }
}
