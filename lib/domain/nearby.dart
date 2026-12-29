import 'dart:math';

import 'visit.dart';

const nearbyMeters = 200;

typedef NearbyProject = ({Project project, double meters});

/// Active projects close enough to propose, nearest first.
List<NearbyProject> nearbyProjects(
  Iterable<Project> projects, {
  required double latitude,
  required double longitude,
}) {
  final near = <NearbyProject>[
    for (final project in projects)
      if (project case Project(archivedAt: null, latitude: final lat?, longitude: final lon?))
        (project: project, meters: metersBetween(latitude, longitude, lat, lon)),
  ];
  return near.where((n) => n.meters <= nearbyMeters).toList()..sort((a, b) => a.meters.compareTo(b.meters));
}

double metersBetween(double lat1, double lon1, double lat2, double lon2) {
  double radians(double degrees) => degrees * pi / 180;
  final a =
      pow(sin(radians(lat2 - lat1) / 2), 2) +
      cos(radians(lat1)) * cos(radians(lat2)) * pow(sin(radians(lon2 - lon1) / 2), 2);
  return 2 * 6371000 * asin(min(1, sqrt(a)));
}
