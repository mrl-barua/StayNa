import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// App name. Brand — do not translate.
  ///
  /// In en, this message translates to:
  /// **'StayNa'**
  String get appTitle;

  /// Tagline under the logo on the login screen
  ///
  /// In en, this message translates to:
  /// **'Rooms, rent, and repairs in one place'**
  String get brandTagline;

  /// Generic retry button on error states
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get commonRetry;

  /// No description provided for @commonRetryShort.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetryShort;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// No description provided for @commonClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// No description provided for @commonEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get commonEdit;

  /// No description provided for @commonDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get commonDelete;

  /// No description provided for @commonLogOut.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get commonLogOut;

  /// No description provided for @commonLogOutQuestion.
  ///
  /// In en, this message translates to:
  /// **'Log out?'**
  String get commonLogOutQuestion;

  /// No description provided for @commonLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get commonLoadMore;

  /// Failed page fetch at the tail of a paginated list; noun is a plural item noun like 'bills'
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load more {noun}'**
  String commonLoadMoreFailed(String noun);

  /// End-of-list marker of a paginated list; noun is a plural item noun like 'bills'
  ///
  /// In en, this message translates to:
  /// **'No more {noun}'**
  String commonNoMore(String noun);

  /// Tooltip on the clear (x) button of a search field
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get commonClearSearch;

  /// Plural noun for generic paginated lists (see commonNoMore)
  ///
  /// In en, this message translates to:
  /// **'items'**
  String get nounItems;

  /// No description provided for @nounBills.
  ///
  /// In en, this message translates to:
  /// **'bills'**
  String get nounBills;

  /// No description provided for @nounTickets.
  ///
  /// In en, this message translates to:
  /// **'tickets'**
  String get nounTickets;

  /// No description provided for @nounNotifications.
  ///
  /// In en, this message translates to:
  /// **'notifications'**
  String get nounNotifications;

  /// No description provided for @nounPayments.
  ///
  /// In en, this message translates to:
  /// **'payments'**
  String get nounPayments;

  /// No description provided for @tabHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get tabHome;

  /// No description provided for @tabBills.
  ///
  /// In en, this message translates to:
  /// **'Bills'**
  String get tabBills;

  /// No description provided for @tabTickets.
  ///
  /// In en, this message translates to:
  /// **'Tickets'**
  String get tabTickets;

  /// No description provided for @tabAlerts.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get tabAlerts;

  /// No description provided for @tabProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get tabProfile;

  /// No description provided for @tabDashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get tabDashboard;

  /// No description provided for @tabRooms.
  ///
  /// In en, this message translates to:
  /// **'Rooms'**
  String get tabRooms;

  /// No description provided for @tabPayments.
  ///
  /// In en, this message translates to:
  /// **'Payments'**
  String get tabPayments;

  /// Fallback message for connection/timeout API failures
  ///
  /// In en, this message translates to:
  /// **'Cannot reach the server. Check your connection and try again.'**
  String get errorNetwork;

  /// Fallback message for unexpected API failures
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorGeneric;

  /// No description provided for @unknownRouteTitle.
  ///
  /// In en, this message translates to:
  /// **'Page not found'**
  String get unknownRouteTitle;

  /// No description provided for @unknownRouteMessage.
  ///
  /// In en, this message translates to:
  /// **'That link doesn\'t match any screen. It may be old or mistyped.'**
  String get unknownRouteMessage;

  /// No description provided for @unknownRouteGoHome.
  ///
  /// In en, this message translates to:
  /// **'Go home'**
  String get unknownRouteGoHome;

  /// No description provided for @validatorEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address'**
  String get validatorEmail;

  /// No description provided for @validatorNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 8 characters'**
  String get validatorNewPassword;

  /// No description provided for @validatorNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Name is required'**
  String get validatorNameRequired;

  /// No description provided for @validatorPasswordRequired.
  ///
  /// In en, this message translates to:
  /// **'Password is required'**
  String get validatorPasswordRequired;

  /// Activity-feed timestamp under a minute old
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get relativeJustNow;

  /// Compact activity-feed timestamp, e.g. '5m ago'
  ///
  /// In en, this message translates to:
  /// **'{minutes}m ago'**
  String relativeMinutesAgo(int minutes);

  /// No description provided for @relativeHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{hours}h ago'**
  String relativeHoursAgo(int hours);

  /// No description provided for @relativeDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{days}d ago'**
  String relativeDaysAgo(int days);

  /// Monthly due day, e.g. '5th of each month'; dayOrdinal is the pre-formatted ordinal day ('5th')
  ///
  /// In en, this message translates to:
  /// **'{dayOrdinal} of each month'**
  String dueDayOfEachMonth(String dayOrdinal);

  /// Days until a bill is due
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =0{Due today} =1{Due tomorrow} other{Due in {days} days}}'**
  String dueInDays(int days);

  /// No description provided for @daysOverdue.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{1 day overdue} other{{days} days overdue}}'**
  String daysOverdue(int days);

  /// No description provided for @imagePickCameraDenied.
  ///
  /// In en, this message translates to:
  /// **'Camera access is turned off. Allow camera access in Settings, then try again.'**
  String get imagePickCameraDenied;

  /// No description provided for @imagePickPhotosDenied.
  ///
  /// In en, this message translates to:
  /// **'Photo access is turned off. Allow photo access in Settings, then try again.'**
  String get imagePickPhotosDenied;

  /// No description provided for @imagePickCameraFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the camera. Please try again.'**
  String get imagePickCameraFailed;

  /// No description provided for @imagePickPhotosFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open your photos. Please try again.'**
  String get imagePickPhotosFailed;

  /// No description provided for @fieldEmailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get fieldEmailLabel;

  /// No description provided for @fieldEmailHint.
  ///
  /// In en, this message translates to:
  /// **'you@example.com'**
  String get fieldEmailHint;

  /// No description provided for @fieldPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get fieldPasswordLabel;

  /// No description provided for @fieldNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get fieldNameLabel;

  /// No description provided for @fieldPhoneOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'Phone (optional)'**
  String get fieldPhoneOptionalLabel;

  /// Tooltip on the password visibility toggle
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @loginEnterYourPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get loginEnterYourPassword;

  /// No description provided for @loginForgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get loginForgotPassword;

  /// No description provided for @loginButton.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get loginButton;

  /// First half of the register footer; the 'Register' link follows on the same line, hence the trailing space
  ///
  /// In en, this message translates to:
  /// **'Have an invite code? '**
  String get loginHaveInviteCode;

  /// No description provided for @loginRegisterLink.
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get loginRegisterLink;

  /// No description provided for @registerTitle.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get registerTitle;

  /// No description provided for @registerInviteCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Invite code'**
  String get registerInviteCodeLabel;

  /// No description provided for @registerInviteCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Code from your boarding house owner'**
  String get registerInviteCodeHint;

  /// No description provided for @registerInviteCodeHelper.
  ///
  /// In en, this message translates to:
  /// **'Ask the owner for your invite code'**
  String get registerInviteCodeHelper;

  /// No description provided for @registerInviteCodeRequired.
  ///
  /// In en, this message translates to:
  /// **'Invite code is required'**
  String get registerInviteCodeRequired;

  /// No description provided for @registerFullNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get registerFullNameLabel;

  /// No description provided for @authPasswordHelper.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters'**
  String get authPasswordHelper;

  /// No description provided for @forgotPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Forgot password'**
  String get forgotPasswordTitle;

  /// No description provided for @forgotIntro.
  ///
  /// In en, this message translates to:
  /// **'Enter your account email and we\'ll send you a 6-digit reset code.'**
  String get forgotIntro;

  /// No description provided for @forgotSendCode.
  ///
  /// In en, this message translates to:
  /// **'Send code'**
  String get forgotSendCode;

  /// No description provided for @authCodeSentTo.
  ///
  /// In en, this message translates to:
  /// **'We sent a 6-digit code to {email}. It expires in 15 minutes.'**
  String authCodeSentTo(String email);

  /// No description provided for @authCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get authCodeLabel;

  /// No description provided for @authCodeHint.
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get authCodeHint;

  /// No description provided for @authCodeValidator.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code from the email'**
  String get authCodeValidator;

  /// No description provided for @authNewPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get authNewPasswordLabel;

  /// No description provided for @authConfirmNewPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm new password'**
  String get authConfirmNewPasswordLabel;

  /// No description provided for @authPasswordsDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get authPasswordsDoNotMatch;

  /// No description provided for @forgotResetButton.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get forgotResetButton;

  /// No description provided for @forgotResetSuccess.
  ///
  /// In en, this message translates to:
  /// **'Password reset — log in with your new password'**
  String get forgotResetSuccess;

  /// No description provided for @authResendCode.
  ///
  /// In en, this message translates to:
  /// **'Resend code'**
  String get authResendCode;

  /// No description provided for @authNewCodeSent.
  ///
  /// In en, this message translates to:
  /// **'New code sent — check your email'**
  String get authNewCodeSent;

  /// No description provided for @changePasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get changePasswordTitle;

  /// No description provided for @changePasswordForcedIntro.
  ///
  /// In en, this message translates to:
  /// **'Your account was issued a temporary password, so a new password is required before you continue. Enter the temporary password as your current one.'**
  String get changePasswordForcedIntro;

  /// No description provided for @changePasswordIntro.
  ///
  /// In en, this message translates to:
  /// **'Changing your password signs you out of your other devices.'**
  String get changePasswordIntro;

  /// No description provided for @changePasswordCurrentLabel.
  ///
  /// In en, this message translates to:
  /// **'Current password'**
  String get changePasswordCurrentLabel;

  /// No description provided for @changePasswordCurrentRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your current password'**
  String get changePasswordCurrentRequired;

  /// No description provided for @changePasswordSuccess.
  ///
  /// In en, this message translates to:
  /// **'Password changed'**
  String get changePasswordSuccess;

  /// No description provided for @verifyEmailTitle.
  ///
  /// In en, this message translates to:
  /// **'Verify your email'**
  String get verifyEmailTitle;

  /// No description provided for @verifyButton.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get verifyButton;

  /// Resend button label while the cooldown runs, e.g. 'Resend code (25s)'
  ///
  /// In en, this message translates to:
  /// **'Resend code ({seconds}s)'**
  String verifyResendCooldown(int seconds);

  /// No description provided for @verifyWrongEmail.
  ///
  /// In en, this message translates to:
  /// **'Wrong email?'**
  String get verifyWrongEmail;

  /// No description provided for @verifySkipForNow.
  ///
  /// In en, this message translates to:
  /// **'Skip for now'**
  String get verifySkipForNow;

  /// No description provided for @verifySuccess.
  ///
  /// In en, this message translates to:
  /// **'Email verified — thanks!'**
  String get verifySuccess;

  /// No description provided for @verifyChangeEmailIntro.
  ///
  /// In en, this message translates to:
  /// **'Typo\'d your email? Enter the correct address and your password — we\'ll send the code there instead.'**
  String get verifyChangeEmailIntro;

  /// No description provided for @verifyNewEmailLabel.
  ///
  /// In en, this message translates to:
  /// **'New email'**
  String get verifyNewEmailLabel;

  /// No description provided for @verifyPasswordHelper.
  ///
  /// In en, this message translates to:
  /// **'Confirms it is really you changing the address'**
  String get verifyPasswordHelper;

  /// No description provided for @verifyUpdateEmailButton.
  ///
  /// In en, this message translates to:
  /// **'Update email & resend code'**
  String get verifyUpdateEmailButton;

  /// No description provided for @verifyBackToCodeEntry.
  ///
  /// In en, this message translates to:
  /// **'Back to code entry'**
  String get verifyBackToCodeEntry;

  /// No description provided for @verifyCodeSentTo.
  ///
  /// In en, this message translates to:
  /// **'Code sent to {email}'**
  String verifyCodeSentTo(String email);

  /// No description provided for @splashLogOutConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This discards the saved session on this device. You can log back in any time.'**
  String get splashLogOutConfirmBody;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileTitle;

  /// No description provided for @profileEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get profileEditTitle;

  /// No description provided for @profileEmailNotVerified.
  ///
  /// In en, this message translates to:
  /// **'Email not verified'**
  String get profileEmailNotVerified;

  /// No description provided for @profileVerifyNudge.
  ///
  /// In en, this message translates to:
  /// **'Verify to secure your account'**
  String get profileVerifyNudge;

  /// No description provided for @profileAppearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get profileAppearance;

  /// No description provided for @profileHelpSupport.
  ///
  /// In en, this message translates to:
  /// **'Help & support'**
  String get profileHelpSupport;

  /// No description provided for @profileTerms.
  ///
  /// In en, this message translates to:
  /// **'Terms of service'**
  String get profileTerms;

  /// No description provided for @profilePrivacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get profilePrivacy;

  /// No description provided for @profileAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get profileAbout;

  /// No description provided for @profileLogOutBody.
  ///
  /// In en, this message translates to:
  /// **'You can log back in any time.'**
  String get profileLogOutBody;

  /// No description provided for @profileCouldNotOpenLink.
  ///
  /// In en, this message translates to:
  /// **'Could not open the link.'**
  String get profileCouldNotOpenLink;

  /// No description provided for @profileNotSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Not signed in'**
  String get profileNotSignedIn;

  /// No description provided for @profileLogInToEdit.
  ///
  /// In en, this message translates to:
  /// **'Log in to edit your profile.'**
  String get profileLogInToEdit;

  /// No description provided for @profileTakePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get profileTakePhoto;

  /// No description provided for @profileChooseFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get profileChooseFromGallery;

  /// No description provided for @profileSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get profileSaveChanges;

  /// No description provided for @profileUpdated.
  ///
  /// In en, this message translates to:
  /// **'Profile updated'**
  String get profileUpdated;

  /// No description provided for @deleteAccountTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccountTitle;

  /// No description provided for @deleteAccountHeadline.
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes your account'**
  String get deleteAccountHeadline;

  /// No description provided for @deleteAccountConsequenceSignIn.
  ///
  /// In en, this message translates to:
  /// **'Signing in is disabled permanently — this cannot be undone.'**
  String get deleteAccountConsequenceSignIn;

  /// No description provided for @deleteAccountConsequencePersonal.
  ///
  /// In en, this message translates to:
  /// **'Your personal information (name, email, phone, photos) is removed.'**
  String get deleteAccountConsequencePersonal;

  /// No description provided for @deleteAccountConsequenceRecords.
  ///
  /// In en, this message translates to:
  /// **'Payment and billing records are retained, as described in the privacy policy.'**
  String get deleteAccountConsequenceRecords;

  /// No description provided for @deleteAccountPasswordHelper.
  ///
  /// In en, this message translates to:
  /// **'Confirms it is really you'**
  String get deleteAccountPasswordHelper;

  /// Field label; word is the literal confirmation word 'DELETE' (not translated)
  ///
  /// In en, this message translates to:
  /// **'Type {word} to confirm'**
  String deleteAccountTypeToConfirm(String word);

  /// No description provided for @deleteAccountTypeToConfirmError.
  ///
  /// In en, this message translates to:
  /// **'Type {word} (in capitals) to confirm'**
  String deleteAccountTypeToConfirmError(String word);

  /// No description provided for @deleteAccountSubmit.
  ///
  /// In en, this message translates to:
  /// **'Delete my account'**
  String get deleteAccountSubmit;

  /// No description provided for @deleteAccountDone.
  ///
  /// In en, this message translates to:
  /// **'Your account has been deleted.'**
  String get deleteAccountDone;

  /// No description provided for @notificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notificationsTitle;

  /// App-bar bell tooltip; unread is the unread count
  ///
  /// In en, this message translates to:
  /// **'{unread, plural, =0{Notifications} other{Notifications, {unread} new}}'**
  String notificationsBellTooltip(int unread);

  /// No description provided for @notificationsMarkAllRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all read'**
  String get notificationsMarkAllRead;

  /// No description provided for @notificationsMarkRead.
  ///
  /// In en, this message translates to:
  /// **'Mark read'**
  String get notificationsMarkRead;

  /// No description provided for @notificationsDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get notificationsDismiss;

  /// No description provided for @notificationsDismissTitle.
  ///
  /// In en, this message translates to:
  /// **'Dismiss this notification?'**
  String get notificationsDismissTitle;

  /// No description provided for @notificationsDismissBody.
  ///
  /// In en, this message translates to:
  /// **'It is removed from the list permanently.'**
  String get notificationsDismissBody;

  /// No description provided for @notificationsDismissed.
  ///
  /// In en, this message translates to:
  /// **'Notification dismissed'**
  String get notificationsDismissed;

  /// No description provided for @notificationsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No notifications'**
  String get notificationsEmptyTitle;

  /// No description provided for @notificationsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Reminders, payment updates and ticket activity will show up here.'**
  String get notificationsEmptyBody;

  /// No description provided for @notificationsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search notifications'**
  String get notificationsSearchHint;

  /// No description provided for @notificationsNoMatchesBody.
  ///
  /// In en, this message translates to:
  /// **'No notifications match your search.'**
  String get notificationsNoMatchesBody;

  /// No description provided for @searchNoMatchesTitle.
  ///
  /// In en, this message translates to:
  /// **'No matches'**
  String get searchNoMatchesTitle;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
