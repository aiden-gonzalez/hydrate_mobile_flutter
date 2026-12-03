import 'package:flutter/material.dart';
import 'package:hydrate_mobile_flutter/src/custom_widgets/fob_info_chips.dart';
import 'package:hydrate_mobile_flutter/src/models/fobs.dart';

// Lets the user filter the map. Returns the new filters, or null if dismissed.
Future<FobFilters?> showFobFilterSheet(BuildContext context, FobFilters filters) {
  return showModalBottomSheet<FobFilters>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => FobFilterSheet(filters: filters),
  );
}

class FobFilterSheet extends StatefulWidget {
  const FobFilterSheet({super.key, required this.filters});

  final FobFilters filters;

  @override
  State<FobFilterSheet> createState() => _FobFilterSheetState();
}

class _FobFilterSheetState extends State<FobFilterSheet> {
  late FobType? type = widget.filters.type;
  late bool bottleFiller = widget.filters.bottleFiller;
  late BathroomGender? gender = widget.filters.gender;
  late bool sanitaryProducts = widget.filters.sanitaryProducts;
  late bool babyChanger = widget.filters.babyChanger;

  FobFilters get filters => FobFilters(
    type: type,
    bottleFiller: bottleFiller,
    gender: gender,
    sanitaryProducts: sanitaryProducts,
    babyChanger: babyChanger,
  );

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text("Filter places", style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            SegmentedButton<FobType?>(
              segments: const [
                ButtonSegment(value: null, label: Text("All")),
                ButtonSegment(value: FobType.fountain, icon: Icon(Icons.water_drop), label: Text("Fountains")),
                ButtonSegment(value: FobType.bathroom, icon: Icon(Icons.wc), label: Text("Bathrooms")),
              ],
              selected: {type},
              showSelectedIcon: false,
              onSelectionChanged: (selection) => setState(() => type = selection.first),
            ),
            const SizedBox(height: 8),
            // Options for the chosen type only, since fountains and bathrooms have different info
            if (type == FobType.fountain)
              SwitchListTile(
                title: const Text("Has a bottle filler"),
                secondary: const Icon(Icons.water_drop),
                value: bottleFiller,
                onChanged: (value) => setState(() => bottleFiller = value),
              ),
            if (type == FobType.bathroom) ...[
              DropdownButtonFormField<BathroomGender?>(
                initialValue: gender,
                decoration: const InputDecoration(labelText: 'Gender'),
                onChanged: (value) => setState(() => gender = value),
                items: [
                  const DropdownMenuItem(value: null, child: Text("Any")),
                  for (final value in BathroomGender.values)
                    DropdownMenuItem(value: value, child: Text(FobInfoChips.genderLabel(value))),
                ],
              ),
              SwitchListTile(
                title: const Text("Has period products"),
                secondary: const Icon(Icons.spa),
                value: sanitaryProducts,
                onChanged: (value) => setState(() => sanitaryProducts = value),
              ),
              SwitchListTile(
                title: const Text("Has a baby changer"),
                secondary: const Icon(Icons.baby_changing_station),
                value: babyChanger,
                onChanged: (value) => setState(() => babyChanger = value),
              ),
            ],
            if (type == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text("Choose fountains or bathrooms to filter by what they have.",
                    style: Theme.of(context).textTheme.bodySmall),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context, const FobFilters()),
                    child: const Text("Clear"),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context, filters),
                    child: const Text("Apply"),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
