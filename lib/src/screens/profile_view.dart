import 'dart:convert';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:hydrate_mobile_flutter/src/custom_widgets/rating_details_widget.dart';
import 'package:hydrate_mobile_flutter/src/models/fobs.dart';
import 'package:hydrate_mobile_flutter/src/models/profiles.dart';
import 'package:hydrate_mobile_flutter/src/models/ratings.dart';
import 'package:hydrate_mobile_flutter/src/screens/fobs/fob_detail_view.dart';
import 'package:hydrate_mobile_flutter/src/screens/settings/settings_controller.dart';
import 'package:hydrate_mobile_flutter/src/screens/settings/settings_view.dart';
import 'package:hydrate_mobile_flutter/src/utils/api.dart';
import 'package:hydrate_mobile_flutter/src/utils/auth.dart';
import 'package:hydrate_mobile_flutter/src/utils/stores.dart';
import 'package:hydrate_mobile_flutter/src/utils/time.dart';
import 'package:hydrate_mobile_flutter/src/utils/toast.dart' as toast;

// Longest full name the backend accepts
const int maxFullNameLength = 100;

// A user's profile and contributions. Shows the signed in user's own profile when username is null.
class ProfileView extends StatefulWidget {
  const ProfileView({super.key, required this.settingsController, required this.camera, this.username});

  final SettingsController settingsController;
  final CameraDescription camera;
  final String? username;

  static const String routeName = "/profile";

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  int currentTab = 0;
  bool isLoading = true;
  String? errorMessage;

  Profile? profile;
  UserContributions? userContributions;

  String get ownUsername => useTokenStore().state.username;
  String get username => widget.username ?? ownUsername;
  bool get isOwnProfile => username == ownUsername;

  @override
  void initState() {
    super.initState();
    fetchProfile();
  }

  Future<void> fetchProfile() async {
    try {
      setState(() {
        isLoading = true;
        errorMessage = null;
      });

      final tokenStore = useTokenStore();
      final tokens = await AuthService.checkOrRefreshToken(tokenStore.state);
      if (tokens == null) {
        debugPrint("Unable to fetch profile: No valid token");
        throw Exception("No valid token");
      }

      final (fetchedProfile, contributionsResponse) = await (
        getProfile(tokens.accessToken, username),
        isOwnProfile
            ? getOwnUserContributions(tokens.accessToken)
            : getUserContributions(tokens.accessToken, username),
      ).wait;
      if (contributionsResponse.statusCode != 200) {
        debugPrint("Unable to fetch user contributions: ${contributionsResponse.body}");
        throw Exception("Failed to fetch contributions: ${contributionsResponse.body}");
      }

      final contributions = UserContributions.fromJson(jsonDecode(contributionsResponse.body));

      if (!mounted) return;
      setState(() {
        profile = fetchedProfile;
        userContributions = contributions;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        errorMessage = 'Failed to load profile: $e';
        isLoading = false;
      });
    }
  }

  Future<void> editName() async {
    final currentProfile = profile;
    if (currentProfile == null) return;
    final newName = await showDialog<String>(
      context: context,
      builder: (context) => _NameDialog(currentName: currentProfile.fullName),
    );
    if (newName == null) return;

    final tokens = await AuthService.checkOrRefreshToken(useTokenStore().state);
    final newProfile = Profile(fullName: newName, pictureLink: currentProfile.pictureLink);
    final response = tokens == null ? null : await updateProfile(tokens.accessToken, username, newProfile);
    if (!mounted) return;
    if (response?.statusCode == 200) {
      setState(() => profile = Profile.fromJson(jsonDecode(response!.body)));
    } else {
      toast.showToast(context, "Couldn't save your name, please try again.");
    }
  }

  void openFob(String fobId) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => FobDetailView(
          settingsController: widget.settingsController,
          camera: widget.camera,
          fobId: fobId,
        ),
      ),
    );
  }

  Widget _buildFobCard(Fob fob, IconData icon) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      elevation: 2,
      child: ListTile(
        leading: Icon(icon, color: Theme.of(context).primaryColor),
        title: Text(fob.name),
        subtitle: Text("Added ${formatDate(fob.createdAt)}"),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (fob.averageRating != null) ...[
              Icon(Icons.star, size: 16, color: Colors.amber),
              const SizedBox(width: 4),
              Text(fob.averageRating!.toStringAsFixed(1)),
              const SizedBox(width: 8),
            ],
            Icon(Icons.arrow_forward_ios, size: 16),
          ],
        ),
        onTap: () => openFob(fob.id),
      ),
    );
  }

  Widget _buildRatingCard(Rating rating, IconData icon) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        // Ratings only have the place's id, so its name is on its own screen
        onTap: () => openFob(rating.fobId),
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header row with icon and title
              Row(
                children: [
                  Icon(icon, color: Theme.of(context).primaryColor),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rating.isFountainRating ? "Fountain rating" : "Bathroom rating",
                          style: Theme.of(context).textTheme.titleMedium,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (rating.createdAt != null)
                          Text(
                            formatDate(rating.createdAt!),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                  Icon(Icons.arrow_forward_ios, size: 16),
                ],
              ),

              // Divider between header and details
              const Divider(),

              // Rating details with average rating at center-right
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Rating details on the left
                  Expanded(
                    child: RatingDetailsWidget(
                      headerText: "",  // Empty header since the card already has a title
                      rating: rating,
                    ),
                  ),

                  // Average rating indicator on the right
                  Container(
                    padding: const EdgeInsets.all(6),
                    margin: const EdgeInsets.only(left: 8),
                    decoration: BoxDecoration(
                      color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.star, size: 18, color: Colors.amber),
                        const SizedBox(width: 4),
                        Text(
                          rating.average.toStringAsFixed(1),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContributionList(List<dynamic> items, IconData icon, String type) {
    if (isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // Always wrap with RefreshIndicator, even for error and empty states
    return RefreshIndicator(
      onRefresh: fetchProfile,
      child: errorMessage != null
          ? ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 100, left: 20, right: 20),
                  child: Center(child: Text(errorMessage!)),
                ),
              ],
            )
          : items.isEmpty
              ? ListView(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 100),
                      child: Center(child: Text('No $type contributions yet')),
                    ),
                  ],
                )
              : ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(top: 16),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    if (type == 'rating') {
                      return _buildRatingCard(items[index] as Rating, icon);
                    }
                    return _buildFobCard(items[index] as Fob, icon);
                  }
                ),
    );
  }

  // The user's full name if they've set one (with their username under it), otherwise their username
  Widget _buildName() {
    final fullName = profile?.fullName ?? "";
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Balances the edit button so the name stays centered
          if (isOwnProfile) const SizedBox(width: 48),
          Flexible(
            child: Column(
              children: [
                Text(fullName.isNotEmpty ? fullName : username,
                    style: textTheme.headlineMedium, textAlign: TextAlign.center),
                if (fullName.isNotEmpty) Text("@$username", style: textTheme.bodyMedium),
              ],
            ),
          ),
          if (isOwnProfile)
            IconButton(
              icon: const Icon(Icons.edit),
              tooltip: "Edit your name",
              onPressed: profile == null ? null : editName,
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      initialIndex: currentTab,
      child: Scaffold(
        appBar: AppBar(
          title: Text(isOwnProfile ? "Profile" : username),
          actions: [
            // Add settings button in the app bar
            if (isOwnProfile)
              IconButton(
                icon: const Icon(Icons.settings),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => SettingsView(
                        settingsControler: widget.settingsController,
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
        body: Column(
          children: [
            Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
              const CircleAvatar(
                  radius: 50,
                  backgroundImage:
                      AssetImage("assets/images/flutter_logo.png")),
              _buildName(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  SizedBox(
                    width: 100,
                    child: Column(children: [
                      Text("${userContributions?.fountains.length ?? 0}",
                          style: Theme.of(context).textTheme.headlineMedium),
                      const SizedBox(height: 15),
                      Text("Fountains",
                          style: Theme.of(context).textTheme.titleSmall)
                    ]),
                  ),
                  SizedBox(
                    width: 100,
                    child: Column(children: [
                      Text("${userContributions?.bathrooms.length ?? 0}",
                          style: Theme.of(context).textTheme.headlineMedium),
                      const SizedBox(height: 15),
                      Text("Bathrooms",
                          style: Theme.of(context).textTheme.titleSmall)
                    ]),
                  ),
                  SizedBox(
                    width: 100,
                    child: Column(children: [
                      Text("${userContributions?.ratings.length ?? 0}",
                          style: Theme.of(context).textTheme.headlineMedium),
                      const SizedBox(height: 15),
                      Text("Ratings",
                          style: Theme.of(context).textTheme.titleSmall)
                    ]),
                  )
                ],
              )
            ]),
            const SizedBox(height: 8),
            SizedBox(
              height: 50,
              child: AppBar(
                automaticallyImplyLeading: false,
                bottom: TabBar(
                  onTap: (int index) {
                    setState(() {
                      currentTab = index;
                    });
                  },
                  tabs: const [
                    Tab(icon: Icon(Icons.water_drop)),
                    Tab(icon: Icon(Icons.wc)),
                    Tab(icon: Icon(Icons.star))
                  ],
                ),
              ),
            ),

            // TabBarView with contribution lists
            Expanded(
              child: TabBarView(
                children: [
                  _buildContributionList(userContributions?.fountains ?? [], Icons.water_drop, 'fountain'),
                  _buildContributionList(userContributions?.bathrooms ?? [], Icons.wc, 'bathroom'),
                  _buildContributionList(userContributions?.ratings ?? [], Icons.star, 'rating'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Asks for the user's full name (which can be cleared, to just show their username)
class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.currentName});

  final String currentName;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final controller = TextEditingController(text: widget.currentName);

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void save() => Navigator.pop(context, controller.text.trim());

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text("Your name"),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLength: maxFullNameLength,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(labelText: "Full name", helperText: "Leave empty to show your username"),
        onSubmitted: (_) => save(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
        TextButton(onPressed: save, child: const Text("Save")),
      ],
    );
  }
}
