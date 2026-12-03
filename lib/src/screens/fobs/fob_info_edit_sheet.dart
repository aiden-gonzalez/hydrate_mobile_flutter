import 'package:flutter/material.dart';
import 'package:hydrate_mobile_flutter/src/custom_widgets/fob_info_chips.dart';
import 'package:hydrate_mobile_flutter/src/models/fobs.dart';

// Lets the user correct a fob's info (any user can, not just the creator). Uses the same fields as
// FobCreateView. Returns the new FountainInfo / BathroomInfo, or null if cancelled or unchanged.
Future<dynamic> showFobInfoEditSheet(BuildContext context, dynamic info) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => FobInfoEditSheet(info: info),
  );
}

class FobInfoEditSheet extends StatefulWidget {
  const FobInfoEditSheet({super.key, required this.info});

  final dynamic info; // FountainInfo or BathroomInfo

  @override
  State<FobInfoEditSheet> createState() => _FobInfoEditSheetState();
}

class _FobInfoEditSheetState extends State<FobInfoEditSheet> {
  late bool bottleFiller;
  late BathroomGender gender;
  late bool sanitaryProducts;
  late bool babyChanger;

  bool get isFountain => widget.info is FountainInfo;

  @override
  void initState() {
    super.initState();
    final info = widget.info;
    bottleFiller = info is FountainInfo && info.bottleFiller;
    gender = info is BathroomInfo ? info.gender : BathroomGender.allGender;
    sanitaryProducts = info is BathroomInfo && info.sanitaryProducts;
    babyChanger = info is BathroomInfo && info.babyChanger;
  }

  dynamic get newInfo => isFountain
      ? FountainInfo(bottleFiller: bottleFiller)
      : BathroomInfo(gender: gender, sanitaryProducts: sanitaryProducts, babyChanger: babyChanger);

  bool get isChanged {
    final info = widget.info;
    return switch (info) {
      FountainInfo info => info.bottleFiller != bottleFiller,
      BathroomInfo info =>
        info.gender != gender || info.sanitaryProducts != sanitaryProducts || info.babyChanger != babyChanger,
      _ => false,
    };
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text("Edit details", style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text("Anyone can correct these if they're out of date.",
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            if (isFountain)
              CheckboxListTile(
                title: const Text("Has Bottle Filler"),
                value: bottleFiller,
                onChanged: (value) => setState(() => bottleFiller = value!),
                secondary: const Icon(Icons.water_drop),
              )
            else ...[
              DropdownButtonFormField<BathroomGender>(
                initialValue: gender,
                decoration: const InputDecoration(labelText: 'Gender'),
                onChanged: (value) => setState(() => gender = value!),
                items: BathroomGender.values
                    .map((value) => DropdownMenuItem(value: value, child: Text(FobInfoChips.genderLabel(value))))
                    .toList(),
              ),
              CheckboxListTile(
                title: const Text('Period Products Available'),
                value: sanitaryProducts,
                onChanged: (value) => setState(() => sanitaryProducts = value!),
                secondary: const Icon(Icons.spa),
              ),
              CheckboxListTile(
                title: const Text('Baby Changer Available'),
                value: babyChanger,
                onChanged: (value) => setState(() => babyChanger = value!),
                secondary: const Icon(Icons.baby_changing_station),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton(
              onPressed: isChanged ? () => Navigator.pop(context, newInfo) : null,
              child: const Text("Save"),
            ),
          ],
        ),
      ),
    );
  }
}
