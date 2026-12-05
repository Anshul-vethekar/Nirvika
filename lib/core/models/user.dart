/// Mirrors `AuthDtos.UserResponse`.
class AppUser {
  const AppUser({
    required this.id,
    required this.fullName,
    required this.phone,
    this.email,
    required this.role,
    required this.status,
    this.locale,
  });

  final String id;
  final String fullName;
  final String phone;
  final String? email;
  final String role;
  final String status;
  final String? locale;

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['id'] as String,
        fullName: json['fullName'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        email: json['email'] as String?,
        role: json['role'] as String? ?? 'USER',
        status: json['status'] as String? ?? 'ACTIVE',
        locale: json['locale'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'fullName': fullName,
        'phone': phone,
        'email': email,
        'role': role,
        'status': status,
        'locale': locale,
      };

  AppUser copyWith({String? fullName, String? email, String? locale}) => AppUser(
        id: id,
        fullName: fullName ?? this.fullName,
        phone: phone,
        email: email ?? this.email,
        role: role,
        status: status,
        locale: locale ?? this.locale,
      );
}

/// Mirrors `AuthDtos.TokenResponse`. Note the expiry field is `expiresInSeconds`.
class TokenResponse {
  const TokenResponse({
    required this.accessToken,
    required this.refreshToken,
    required this.tokenType,
    required this.expiresInSeconds,
    required this.user,
  });

  final String accessToken;
  final String refreshToken;
  final String tokenType;
  final int expiresInSeconds;
  final AppUser user;

  factory TokenResponse.fromJson(Map<String, dynamic> json) => TokenResponse(
        accessToken: json['accessToken'] as String,
        refreshToken: json['refreshToken'] as String,
        tokenType: json['tokenType'] as String? ?? 'Bearer',
        expiresInSeconds: (json['expiresInSeconds'] as num?)?.toInt() ?? 0,
        user: AppUser.fromJson(json['user'] as Map<String, dynamic>),
      );
}
