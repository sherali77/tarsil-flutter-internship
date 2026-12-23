class LocationModel {
  final double latitude;
  final double longitude;
  final double accuracy;

  LocationModel({
    required this.latitude,
    required this.longitude,
    required this.accuracy,
  });

  bool get isValid =>
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180 &&
      accuracy >= 0;
}
