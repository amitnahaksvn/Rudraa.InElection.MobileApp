/// The signed-in user's editable profile.
///
/// Mirrors the fields exposed by the backend `GET/POST /api/Users/me` endpoints
/// (which extend `ApplicationUser`). Everything is optional so a brand-new user
/// starts with an empty profile they fill in over time.
class UserProfile {
  final String? firstName;
  final String? lastName;
  final String? phoneNumber;
  final String? gender; // 'male' | 'female' | 'other' | 'prefer_not_to_say'
  final DateTime? dateOfBirth;

  // Social media handles / URLs
  final String? twitter;
  final String? facebook;
  final String? instagram;
  final String? youtube;

  // Political party affiliation (references a PartyMaster by code)
  final String? affiliationPartyCode;
  final String? affiliationPartyName;

  const UserProfile({
    this.firstName,
    this.lastName,
    this.phoneNumber,
    this.gender,
    this.dateOfBirth,
    this.twitter,
    this.facebook,
    this.instagram,
    this.youtube,
    this.affiliationPartyCode,
    this.affiliationPartyName,
  });

  static const empty = UserProfile();

  String get fullName => [
    firstName,
    lastName,
  ].where((s) => s != null && s.trim().isNotEmpty).join(' ').trim();

  /// Whether the profile has what the API asks of every account: first name,
  /// last name and date of birth. Comments carry the reader's name, so they
  /// need it.
  bool get isComplete =>
      (firstName ?? '').trim().isNotEmpty &&
      (lastName ?? '').trim().isNotEmpty &&
      dateOfBirth != null;

  bool get isEmpty =>
      fullName.isEmpty &&
      (phoneNumber == null || phoneNumber!.isEmpty) &&
      gender == null &&
      dateOfBirth == null;

  String get initials {
    final f = (firstName ?? '').trim();
    final l = (lastName ?? '').trim();
    if (f.isEmpty && l.isEmpty) return '';
    final a = f.isNotEmpty ? f[0] : '';
    final b = l.isNotEmpty ? l[0] : '';
    return (a + b).toUpperCase();
  }

  UserProfile copyWith({
    String? firstName,
    String? lastName,
    String? phoneNumber,
    String? gender,
    DateTime? dateOfBirth,
    String? twitter,
    String? facebook,
    String? instagram,
    String? youtube,
    String? affiliationPartyCode,
    String? affiliationPartyName,
    bool clearDob = false,
    bool clearAffiliation = false,
  }) {
    return UserProfile(
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      gender: gender ?? this.gender,
      dateOfBirth: clearDob ? null : (dateOfBirth ?? this.dateOfBirth),
      twitter: twitter ?? this.twitter,
      facebook: facebook ?? this.facebook,
      instagram: instagram ?? this.instagram,
      youtube: youtube ?? this.youtube,
      affiliationPartyCode: clearAffiliation
          ? null
          : (affiliationPartyCode ?? this.affiliationPartyCode),
      affiliationPartyName: clearAffiliation
          ? null
          : (affiliationPartyName ?? this.affiliationPartyName),
    );
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    firstName: json['firstName'] as String?,
    lastName: json['lastName'] as String?,
    phoneNumber: json['phoneNumber'] as String?,
    gender: json['gender'] as String?,
    dateOfBirth: json['dateOfBirth'] != null
        ? DateTime.tryParse(json['dateOfBirth'] as String)
        : null,
    twitter: json['twitter'] as String?,
    facebook: json['facebook'] as String?,
    instagram: json['instagram'] as String?,
    youtube: json['youtube'] as String?,
    affiliationPartyCode: json['affiliationPartyCode'] as String?,
    affiliationPartyName: json['affiliationPartyName'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'firstName': firstName,
    'lastName': lastName,
    'phoneNumber': phoneNumber,
    'gender': gender,
    'dateOfBirth': dateOfBirth?.toIso8601String(),
    'twitter': twitter,
    'facebook': facebook,
    'instagram': instagram,
    'youtube': youtube,
    'affiliationPartyCode': affiliationPartyCode,
    'affiliationPartyName': affiliationPartyName,
  };
}
