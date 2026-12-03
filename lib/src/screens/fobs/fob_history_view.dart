import 'package:flutter/material.dart';
import 'package:hydrate_mobile_flutter/src/custom_widgets/fob_info_chips.dart';
import 'package:hydrate_mobile_flutter/src/models/fobs.dart';
import 'package:hydrate_mobile_flutter/src/utils/api.dart';
import 'package:hydrate_mobile_flutter/src/utils/auth.dart';
import 'package:hydrate_mobile_flutter/src/utils/stores.dart';
import 'package:hydrate_mobile_flutter/src/utils/time.dart';

// Who changed what and when for a place, newest first
class FobHistoryView extends StatefulWidget {
  const FobHistoryView({super.key, required this.fobId});

  final String fobId;

  @override
  State<FobHistoryView> createState() => _FobHistoryViewState();
}

class _FobHistoryViewState extends State<FobHistoryView> {
  late final Future<List<FobChange>> changesFuture;

  @override
  void initState() {
    super.initState();
    changesFuture = AuthService.checkOrRefreshToken(useTokenStore().state).then((tokens) {
      if (tokens == null) return Future.error("No valid token");
      return getFobChanges(tokens.accessToken, widget.fobId);
    });
  }

  String who(FobChange change) {
    if (change.byModerator) return "A moderator";
    if (change.username == null) return "A deleted user";
    if (change.username == useTokenStore().state.username) return "You";
    return change.username!;
  }

  String yesNo(bool value) => value ? "Yes" : "No";

  // One line per field that changed, e.g. "Bottle filler: No to Yes". Words rather than an arrow,
  // which Roboto doesn't have.
  List<String> infoChanges(dynamic from, dynamic to) {
    final lines = <String>[];
    void add(String field, String before, String after) {
      if (before != after) lines.add("$field: $before to $after");
    }
    if (from is FountainInfo && to is FountainInfo) {
      add("Bottle filler", yesNo(from.bottleFiller), yesNo(to.bottleFiller));
    } else if (from is BathroomInfo && to is BathroomInfo) {
      add("Gender", FobInfoChips.genderLabel(from.gender), FobInfoChips.genderLabel(to.gender));
      add("Period products", yesNo(from.sanitaryProducts), yesNo(to.sanitaryProducts));
      add("Baby changer", yesNo(from.babyChanger), yesNo(to.babyChanger));
    }
    return lines;
  }

  Widget buildChange(FobChange change) {
    final (icon, title, details) = switch (change.action) {
      FobChangeAction.create => (Icons.add_location_alt, "${who(change)} added this place", <String>[]),
      FobChangeAction.updateInfo =>
        (Icons.edit, "${who(change)} updated the details", infoChanges(change.fromInfo, change.toInfo)),
      FobChangeAction.rename =>
        (Icons.drive_file_rename_outline, "${who(change)} renamed it", ["from “${change.fromName}” to “${change.toName}”"]),
      FobChangeAction.delete => (Icons.delete, "${who(change)} deleted this place", <String>[]),
    };
    return ListTile(
      leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
      title: Text(title),
      subtitle: Text([...details, timeAgo(change.changedAt)].join("\n")),
      isThreeLine: details.isNotEmpty,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("History")),
      body: FutureBuilder<List<FobChange>>(
        future: changesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text("Couldn't load this place's history"));
          }
          final changes = snapshot.data!.reversed.toList();
          if (changes.isEmpty) {
            return const Center(child: Text("No history yet"));
          }
          return ListView.separated(
            itemCount: changes.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) => buildChange(changes[index]),
          );
        },
      ),
    );
  }
}
