import 'package:flutter/material.dart';
import 'package:hydrate_mobile_flutter/src/utils/constants.dart' as constants;

// Asks the fob's creator for a new name. Returns the trimmed name, or null if cancelled or unchanged.
Future<String?> showFobRenameDialog(BuildContext context, String currentName) {
  return showDialog<String>(
    context: context,
    builder: (context) => FobRenameDialog(currentName: currentName),
  );
}

class FobRenameDialog extends StatefulWidget {
  const FobRenameDialog({super.key, required this.currentName});

  final String currentName;

  @override
  State<FobRenameDialog> createState() => _FobRenameDialogState();
}

class _FobRenameDialogState extends State<FobRenameDialog> {
  late final controller = TextEditingController(text: widget.currentName);

  String get name => controller.text.trim();

  // The backend rejects blank names, and there's nothing to save if the name is the same
  bool get canSave => name.isNotEmpty && name != widget.currentName;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text("Rename this place"),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLength: constants.maxFobNameLength,
        decoration: const InputDecoration(labelText: "Name"),
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) {
          if (canSave) Navigator.pop(context, name);
        },
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
        TextButton(onPressed: canSave ? () => Navigator.pop(context, name) : null, child: const Text("Save")),
      ],
    );
  }
}
