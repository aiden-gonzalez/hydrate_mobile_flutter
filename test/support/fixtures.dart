// JSON fixtures in the backend's response format, for FakeBackend. Each builder has sensible
// defaults, so tests only spell out what they care about.

// 2026-11-01, so timestamps look realistic
const fixtureTime = 1793491200000;

Map<String, dynamic> userJson(String username, {String? fullName, String? email}) => {
  'id': 'user_$username',
  'username': username,
  if (email != null) 'email': email,
  'profile': {'full_name': fullName ?? '', 'picture_link': 'https://i.imgur.com/JGmoHaP.jpeg'},
  'created_at': fixtureTime,
  'updated_at': fixtureTime,
};

Map<String, dynamic> locationJson({double latitude = 40.4237, double longitude = -86.9212}) =>
    {'latitude': latitude, 'longitude': longitude};

Map<String, dynamic> fountainJson({
  String id = 'fount_1',
  String name = 'Library 2nd floor fountain',
  String creator = 'alice',
  bool bottleFiller = true,
  num? averageRating = 4.3,
  Map<String, dynamic>? location,
}) => {
  'id': id,
  'name': name,
  'user_id': 'user_$creator',
  'location': location ?? locationJson(),
  'info': {'bottle_filler': bottleFiller},
  'average_rating': averageRating,
  'created_at': fixtureTime,
  'updated_at': fixtureTime,
};

Map<String, dynamic> bathroomJson({
  String id = 'bath_1',
  String name = 'Union ground floor restroom',
  String creator = 'alice',
  String gender = 'all-gender',
  bool sanitaryProducts = true,
  bool babyChanger = false,
  num? averageRating = 3.8,
  Map<String, dynamic>? location,
}) => {
  'id': id,
  'name': name,
  'user_id': 'user_$creator',
  'location': location ?? locationJson(latitude: 40.4242, longitude: -86.9105),
  'info': {'gender': gender, 'sanitary_products': sanitaryProducts, 'baby_changer': babyChanger},
  'average_rating': averageRating,
  'created_at': fixtureTime,
  'updated_at': fixtureTime,
};

Map<String, dynamic> fountainRatingJson({
  String id = 'fountrate_1',
  String fobId = 'fount_1',
  String rater = 'bob',
  int pressure = 4,
  int taste = 5,
  int temperature = 4,
}) => {
  'id': id,
  'fob_id': fobId,
  'user_id': 'user_$rater',
  'details': {'pressure': pressure, 'taste': taste, 'temperature': temperature},
  'created_at': fixtureTime,
  'updated_at': fixtureTime,
};

Map<String, dynamic> bathroomRatingJson({
  String id = 'bathrate_1',
  String fobId = 'bath_1',
  String rater = 'bob',
  int cleanliness = 4,
  int decor = 3,
  int drying = 4,
  int privacy = 5,
  int washing = 4,
}) => {
  'id': id,
  'fob_id': fobId,
  'user_id': 'user_$rater',
  'details': {
    'cleanliness': cleanliness,
    'decor': decor,
    'drying': drying,
    'privacy': privacy,
    'washing': washing,
  },
  'created_at': fixtureTime,
  'updated_at': fixtureTime,
};

// GET /api/fobs/{id}/details. The creator is left out when their account was deleted.
Map<String, dynamic> fobDetailsJson(Map<String, dynamic> fob, {
  bool creatorDeleted = false,
  List<Map<String, dynamic>> ratings = const [],
  List<Map<String, dynamic>> pictures = const [],
}) => {
  'fob': fob,
  if (!creatorDeleted) 'user': userJson((fob['user_id'] as String).replaceFirst('user_', '')),
  'pictures': pictures,
  'ratingsWithDetails': [
    for (final rating in ratings)
      {'rating': rating, 'user': userJson((rating['user_id'] as String).replaceFirst('user_', ''))}
  ],
};

// GET /api/me/contributions and /api/profiles/{username}/contributions
Map<String, dynamic> contributionsJson({
  List<Map<String, dynamic>> fobs = const [],
  List<Map<String, dynamic>> ratings = const [],
  List<Map<String, dynamic>> pictures = const [],
}) => {'fobs': fobs, 'ratings': ratings, 'pictures': pictures};

// An entry in GET /api/fobs/{id}/changes. username is null for moderators and deleted users.
Map<String, dynamic> fobChangeJson(int id, Map<String, dynamic> details,
    {String fobId = 'fount_1', String? username = 'alice', String? userId, int changedAt = fixtureTime}) => {
  'id': id,
  'fob_id': fobId,
  'user_id': userId ?? 'user_${username ?? 'deleted'}',
  'username': username,
  'details': details,
  'changed_at': changedAt,
};
