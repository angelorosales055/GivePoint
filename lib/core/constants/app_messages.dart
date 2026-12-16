class AppMessages {
  AppMessages._();

  // Exact validation & error messages from Section 10
  static const String duplicateEmail = 'This email is already in use.';
  static const String invalidCredentials = 'Incorrect email or password.';
  static const String locationUnavailable =
      "We couldn't detect your location. Please enter your city or barangay.";
  static const String noCentersFound =
      'No centers found. Try widening your search.';
  static const String selectAtLeastOneItemType =
      'Please select at least one item type.';
  static const String centerNoLongerAvailable =
      'This donation center is no longer available.';
  static const String centerAlreadySaved =
      'This center is already in your saved list.';
  static const String duplicateCenter =
      'This donation center is already registered.';
  static const String invalidOperatingHours = 'Invalid operating hours';
  static const String actionCancelled = 'Action cancelled.';
  static const String unableToLoadRegistrations =
      'Unable to load registrations.';
  static const String blankRejectionReason =
      'Please enter a reason for rejection.';
  static const String cannotChangeOwnAccount =
      'You cannot change your own account.';

  static const String connectionError =
      'Check your internet connection and try again.';
}
