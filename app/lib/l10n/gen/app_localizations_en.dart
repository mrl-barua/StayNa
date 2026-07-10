// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'StayNa';

  @override
  String get brandTagline => 'Rooms, rent, and repairs in one place';

  @override
  String get commonRetry => 'Try again';

  @override
  String get commonRetryShort => 'Retry';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonClose => 'Close';

  @override
  String get commonEdit => 'Edit';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonLogOut => 'Log out';

  @override
  String get commonLogOutQuestion => 'Log out?';

  @override
  String get commonLoadMore => 'Load more';

  @override
  String commonLoadMoreFailed(String noun) {
    return 'Couldn\'t load more $noun';
  }

  @override
  String commonNoMore(String noun) {
    return 'No more $noun';
  }

  @override
  String get commonClearSearch => 'Clear search';

  @override
  String get nounItems => 'items';

  @override
  String get nounBills => 'bills';

  @override
  String get nounTickets => 'tickets';

  @override
  String get nounNotifications => 'notifications';

  @override
  String get nounPayments => 'payments';

  @override
  String get tabHome => 'Home';

  @override
  String get tabBills => 'Bills';

  @override
  String get tabTickets => 'Tickets';

  @override
  String get tabAlerts => 'Alerts';

  @override
  String get tabProfile => 'Profile';

  @override
  String get tabDashboard => 'Dashboard';

  @override
  String get tabRooms => 'Rooms';

  @override
  String get tabPayments => 'Payments';

  @override
  String get errorNetwork =>
      'Cannot reach the server. Check your connection and try again.';

  @override
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get unknownRouteTitle => 'Page not found';

  @override
  String get unknownRouteMessage =>
      'That link doesn\'t match any screen. It may be old or mistyped.';

  @override
  String get unknownRouteGoHome => 'Go home';

  @override
  String get validatorEmail => 'Enter a valid email address';

  @override
  String get validatorNewPassword => 'Password must be at least 8 characters';

  @override
  String get validatorNameRequired => 'Name is required';

  @override
  String get validatorPasswordRequired => 'Password is required';

  @override
  String get relativeJustNow => 'Just now';

  @override
  String relativeMinutesAgo(int minutes) {
    return '${minutes}m ago';
  }

  @override
  String relativeHoursAgo(int hours) {
    return '${hours}h ago';
  }

  @override
  String relativeDaysAgo(int days) {
    return '${days}d ago';
  }

  @override
  String dueDayOfEachMonth(String dayOrdinal) {
    return '$dayOrdinal of each month';
  }

  @override
  String dueInDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Due in $days days',
      one: 'Due tomorrow',
      zero: 'Due today',
    );
    return '$_temp0';
  }

  @override
  String daysOverdue(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days overdue',
      one: '1 day overdue',
    );
    return '$_temp0';
  }

  @override
  String get imagePickCameraDenied =>
      'Camera access is turned off. Allow camera access in Settings, then try again.';

  @override
  String get imagePickPhotosDenied =>
      'Photo access is turned off. Allow photo access in Settings, then try again.';

  @override
  String get imagePickCameraFailed =>
      'Could not open the camera. Please try again.';

  @override
  String get imagePickPhotosFailed =>
      'Could not open your photos. Please try again.';

  @override
  String get fieldEmailLabel => 'Email';

  @override
  String get fieldEmailHint => 'you@example.com';

  @override
  String get fieldPasswordLabel => 'Password';

  @override
  String get fieldNameLabel => 'Name';

  @override
  String get fieldPhoneOptionalLabel => 'Phone (optional)';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get loginEnterYourPassword => 'Enter your password';

  @override
  String get loginForgotPassword => 'Forgot password?';

  @override
  String get loginButton => 'Log in';

  @override
  String get loginHaveInviteCode => 'Have an invite code? ';

  @override
  String get loginRegisterLink => 'Register';

  @override
  String get registerTitle => 'Create account';

  @override
  String get registerInviteCodeLabel => 'Invite code';

  @override
  String get registerInviteCodeHint => 'Code from your boarding house owner';

  @override
  String get registerInviteCodeHelper => 'Ask the owner for your invite code';

  @override
  String get registerInviteCodeRequired => 'Invite code is required';

  @override
  String get registerFullNameLabel => 'Full name';

  @override
  String get authPasswordHelper => 'At least 8 characters';

  @override
  String get forgotPasswordTitle => 'Forgot password';

  @override
  String get forgotIntro =>
      'Enter your account email and we\'ll send you a 6-digit reset code.';

  @override
  String get forgotSendCode => 'Send code';

  @override
  String authCodeSentTo(String email) {
    return 'We sent a 6-digit code to $email. It expires in 15 minutes.';
  }

  @override
  String get authCodeLabel => 'Code';

  @override
  String get authCodeHint => '6-digit code';

  @override
  String get authCodeValidator => 'Enter the 6-digit code from the email';

  @override
  String get authNewPasswordLabel => 'New password';

  @override
  String get authConfirmNewPasswordLabel => 'Confirm new password';

  @override
  String get authPasswordsDoNotMatch => 'Passwords do not match';

  @override
  String get forgotResetButton => 'Reset password';

  @override
  String get forgotResetSuccess =>
      'Password reset — log in with your new password';

  @override
  String get authResendCode => 'Resend code';

  @override
  String get authNewCodeSent => 'New code sent — check your email';

  @override
  String get changePasswordTitle => 'Change password';

  @override
  String get changePasswordForcedIntro =>
      'Your account was issued a temporary password, so a new password is required before you continue. Enter the temporary password as your current one.';

  @override
  String get changePasswordIntro =>
      'Changing your password signs you out of your other devices.';

  @override
  String get changePasswordCurrentLabel => 'Current password';

  @override
  String get changePasswordCurrentRequired => 'Enter your current password';

  @override
  String get changePasswordSuccess => 'Password changed';

  @override
  String get verifyEmailTitle => 'Verify your email';

  @override
  String get verifyButton => 'Verify';

  @override
  String verifyResendCooldown(int seconds) {
    return 'Resend code (${seconds}s)';
  }

  @override
  String get verifyWrongEmail => 'Wrong email?';

  @override
  String get verifySkipForNow => 'Skip for now';

  @override
  String get verifySuccess => 'Email verified — thanks!';

  @override
  String get verifyChangeEmailIntro =>
      'Typo\'d your email? Enter the correct address and your password — we\'ll send the code there instead.';

  @override
  String get verifyNewEmailLabel => 'New email';

  @override
  String get verifyPasswordHelper =>
      'Confirms it is really you changing the address';

  @override
  String get verifyUpdateEmailButton => 'Update email & resend code';

  @override
  String get verifyBackToCodeEntry => 'Back to code entry';

  @override
  String verifyCodeSentTo(String email) {
    return 'Code sent to $email';
  }

  @override
  String get splashLogOutConfirmBody =>
      'This discards the saved session on this device. You can log back in any time.';

  @override
  String get profileTitle => 'Profile';

  @override
  String get profileEditTitle => 'Edit profile';

  @override
  String get profileEmailNotVerified => 'Email not verified';

  @override
  String get profileVerifyNudge => 'Verify to secure your account';

  @override
  String get profileAppearance => 'Appearance';

  @override
  String get profileHelpSupport => 'Help & support';

  @override
  String get profileTerms => 'Terms of service';

  @override
  String get profilePrivacy => 'Privacy policy';

  @override
  String get profileAbout => 'About';

  @override
  String get profileLogOutBody => 'You can log back in any time.';

  @override
  String get profileCouldNotOpenLink => 'Could not open the link.';

  @override
  String get profileNotSignedIn => 'Not signed in';

  @override
  String get profileLogInToEdit => 'Log in to edit your profile.';

  @override
  String get profileTakePhoto => 'Take photo';

  @override
  String get profileChooseFromGallery => 'Choose from gallery';

  @override
  String get profileSaveChanges => 'Save changes';

  @override
  String get profileUpdated => 'Profile updated';

  @override
  String get deleteAccountTitle => 'Delete account';

  @override
  String get deleteAccountHeadline => 'This permanently deletes your account';

  @override
  String get deleteAccountConsequenceSignIn =>
      'Signing in is disabled permanently — this cannot be undone.';

  @override
  String get deleteAccountConsequencePersonal =>
      'Your personal information (name, email, phone, photos) is removed.';

  @override
  String get deleteAccountConsequenceRecords =>
      'Payment and billing records are retained, as described in the privacy policy.';

  @override
  String get deleteAccountPasswordHelper => 'Confirms it is really you';

  @override
  String deleteAccountTypeToConfirm(String word) {
    return 'Type $word to confirm';
  }

  @override
  String deleteAccountTypeToConfirmError(String word) {
    return 'Type $word (in capitals) to confirm';
  }

  @override
  String get deleteAccountSubmit => 'Delete my account';

  @override
  String get deleteAccountDone => 'Your account has been deleted.';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String notificationsBellTooltip(int unread) {
    String _temp0 = intl.Intl.pluralLogic(
      unread,
      locale: localeName,
      other: 'Notifications, $unread new',
      zero: 'Notifications',
    );
    return '$_temp0';
  }

  @override
  String get notificationsMarkAllRead => 'Mark all read';

  @override
  String get notificationsMarkRead => 'Mark read';

  @override
  String get notificationsDismiss => 'Dismiss';

  @override
  String get notificationsDismissTitle => 'Dismiss this notification?';

  @override
  String get notificationsDismissBody =>
      'It is removed from the list permanently.';

  @override
  String get notificationsDismissed => 'Notification dismissed';

  @override
  String get notificationsEmptyTitle => 'No notifications';

  @override
  String get notificationsEmptyBody =>
      'Reminders, payment updates and ticket activity will show up here.';

  @override
  String get notificationsSearchHint => 'Search notifications';

  @override
  String get notificationsNoMatchesBody =>
      'No notifications match your search.';

  @override
  String get searchNoMatchesTitle => 'No matches';
}
