class AppConstants {
  // Collections
  static const String usersCollection = 'users';
  static const String tractorsCollection = 'tractors';
  static const String bookingsCollection = 'bookings';

  // User Fields
  static const String userRoleField = 'role';
  static const String userNameField = 'name';
  static const String userPhoneField = 'phone';
  static const String userEmailField = 'email';

  // Booking Status
  static const String statusPending = 'pending';
  static const String statusConfirmed = 'confirmed';
  static const String statusCompleted = 'completed';
  static const String statusCancelled = 'cancelled';

  // Preferences Keys
  static const String languageKey = 'language';
  static const String currentRoleKey = 'current_role';

  /// Farthest a tractor can be from the farmer (or field) and still be offered.
  static const double searchRadiusMeters = 50000;
}
