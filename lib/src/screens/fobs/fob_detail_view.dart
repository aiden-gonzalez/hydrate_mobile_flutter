import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:hydrate_mobile_flutter/src/custom_widgets/fob_info_chips.dart';
import 'package:hydrate_mobile_flutter/src/custom_widgets/rating_details_widget.dart';
import 'package:hydrate_mobile_flutter/src/custom_widgets/report_dialog.dart';
import 'package:hydrate_mobile_flutter/src/models/fobs.dart';
import 'package:hydrate_mobile_flutter/src/models/misc.dart';
import 'package:hydrate_mobile_flutter/src/models/ratings.dart';
import 'package:hydrate_mobile_flutter/src/screens/fobs/fob_history_view.dart';
import 'package:hydrate_mobile_flutter/src/screens/fobs/fob_info_edit_sheet.dart';
import 'package:hydrate_mobile_flutter/src/screens/fobs/fob_rating_create_view.dart';
import 'package:hydrate_mobile_flutter/src/screens/fobs/fob_rename_dialog.dart';
import 'package:hydrate_mobile_flutter/src/screens/profile_view.dart';
import 'package:hydrate_mobile_flutter/src/screens/settings/settings_controller.dart';
import 'package:hydrate_mobile_flutter/src/utils/api.dart';
import 'package:hydrate_mobile_flutter/src/utils/auth.dart';
import 'package:hydrate_mobile_flutter/src/utils/constants.dart' as constants;
import 'package:hydrate_mobile_flutter/src/utils/stores.dart';
import 'package:hydrate_mobile_flutter/src/utils/toast.dart' as toast;

// Define color constants
const Color skeletonColor = Color(0xFFE0E0E0);
const Color starBackgroundColor = Colors.red;
const Color starIconColor = Colors.blue;
const Color likesBackgroundColor = Colors.amber;
const Color likesIconColor = Colors.red;

class FobDetailView extends StatefulWidget {
  const FobDetailView({super.key, required this.settingsController, required this.camera, required this.fobId});

  final SettingsController settingsController;
  final CameraDescription camera;
  final String fobId;

  @override
  State<FobDetailView> createState() => _FobDetailViewState();
}

class _FobDetailViewState extends State<FobDetailView> {
  late Future<FobWithDetails> fobDetailsFuture;
  int _currentImageIndex = 0;
  // Set once this place is edited or renamed, so the map refreshes when we go back
  bool _changed = false;
  
  final SizedBox skeletonFobPicture = SizedBox(
    width: double.infinity,
    child: Image.asset("assets/images/flutter_logo.png")
  );

  @override
  void initState() {
    super.initState();
    fobDetailsFuture = loadDetails();
  }

  Future<FobWithDetails> loadDetails() {
    final tokenStore = useTokenStore();
    return AuthService.checkOrRefreshToken(tokenStore.state).then((tokens) {
      if (tokens == null) {
        debugPrint("Unable to fetch fob details: No valid token");
        return Future.error("No valid token");
      }
      return getFobWithDetails(tokens.accessToken, widget.fobId);
    });
  }

  Widget buildSkeletonRatingCard(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: skeletonColor,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(height: 15, width: 100, color: skeletonColor),
                    const SizedBox(height: 5),
                    Container(height: 15, width: 50, color: skeletonColor),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget buildRatingCard(BuildContext context, {required RatingWithDetails ratingWithDetails}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: starBackgroundColor,
                child: Icon(Icons.star, color: starIconColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: () => openProfile(ratingWithDetails.user.username),
                  child: RatingDetailsWidget(
                    headerText: ratingWithDetails.user.username,
                    rating: ratingWithDetails.rating
                  ),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

  void openProfile(String username) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ProfileView(
            settingsController: widget.settingsController, camera: widget.camera, username: username),
      ),
    );
  }

  Widget buildOptionsMenu(FobWithDetails fobWithDetails) {
    final creator = fobWithDetails.user;
    final isOwnFob = creator != null && creator.username == useTokenStore().state.username;
    final hasPicture = fobWithDetails.pictures.isNotEmpty;

    return PopupMenuButton<String>(
      onSelected: (choice) {
        switch (choice) {
          case "reportPlace":
            showReportDialog(context,
                contentType: ReportContentType.fob, contentId: fobWithDetails.fob.id, title: "Report this place");
          case "reportPicture":
            final index = _currentImageIndex.clamp(0, fobWithDetails.pictures.length - 1);
            showReportDialog(context,
                contentType: ReportContentType.picture,
                contentId: fobWithDetails.pictures[index].id,
                title: "Report this photo");
          case "reportUser":
            showReportDialog(context,
                contentType: ReportContentType.user, contentId: creator!.username, title: "Report ${creator.username}");
          case "edit":
            editDetails(fobWithDetails.fob);
          case "rename":
            rename(fobWithDetails.fob);
          case "history":
            Navigator.push(context, MaterialPageRoute(builder: (context) => FobHistoryView(fobId: widget.fobId)));
          case "delete":
            confirmDeleteFob();
        }
      },
      itemBuilder: (context) => [
        const PopupMenuItem(value: "edit", child: Text("Edit details")),
        if (isOwnFob) const PopupMenuItem(value: "rename", child: Text("Rename")),
        const PopupMenuItem(value: "history", child: Text("View history")),
        const PopupMenuItem(value: "reportPlace", child: Text("Report this place")),
        if (hasPicture) const PopupMenuItem(value: "reportPicture", child: Text("Report this photo")),
        if (creator != null && !isOwnFob)
          PopupMenuItem(value: "reportUser", child: Text("Report ${creator.username}")),
        if (isOwnFob) const PopupMenuItem(value: "delete", child: Text("Delete this place")),
      ],
    );
  }

  Future<void> editDetails(Fob fob) async {
    final newInfo = await showFobInfoEditSheet(context, fob.info);
    if (newInfo == null) return;
    await saveChange((token) => updateFobInfo(token, fob.id, newInfo));
  }

  Future<void> rename(Fob fob) async {
    final newName = await showFobRenameDialog(context, fob.name);
    if (newName == null) return;
    await saveChange((token) => renameFob(token, fob.id, newName));
  }

  // Sends an edit to the backend, then reloads the details to show it
  Future<void> saveChange(Future<http.Response> Function(String token) request) async {
    final tokens = await AuthService.checkOrRefreshToken(useTokenStore().state);
    final response = tokens == null ? null : await request(tokens.accessToken);
    if (!mounted) return;
    if (response?.statusCode == 200) {
      setState(() {
        _changed = true;
        fobDetailsFuture = loadDetails();
      });
    } else {
      toast.showToast(context, "Couldn't save your changes, please try again.");
    }
  }

  Future<void> confirmDeleteFob() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete this place?"),
        content: const Text("This removes it from the map along with all of its ratings and photos."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Cancel")),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text("Delete")),
        ],
      ),
    );
    if (confirmed != true) return;

    final tokens = await AuthService.checkOrRefreshToken(useTokenStore().state);
    final response = tokens == null ? null : await deleteFob(tokens.accessToken, widget.fobId);
    if (!mounted) return;
    if (response?.statusCode == 200) {
      // Tell the previous screen to refresh
      Navigator.pop(context, true);
    } else {
      toast.showToast(context, "Couldn't delete this place, please try again.");
    }
  }

  Widget buildSkeleton() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(height: 20, width: 150, color: skeletonColor),
        const SizedBox(height: 15),
        Row(
          children: [
            CircleAvatar(radius: 25, backgroundColor: skeletonColor),
            const SizedBox(width: 10),
            Container(height: 20, width: 100, color: skeletonColor),
            const Spacer(),
            Container(height: 20, width: 50, color: skeletonColor),
            const SizedBox(width: 10),
            CircleAvatar(radius: 25, backgroundColor: skeletonColor),
          ],
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 15),
          child: Divider(height: 4),
        ),
        Text("Ratings", style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 10),
        ListView.builder(
          physics: const NeverScrollableScrollPhysics(),
          shrinkWrap: true,
          itemCount: 4,
          itemBuilder: (context, index) => buildSkeletonRatingCard(context),
        ),
      ],
    );
  }

  Widget buildFobDetails(FobWithDetails fobWithDetails) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(fobWithDetails.fob.name, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 8),
        FobInfoChips(info: fobWithDetails.fob.info),
        const SizedBox(height: 15),
        Row(
          children: [
            // The creator, linking to their profile (unless they've deleted their account)
            Expanded(
              child: InkWell(
                onTap: fobWithDetails.user == null ? null : () => openProfile(fobWithDetails.user!.username),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 25,
                      backgroundImage: AssetImage("assets/images/flutter_logo.png"),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        fobWithDetails.user?.username ?? "Deleted user",
                        style: Theme.of(context).textTheme.bodyLarge,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10), // Replace Spacer with SizedBox for consistent spacing
            Text(
              "${fobWithDetails.fob.averageRating?.toStringAsFixed(1) ?? "No"} stars",
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(width: 10),
            CircleAvatar(
              radius: 25,
              backgroundColor: likesBackgroundColor,
              child: Icon(Icons.star, color: likesIconColor),
            ),
          ],
        ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 15),
          child: Divider(height: 4),
        ),
        Text("Ratings", style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 10),
        ListView.builder(
          physics: const NeverScrollableScrollPhysics(),
          shrinkWrap: true,
          itemCount: fobWithDetails.ratingsWithDetails.isEmpty ? 1 : fobWithDetails.ratingsWithDetails.length,
          itemBuilder: (context, index) {
            if (fobWithDetails.ratingsWithDetails.isEmpty) {
              return Center(
                child: Text(
                  "No ratings available",
                  style: Theme.of(context).textTheme.bodyLarge,
                )
              );
            }
            return buildRatingCard(
              context,
              ratingWithDetails: fobWithDetails.ratingsWithDetails[index]
            );
          },
        ),
      ],
    );
  }

  Widget buildImageScroll(List<Picture> pictures) {
    return Stack(
      alignment: Alignment.bottomCenter,
      children: [
        PageView.builder(
          itemCount: pictures.length,
          onPageChanged: (index) {
            setState(() {
              _currentImageIndex = index;
            });
          },
          itemBuilder: (context, index) {
            return Image.network(
              pictures[index].url,
              fit: BoxFit.fitHeight,
              width: double.infinity,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return Center(child: CircularProgressIndicator());
              },
              errorBuilder: (context, error, stackTrace) => 
                Center(child: Icon(Icons.error, size: 50)),
            );
          },
        ),
        Positioned(
          bottom: 20,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black54,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(
                pictures.length,
                (index) => Container(
                  width: 8,
                  height: 8,
                  margin: EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _currentImageIndex == index 
                        ? Colors.white 
                        : Colors.white38,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget buildPageStack() {
    return Stack(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            // Calculate the height of the image based on the screen size
            double imageHeight = constraints.maxHeight * 0.4;

            return SizedBox(
              height: imageHeight,
              child: FutureBuilder<FobWithDetails>(
                future: fobDetailsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return skeletonFobPicture;
                  } else if (snapshot.hasError) {
                    return Center(child: Text("Error loading fob pictures"));
                  } else {
                    // Check if the pictures list is empty
                    if (snapshot.data!.pictures.isEmpty) {
                      return skeletonFobPicture;
                    }
                    return buildImageScroll(snapshot.data!.pictures);
                  }
                }
              )
            );
          }
        ),
        DraggableScrollableSheet(
          initialChildSize: 0.6,
          maxChildSize: 1.0,
          minChildSize: 0.6,
          builder: (context, scrollController) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              clipBehavior: Clip.hardEdge,
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
                color: Theme.of(context).canvasColor,
              ),
              child: SingleChildScrollView(
                controller: scrollController,
                child: FutureBuilder<FobWithDetails>(
                  future: fobDetailsFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return buildSkeleton();
                    } else if (snapshot.hasError) {
                      return Center(child: Text("Error loading fob details"));
                    } else {
                      return buildFobDetails(snapshot.data!);
                    }
                  },
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // After an edit, going back tells the previous screen to refresh
    return PopScope(
      canPop: !_changed,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) Navigator.pop(context, true);
      },
      child: buildScaffold(),
    );
  }

  Widget buildScaffold() {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.fobId.startsWith(constants.fountainIdPrefix) ? "Fountain" : "Bathroom"),
        actions: [
          FutureBuilder<FobWithDetails>(
            future: fobDetailsFuture,
            builder: (context, snapshot) => snapshot.hasData
                ? buildOptionsMenu(snapshot.data!)
                : const SizedBox.shrink(),
          ),
        ],
      ),
      body: buildPageStack(),
      floatingActionButton: FutureBuilder<FobWithDetails>(
        future: fobDetailsFuture,
        builder: (context, snapshot) => buildRatingButton(snapshot.data),
      ),
    );
  }

  // "Add Rating", or "Edit your rating" once the user has rated this place (they can only rate it once)
  Widget buildRatingButton(FobWithDetails? fobWithDetails) {
    final username = useTokenStore().state.username;
    final ownRating = fobWithDetails?.ratingsWithDetails
        .where((ratingWithDetails) => ratingWithDetails.user.username == username)
        .firstOrNull
        ?.rating;
    final label = ownRating == null ? "Add Rating" : "Edit your rating";

    return FloatingActionButton.extended(
      label: Text(label),
      tooltip: label,
      icon: Icon(ownRating == null ? Icons.add : Icons.edit),
      onPressed: () async {
        final saved = await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => FobRatingCreateView(
              camera: widget.camera,
              fobId: widget.fobId,
              existingRating: ownRating,
            )
          )
        );
        // Refresh the ratings, and the map's average rating when we go back
        if (saved == true) {
          setState(() {
            _changed = true;
            fobDetailsFuture = loadDetails();
          });
        }
      },
    );
  }
}
