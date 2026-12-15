import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

class MapView extends StatelessWidget {
  const MapView({super.key});

  @override
  Widget build(BuildContext context) {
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
            MarkerLayer(
              markers: [
                Marker(
                  point: LatLng(31.47588, 74.34265),
                  width: 50,
                  height: 50,
                  child: Icon(Icons.location_pin, color: Colors.red, size: 40),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
