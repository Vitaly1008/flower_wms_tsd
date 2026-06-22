class LoginRequest {
  final String username;
  final String password;

  LoginRequest({required this.username, required this.password});

  Map<String, dynamic> toJson() => {
        'username': username,
        'password': password,
      };
}

class LoginResponse {
  final String token;
  final String username;
  final String role;
  final DateTime expiresAt;

  LoginResponse({
    required this.token,
    required this.username,
    required this.role,
    required this.expiresAt,
  });

  factory LoginResponse.fromJson(Map<String, dynamic> json) => LoginResponse(
        token: json['token'],
        username: json['username'],
        role: json['role'],
        expiresAt: DateTime.parse(json['expiresAt']),
      );
}
