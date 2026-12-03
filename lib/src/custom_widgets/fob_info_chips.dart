import 'package:flutter/material.dart';
import 'package:hydrate_mobile_flutter/src/models/fobs.dart';

// Shows a fob's info as chips: what a fountain or bathroom has, and greyed out, what it doesn't
class FobInfoChips extends StatelessWidget {
  const FobInfoChips({super.key, required this.info});

  final dynamic info; // FountainInfo or BathroomInfo

  static String genderLabel(BathroomGender gender) {
    return switch (gender) {
      BathroomGender.male => "Male",
      BathroomGender.female => "Female",
      BathroomGender.allGender => "All gender",
    };
  }

  Widget buildChip(BuildContext context, IconData icon, String label, {bool available = true}) {
    final colors = Theme.of(context).colorScheme;
    final color = available ? colors.primary : colors.onSurfaceVariant;
    return Chip(
      avatar: Icon(icon, size: 18, color: color),
      label: Text(label, style: TextStyle(color: available ? null : colors.onSurfaceVariant)),
      visualDensity: VisualDensity.compact,
    );
  }

  @override
  Widget build(BuildContext context) {
    final chips = switch (info) {
      FountainInfo info => [
        buildChip(context, Icons.water_drop, info.bottleFiller ? "Bottle filler" : "No bottle filler",
            available: info.bottleFiller),
      ],
      BathroomInfo info => [
        buildChip(context, Icons.wc, genderLabel(info.gender)),
        buildChip(context, Icons.spa, info.sanitaryProducts ? "Period products" : "No period products",
            available: info.sanitaryProducts),
        buildChip(context, Icons.baby_changing_station, info.babyChanger ? "Baby changer" : "No baby changer",
            available: info.babyChanger),
      ],
      _ => <Widget>[],
    };
    return Wrap(spacing: 8, runSpacing: 4, children: chips);
  }
}
