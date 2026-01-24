import 'package:hello_farmer/enums/user_role.dart';

class CustomUser {
  final String uid;
  final String? email;
  final String? name;
  final String? phone;
  final UserRole role;

  CustomUser({
    required this.uid,
    this.email,
    this.name,
    this.phone,
    this.role = UserRole.farmer,
  });

  factory CustomUser.fromMap(Map<String, dynamic> data, String uid) {
    return CustomUser(
      uid: uid,
      email: data['email'] as String?,
      name: data['name'] as String?,
      phone: data['phone'] as String?,
      role: data['role'] != null 
          ? UserRole.fromString(data['role'] as String)
          : UserRole.farmer,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'email': email,
      'name': name,
      'phone': phone,
      'role': role.name,
    };
  }

  CustomUser copyWith({
    String? uid,
    String? email,
    String? name,
    String? phone,
    UserRole? role,
  }) {
    return CustomUser(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      role: role ?? this.role,
    );
  }
}
