enum UserRole {
  farmer,
  owner,
  both;

  String get displayName {
    switch (this) {
      case UserRole.farmer:
        return 'Farmer';
      case UserRole.owner:
        return 'Tractor Owner';
      case UserRole.both:
        return 'Both';
    }
  }

  static UserRole fromString(String role) {
    switch (role.toLowerCase()) {
      case 'farmer':
        return UserRole.farmer;
      case 'owner':
        return UserRole.owner;
      case 'both':
        return UserRole.both;
      default:
        return UserRole.farmer;
    }
  }
}
