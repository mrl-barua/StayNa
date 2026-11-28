import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fil.dart';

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
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fil'),
  ];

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

  /// No description provided for @billsStatementOfAccountAction.
  ///
  /// In en, this message translates to:
  /// **'Statement of account'**
  String get billsStatementOfAccountAction;

  /// No description provided for @billsDownloadStatementTooltip.
  ///
  /// In en, this message translates to:
  /// **'Download statement (PDF)'**
  String get billsDownloadStatementTooltip;

  /// No description provided for @billsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No bills yet'**
  String get billsEmptyTitle;

  /// No description provided for @billsEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Your rent bill appears here about a week before it is due.'**
  String get billsEmptyMessage;

  /// No description provided for @billsSectionOutstanding.
  ///
  /// In en, this message translates to:
  /// **'Outstanding'**
  String get billsSectionOutstanding;

  /// No description provided for @billsSectionSettled.
  ///
  /// In en, this message translates to:
  /// **'Settled'**
  String get billsSectionSettled;

  /// No description provided for @billsTourOutstandingTitle.
  ///
  /// In en, this message translates to:
  /// **'Outstanding bills'**
  String get billsTourOutstandingTitle;

  /// No description provided for @billsTourOutstandingBody.
  ///
  /// In en, this message translates to:
  /// **'Bills you still owe show up here, soonest due date first. Tap one to see the breakdown and submit a payment.'**
  String get billsTourOutstandingBody;

  /// No description provided for @billsTourStatementBody.
  ///
  /// In en, this message translates to:
  /// **'Tap here anytime for a full, dated statement of your charges and payments.'**
  String get billsTourStatementBody;

  /// No description provided for @billsTourSettledTitle.
  ///
  /// In en, this message translates to:
  /// **'Settled bills'**
  String get billsTourSettledTitle;

  /// No description provided for @billsTourSettledBody.
  ///
  /// In en, this message translates to:
  /// **'Bills you\'ve fully paid move down here — open one to share a PDF receipt for any accepted payment.'**
  String get billsTourSettledBody;

  /// Bill row subtitle: formatted amount plus due date
  ///
  /// In en, this message translates to:
  /// **'{amount} · due {date}'**
  String billsAmountDue(String amount, String date);

  /// No description provided for @billsDetailTitle.
  ///
  /// In en, this message translates to:
  /// **'Bill'**
  String get billsDetailTitle;

  /// No description provided for @billsVoidBillAction.
  ///
  /// In en, this message translates to:
  /// **'Void bill'**
  String get billsVoidBillAction;

  /// No description provided for @billsBillVoided.
  ///
  /// In en, this message translates to:
  /// **'Bill voided'**
  String get billsBillVoided;

  /// No description provided for @billsDetailsSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get billsDetailsSectionTitle;

  /// No description provided for @billsFieldType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get billsFieldType;

  /// No description provided for @billsFieldBilledAmount.
  ///
  /// In en, this message translates to:
  /// **'Billed amount'**
  String get billsFieldBilledAmount;

  /// No description provided for @billsFieldDueDate.
  ///
  /// In en, this message translates to:
  /// **'Due date'**
  String get billsFieldDueDate;

  /// No description provided for @billsFieldPaymentsSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Payments submitted'**
  String get billsFieldPaymentsSubmitted;

  /// No description provided for @billsSectionPaymentHistory.
  ///
  /// In en, this message translates to:
  /// **'Payment history'**
  String get billsSectionPaymentHistory;

  /// No description provided for @billsSubmitPaymentAction.
  ///
  /// In en, this message translates to:
  /// **'Submit payment'**
  String get billsSubmitPaymentAction;

  /// No description provided for @billsHeroPaidInFull.
  ///
  /// In en, this message translates to:
  /// **'Paid in full'**
  String get billsHeroPaidInFull;

  /// Bill detail hero caption when a partial amount has been approved
  ///
  /// In en, this message translates to:
  /// **'Remaining of {amount} total'**
  String billsHeroRemainingOfTotal(String amount);

  /// No description provided for @billsHeroTotalDue.
  ///
  /// In en, this message translates to:
  /// **'Total due'**
  String get billsHeroTotalDue;

  /// No description provided for @billsLegendPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get billsLegendPaid;

  /// No description provided for @billsPendingReviewLabel.
  ///
  /// In en, this message translates to:
  /// **'Pending review'**
  String get billsPendingReviewLabel;

  /// No description provided for @billsLegendRemaining.
  ///
  /// In en, this message translates to:
  /// **'Remaining'**
  String get billsLegendRemaining;

  /// Screen-reader label for the bill payment progress bar
  ///
  /// In en, this message translates to:
  /// **'Payment progress: {approved} of {total} paid'**
  String billsPaymentProgressSemantics(String approved, String total);

  /// No description provided for @billsNoPaymentsYetTitle.
  ///
  /// In en, this message translates to:
  /// **'No payments yet'**
  String get billsNoPaymentsYetTitle;

  /// No description provided for @billsNoPaymentsYetBody.
  ///
  /// In en, this message translates to:
  /// **'When you submit a payment, it appears here with its review status.'**
  String get billsNoPaymentsYetBody;

  /// No description provided for @billsVoidDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Void this bill?'**
  String get billsVoidDialogTitle;

  /// No description provided for @billsVoidDialogBody.
  ///
  /// In en, this message translates to:
  /// **'The bill is removed from the tenant\'s bills and statements. This cannot be undone.'**
  String get billsVoidDialogBody;

  /// No description provided for @billsVoidWarningAccepted.
  ///
  /// In en, this message translates to:
  /// **'This bill has accepted payments. Voiding removes a paid bill from the tenant\'s ledger and statements.'**
  String get billsVoidWarningAccepted;

  /// No description provided for @billsVoidWarningPending.
  ///
  /// In en, this message translates to:
  /// **'Pending payment submissions are auto-rejected and the tenant is notified.'**
  String get billsVoidWarningPending;

  /// No description provided for @billsVoidReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Reason (shown to the tenant)'**
  String get billsVoidReasonLabel;

  /// No description provided for @billsVoidReasonHint.
  ///
  /// In en, this message translates to:
  /// **'Wrong amount — re-issued as a corrected bill.'**
  String get billsVoidReasonHint;

  /// No description provided for @billsAddChargeAction.
  ///
  /// In en, this message translates to:
  /// **'Add charge'**
  String get billsAddChargeAction;

  /// No description provided for @billsDescriptionLabel.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get billsDescriptionLabel;

  /// No description provided for @billsDescriptionHint.
  ///
  /// In en, this message translates to:
  /// **'Electricity — May 2026'**
  String get billsDescriptionHint;

  /// No description provided for @billsDescriptionRequired.
  ///
  /// In en, this message translates to:
  /// **'Description is required'**
  String get billsDescriptionRequired;

  /// No description provided for @billsAmountLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount (₱)'**
  String get billsAmountLabel;

  /// No description provided for @billsAmountInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid amount'**
  String get billsAmountInvalid;

  /// No description provided for @billsAllBillsTitle.
  ///
  /// In en, this message translates to:
  /// **'All bills'**
  String get billsAllBillsTitle;

  /// No description provided for @billsSearchByTenantHint.
  ///
  /// In en, this message translates to:
  /// **'Search by tenant name'**
  String get billsSearchByTenantHint;

  /// Empty-state title when a status filter has no matching bills; status is the already-localized, lowercased status label
  ///
  /// In en, this message translates to:
  /// **'No {status} bills'**
  String billsNoStatusBills(String status);

  /// No description provided for @billsAllBillsEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Rent and other charges across your tenancies appear here.'**
  String get billsAllBillsEmptyMessage;

  /// No description provided for @billsFilterEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches this filter right now.'**
  String get billsFilterEmptyMessage;

  /// No description provided for @billsSearchNoMatchesMessage.
  ///
  /// In en, this message translates to:
  /// **'No bills match your search.'**
  String get billsSearchNoMatchesMessage;

  /// No description provided for @billsStatusAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get billsStatusAll;

  /// No description provided for @billsStatusUnpaid.
  ///
  /// In en, this message translates to:
  /// **'Unpaid'**
  String get billsStatusUnpaid;

  /// No description provided for @billsStatusPartial.
  ///
  /// In en, this message translates to:
  /// **'Partial'**
  String get billsStatusPartial;

  /// No description provided for @billsStatusPaid.
  ///
  /// In en, this message translates to:
  /// **'Paid'**
  String get billsStatusPaid;

  /// No description provided for @billsStatusOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get billsStatusOverdue;

  /// No description provided for @billsTypeLabelRent.
  ///
  /// In en, this message translates to:
  /// **'Monthly rent'**
  String get billsTypeLabelRent;

  /// No description provided for @billsTypeLabelGuest.
  ///
  /// In en, this message translates to:
  /// **'Guest fee'**
  String get billsTypeLabelGuest;

  /// No description provided for @billsTypeLabelExtra.
  ///
  /// In en, this message translates to:
  /// **'Other charge'**
  String get billsTypeLabelExtra;

  /// No description provided for @billsTypeLabelOrder.
  ///
  /// In en, this message translates to:
  /// **'Order'**
  String get billsTypeLabelOrder;

  /// No description provided for @billsTypeSubtitleRent.
  ///
  /// In en, this message translates to:
  /// **'Rent bill'**
  String get billsTypeSubtitleRent;

  /// No description provided for @billsTypeSubtitleExtra.
  ///
  /// In en, this message translates to:
  /// **'One-time bill'**
  String get billsTypeSubtitleExtra;

  /// No description provided for @billsTypeSubtitleOrder.
  ///
  /// In en, this message translates to:
  /// **'Order bill'**
  String get billsTypeSubtitleOrder;

  /// No description provided for @billsNoBillsForTenancy.
  ///
  /// In en, this message translates to:
  /// **'No bills for this tenancy yet.'**
  String get billsNoBillsForTenancy;

  /// Owner-facing tenancy bill row subtitle: bill type plus due date
  ///
  /// In en, this message translates to:
  /// **'{type} · due {date}'**
  String billsTypeAndDue(String type, String date);

  /// No description provided for @billsShowLess.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get billsShowLess;

  /// Expander button revealing the rest of a truncated bill list
  ///
  /// In en, this message translates to:
  /// **'Show all ({count})'**
  String billsShowAllCount(int count);

  /// Owner-wide bill row second line: due date
  ///
  /// In en, this message translates to:
  /// **'Due {date}'**
  String billsDueOnDate(String date);

  /// No description provided for @paymentsShareReceiptTooltip.
  ///
  /// In en, this message translates to:
  /// **'Share receipt'**
  String get paymentsShareReceiptTooltip;

  /// No description provided for @paymentsDepositSettlementSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Held deposit/advance applied at move-out'**
  String get paymentsDepositSettlementSubtitle;

  /// Payment row subtitle when not yet reviewed
  ///
  /// In en, this message translates to:
  /// **'Submitted {date}'**
  String paymentsSubmittedOn(String date);

  /// Payment row subtitle once a decision has been made
  ///
  /// In en, this message translates to:
  /// **'Submitted {submitted} · Reviewed {reviewed}'**
  String paymentsSubmittedAndReviewed(String submitted, String reviewed);

  /// No description provided for @paymentsStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get paymentsStatusPending;

  /// No description provided for @paymentsStatusAccepted.
  ///
  /// In en, this message translates to:
  /// **'Accepted'**
  String get paymentsStatusAccepted;

  /// No description provided for @paymentsStatusRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get paymentsStatusRejected;

  /// No description provided for @paymentsProofRequired.
  ///
  /// In en, this message translates to:
  /// **'A proof photo is required'**
  String get paymentsProofRequired;

  /// No description provided for @paymentsAmountPaidLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount paid (₱)'**
  String get paymentsAmountPaidLabel;

  /// No description provided for @paymentsPartialAllowedHelper.
  ///
  /// In en, this message translates to:
  /// **'Partial payments are allowed'**
  String get paymentsPartialAllowedHelper;

  /// Amount field helper text on the submit-payment screen
  ///
  /// In en, this message translates to:
  /// **'Remaining balance: {amount} — partial payments are allowed'**
  String paymentsRemainingBalanceHelper(String amount);

  /// Warning shown when the entered payment amount exceeds the bill's remaining balance
  ///
  /// In en, this message translates to:
  /// **'More than the remaining {amount} — the extra will still need owner approval'**
  String paymentsOverpayWarning(String amount);

  /// No description provided for @paymentsProofOfPaymentLabel.
  ///
  /// In en, this message translates to:
  /// **'Proof of payment'**
  String get paymentsProofOfPaymentLabel;

  /// No description provided for @paymentsSubmittedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Payment submitted for review'**
  String get paymentsSubmittedSnackbar;

  /// No description provided for @paymentsSubmitForReviewButton.
  ///
  /// In en, this message translates to:
  /// **'Submit for review'**
  String get paymentsSubmitForReviewButton;

  /// No description provided for @paymentsAddProofPhotoHint.
  ///
  /// In en, this message translates to:
  /// **'Add a photo of your receipt or deposit slip'**
  String get paymentsAddProofPhotoHint;

  /// No description provided for @paymentsChangePhotoLabel.
  ///
  /// In en, this message translates to:
  /// **'Change photo'**
  String get paymentsChangePhotoLabel;

  /// No description provided for @paymentsReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Review payment'**
  String get paymentsReviewTitle;

  /// No description provided for @paymentsGenericTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment'**
  String get paymentsGenericTitle;

  /// No description provided for @paymentsNotFoundEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment not found'**
  String get paymentsNotFoundEmptyTitle;

  /// No description provided for @paymentsNotFoundEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'It may have been decided already. Open it from the Payments tab.'**
  String get paymentsNotFoundEmptyMessage;

  /// No description provided for @paymentsAcceptDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Accept payment?'**
  String get paymentsAcceptDialogTitle;

  /// Confirmation dialog body before accepting a payment
  ///
  /// In en, this message translates to:
  /// **'Accept {amount} from {tenant} for \"{bill}\". This posts to the bill and the tenant is notified.'**
  String paymentsAcceptDialogBody(String amount, String tenant, String bill);

  /// No description provided for @paymentsAcceptButton.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get paymentsAcceptButton;

  /// No description provided for @paymentsAcceptedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Payment accepted'**
  String get paymentsAcceptedSnackbar;

  /// No description provided for @paymentsRejectedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Payment rejected'**
  String get paymentsRejectedSnackbar;

  /// No description provided for @paymentsFieldTenant.
  ///
  /// In en, this message translates to:
  /// **'Tenant'**
  String get paymentsFieldTenant;

  /// No description provided for @paymentsFieldRoom.
  ///
  /// In en, this message translates to:
  /// **'Room'**
  String get paymentsFieldRoom;

  /// No description provided for @paymentsFieldBill.
  ///
  /// In en, this message translates to:
  /// **'Bill'**
  String get paymentsFieldBill;

  /// No description provided for @paymentsFieldBillDue.
  ///
  /// In en, this message translates to:
  /// **'Bill due'**
  String get paymentsFieldBillDue;

  /// No description provided for @paymentsFieldSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Submitted'**
  String get paymentsFieldSubmitted;

  /// No description provided for @paymentsFieldDecided.
  ///
  /// In en, this message translates to:
  /// **'Decided'**
  String get paymentsFieldDecided;

  /// No description provided for @paymentsRejectButton.
  ///
  /// In en, this message translates to:
  /// **'Reject…'**
  String get paymentsRejectButton;

  /// No description provided for @paymentsRejectReasonRequired.
  ///
  /// In en, this message translates to:
  /// **'A reason is required — the tenant will see it'**
  String get paymentsRejectReasonRequired;

  /// No description provided for @paymentsRejectReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Why is this payment rejected?'**
  String get paymentsRejectReasonLabel;

  /// No description provided for @paymentsRejectReasonHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Amount on the receipt does not match'**
  String get paymentsRejectReasonHint;

  /// No description provided for @paymentsRejectPaymentButton.
  ///
  /// In en, this message translates to:
  /// **'Reject payment'**
  String get paymentsRejectPaymentButton;

  /// No description provided for @paymentsTourSegmentTitle.
  ///
  /// In en, this message translates to:
  /// **'Pending vs. history'**
  String get paymentsTourSegmentTitle;

  /// No description provided for @paymentsTourSegmentBody.
  ///
  /// In en, this message translates to:
  /// **'Switch between proofs waiting for your review and every payment you\'ve already decided.'**
  String get paymentsTourSegmentBody;

  /// No description provided for @paymentsTourSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Search the queue'**
  String get paymentsTourSearchTitle;

  /// No description provided for @paymentsTourSearchBody.
  ///
  /// In en, this message translates to:
  /// **'Find a submission by the tenant\'s name or the amount they paid.'**
  String get paymentsTourSearchBody;

  /// No description provided for @paymentsTourBellTitle.
  ///
  /// In en, this message translates to:
  /// **'Get notified'**
  String get paymentsTourBellTitle;

  /// No description provided for @paymentsTourBellBody.
  ///
  /// In en, this message translates to:
  /// **'New payment submissions notify you here.'**
  String get paymentsTourBellBody;

  /// No description provided for @paymentsFilterHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get paymentsFilterHistory;

  /// No description provided for @paymentsEmptyPendingTitle.
  ///
  /// In en, this message translates to:
  /// **'No pending payments'**
  String get paymentsEmptyPendingTitle;

  /// No description provided for @paymentsEmptyPendingMessage.
  ///
  /// In en, this message translates to:
  /// **'Payment proofs submitted by tenants appear here for your review.'**
  String get paymentsEmptyPendingMessage;

  /// No description provided for @paymentsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search by tenant or amount'**
  String get paymentsSearchHint;

  /// No description provided for @paymentsSearchNoMatchesMessage.
  ///
  /// In en, this message translates to:
  /// **'No pending payments match your search.'**
  String get paymentsSearchNoMatchesMessage;

  /// No description provided for @paymentsHistoryEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No decided payments yet'**
  String get paymentsHistoryEmptyTitle;

  /// No description provided for @paymentsHistoryEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Accepted and rejected payments appear here.'**
  String get paymentsHistoryEmptyMessage;

  /// No description provided for @statementsTitle.
  ///
  /// In en, this message translates to:
  /// **'Statement of Account'**
  String get statementsTitle;

  /// No description provided for @statementsExportPdfTooltip.
  ///
  /// In en, this message translates to:
  /// **'Export PDF'**
  String get statementsExportPdfTooltip;

  /// No description provided for @statementsLedgerSection.
  ///
  /// In en, this message translates to:
  /// **'Ledger'**
  String get statementsLedgerSection;

  /// No description provided for @statementsMemosSection.
  ///
  /// In en, this message translates to:
  /// **'Memos'**
  String get statementsMemosSection;

  /// No description provided for @statementsFieldOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get statementsFieldOwner;

  /// Statement period card subtitle
  ///
  /// In en, this message translates to:
  /// **'Generated {date}'**
  String statementsGeneratedOn(String date);

  /// No description provided for @statementsChangeRangeButton.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get statementsChangeRangeButton;

  /// No description provided for @statementsOpeningBalance.
  ///
  /// In en, this message translates to:
  /// **'Opening balance'**
  String get statementsOpeningBalance;

  /// No description provided for @statementsNoEntriesMessage.
  ///
  /// In en, this message translates to:
  /// **'No charges or payments in this period.'**
  String get statementsNoEntriesMessage;

  /// No description provided for @statementsClosingBalance.
  ///
  /// In en, this message translates to:
  /// **'Closing balance'**
  String get statementsClosingBalance;

  /// No description provided for @statementsTotalCharges.
  ///
  /// In en, this message translates to:
  /// **'Total Charges'**
  String get statementsTotalCharges;

  /// No description provided for @statementsTotalPayments.
  ///
  /// In en, this message translates to:
  /// **'Total Payments'**
  String get statementsTotalPayments;

  /// No description provided for @statementsDepositHeldLabel.
  ///
  /// In en, this message translates to:
  /// **'Deposit held'**
  String get statementsDepositHeldLabel;

  /// No description provided for @statementsAdvanceHeldLabel.
  ///
  /// In en, this message translates to:
  /// **'Advance held'**
  String get statementsAdvanceHeldLabel;

  /// No description provided for @statementsPendingNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get statementsPendingNone;

  /// No description provided for @statementsMemosFootnote.
  ///
  /// In en, this message translates to:
  /// **'Memos are informational and not part of the running balance. Payments still in review are excluded until accepted.'**
  String get statementsMemosFootnote;

  /// No description provided for @roomsAddButton.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get roomsAddButton;

  /// No description provided for @roomsArchiveAction.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get roomsArchiveAction;

  /// No description provided for @roomsArchivedBadge.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get roomsArchivedBadge;

  /// No description provided for @roomsFullBadge.
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get roomsFullBadge;

  /// Status badge showing free slots in a room
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 free} other{{count} free}}'**
  String roomsFreeSlots(int count);

  /// Occupancy fraction, e.g. '3/5 occupied'
  ///
  /// In en, this message translates to:
  /// **'{occupied}/{total} occupied'**
  String roomsOccupiedOfTotal(int occupied, int total);

  /// Room row subtitle in the rooms list
  ///
  /// In en, this message translates to:
  /// **'{rate} monthly · {occupied}/{capacity} occupied'**
  String roomsMonthlyOccupied(String rate, int occupied, int capacity);

  /// Pre-formatted peso rate followed by '/ month'
  ///
  /// In en, this message translates to:
  /// **'{rate} / month'**
  String roomsRatePerMonth(String rate);

  /// No description provided for @roomsCapacityOccupied.
  ///
  /// In en, this message translates to:
  /// **'Capacity {capacity} · {occupied} occupied'**
  String roomsCapacityOccupied(int capacity, int occupied);

  /// No description provided for @roomsNoRoomsYet.
  ///
  /// In en, this message translates to:
  /// **'No rooms yet — add the first one.'**
  String get roomsNoRoomsYet;

  /// Bottom sheet item to add a room to a specific house
  ///
  /// In en, this message translates to:
  /// **'Add room to {houseName}'**
  String roomsAddRoomToHouse(String houseName);

  /// No description provided for @roomsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search houses and rooms'**
  String get roomsSearchHint;

  /// No description provided for @roomsNoMatchesBody.
  ///
  /// In en, this message translates to:
  /// **'No house or room matches your search.'**
  String get roomsNoMatchesBody;

  /// No description provided for @roomsTourAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add a house or room'**
  String get roomsTourAddTitle;

  /// No description provided for @roomsTourAddBody.
  ///
  /// In en, this message translates to:
  /// **'Start here to add a boarding house, then add its rooms.'**
  String get roomsTourAddBody;

  /// No description provided for @roomsTourSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Search everything'**
  String get roomsTourSearchTitle;

  /// No description provided for @roomsTourSearchBody.
  ///
  /// In en, this message translates to:
  /// **'Find a house or room by name or address across your whole portfolio.'**
  String get roomsTourSearchBody;

  /// No description provided for @roomsTourHousesTitle.
  ///
  /// In en, this message translates to:
  /// **'Houses and rooms'**
  String get roomsTourHousesTitle;

  /// No description provided for @roomsTourHousesBody.
  ///
  /// In en, this message translates to:
  /// **'Tap a house for its rooms, rules, and catalog; tap a room to see who\'s staying there.'**
  String get roomsTourHousesBody;

  /// No description provided for @roomsDefaultTitle.
  ///
  /// In en, this message translates to:
  /// **'Room'**
  String get roomsDefaultTitle;

  /// No description provided for @roomsEditTooltip.
  ///
  /// In en, this message translates to:
  /// **'Edit room'**
  String get roomsEditTooltip;

  /// No description provided for @roomsArchiveRoomMenuItem.
  ///
  /// In en, this message translates to:
  /// **'Archive room'**
  String get roomsArchiveRoomMenuItem;

  /// No description provided for @roomsInventorySectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Inventory'**
  String get roomsInventorySectionTitle;

  /// No description provided for @roomsInventoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing listed yet. Add beds, fans, lockers…'**
  String get roomsInventoryEmpty;

  /// Inventory item row title, e.g. 'Electric fan ×2'
  ///
  /// In en, this message translates to:
  /// **'{name} ×{quantity}'**
  String roomsItemNameQuantity(String name, int quantity);

  /// No description provided for @roomsAddItemTitle.
  ///
  /// In en, this message translates to:
  /// **'Add item'**
  String get roomsAddItemTitle;

  /// No description provided for @roomsEditItemTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit item'**
  String get roomsEditItemTitle;

  /// No description provided for @roomsItemFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Item'**
  String get roomsItemFieldLabel;

  /// No description provided for @roomsItemFieldHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Electric fan'**
  String get roomsItemFieldHint;

  /// No description provided for @roomsItemNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Item name is required'**
  String get roomsItemNameRequired;

  /// No description provided for @roomsQuantityLabel.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get roomsQuantityLabel;

  /// No description provided for @roomsQuantityValidator.
  ///
  /// In en, this message translates to:
  /// **'Enter a quantity of 1+'**
  String get roomsQuantityValidator;

  /// No description provided for @roomsConditionNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'Condition note (optional)'**
  String get roomsConditionNoteLabel;

  /// No description provided for @roomsConditionNoteHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Slight scratch on side'**
  String get roomsConditionNoteHint;

  /// No description provided for @roomsRemoveItemButton.
  ///
  /// In en, this message translates to:
  /// **'Remove item'**
  String get roomsRemoveItemButton;

  /// No description provided for @roomsRemoveAction.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get roomsRemoveAction;

  /// No description provided for @roomsRemoveItemConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String roomsRemoveItemConfirmTitle(String name);

  /// No description provided for @roomsRemoveItemConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'The item is removed from the room\'s inventory list.'**
  String get roomsRemoveItemConfirmBody;

  /// No description provided for @roomsArchiveConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Archive this room?'**
  String get roomsArchiveConfirmTitle;

  /// No description provided for @roomsArchiveConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'The room is hidden from lists but its history is kept. Only empty rooms can be archived.'**
  String get roomsArchiveConfirmBody;

  /// No description provided for @roomsArchivedSnack.
  ///
  /// In en, this message translates to:
  /// **'Room archived'**
  String get roomsArchivedSnack;

  /// No description provided for @roomsFormEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit room'**
  String get roomsFormEditTitle;

  /// No description provided for @roomsFormNewTitle.
  ///
  /// In en, this message translates to:
  /// **'New room'**
  String get roomsFormNewTitle;

  /// No description provided for @roomsNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Room name'**
  String get roomsNameLabel;

  /// No description provided for @roomsNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Room 2A'**
  String get roomsNameHint;

  /// No description provided for @roomsCapacityLabel.
  ///
  /// In en, this message translates to:
  /// **'Capacity (beds)'**
  String get roomsCapacityLabel;

  /// No description provided for @roomsCapacityHelper.
  ///
  /// In en, this message translates to:
  /// **'How many tenants can share this room'**
  String get roomsCapacityHelper;

  /// No description provided for @roomsCapacityValidator.
  ///
  /// In en, this message translates to:
  /// **'Enter a number from 1 to 20'**
  String get roomsCapacityValidator;

  /// No description provided for @roomsMonthlyRateLabel.
  ///
  /// In en, this message translates to:
  /// **'Monthly rate (₱)'**
  String get roomsMonthlyRateLabel;

  /// No description provided for @roomsMonthlyRateHelper.
  ///
  /// In en, this message translates to:
  /// **'Default rent for new tenants in this room'**
  String get roomsMonthlyRateHelper;

  /// No description provided for @roomsInvalidAmountValidator.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid amount'**
  String get roomsInvalidAmountValidator;

  /// No description provided for @roomsNotesLabel.
  ///
  /// In en, this message translates to:
  /// **'Notes (optional)'**
  String get roomsNotesLabel;

  /// No description provided for @roomsNotesHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Window facing street'**
  String get roomsNotesHint;

  /// No description provided for @roomsCreateRoomButton.
  ///
  /// In en, this message translates to:
  /// **'Create room'**
  String get roomsCreateRoomButton;

  /// No description provided for @houseAddBoardingHouseAction.
  ///
  /// In en, this message translates to:
  /// **'Add boarding house'**
  String get houseAddBoardingHouseAction;

  /// No description provided for @houseEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No boarding house yet'**
  String get houseEmptyTitle;

  /// No description provided for @houseEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Create your boarding house first, then add its rooms and tenants.'**
  String get houseEmptyBody;

  /// No description provided for @houseDefaultTitle.
  ///
  /// In en, this message translates to:
  /// **'House'**
  String get houseDefaultTitle;

  /// No description provided for @houseNotFound.
  ///
  /// In en, this message translates to:
  /// **'House not found'**
  String get houseNotFound;

  /// No description provided for @houseEditTooltip.
  ///
  /// In en, this message translates to:
  /// **'Edit house'**
  String get houseEditTooltip;

  /// No description provided for @houseArchiveMenuItem.
  ///
  /// In en, this message translates to:
  /// **'Archive house'**
  String get houseArchiveMenuItem;

  /// No description provided for @houseDetailsSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get houseDetailsSectionTitle;

  /// No description provided for @houseAddressLabel.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get houseAddressLabel;

  /// No description provided for @housePoliciesSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Policies'**
  String get housePoliciesSectionTitle;

  /// No description provided for @houseRulesOwnerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'What tenants see and acknowledge'**
  String get houseRulesOwnerSubtitle;

  /// No description provided for @houseBillingSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Billing'**
  String get houseBillingSectionTitle;

  /// No description provided for @houseRecurringChargesTitle.
  ///
  /// In en, this message translates to:
  /// **'Recurring charges'**
  String get houseRecurringChargesTitle;

  /// No description provided for @houseRecurringChargesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Electricity, water, wifi — billed automatically each month'**
  String get houseRecurringChargesSubtitle;

  /// No description provided for @houseExpensesTitle.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get houseExpensesTitle;

  /// No description provided for @houseExpensesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Repairs, utilities, supplies — track what this house costs you'**
  String get houseExpensesSubtitle;

  /// No description provided for @houseOrderingSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Ordering'**
  String get houseOrderingSectionTitle;

  /// No description provided for @houseEnableOrderingTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable ordering'**
  String get houseEnableOrderingTitle;

  /// No description provided for @houseOrderingEnabledSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tenants can browse this house\'s catalog and place orders.'**
  String get houseOrderingEnabledSubtitle;

  /// No description provided for @houseOrderingDisabledSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Turn on to sell water, food, or load to this house\'s tenants. (Pro)'**
  String get houseOrderingDisabledSubtitle;

  /// No description provided for @houseCatalogTitle.
  ///
  /// In en, this message translates to:
  /// **'Catalog'**
  String get houseCatalogTitle;

  /// No description provided for @houseOrdersTitle.
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get houseOrdersTitle;

  /// No description provided for @houseArchiveConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Archive this house?'**
  String get houseArchiveConfirmTitle;

  /// No description provided for @houseArchiveConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'The house is hidden from lists but its history is kept. Only houses without active tenants can be archived.'**
  String get houseArchiveConfirmBody;

  /// No description provided for @houseArchivedSnack.
  ///
  /// In en, this message translates to:
  /// **'House archived'**
  String get houseArchivedSnack;

  /// No description provided for @houseFormEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit boarding house'**
  String get houseFormEditTitle;

  /// No description provided for @houseFormNewTitle.
  ///
  /// In en, this message translates to:
  /// **'New boarding house'**
  String get houseFormNewTitle;

  /// No description provided for @houseNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Mabini Street House'**
  String get houseNameHint;

  /// No description provided for @houseAddressRequired.
  ///
  /// In en, this message translates to:
  /// **'Address is required'**
  String get houseAddressRequired;

  /// No description provided for @houseFormCreateButton.
  ///
  /// In en, this message translates to:
  /// **'Create house'**
  String get houseFormCreateButton;

  /// No description provided for @tenancySectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Tenants ({occupied}/{capacity})'**
  String tenancySectionTitle(int occupied, int capacity);

  /// No description provided for @tenancyNoneYet.
  ///
  /// In en, this message translates to:
  /// **'No tenants in this room yet.'**
  String get tenancyNoneYet;

  /// Rate followed by the pre-formatted due day, e.g. '₱3,500 · due 5th of each month'
  ///
  /// In en, this message translates to:
  /// **'{rate} · due {dueDay}'**
  String tenancyRentDue(String rate, String dueDay);

  /// No description provided for @tenancyMovedInLabel.
  ///
  /// In en, this message translates to:
  /// **'Moved in'**
  String get tenancyMovedInLabel;

  /// No description provided for @tenancyMovedInSentence.
  ///
  /// In en, this message translates to:
  /// **'Moved in {date}'**
  String tenancyMovedInSentence(String date);

  /// No description provided for @tenancyViewDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'View tenant, address & guests'**
  String get tenancyViewDetailsTitle;

  /// No description provided for @tenancyEditDetailsTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit details'**
  String get tenancyEditDetailsTitle;

  /// No description provided for @tenancyMoveOutAction.
  ///
  /// In en, this message translates to:
  /// **'Move out'**
  String get tenancyMoveOutAction;

  /// No description provided for @tenancyMoveOutConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Move out {tenantName}?'**
  String tenancyMoveOutConfirmTitle(String tenantName);

  /// No description provided for @tenancyMoveOutConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'The tenancy is archived: the slot is freed and history is kept. Settle the deposit offline and note it here.'**
  String get tenancyMoveOutConfirmBody;

  /// No description provided for @tenancyApplyHeldFundsTitle.
  ///
  /// In en, this message translates to:
  /// **'Apply held funds ({amount}) to outstanding bills'**
  String tenancyApplyHeldFundsTitle(String amount);

  /// No description provided for @tenancyMoveOutNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get tenancyMoveOutNoteLabel;

  /// No description provided for @tenancyMoveOutNoteHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Deposit returned in cash'**
  String get tenancyMoveOutNoteHint;

  /// No description provided for @tenancyKeepAction.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get tenancyKeepAction;

  /// No description provided for @tenancyMovedOutSnack.
  ///
  /// In en, this message translates to:
  /// **'{tenantName} moved out'**
  String tenancyMovedOutSnack(String tenantName);

  /// No description provided for @tenancyMovedOutWithSettlementSnack.
  ///
  /// In en, this message translates to:
  /// **'{tenantName} moved out · {applied} applied to bills'**
  String tenancyMovedOutWithSettlementSnack(String tenantName, String applied);

  /// Appended to tenancyMovedOutWithSettlementSnack when a refund is owed
  ///
  /// In en, this message translates to:
  /// **', {refund} refund due'**
  String tenancyRefundDueSuffix(String refund);

  /// No description provided for @tenancyInvitedBadge.
  ///
  /// In en, this message translates to:
  /// **'Invited'**
  String get tenancyInvitedBadge;

  /// No description provided for @tenancyActiveBadge.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get tenancyActiveBadge;

  /// No description provided for @tenancyRentDueDay.
  ///
  /// In en, this message translates to:
  /// **'{rate} · due day {day}'**
  String tenancyRentDueDay(String rate, int day);

  /// No description provided for @tenancyCheckingOutstanding.
  ///
  /// In en, this message translates to:
  /// **'Checking outstanding bills…'**
  String get tenancyCheckingOutstanding;

  /// No description provided for @tenancyAppliedOldestFirst.
  ///
  /// In en, this message translates to:
  /// **'Applied to unpaid bills, oldest first.'**
  String get tenancyAppliedOldestFirst;

  /// No description provided for @tenancyOutstandingAmount.
  ///
  /// In en, this message translates to:
  /// **'Outstanding: {amount} — oldest bills are covered first; any remainder is refund due.'**
  String tenancyOutstandingAmount(String amount);

  /// No description provided for @tenancyNoOutstanding.
  ///
  /// In en, this message translates to:
  /// **'No outstanding bills — the full amount becomes refund due.'**
  String get tenancyNoOutstanding;

  /// No description provided for @tenancyDefaultTitle.
  ///
  /// In en, this message translates to:
  /// **'Tenant'**
  String get tenancyDefaultTitle;

  /// No description provided for @tenancyPaymentTermsSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment terms'**
  String get tenancyPaymentTermsSectionTitle;

  /// No description provided for @tenancyNotRegisteredHint.
  ///
  /// In en, this message translates to:
  /// **'The tenant has not registered an account yet. Address and ID can be added once they sign up.'**
  String get tenancyNotRegisteredHint;

  /// No description provided for @tenancyEmailNotRegistered.
  ///
  /// In en, this message translates to:
  /// **'Not registered yet'**
  String get tenancyEmailNotRegistered;

  /// No description provided for @tenancyPhoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get tenancyPhoneLabel;

  /// No description provided for @tenancyRentLabel.
  ///
  /// In en, this message translates to:
  /// **'Rent'**
  String get tenancyRentLabel;

  /// No description provided for @tenancyGracePeriodLabel.
  ///
  /// In en, this message translates to:
  /// **'Grace period'**
  String get tenancyGracePeriodLabel;

  /// No description provided for @tenancyGracePeriodNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get tenancyGracePeriodNone;

  /// No description provided for @tenancyDaysCount.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, one{1 day} other{{days} days}}'**
  String tenancyDaysCount(int days);

  /// No description provided for @tenancyPaymentMethodsLabel.
  ///
  /// In en, this message translates to:
  /// **'Payment methods'**
  String get tenancyPaymentMethodsLabel;

  /// No description provided for @tenancyLateRulesLabel.
  ///
  /// In en, this message translates to:
  /// **'Late payment rules'**
  String get tenancyLateRulesLabel;

  /// No description provided for @tenancyPermanentAddressLabel.
  ///
  /// In en, this message translates to:
  /// **'Permanent address'**
  String get tenancyPermanentAddressLabel;

  /// No description provided for @tenancyNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get tenancyNotSet;

  /// No description provided for @tenancyIdLabel.
  ///
  /// In en, this message translates to:
  /// **'ID'**
  String get tenancyIdLabel;

  /// No description provided for @tenancyFormEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit tenant'**
  String get tenancyFormEditTitle;

  /// No description provided for @tenancyFormAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add tenant'**
  String get tenancyFormAddTitle;

  /// No description provided for @tenancyNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Tenant name'**
  String get tenancyNameLabel;

  /// No description provided for @tenancyRentFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Monthly rent (₱)'**
  String get tenancyRentFieldLabel;

  /// No description provided for @tenancyAmountRequired.
  ///
  /// In en, this message translates to:
  /// **'Amount is required'**
  String get tenancyAmountRequired;

  /// No description provided for @tenancyDueDayLabel.
  ///
  /// In en, this message translates to:
  /// **'Rent due day'**
  String get tenancyDueDayLabel;

  /// No description provided for @tenancyDueDayHelper.
  ///
  /// In en, this message translates to:
  /// **'Day of the month (1–28)'**
  String get tenancyDueDayHelper;

  /// No description provided for @tenancyDueDayValidator.
  ///
  /// In en, this message translates to:
  /// **'Enter a day from 1 to 28'**
  String get tenancyDueDayValidator;

  /// No description provided for @tenancyMoveInDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Move-in date'**
  String get tenancyMoveInDateLabel;

  /// No description provided for @tenancyGracePeriodFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Grace period (days)'**
  String get tenancyGracePeriodFieldLabel;

  /// No description provided for @tenancyGracePeriodHelper.
  ///
  /// In en, this message translates to:
  /// **'Days after the due date before a bill counts as overdue'**
  String get tenancyGracePeriodHelper;

  /// No description provided for @tenancyGraceDaysValidator.
  ///
  /// In en, this message translates to:
  /// **'Enter a value from 0 to 30'**
  String get tenancyGraceDaysValidator;

  /// No description provided for @tenancyAcceptedMethodsLabel.
  ///
  /// In en, this message translates to:
  /// **'Accepted payment methods (optional)'**
  String get tenancyAcceptedMethodsLabel;

  /// No description provided for @tenancyAcceptedMethodsHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. GCash, cash'**
  String get tenancyAcceptedMethodsHint;

  /// No description provided for @tenancyAcceptedMethodsValidator.
  ///
  /// In en, this message translates to:
  /// **'Keep it under 300 characters'**
  String get tenancyAcceptedMethodsValidator;

  /// No description provided for @tenancyLateRulesFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Late payment rules (optional)'**
  String get tenancyLateRulesFieldLabel;

  /// No description provided for @tenancyLateRulesHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 5% penalty after 7 days overdue'**
  String get tenancyLateRulesHint;

  /// No description provided for @tenancyLateRulesValidator.
  ///
  /// In en, this message translates to:
  /// **'Keep it under 500 characters'**
  String get tenancyLateRulesValidator;

  /// No description provided for @tenancyDepositLabel.
  ///
  /// In en, this message translates to:
  /// **'Deposit held (₱, optional)'**
  String get tenancyDepositLabel;

  /// No description provided for @tenancyLeaveZeroHelper.
  ///
  /// In en, this message translates to:
  /// **'Leave 0 if none'**
  String get tenancyLeaveZeroHelper;

  /// No description provided for @tenancyAdvanceLabel.
  ///
  /// In en, this message translates to:
  /// **'Advance held (₱, optional)'**
  String get tenancyAdvanceLabel;

  /// No description provided for @tenancyInviteCodeNotice.
  ///
  /// In en, this message translates to:
  /// **'An invite code will be generated for the tenant to create their account.'**
  String get tenancyInviteCodeNotice;

  /// No description provided for @tenancyAddressIdTitle.
  ///
  /// In en, this message translates to:
  /// **'Address & ID'**
  String get tenancyAddressIdTitle;

  /// No description provided for @tenancyIdentityIntro.
  ///
  /// In en, this message translates to:
  /// **'These details are private — visible only to you. Use them for your own records (e.g. collected on paper at move-in).'**
  String get tenancyIdentityIntro;

  /// No description provided for @tenancyAddressHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 123 Mabini St, Quezon City'**
  String get tenancyAddressHint;

  /// No description provided for @tenancyIdTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'ID type'**
  String get tenancyIdTypeLabel;

  /// No description provided for @tenancyIdTypeHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Driver\'s License'**
  String get tenancyIdTypeHint;

  /// No description provided for @tenancyIdNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'ID number'**
  String get tenancyIdNumberLabel;

  /// No description provided for @tenancyIdNumberHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. N01-23-456789'**
  String get tenancyIdNumberHint;

  /// No description provided for @tenancyDetailsUpdatedSnack.
  ///
  /// In en, this message translates to:
  /// **'Tenant details updated'**
  String get tenancyDetailsUpdatedSnack;

  /// No description provided for @tenancyStatementSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Statement of account'**
  String get tenancyStatementSectionTitle;

  /// No description provided for @tenancyViewStatementTitle.
  ///
  /// In en, this message translates to:
  /// **'View statement'**
  String get tenancyViewStatementTitle;

  /// No description provided for @tenancyStatementSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A dated ledger of charges and payments, with PDF export.'**
  String get tenancyStatementSubtitle;

  /// No description provided for @tenancyStatementProTitle.
  ///
  /// In en, this message translates to:
  /// **'Statements are a Pro feature'**
  String get tenancyStatementProTitle;

  /// No description provided for @tenancyStatementProBody.
  ///
  /// In en, this message translates to:
  /// **'Upgrade to Pro to generate a Statement of Account for each tenant, with a printable PDF.'**
  String get tenancyStatementProBody;

  /// No description provided for @tenancyRequestUpgradeButton.
  ///
  /// In en, this message translates to:
  /// **'Request upgrade'**
  String get tenancyRequestUpgradeButton;

  /// No description provided for @guestSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Guests'**
  String get guestSectionTitle;

  /// No description provided for @guestNoneYet.
  ///
  /// In en, this message translates to:
  /// **'No guests added to this tenancy.'**
  String get guestNoneYet;

  /// No description provided for @guestRemoveConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String guestRemoveConfirmTitle(String name);

  /// No description provided for @guestRemoveConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'The guest is removed, the room slot is freed, and the recurring guest fee stops on the next bill.'**
  String get guestRemoveConfirmBody;

  /// No description provided for @guestRemovedSnack.
  ///
  /// In en, this message translates to:
  /// **'{name} removed'**
  String guestRemovedSnack(String name);

  /// No description provided for @guestFormEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit guest'**
  String get guestFormEditTitle;

  /// No description provided for @guestFormAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add guest'**
  String get guestFormAddTitle;

  /// No description provided for @guestNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Guest name'**
  String get guestNameLabel;

  /// No description provided for @guestFeeLabel.
  ///
  /// In en, this message translates to:
  /// **'Monthly fee (₱, optional)'**
  String get guestFeeLabel;

  /// No description provided for @guestFeeHelperEdit.
  ///
  /// In en, this message translates to:
  /// **'Updates the snapshotted fee for this guest.'**
  String get guestFeeHelperEdit;

  /// No description provided for @guestFeeHelperAdd.
  ///
  /// In en, this message translates to:
  /// **'Leave blank to use the room or house default.'**
  String get guestFeeHelperAdd;

  /// No description provided for @inviteNoActiveCode.
  ///
  /// In en, this message translates to:
  /// **'No active invite code'**
  String get inviteNoActiveCode;

  /// No description provided for @inviteCopyCodeTitle.
  ///
  /// In en, this message translates to:
  /// **'Copy invite code ({code})'**
  String inviteCopyCodeTitle(String code);

  /// No description provided for @inviteCodeCopied.
  ///
  /// In en, this message translates to:
  /// **'Invite code copied'**
  String get inviteCodeCopied;

  /// No description provided for @inviteGenerateNewTitle.
  ///
  /// In en, this message translates to:
  /// **'Generate new invite code'**
  String get inviteGenerateNewTitle;

  /// No description provided for @inviteCancelAction.
  ///
  /// In en, this message translates to:
  /// **'Cancel invitation'**
  String get inviteCancelAction;

  /// No description provided for @inviteCancelConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel invitation for {tenantName}?'**
  String inviteCancelConfirmTitle(String tenantName);

  /// No description provided for @inviteCancelConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'The invite code stops working and the slot is freed.'**
  String get inviteCancelConfirmBody;

  /// No description provided for @inviteCancelledSnack.
  ///
  /// In en, this message translates to:
  /// **'Invitation cancelled'**
  String get inviteCancelledSnack;

  /// No description provided for @inviteCodeForTitle.
  ///
  /// In en, this message translates to:
  /// **'Invite code for {tenantName}'**
  String inviteCodeForTitle(String tenantName);

  /// No description provided for @inviteShareText.
  ///
  /// In en, this message translates to:
  /// **'Share this code with the tenant. They use it once to create their account. Expires {date}.'**
  String inviteShareText(String date);

  /// No description provided for @inviteDoneAction.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get inviteDoneAction;

  /// No description provided for @inviteCopyCodeButton.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get inviteCopyCodeButton;

  /// No description provided for @transferRoomTitle.
  ///
  /// In en, this message translates to:
  /// **'Transfer room'**
  String get transferRoomTitle;

  /// No description provided for @transferRoomSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Move to another room; rent is prorated by the date'**
  String get transferRoomSubtitle;

  /// No description provided for @transferPickRoomError.
  ///
  /// In en, this message translates to:
  /// **'Pick the room to transfer into.'**
  String get transferPickRoomError;

  /// No description provided for @transferConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Transfer {tenantName}?'**
  String transferConfirmTitle(String tenantName);

  /// No description provided for @transferConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Moves {tenantName} from {fromRoom} to {toRoom} effective {date}.\n\nBilling: that month\'\'s unpaid rent bill is replaced by a prorated close-out for {fromRoom} and a prorated bill for {toRoom} at {rate}/month. Bills that already have accepted payments are never changed. Following months bill at the new rent.'**
  String transferConfirmBody(
    String tenantName,
    String fromRoom,
    String toRoom,
    String date,
    String rate,
  );

  /// No description provided for @transferAction.
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get transferAction;

  /// No description provided for @transferSuccessSnack.
  ///
  /// In en, this message translates to:
  /// **'{tenantName} transferred to {roomName}'**
  String transferSuccessSnack(String tenantName, String roomName);

  /// Appended to transferSuccessSnack when bills were issued
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{ · 1 bill issued} other{ · {count} bills issued}}'**
  String transferBillsIssuedSuffix(int count);

  /// No description provided for @transferCurrentlyInLabel.
  ///
  /// In en, this message translates to:
  /// **'{tenantName} · currently in {roomName} ({houseName}) at {rate}/month'**
  String transferCurrentlyInLabel(
    String tenantName,
    String roomName,
    String houseName,
    String rate,
  );

  /// No description provided for @transferRoomNameRate.
  ///
  /// In en, this message translates to:
  /// **'{name} · {rate}/month'**
  String transferRoomNameRate(String name, String rate);

  /// No description provided for @transferNewRoomLabel.
  ///
  /// In en, this message translates to:
  /// **'New room'**
  String get transferNewRoomLabel;

  /// No description provided for @transferCurrentRoomLabel.
  ///
  /// In en, this message translates to:
  /// **'Current room'**
  String get transferCurrentRoomLabel;

  /// No description provided for @transferRoomFullLabel.
  ///
  /// In en, this message translates to:
  /// **'Full ({occupied}/{capacity})'**
  String transferRoomFullLabel(int occupied, int capacity);

  /// No description provided for @transferEffectiveDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Effective date'**
  String get transferEffectiveDateLabel;

  /// No description provided for @transferNewRentLabel.
  ///
  /// In en, this message translates to:
  /// **'New monthly rent (₱)'**
  String get transferNewRentLabel;

  /// No description provided for @transferProratedNote.
  ///
  /// In en, this message translates to:
  /// **'The old room is billed up to the day before the transfer; the new room from the transfer date — both prorated by days of use.'**
  String get transferProratedNote;

  /// No description provided for @myRoomTitle.
  ///
  /// In en, this message translates to:
  /// **'My room'**
  String get myRoomTitle;

  /// No description provided for @myRoomEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No active room'**
  String get myRoomEmptyTitle;

  /// No description provided for @myRoomEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Your account is not linked to a room right now. Contact your boarding house owner.'**
  String get myRoomEmptyBody;

  /// No description provided for @myRoomTourWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to StayNa'**
  String get myRoomTourWelcomeTitle;

  /// No description provided for @myRoomTourWelcomeBody.
  ///
  /// In en, this message translates to:
  /// **'This is your room at a glance — rent, house, and when it\'s due.'**
  String get myRoomTourWelcomeBody;

  /// No description provided for @myRoomTourLeaseTitle.
  ///
  /// In en, this message translates to:
  /// **'Lease details'**
  String get myRoomTourLeaseTitle;

  /// No description provided for @myRoomTourLeaseBody.
  ///
  /// In en, this message translates to:
  /// **'Move-in date, deposit/advance held, and any payment terms your owner has set for you.'**
  String get myRoomTourLeaseBody;

  /// No description provided for @myRoomTourPoliciesTitle.
  ///
  /// In en, this message translates to:
  /// **'House rules & visitor passes'**
  String get myRoomTourPoliciesTitle;

  /// No description provided for @myRoomTourPoliciesBody.
  ///
  /// In en, this message translates to:
  /// **'Check the house rules and request permission for a visitor from here.'**
  String get myRoomTourPoliciesBody;

  /// No description provided for @myRoomItemsSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'What\'s in your room'**
  String get myRoomItemsSectionTitle;

  /// No description provided for @myRoomNoItems.
  ///
  /// In en, this message translates to:
  /// **'No items listed for this room.'**
  String get myRoomNoItems;

  /// No description provided for @myRoomHouseRulesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'What applies in your house'**
  String get myRoomHouseRulesSubtitle;

  /// No description provided for @myRoomVisitorPassesTitle.
  ///
  /// In en, this message translates to:
  /// **'Visitor passes'**
  String get myRoomVisitorPassesTitle;

  /// No description provided for @myRoomVisitorPassesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Request permission for a visitor'**
  String get myRoomVisitorPassesSubtitle;

  /// No description provided for @myRoomOrderTitle.
  ///
  /// In en, this message translates to:
  /// **'Order food & supplies'**
  String get myRoomOrderTitle;

  /// No description provided for @myRoomOrderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Browse available items'**
  String get myRoomOrderSubtitle;

  /// No description provided for @myRoomMyOrdersTitle.
  ///
  /// In en, this message translates to:
  /// **'My orders'**
  String get myRoomMyOrdersTitle;

  /// No description provided for @myRoomMyOrdersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Track your order history'**
  String get myRoomMyOrdersSubtitle;

  /// No description provided for @myRoomDueBadge.
  ///
  /// In en, this message translates to:
  /// **'Due {dueDay}'**
  String myRoomDueBadge(String dueDay);

  /// No description provided for @myRoomMonthlyRentLabel.
  ///
  /// In en, this message translates to:
  /// **'Monthly rent'**
  String get myRoomMonthlyRentLabel;

  /// No description provided for @myRoomRoomSharingLabel.
  ///
  /// In en, this message translates to:
  /// **'Room sharing'**
  String get myRoomRoomSharingLabel;

  /// No description provided for @myRoomSlotsOccupied.
  ///
  /// In en, this message translates to:
  /// **'{occupied} of {capacity} slots occupied'**
  String myRoomSlotsOccupied(int occupied, int capacity);

  /// No description provided for @myRoomDepositHeldLabel.
  ///
  /// In en, this message translates to:
  /// **'Deposit held'**
  String get myRoomDepositHeldLabel;

  /// No description provided for @myRoomAdvanceHeldLabel.
  ///
  /// In en, this message translates to:
  /// **'Advance held'**
  String get myRoomAdvanceHeldLabel;

  /// No description provided for @myRoomVacanciesSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Other rooms available'**
  String get myRoomVacanciesSectionTitle;

  /// No description provided for @myRoomRatePerMonthShort.
  ///
  /// In en, this message translates to:
  /// **'{rate}/mo'**
  String myRoomRatePerMonthShort(String rate);

  /// No description provided for @myRoomTransferInterestNote.
  ///
  /// In en, this message translates to:
  /// **'Interested in transferring? Talk to your owner.'**
  String get myRoomTransferInterestNote;

  /// AppBar title for the new-ticket screen; also reused as the tenant tickets list's new-ticket tooltip/action label
  ///
  /// In en, this message translates to:
  /// **'New ticket'**
  String get ticketsNewTicketTitle;

  /// Field label above the ticket category ChoiceChip row
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get ticketsCategoryLabel;

  /// No description provided for @ticketsCategoryMaintenance.
  ///
  /// In en, this message translates to:
  /// **'Maintenance'**
  String get ticketsCategoryMaintenance;

  /// No description provided for @ticketsCategoryNeighbor.
  ///
  /// In en, this message translates to:
  /// **'Neighbor / noise'**
  String get ticketsCategoryNeighbor;

  /// No description provided for @ticketsCategoryBilling.
  ///
  /// In en, this message translates to:
  /// **'Billing'**
  String get ticketsCategoryBilling;

  /// Ticket category option: anything not maintenance/neighbor/billing
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get ticketsCategoryOther;

  /// Ticket lifecycle status: not yet started
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get ticketsStatusOpen;

  /// Ticket lifecycle status: owner is working on it
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get ticketsStatusInProgress;

  /// Ticket lifecycle status: done
  ///
  /// In en, this message translates to:
  /// **'Resolved'**
  String get ticketsStatusResolved;

  /// Label for the ticket title text field
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get ticketsTitleFieldLabel;

  /// No description provided for @ticketsTitleFieldHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Leaking faucet in the bathroom'**
  String get ticketsTitleFieldHint;

  /// No description provided for @ticketsTitleRequired.
  ///
  /// In en, this message translates to:
  /// **'A title is required'**
  String get ticketsTitleRequired;

  /// No description provided for @ticketsDescriptionFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get ticketsDescriptionFieldLabel;

  /// No description provided for @ticketsDescriptionFieldHint.
  ///
  /// In en, this message translates to:
  /// **'What happened, since when, where exactly?'**
  String get ticketsDescriptionFieldHint;

  /// No description provided for @ticketsDescriptionRequired.
  ///
  /// In en, this message translates to:
  /// **'A description is required'**
  String get ticketsDescriptionRequired;

  /// Label above the ticket photo picker strip
  ///
  /// In en, this message translates to:
  /// **'Photos (optional, up to {max})'**
  String ticketsPhotosLabel(int max);

  /// No description provided for @ticketsFileButton.
  ///
  /// In en, this message translates to:
  /// **'File ticket'**
  String get ticketsFileButton;

  /// No description provided for @ticketsFiledSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Ticket filed — the owner was notified'**
  String get ticketsFiledSnackbar;

  /// Owner tickets screen: AppBar icon-button tooltip and onboarding tour heading that links to the visitor passes queue
  ///
  /// In en, this message translates to:
  /// **'Visitor passes'**
  String get ticketsVisitorPassesTooltip;

  /// No description provided for @ticketsTourSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Search the queue'**
  String get ticketsTourSearchTitle;

  /// No description provided for @ticketsTourSearchBody.
  ///
  /// In en, this message translates to:
  /// **'Find a ticket by its title or the tenant who filed it.'**
  String get ticketsTourSearchBody;

  /// No description provided for @ticketsTourFilterTitle.
  ///
  /// In en, this message translates to:
  /// **'Active vs. resolved'**
  String get ticketsTourFilterTitle;

  /// No description provided for @ticketsTourFilterBody.
  ///
  /// In en, this message translates to:
  /// **'Switch between tickets that still need attention and ones you\'ve closed out.'**
  String get ticketsTourFilterBody;

  /// No description provided for @ticketsTourVisitorBody.
  ///
  /// In en, this message translates to:
  /// **'Review visitor pass requests your tenants send in, right from here.'**
  String get ticketsTourVisitorBody;

  /// No description provided for @ticketsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search by title or tenant'**
  String get ticketsSearchHint;

  /// Section header / filter segment label for tickets not yet resolved
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get ticketsFilterActive;

  /// Owner tickets filter segment once the queue count is known, e.g. 'Active (3)'
  ///
  /// In en, this message translates to:
  /// **'Active ({count})'**
  String ticketsFilterActiveCount(int count);

  /// Section header / filter segment label for resolved tickets
  ///
  /// In en, this message translates to:
  /// **'Resolved'**
  String get ticketsFilterResolved;

  /// Owner tickets filter segment once the queue count is known, e.g. 'Resolved (5)'
  ///
  /// In en, this message translates to:
  /// **'Resolved ({count})'**
  String ticketsFilterResolvedCount(int count);

  /// No description provided for @ticketsEmptyActiveTitle.
  ///
  /// In en, this message translates to:
  /// **'No active tickets'**
  String get ticketsEmptyActiveTitle;

  /// No description provided for @ticketsEmptyActiveBody.
  ///
  /// In en, this message translates to:
  /// **'Issues your tenants report appear here.'**
  String get ticketsEmptyActiveBody;

  /// No description provided for @ticketsEmptyResolvedTitle.
  ///
  /// In en, this message translates to:
  /// **'No resolved tickets yet'**
  String get ticketsEmptyResolvedTitle;

  /// No description provided for @ticketsEmptyResolvedBody.
  ///
  /// In en, this message translates to:
  /// **'Tickets you resolve appear here.'**
  String get ticketsEmptyResolvedBody;

  /// No description provided for @ticketsNoMatchesBody.
  ///
  /// In en, this message translates to:
  /// **'No tickets match your search.'**
  String get ticketsNoMatchesBody;

  /// No description provided for @ticketsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No tickets yet'**
  String get ticketsEmptyTitle;

  /// No description provided for @ticketsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Report maintenance issues, noise complaints or billing questions here.'**
  String get ticketsEmptyBody;

  /// No description provided for @ticketsTourFileTitle.
  ///
  /// In en, this message translates to:
  /// **'File a ticket'**
  String get ticketsTourFileTitle;

  /// No description provided for @ticketsTourFileBody.
  ///
  /// In en, this message translates to:
  /// **'Report a maintenance issue, a noise complaint, or a billing question — your owner is notified right away.'**
  String get ticketsTourFileBody;

  /// No description provided for @ticketsTourTrackTitle.
  ///
  /// In en, this message translates to:
  /// **'Track its status'**
  String get ticketsTourTrackTitle;

  /// No description provided for @ticketsTourTrackBody.
  ///
  /// In en, this message translates to:
  /// **'Open tickets show up here and move from Open to In progress to Resolved — tap one to add photos or chat with your owner.'**
  String get ticketsTourTrackBody;

  /// AppBar title on the ticket detail/thread screen
  ///
  /// In en, this message translates to:
  /// **'Ticket'**
  String get ticketsDetailTitle;

  /// No description provided for @ticketsReopenedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Ticket reopened'**
  String get ticketsReopenedSnackbar;

  /// No description provided for @ticketsMarkedInProgressSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Marked in progress'**
  String get ticketsMarkedInProgressSnackbar;

  /// No description provided for @ticketsResolvedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Ticket resolved'**
  String get ticketsResolvedSnackbar;

  /// Ticket detail meta line, e.g. 'Maintenance · Filed Jul 12, 2026'; date is pre-formatted
  ///
  /// In en, this message translates to:
  /// **'Filed {date}'**
  String ticketsFiledOn(String date);

  /// No description provided for @ticketsCommentsHeader.
  ///
  /// In en, this message translates to:
  /// **'Comments'**
  String get ticketsCommentsHeader;

  /// No description provided for @ticketsNoCommentsOwner.
  ///
  /// In en, this message translates to:
  /// **'No comments yet — reply to keep the tenant posted.'**
  String get ticketsNoCommentsOwner;

  /// No description provided for @ticketsNoCommentsTenant.
  ///
  /// In en, this message translates to:
  /// **'No comments yet — the owner will reply here.'**
  String get ticketsNoCommentsTenant;

  /// Comment author label when the commenter is the owner, e.g. 'Juan Dela Cruz · Owner'
  ///
  /// In en, this message translates to:
  /// **'{name} · Owner'**
  String ticketsAuthorOwnerSuffix(String name);

  /// No description provided for @ticketsCommentHint.
  ///
  /// In en, this message translates to:
  /// **'Add a comment…'**
  String get ticketsCommentHint;

  /// Tooltip on the send-comment icon button
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get ticketsSendTooltip;

  /// No description provided for @ticketsStartProgressButton.
  ///
  /// In en, this message translates to:
  /// **'Start progress'**
  String get ticketsStartProgressButton;

  /// No description provided for @ticketsMarkResolvedButton.
  ///
  /// In en, this message translates to:
  /// **'Mark resolved'**
  String get ticketsMarkResolvedButton;

  /// No description provided for @ticketsReopenButton.
  ///
  /// In en, this message translates to:
  /// **'Reopen ticket'**
  String get ticketsReopenButton;

  /// No description provided for @houseRulesTitle.
  ///
  /// In en, this message translates to:
  /// **'House rules'**
  String get houseRulesTitle;

  /// Used as the FAB label, the add-rule bottom sheet heading, and the sheet's submit button when creating
  ///
  /// In en, this message translates to:
  /// **'Add rule'**
  String get houseRulesAddButton;

  /// No description provided for @houseRulesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No rules yet'**
  String get houseRulesEmptyTitle;

  /// No description provided for @houseRulesEmptyArchivedBody.
  ///
  /// In en, this message translates to:
  /// **'This house has no rules on record.'**
  String get houseRulesEmptyArchivedBody;

  /// No description provided for @houseRulesEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Write down your house rules — curfew, visitors, noise — so tenants know what applies.'**
  String get houseRulesEmptyBody;

  /// No description provided for @houseRulesDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete rule?'**
  String get houseRulesDeleteConfirmTitle;

  /// Confirm-delete dialog body; title is the rule's own title
  ///
  /// In en, this message translates to:
  /// **'\"{title}\" will be removed for all tenants of this house.'**
  String houseRulesDeleteConfirmBody(String title);

  /// No description provided for @houseRulesDeletedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Rule deleted'**
  String get houseRulesDeletedSnackbar;

  /// Bottom sheet heading when editing an existing rule
  ///
  /// In en, this message translates to:
  /// **'Edit rule'**
  String get houseRulesEditTitle;

  /// No description provided for @houseRulesTitleFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get houseRulesTitleFieldLabel;

  /// No description provided for @houseRulesTitleFieldHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Quiet hours'**
  String get houseRulesTitleFieldHint;

  /// Shared validator message for the rule title and rule body fields
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get houseRulesRequiredValidator;

  /// Shared max-length validator for the rule title (120) and rule body (2000) fields
  ///
  /// In en, this message translates to:
  /// **'Keep it under {max} characters'**
  String houseRulesMaxLengthError(int max);

  /// No description provided for @houseRulesBodyFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Rule'**
  String get houseRulesBodyFieldLabel;

  /// No description provided for @houseRulesBodyFieldHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. No loud music or noise from 10 PM to 6 AM.'**
  String get houseRulesBodyFieldHint;

  /// No description provided for @houseRulesAddedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Rule added'**
  String get houseRulesAddedSnackbar;

  /// No description provided for @houseRulesUpdatedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Rule updated'**
  String get houseRulesUpdatedSnackbar;

  /// No description provided for @houseRulesTenantEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No house rules'**
  String get houseRulesTenantEmptyTitle;

  /// No description provided for @houseRulesTenantEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Your boarding house has not published any rules yet.'**
  String get houseRulesTenantEmptyBody;

  /// No description provided for @houseRulesAcknowledgeConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Acknowledge house rules?'**
  String get houseRulesAcknowledgeConfirmTitle;

  /// No description provided for @houseRulesAcknowledgeConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'You confirm that you have read and understood the house rules above. Your owner will be notified.'**
  String get houseRulesAcknowledgeConfirmBody;

  /// Used as both the confirm-dialog action and the tenant screen's acknowledge button label
  ///
  /// In en, this message translates to:
  /// **'Acknowledge'**
  String get houseRulesAcknowledgeButton;

  /// No description provided for @houseRulesAcknowledgedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'House rules acknowledged'**
  String get houseRulesAcknowledgedSnackbar;

  /// Shown once the tenant has acknowledged the house rules; date is pre-formatted
  ///
  /// In en, this message translates to:
  /// **'Acknowledged on {date}'**
  String houseRulesAcknowledgedOn(String date);

  /// No description provided for @houseRulesAcknowledgeCaption.
  ///
  /// In en, this message translates to:
  /// **'Confirm that you have read and understood these rules.'**
  String get houseRulesAcknowledgeCaption;

  /// Used as the new-request screen's AppBar title, the tenant list's FAB label, and its empty-state action label
  ///
  /// In en, this message translates to:
  /// **'Request visitor pass'**
  String get visitorPassRequestTitle;

  /// No description provided for @visitorPassRequestedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Visitor pass requested — the owner was notified'**
  String get visitorPassRequestedSnackbar;

  /// No description provided for @visitorPassNameFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Visitor name'**
  String get visitorPassNameFieldLabel;

  /// No description provided for @visitorPassNameFieldHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Maria Santos'**
  String get visitorPassNameFieldHint;

  /// No description provided for @visitorPassNameRequired.
  ///
  /// In en, this message translates to:
  /// **'A visitor name is required'**
  String get visitorPassNameRequired;

  /// No description provided for @visitorPassDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Visit date'**
  String get visitorPassDateLabel;

  /// No description provided for @visitorPassDurationFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Duration (days)'**
  String get visitorPassDurationFieldLabel;

  /// Helper text under the duration field
  ///
  /// In en, this message translates to:
  /// **'Up to {max} days'**
  String visitorPassDurationHelper(int max);

  /// Validator error when the duration is out of range
  ///
  /// In en, this message translates to:
  /// **'Enter 1–{max} days'**
  String visitorPassDurationRangeError(int max);

  /// No description provided for @visitorPassNoteFieldLabel.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get visitorPassNoteFieldLabel;

  /// No description provided for @visitorPassNoteFieldHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. My cousin visiting for the fiesta'**
  String get visitorPassNoteFieldHint;

  /// No description provided for @visitorPassRequestButton.
  ///
  /// In en, this message translates to:
  /// **'Request pass'**
  String get visitorPassRequestButton;

  /// AppBar title shared by the tenant and owner visitor-pass list screens
  ///
  /// In en, this message translates to:
  /// **'Visitor passes'**
  String get visitorPassesTitle;

  /// No description provided for @visitorPassFilterPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get visitorPassFilterPending;

  /// Owner visitor-pass filter segment once the queue count is known
  ///
  /// In en, this message translates to:
  /// **'Pending ({count})'**
  String visitorPassFilterPendingCount(int count);

  /// No description provided for @visitorPassFilterDecided.
  ///
  /// In en, this message translates to:
  /// **'Decided'**
  String get visitorPassFilterDecided;

  /// Owner visitor-pass filter segment once the queue count is known
  ///
  /// In en, this message translates to:
  /// **'Decided ({count})'**
  String visitorPassFilterDecidedCount(int count);

  /// No description provided for @visitorPassEmptyPendingTitle.
  ///
  /// In en, this message translates to:
  /// **'No pending visitor passes'**
  String get visitorPassEmptyPendingTitle;

  /// No description provided for @visitorPassEmptyPendingBody.
  ///
  /// In en, this message translates to:
  /// **'Visitor passes your tenants request appear here for your review.'**
  String get visitorPassEmptyPendingBody;

  /// No description provided for @visitorPassEmptyDecidedTitle.
  ///
  /// In en, this message translates to:
  /// **'No decided visitor passes yet'**
  String get visitorPassEmptyDecidedTitle;

  /// No description provided for @visitorPassEmptyDecidedBody.
  ///
  /// In en, this message translates to:
  /// **'Approved, denied and cancelled passes appear here.'**
  String get visitorPassEmptyDecidedBody;

  /// Plural noun passed into the shared load-more-footer widget (see commonNoMore/commonLoadMoreFailed)
  ///
  /// In en, this message translates to:
  /// **'visitor passes'**
  String get visitorPassNounPlural;

  /// No description provided for @visitorPassApproveConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Approve visitor pass?'**
  String get visitorPassApproveConfirmTitle;

  /// Fallback used in the approve-confirm dialog when the tenant's name isn't available
  ///
  /// In en, this message translates to:
  /// **'your tenant'**
  String get visitorPassDefaultTenantLabel;

  /// Approve-confirm dialog body; duration is a pre-formatted '1 day'/'N days' string
  ///
  /// In en, this message translates to:
  /// **'Allow {visitor} to visit {tenant} on {date} for {duration}. The tenant is notified.'**
  String visitorPassApproveConfirmBody(
    String visitor,
    String tenant,
    String date,
    String duration,
  );

  /// Used as both the approve-confirm dialog action and the pending row's approve button
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get visitorPassApproveButton;

  /// No description provided for @visitorPassApprovedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Visitor pass approved'**
  String get visitorPassApprovedSnackbar;

  /// No description provided for @visitorPassDenyNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'Why is this pass denied? (optional)'**
  String get visitorPassDenyNoteLabel;

  /// No description provided for @visitorPassDenyNoteHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. House is full that weekend'**
  String get visitorPassDenyNoteHint;

  /// Deny bottom-sheet submit button
  ///
  /// In en, this message translates to:
  /// **'Deny pass'**
  String get visitorPassDenyButton;

  /// Pending row's outlined button that opens the deny bottom sheet
  ///
  /// In en, this message translates to:
  /// **'Deny…'**
  String get visitorPassDenyEllipsisButton;

  /// No description provided for @visitorPassDeniedSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Visitor pass denied'**
  String get visitorPassDeniedSnackbar;

  /// Pass card subtitle; duration is a pre-formatted '1 day'/'N days' string
  ///
  /// In en, this message translates to:
  /// **'Visit {date} · {duration}'**
  String visitorPassVisitSummary(String date, String duration);

  /// Owner pass card: who requested it
  ///
  /// In en, this message translates to:
  /// **'Requested by {tenant}'**
  String visitorPassRequestedBy(String tenant);

  /// Shows the owner's decision note on a denied pass card
  ///
  /// In en, this message translates to:
  /// **'Denied: {note}'**
  String visitorPassDeniedNotePrefix(String note);

  /// Visit duration, e.g. '1 day' / '3 days'
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{1 day} other{{days} days}}'**
  String visitorPassDurationDays(int days);

  /// Cancel-pass dialog's dismiss action (keep the pass request)
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get visitorPassKeepButton;

  /// No description provided for @visitorPassCancelConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel visitor pass?'**
  String get visitorPassCancelConfirmTitle;

  /// No description provided for @visitorPassCancelConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This request will be withdrawn.'**
  String get visitorPassCancelConfirmBody;

  /// Cancel-pass dialog's destructive confirm action
  ///
  /// In en, this message translates to:
  /// **'Cancel pass'**
  String get visitorPassCancelButton;

  /// No description provided for @visitorPassCancelledSnackbar.
  ///
  /// In en, this message translates to:
  /// **'Visitor pass cancelled'**
  String get visitorPassCancelledSnackbar;

  /// No description provided for @visitorPassEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No visitor passes yet'**
  String get visitorPassEmptyTitle;

  /// No description provided for @visitorPassEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Request permission for a short-stay visitor — the owner approves or denies it.'**
  String get visitorPassEmptyBody;

  /// Visitor pass lifecycle status badge
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get visitorPassStatusPending;

  /// No description provided for @visitorPassStatusApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get visitorPassStatusApproved;

  /// No description provided for @visitorPassStatusDenied.
  ///
  /// In en, this message translates to:
  /// **'Denied'**
  String get visitorPassStatusDenied;

  /// No description provided for @visitorPassStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get visitorPassStatusCancelled;

  /// No description provided for @dashboardSectionYourPlan.
  ///
  /// In en, this message translates to:
  /// **'Your plan'**
  String get dashboardSectionYourPlan;

  /// No description provided for @dashboardSectionUsage.
  ///
  /// In en, this message translates to:
  /// **'Usage'**
  String get dashboardSectionUsage;

  /// No description provided for @dashboardAddFirstHouseHint.
  ///
  /// In en, this message translates to:
  /// **'Add your first boarding house from the Rooms tab to get started.'**
  String get dashboardAddFirstHouseHint;

  /// No description provided for @dashboardActiveHousesLabel.
  ///
  /// In en, this message translates to:
  /// **'Active houses'**
  String get dashboardActiveHousesLabel;

  /// No description provided for @dashboardLockedBadge.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get dashboardLockedBadge;

  /// No description provided for @dashboardRoomsLabel.
  ///
  /// In en, this message translates to:
  /// **'Rooms'**
  String get dashboardRoomsLabel;

  /// Room row label in the usage list under a house
  ///
  /// In en, this message translates to:
  /// **'Room {name}'**
  String dashboardRoomName(String name);

  /// No description provided for @dashboardOccupiedLabel.
  ///
  /// In en, this message translates to:
  /// **'Occupied'**
  String get dashboardOccupiedLabel;

  /// No description provided for @dashboardLockTooltip.
  ///
  /// In en, this message translates to:
  /// **'Lock'**
  String get dashboardLockTooltip;

  /// No description provided for @dashboardUnlockTooltip.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get dashboardUnlockTooltip;

  /// Usage meter value when the cap is unlimited
  ///
  /// In en, this message translates to:
  /// **'{used} · Unlimited'**
  String dashboardUsedUnlimited(int used);

  /// Usage meter value, e.g. '3 / 5'
  ///
  /// In en, this message translates to:
  /// **'{used} / {cap}'**
  String dashboardUsedOfCap(int used, int cap);

  /// No description provided for @dashboardSectionThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get dashboardSectionThisMonth;

  /// No description provided for @dashboardCollectedLabel.
  ///
  /// In en, this message translates to:
  /// **'Collected'**
  String get dashboardCollectedLabel;

  /// No description provided for @dashboardOutstandingLabel.
  ///
  /// In en, this message translates to:
  /// **'Outstanding'**
  String get dashboardOutstandingLabel;

  /// No description provided for @dashboardActiveTenantsLabel.
  ///
  /// In en, this message translates to:
  /// **'Active tenants'**
  String get dashboardActiveTenantsLabel;

  /// No description provided for @dashboardSectionReports.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get dashboardSectionReports;

  /// No description provided for @dashboardSectionNeedsAttention.
  ///
  /// In en, this message translates to:
  /// **'Needs attention'**
  String get dashboardSectionNeedsAttention;

  /// No description provided for @dashboardOccupancyLabel.
  ///
  /// In en, this message translates to:
  /// **'Occupancy'**
  String get dashboardOccupancyLabel;

  /// No description provided for @dashboardRevenueChartTitle.
  ///
  /// In en, this message translates to:
  /// **'Revenue · last 6 months'**
  String get dashboardRevenueChartTitle;

  /// No description provided for @dashboardPaymentsToReviewLabel.
  ///
  /// In en, this message translates to:
  /// **'Payments to review'**
  String get dashboardPaymentsToReviewLabel;

  /// No description provided for @dashboardOverdueBillsLabel.
  ///
  /// In en, this message translates to:
  /// **'Overdue bills'**
  String get dashboardOverdueBillsLabel;

  /// No description provided for @dashboardOpenTicketsLabel.
  ///
  /// In en, this message translates to:
  /// **'Open tickets'**
  String get dashboardOpenTicketsLabel;

  /// No description provided for @dashboardAllCaughtUpMessage.
  ///
  /// In en, this message translates to:
  /// **'All caught up — nothing needs your attention.'**
  String get dashboardAllCaughtUpMessage;

  /// Attention-list row detail: item count and peso total, e.g. '3 · ₱4,500'
  ///
  /// In en, this message translates to:
  /// **'{count} · {amount}'**
  String dashboardAttentionCountAndAmount(int count, String amount);

  /// No description provided for @subscriptionTierFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get subscriptionTierFree;

  /// No description provided for @subscriptionTierStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get subscriptionTierStandard;

  /// No description provided for @subscriptionTierPro.
  ///
  /// In en, this message translates to:
  /// **'Pro'**
  String get subscriptionTierPro;

  /// No description provided for @subscriptionPriceFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get subscriptionPriceFree;

  /// No description provided for @subscriptionPriceStandard.
  ///
  /// In en, this message translates to:
  /// **'₱99 / month'**
  String get subscriptionPriceStandard;

  /// No description provided for @subscriptionPricePro.
  ///
  /// In en, this message translates to:
  /// **'₱299 / month'**
  String get subscriptionPricePro;

  /// No description provided for @subscriptionAllowanceFree.
  ///
  /// In en, this message translates to:
  /// **'Up to 1 house, 5 rooms per house'**
  String get subscriptionAllowanceFree;

  /// No description provided for @subscriptionAllowanceStandard.
  ///
  /// In en, this message translates to:
  /// **'Up to 5 houses, unlimited rooms'**
  String get subscriptionAllowanceStandard;

  /// No description provided for @subscriptionAllowancePro.
  ///
  /// In en, this message translates to:
  /// **'Unlimited houses and rooms'**
  String get subscriptionAllowancePro;

  /// No description provided for @subscriptionCurrentPlanLabel.
  ///
  /// In en, this message translates to:
  /// **'Current plan'**
  String get subscriptionCurrentPlanLabel;

  /// No description provided for @subscriptionTopTierBadge.
  ///
  /// In en, this message translates to:
  /// **'Top tier'**
  String get subscriptionTopTierBadge;

  /// Shown on the plan card when a cancellation is scheduled
  ///
  /// In en, this message translates to:
  /// **'Cancels on {date} — drops to Free'**
  String subscriptionCancelsOnDate(String date);

  /// No description provided for @subscriptionCancelsAtNextBilling.
  ///
  /// In en, this message translates to:
  /// **'Cancels at your next billing check — drops to Free'**
  String get subscriptionCancelsAtNextBilling;

  /// No description provided for @subscriptionPaidThrough.
  ///
  /// In en, this message translates to:
  /// **'Paid through {date}'**
  String subscriptionPaidThrough(String date);

  /// No description provided for @subscriptionManagePlanButton.
  ///
  /// In en, this message translates to:
  /// **'Manage plan'**
  String get subscriptionManagePlanButton;

  /// No description provided for @subscriptionRequestUpgradeAction.
  ///
  /// In en, this message translates to:
  /// **'Request upgrade'**
  String get subscriptionRequestUpgradeAction;

  /// No description provided for @subscriptionDowngradePlanAction.
  ///
  /// In en, this message translates to:
  /// **'Downgrade plan'**
  String get subscriptionDowngradePlanAction;

  /// No description provided for @subscriptionResumeAction.
  ///
  /// In en, this message translates to:
  /// **'Resume subscription'**
  String get subscriptionResumeAction;

  /// No description provided for @subscriptionCancelAction.
  ///
  /// In en, this message translates to:
  /// **'Cancel subscription'**
  String get subscriptionCancelAction;

  /// No description provided for @subscriptionCancelConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel subscription?'**
  String get subscriptionCancelConfirmTitle;

  /// No description provided for @subscriptionKeepAction.
  ///
  /// In en, this message translates to:
  /// **'Keep subscription'**
  String get subscriptionKeepAction;

  /// No description provided for @subscriptionNextBillingCheck.
  ///
  /// In en, this message translates to:
  /// **'your next billing check'**
  String get subscriptionNextBillingCheck;

  /// Cancel-subscription confirmation dialog body; when is either a formatted date or the 'your next billing check' phrase
  ///
  /// In en, this message translates to:
  /// **'You\'ll drop to the Free plan on {when}. Free allows up to 1 house and 5 rooms — vacant houses/rooms over that limit will be locked automatically. Occupied ones stay, but you won\'t be able to add more until you upgrade again.'**
  String subscriptionCancelDialogBody(String when);

  /// No description provided for @subscriptionResumedSnack.
  ///
  /// In en, this message translates to:
  /// **'Subscription resumed'**
  String get subscriptionResumedSnack;

  /// No description provided for @subscriptionSetToCancelOn.
  ///
  /// In en, this message translates to:
  /// **'Subscription set to cancel on {when}'**
  String subscriptionSetToCancelOn(String when);

  /// No description provided for @subscriptionOverPlanLimitTitle.
  ///
  /// In en, this message translates to:
  /// **'You\'re over your plan limit'**
  String get subscriptionOverPlanLimitTitle;

  /// No description provided for @subscriptionNeedMoreRoomTitle.
  ///
  /// In en, this message translates to:
  /// **'Need more room?'**
  String get subscriptionNeedMoreRoomTitle;

  /// No description provided for @subscriptionOverLimitBody.
  ///
  /// In en, this message translates to:
  /// **'You\'re over your {tier} limit. Lock unused houses or rooms below to fit your plan, or upgrade for more.'**
  String subscriptionOverLimitBody(String tier);

  /// No description provided for @subscriptionUpgradeUpsellBody.
  ///
  /// In en, this message translates to:
  /// **'Upgrade for more boarding houses and rooms as you grow.'**
  String get subscriptionUpgradeUpsellBody;

  /// No description provided for @subscriptionSeePlansPricing.
  ///
  /// In en, this message translates to:
  /// **'See plans & pricing'**
  String get subscriptionSeePlansPricing;

  /// No description provided for @subscriptionRequestDowngradeTitle.
  ///
  /// In en, this message translates to:
  /// **'Request downgrade'**
  String get subscriptionRequestDowngradeTitle;

  /// No description provided for @subscriptionAlreadyLowestBody.
  ///
  /// In en, this message translates to:
  /// **'You\'re already on the {tier} plan — the lowest tier, so there\'s nothing to downgrade to.'**
  String subscriptionAlreadyLowestBody(String tier);

  /// No description provided for @subscriptionAlreadyHighestBody.
  ///
  /// In en, this message translates to:
  /// **'You\'re already on the {tier} plan — the highest tier, so there\'s nothing to upgrade to.'**
  String subscriptionAlreadyHighestBody(String tier);

  /// No description provided for @subscriptionPickLowerTierBody.
  ///
  /// In en, this message translates to:
  /// **'You\'re currently on the {tier} plan. Pick a lower tier — an admin will confirm and handle the change with you.'**
  String subscriptionPickLowerTierBody(String tier);

  /// No description provided for @subscriptionPickHigherTierBody.
  ///
  /// In en, this message translates to:
  /// **'You\'re currently on the {tier} plan. Pick a higher tier — an admin will confirm and arrange payment with you.'**
  String subscriptionPickHigherTierBody(String tier);

  /// No description provided for @subscriptionNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get subscriptionNoteLabel;

  /// No description provided for @subscriptionDowngradeNoteHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Scaling back to one house.'**
  String get subscriptionDowngradeNoteHint;

  /// No description provided for @subscriptionUpgradeNoteHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Expanding to a second house next month.'**
  String get subscriptionUpgradeNoteHint;

  /// No description provided for @subscriptionRequestTierButton.
  ///
  /// In en, this message translates to:
  /// **'Request {tier}'**
  String subscriptionRequestTierButton(String tier);

  /// No description provided for @subscriptionDowngradeRequestSentSnack.
  ///
  /// In en, this message translates to:
  /// **'Downgrade request sent. We\'ll be in touch to arrange it.'**
  String get subscriptionDowngradeRequestSentSnack;

  /// No description provided for @subscriptionUpgradeRequestSentSnack.
  ///
  /// In en, this message translates to:
  /// **'Upgrade request sent. We\'ll be in touch to arrange payment.'**
  String get subscriptionUpgradeRequestSentSnack;

  /// No description provided for @reportsArrearsAgingTitle.
  ///
  /// In en, this message translates to:
  /// **'Arrears aging'**
  String get reportsArrearsAgingTitle;

  /// No description provided for @reportsRevenueReportTitle.
  ///
  /// In en, this message translates to:
  /// **'Revenue report'**
  String get reportsRevenueReportTitle;

  /// No description provided for @reportsPnlTitle.
  ///
  /// In en, this message translates to:
  /// **'Profit & loss'**
  String get reportsPnlTitle;

  /// No description provided for @reportsExportTooltip.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get reportsExportTooltip;

  /// No description provided for @reportsExportAsPdf.
  ///
  /// In en, this message translates to:
  /// **'Export as PDF'**
  String get reportsExportAsPdf;

  /// No description provided for @reportsExportAsCsv.
  ///
  /// In en, this message translates to:
  /// **'Export as CSV'**
  String get reportsExportAsCsv;

  /// No description provided for @reportsExportAsXlsx.
  ///
  /// In en, this message translates to:
  /// **'Export as XLSX'**
  String get reportsExportAsXlsx;

  /// No description provided for @reportsPreparingExport.
  ///
  /// In en, this message translates to:
  /// **'Preparing export…'**
  String get reportsPreparingExport;

  /// No description provided for @reportsSectionMonthlyBreakdown.
  ///
  /// In en, this message translates to:
  /// **'Monthly breakdown'**
  String get reportsSectionMonthlyBreakdown;

  /// No description provided for @reportsSectionByHouse.
  ///
  /// In en, this message translates to:
  /// **'By house'**
  String get reportsSectionByHouse;

  /// No description provided for @reportsPreset3Months.
  ///
  /// In en, this message translates to:
  /// **'3 months'**
  String get reportsPreset3Months;

  /// No description provided for @reportsPreset6Months.
  ///
  /// In en, this message translates to:
  /// **'6 months'**
  String get reportsPreset6Months;

  /// No description provided for @reportsPreset12Months.
  ///
  /// In en, this message translates to:
  /// **'12 months'**
  String get reportsPreset12Months;

  /// No description provided for @reportsPresetCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get reportsPresetCustom;

  /// No description provided for @reportsHouseFilterLabel.
  ///
  /// In en, this message translates to:
  /// **'House'**
  String get reportsHouseFilterLabel;

  /// No description provided for @reportsAllHousesOption.
  ///
  /// In en, this message translates to:
  /// **'All houses'**
  String get reportsAllHousesOption;

  /// No description provided for @reportsMonthJan.
  ///
  /// In en, this message translates to:
  /// **'Jan'**
  String get reportsMonthJan;

  /// No description provided for @reportsMonthFeb.
  ///
  /// In en, this message translates to:
  /// **'Feb'**
  String get reportsMonthFeb;

  /// No description provided for @reportsMonthMar.
  ///
  /// In en, this message translates to:
  /// **'Mar'**
  String get reportsMonthMar;

  /// No description provided for @reportsMonthApr.
  ///
  /// In en, this message translates to:
  /// **'Apr'**
  String get reportsMonthApr;

  /// No description provided for @reportsMonthMay.
  ///
  /// In en, this message translates to:
  /// **'May'**
  String get reportsMonthMay;

  /// No description provided for @reportsMonthJun.
  ///
  /// In en, this message translates to:
  /// **'Jun'**
  String get reportsMonthJun;

  /// No description provided for @reportsMonthJul.
  ///
  /// In en, this message translates to:
  /// **'Jul'**
  String get reportsMonthJul;

  /// No description provided for @reportsMonthAug.
  ///
  /// In en, this message translates to:
  /// **'Aug'**
  String get reportsMonthAug;

  /// No description provided for @reportsMonthSep.
  ///
  /// In en, this message translates to:
  /// **'Sep'**
  String get reportsMonthSep;

  /// No description provided for @reportsMonthOct.
  ///
  /// In en, this message translates to:
  /// **'Oct'**
  String get reportsMonthOct;

  /// No description provided for @reportsMonthNov.
  ///
  /// In en, this message translates to:
  /// **'Nov'**
  String get reportsMonthNov;

  /// No description provided for @reportsMonthDec.
  ///
  /// In en, this message translates to:
  /// **'Dec'**
  String get reportsMonthDec;

  /// No description provided for @arrearsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No arrears'**
  String get arrearsEmptyTitle;

  /// No description provided for @arrearsEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Everyone\'s paid up — no overdue balances.'**
  String get arrearsEmptyMessage;

  /// No description provided for @arrearsTotalOverdue.
  ///
  /// In en, this message translates to:
  /// **'Total overdue {amount}'**
  String arrearsTotalOverdue(String amount);

  /// No description provided for @arrearsBucket0to30.
  ///
  /// In en, this message translates to:
  /// **'0–30'**
  String get arrearsBucket0to30;

  /// No description provided for @arrearsBucket31to60.
  ///
  /// In en, this message translates to:
  /// **'31–60'**
  String get arrearsBucket31to60;

  /// No description provided for @arrearsBucket61to90.
  ///
  /// In en, this message translates to:
  /// **'61–90'**
  String get arrearsBucket61to90;

  /// No description provided for @arrearsBucket90plus.
  ///
  /// In en, this message translates to:
  /// **'90+'**
  String get arrearsBucket90plus;

  /// No description provided for @arrearsHouseOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue {amount}'**
  String arrearsHouseOverdue(String amount);

  /// No description provided for @arrearsUnclaimedTenancy.
  ///
  /// In en, this message translates to:
  /// **'Unclaimed tenancy'**
  String get arrearsUnclaimedTenancy;

  /// No description provided for @arrearsMovedOutBadge.
  ///
  /// In en, this message translates to:
  /// **'Moved out'**
  String get arrearsMovedOutBadge;

  /// No description provided for @arrearsOwesAmount.
  ///
  /// In en, this message translates to:
  /// **'Owes {amount}'**
  String arrearsOwesAmount(String amount);

  /// Bill row title; type is the server-provided bill type label
  ///
  /// In en, this message translates to:
  /// **'{type} · due {date}'**
  String arrearsBillDue(String type, String date);

  /// Appended after commonly-reused daysOverdue text when the bill is in the 90+ bucket
  ///
  /// In en, this message translates to:
  /// **' · 90+'**
  String get arrearsBucket90Suffix;

  /// No description provided for @pnlEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No activity yet'**
  String get pnlEmptyTitle;

  /// No description provided for @pnlEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Revenue and expenses in this range will show up here.'**
  String get pnlEmptyMessage;

  /// No description provided for @pnlKpiRevenue.
  ///
  /// In en, this message translates to:
  /// **'Revenue'**
  String get pnlKpiRevenue;

  /// No description provided for @pnlKpiExpenses.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get pnlKpiExpenses;

  /// No description provided for @pnlKpiNet.
  ///
  /// In en, this message translates to:
  /// **'Net'**
  String get pnlKpiNet;

  /// No description provided for @pnlMonthRevenueExpenses.
  ///
  /// In en, this message translates to:
  /// **'Revenue {revenue} · Expenses {expenses}'**
  String pnlMonthRevenueExpenses(String revenue, String expenses);

  /// No description provided for @pnlHouseNet.
  ///
  /// In en, this message translates to:
  /// **'Net {amount}'**
  String pnlHouseNet(String amount);

  /// No description provided for @revenueEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No revenue yet'**
  String get revenueEmptyTitle;

  /// No description provided for @revenueEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Accepted payments in this range will show up here.'**
  String get revenueEmptyMessage;

  /// No description provided for @revenueKpiTotalRevenue.
  ///
  /// In en, this message translates to:
  /// **'Total revenue'**
  String get revenueKpiTotalRevenue;

  /// No description provided for @revenueKpiAvgOccupancy.
  ///
  /// In en, this message translates to:
  /// **'Avg occupancy'**
  String get revenueKpiAvgOccupancy;

  /// No description provided for @revenueEmailMonthlyToggleTitle.
  ///
  /// In en, this message translates to:
  /// **'Email me monthly reports'**
  String get revenueEmailMonthlyToggleTitle;

  /// No description provided for @revenueEmailMonthlyToggleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Revenue + arrears spreadsheets on the 1st of each month'**
  String get revenueEmailMonthlyToggleSubtitle;

  /// No description provided for @revenueOccupiedPercent.
  ///
  /// In en, this message translates to:
  /// **'{percent}% occupied'**
  String revenueOccupiedPercent(int percent);

  /// No description provided for @revenueHouseTotal.
  ///
  /// In en, this message translates to:
  /// **'Total {amount}'**
  String revenueHouseTotal(String amount);

  /// No description provided for @expensesEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit expense'**
  String get expensesEditTitle;

  /// No description provided for @expensesNewTitle.
  ///
  /// In en, this message translates to:
  /// **'New expense'**
  String get expensesNewTitle;

  /// No description provided for @expensesAmountLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount (₱)'**
  String get expensesAmountLabel;

  /// No description provided for @expensesAmountInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid amount'**
  String get expensesAmountInvalid;

  /// No description provided for @expensesCategoryLabel.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get expensesCategoryLabel;

  /// No description provided for @expensesCategoryRepairs.
  ///
  /// In en, this message translates to:
  /// **'Repairs'**
  String get expensesCategoryRepairs;

  /// No description provided for @expensesCategoryUtilities.
  ///
  /// In en, this message translates to:
  /// **'Utilities'**
  String get expensesCategoryUtilities;

  /// No description provided for @expensesCategorySupplies.
  ///
  /// In en, this message translates to:
  /// **'Supplies'**
  String get expensesCategorySupplies;

  /// No description provided for @expensesCategoryTaxes.
  ///
  /// In en, this message translates to:
  /// **'Taxes'**
  String get expensesCategoryTaxes;

  /// No description provided for @expensesCategoryOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get expensesCategoryOther;

  /// No description provided for @expensesDateIncurredLabel.
  ///
  /// In en, this message translates to:
  /// **'Date incurred'**
  String get expensesDateIncurredLabel;

  /// No description provided for @expensesNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get expensesNoteLabel;

  /// No description provided for @expensesNoteHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Plumber — bathroom leak'**
  String get expensesNoteHint;

  /// No description provided for @expensesNoteTooLong.
  ///
  /// In en, this message translates to:
  /// **'Keep it under 500 characters'**
  String get expensesNoteTooLong;

  /// No description provided for @expensesUpdatedSnack.
  ///
  /// In en, this message translates to:
  /// **'Expense updated'**
  String get expensesUpdatedSnack;

  /// No description provided for @expensesAddedSnack.
  ///
  /// In en, this message translates to:
  /// **'Expense added'**
  String get expensesAddedSnack;

  /// No description provided for @expensesAddButton.
  ///
  /// In en, this message translates to:
  /// **'Add expense'**
  String get expensesAddButton;

  /// No description provided for @expensesTitle.
  ///
  /// In en, this message translates to:
  /// **'Expenses'**
  String get expensesTitle;

  /// No description provided for @expensesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No expenses yet'**
  String get expensesEmptyTitle;

  /// No description provided for @expensesEmptyArchivedMessage.
  ///
  /// In en, this message translates to:
  /// **'This house has no expenses on record.'**
  String get expensesEmptyArchivedMessage;

  /// No description provided for @expensesEmptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Log repairs, utilities, supplies and other house costs here to track them against revenue.'**
  String get expensesEmptyMessage;

  /// No description provided for @expensesAllFilterChip.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get expensesAllFilterChip;

  /// No description provided for @expensesDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete expense?'**
  String get expensesDeleteTitle;

  /// No description provided for @expensesDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'This will permanently remove this {category} expense of {amount}.'**
  String expensesDeleteBody(String category, String amount);

  /// No description provided for @expensesDeletedSnack.
  ///
  /// In en, this message translates to:
  /// **'Expense deleted'**
  String get expensesDeletedSnack;

  /// No description provided for @expensesNounPlural.
  ///
  /// In en, this message translates to:
  /// **'expenses'**
  String get expensesNounPlural;

  /// No description provided for @catalogTitle.
  ///
  /// In en, this message translates to:
  /// **'Catalog'**
  String get catalogTitle;

  /// Tenant catalog screen app-bar title and cold-deep-link placeholder title
  ///
  /// In en, this message translates to:
  /// **'Order'**
  String get catalogOrderTitle;

  /// No description provided for @catalogAddItem.
  ///
  /// In en, this message translates to:
  /// **'Add item'**
  String get catalogAddItem;

  /// No description provided for @catalogOwnerEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No items yet'**
  String get catalogOwnerEmptyTitle;

  /// No description provided for @catalogOwnerEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Add water, food, or load that tenants can order.'**
  String get catalogOwnerEmptyBody;

  /// No description provided for @catalogArchiveConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Archive item?'**
  String get catalogArchiveConfirmTitle;

  /// Confirmation dialog body when archiving a catalog item
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" will be hidden from tenants. Existing orders keep their record.'**
  String catalogArchiveConfirmBody(String name);

  /// No description provided for @catalogArchiveAction.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get catalogArchiveAction;

  /// No description provided for @catalogPromoBadge.
  ///
  /// In en, this message translates to:
  /// **'Promo'**
  String get catalogPromoBadge;

  /// No description provided for @catalogPromoScheduledBadge.
  ///
  /// In en, this message translates to:
  /// **'Promo scheduled'**
  String get catalogPromoScheduledBadge;

  /// Catalog item price when a promo is active; both values are pre-formatted peso strings
  ///
  /// In en, this message translates to:
  /// **'{effectivePrice} (was {price})'**
  String catalogPriceWasPrice(String effectivePrice, String price);

  /// No description provided for @catalogOutOfStock.
  ///
  /// In en, this message translates to:
  /// **'Out of stock'**
  String get catalogOutOfStock;

  /// Owner catalog tile stock remaining indicator
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 in stock} other{{count} in stock}}'**
  String catalogStockCount(int count);

  /// Tenant catalog row stock remaining indicator
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 left} other{{count} left}}'**
  String catalogStockLeft(int count);

  /// No description provided for @catalogTenantEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing available'**
  String get catalogTenantEmptyTitle;

  /// No description provided for @catalogTenantEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Your landlord hasn\'t listed any items yet.'**
  String get catalogTenantEmptyBody;

  /// Button to add a catalog item to the cart
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get catalogAddToCart;

  /// No description provided for @catalogEditItemTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit item'**
  String get catalogEditItemTitle;

  /// No description provided for @catalogNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Mineral water 500ml'**
  String get catalogNameHint;

  /// No description provided for @catalogFieldRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get catalogFieldRequired;

  /// No description provided for @catalogPriceLabel.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get catalogPriceLabel;

  /// No description provided for @catalogInvalidPriceError.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid price'**
  String get catalogInvalidPriceError;

  /// No description provided for @catalogPriceMustBePositive.
  ///
  /// In en, this message translates to:
  /// **'Must be greater than zero'**
  String get catalogPriceMustBePositive;

  /// No description provided for @catalogCategoryLabel.
  ///
  /// In en, this message translates to:
  /// **'Category (optional)'**
  String get catalogCategoryLabel;

  /// No description provided for @catalogCategoryHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Food, Load, Water'**
  String get catalogCategoryHint;

  /// No description provided for @catalogStockCountLabel.
  ///
  /// In en, this message translates to:
  /// **'Stock count (optional)'**
  String get catalogStockCountLabel;

  /// No description provided for @catalogStockCountHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. 20'**
  String get catalogStockCountHint;

  /// No description provided for @catalogStockCountHelper.
  ///
  /// In en, this message translates to:
  /// **'Leave empty for unlimited'**
  String get catalogStockCountHelper;

  /// No description provided for @catalogStockCountInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a whole number, 0 or more'**
  String get catalogStockCountInvalid;

  /// No description provided for @catalogPromoPriceLabel.
  ///
  /// In en, this message translates to:
  /// **'Promo price (optional)'**
  String get catalogPromoPriceLabel;

  /// No description provided for @catalogPromoPriceHelper.
  ///
  /// In en, this message translates to:
  /// **'Leave empty for no promo'**
  String get catalogPromoPriceHelper;

  /// No description provided for @catalogPromoPriceTooHigh.
  ///
  /// In en, this message translates to:
  /// **'Must be less than the regular price'**
  String get catalogPromoPriceTooHigh;

  /// No description provided for @catalogPromoStartsLabel.
  ///
  /// In en, this message translates to:
  /// **'Promo starts (optional)'**
  String get catalogPromoStartsLabel;

  /// No description provided for @catalogPromoEndsLabel.
  ///
  /// In en, this message translates to:
  /// **'Promo ends (optional)'**
  String get catalogPromoEndsLabel;

  /// Tooltip on the clear button of the promo date pickers
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get catalogClearDate;

  /// No description provided for @catalogSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get catalogSaveChanges;

  /// Bottom bar button opening the cart review sheet; total is a pre-formatted peso string
  ///
  /// In en, this message translates to:
  /// **'Review · {count, plural, one{{count} item} other{{count} items}} · {total}'**
  String cartReviewButton(int count, String total);

  /// No description provided for @cartTitle.
  ///
  /// In en, this message translates to:
  /// **'Your order'**
  String get cartTitle;

  /// No description provided for @cartNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get cartNoteLabel;

  /// No description provided for @cartDeliveryTimeLabel.
  ///
  /// In en, this message translates to:
  /// **'Delivery time (optional)'**
  String get cartDeliveryTimeLabel;

  /// Shared 'no selection' option for the delivery-time dropdown and promo date fields
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get orderNoneOption;

  /// No description provided for @orderSlotMorning.
  ///
  /// In en, this message translates to:
  /// **'Morning'**
  String get orderSlotMorning;

  /// No description provided for @orderSlotAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Afternoon'**
  String get orderSlotAfternoon;

  /// No description provided for @orderSlotEvening.
  ///
  /// In en, this message translates to:
  /// **'Evening'**
  String get orderSlotEvening;

  /// No description provided for @orderPlaceButton.
  ///
  /// In en, this message translates to:
  /// **'Place order'**
  String get orderPlaceButton;

  /// No description provided for @orderMyOrdersTitle.
  ///
  /// In en, this message translates to:
  /// **'My orders'**
  String get orderMyOrdersTitle;

  /// No description provided for @orderOwnerListTitle.
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get orderOwnerListTitle;

  /// Owner orders app-bar subtitle counting pending orders
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 awaiting confirmation} other{{count} awaiting confirmation}}'**
  String orderPendingBanner(int count);

  /// No description provided for @orderEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No orders yet'**
  String get orderEmptyTitle;

  /// No description provided for @orderOwnerEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Orders from your tenants will appear here.'**
  String get orderOwnerEmptyBody;

  /// No description provided for @orderTenantEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Place an order from the catalog and track it here.'**
  String get orderTenantEmptyBody;

  /// No description provided for @orderConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm order?'**
  String get orderConfirmTitle;

  /// Confirm-order dialog body; amount is a pre-formatted peso string
  ///
  /// In en, this message translates to:
  /// **'A bill for {amount} will be created for the tenant.'**
  String orderConfirmBody(String amount);

  /// No description provided for @orderConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get orderConfirmAction;

  /// No description provided for @orderDeclineTitle.
  ///
  /// In en, this message translates to:
  /// **'Decline order?'**
  String get orderDeclineTitle;

  /// No description provided for @orderDeclineReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Reason (optional)'**
  String get orderDeclineReasonLabel;

  /// No description provided for @orderDeclineAction.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get orderDeclineAction;

  /// No description provided for @orderCancelTitle.
  ///
  /// In en, this message translates to:
  /// **'Cancel order?'**
  String get orderCancelTitle;

  /// Owner cancel-order dialog body; amount is a pre-formatted peso string
  ///
  /// In en, this message translates to:
  /// **'This voids the linked bill ({amount}). This cannot be undone.'**
  String orderCancelBody(String amount);

  /// No description provided for @orderCancelAction.
  ///
  /// In en, this message translates to:
  /// **'Cancel order'**
  String get orderCancelAction;

  /// No description provided for @orderCancelWithdrawBody.
  ///
  /// In en, this message translates to:
  /// **'This request will be withdrawn.'**
  String get orderCancelWithdrawBody;

  /// No description provided for @orderCancelKeepAction.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get orderCancelKeepAction;

  /// No description provided for @orderRefundConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Refund order?'**
  String get orderRefundConfirmTitle;

  /// No description provided for @orderRefundConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'The order will be marked refunded and its unpaid bill voided. If the tenant already paid, you still owe them that amount back.'**
  String get orderRefundConfirmBody;

  /// No description provided for @orderRefundConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Refund order'**
  String get orderRefundConfirmAction;

  /// No description provided for @orderRefundAction.
  ///
  /// In en, this message translates to:
  /// **'Refund'**
  String get orderRefundAction;

  /// Snackbar after a refund that leaves an amount owed to the tenant; amount is a pre-formatted peso string
  ///
  /// In en, this message translates to:
  /// **'Order refunded — {amount} due back to tenant'**
  String orderRefundedWithDueSnack(String amount);

  /// No description provided for @orderRefundedSnack.
  ///
  /// In en, this message translates to:
  /// **'Order refunded'**
  String get orderRefundedSnack;

  /// Owner order card note line
  ///
  /// In en, this message translates to:
  /// **'Note: {note}'**
  String orderNoteLabel(String note);

  /// Requested delivery time slot line; slot is the already-localized slot label
  ///
  /// In en, this message translates to:
  /// **'Requested: {slot}'**
  String orderRequestedLabel(String slot);

  /// Order total line; amount is a pre-formatted peso string
  ///
  /// In en, this message translates to:
  /// **'Total {amount}'**
  String orderTotalLabel(String amount);

  /// No description provided for @orderMarkDeliveredAction.
  ///
  /// In en, this message translates to:
  /// **'Mark delivered'**
  String get orderMarkDeliveredAction;

  /// Owner order card decline reason line
  ///
  /// In en, this message translates to:
  /// **'Reason: {reason}'**
  String orderDeclineReasonDisplay(String reason);

  /// Tenant order card decline reason line
  ///
  /// In en, this message translates to:
  /// **'Declined: {reason}'**
  String orderDeclinedReasonDisplay(String reason);

  /// No description provided for @orderPayAction.
  ///
  /// In en, this message translates to:
  /// **'Pay'**
  String get orderPayAction;

  /// No description provided for @orderNoActiveRoomTitle.
  ///
  /// In en, this message translates to:
  /// **'No active room'**
  String get orderNoActiveRoomTitle;

  /// No description provided for @orderNoActiveRoomBody.
  ///
  /// In en, this message translates to:
  /// **'Your account is not linked to a room right now. Contact your boarding house owner.'**
  String get orderNoActiveRoomBody;

  /// No description provided for @orderStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get orderStatusPending;

  /// No description provided for @orderStatusConfirmed.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get orderStatusConfirmed;

  /// No description provided for @orderStatusFulfilled.
  ///
  /// In en, this message translates to:
  /// **'Delivered'**
  String get orderStatusFulfilled;

  /// No description provided for @orderStatusDeclined.
  ///
  /// In en, this message translates to:
  /// **'Declined'**
  String get orderStatusDeclined;

  /// No description provided for @orderStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get orderStatusCancelled;

  /// No description provided for @orderStatusRefunded.
  ///
  /// In en, this message translates to:
  /// **'Refunded'**
  String get orderStatusRefunded;

  /// No description provided for @billTemplatesTitle.
  ///
  /// In en, this message translates to:
  /// **'Recurring charges'**
  String get billTemplatesTitle;

  /// No description provided for @billTemplatesAddAction.
  ///
  /// In en, this message translates to:
  /// **'Add template'**
  String get billTemplatesAddAction;

  /// No description provided for @billTemplatesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No recurring charges yet'**
  String get billTemplatesEmptyTitle;

  /// No description provided for @billTemplatesEmptyArchivedBody.
  ///
  /// In en, this message translates to:
  /// **'This house has no recurring charges on record.'**
  String get billTemplatesEmptyArchivedBody;

  /// No description provided for @billTemplatesEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Set up electricity, water or wifi once and StayNa bills it automatically every month.'**
  String get billTemplatesEmptyBody;

  /// No description provided for @billTemplatesDeactivateTitle.
  ///
  /// In en, this message translates to:
  /// **'Deactivate template?'**
  String get billTemplatesDeactivateTitle;

  /// No description provided for @billTemplatesReactivateTitle.
  ///
  /// In en, this message translates to:
  /// **'Reactivate template?'**
  String get billTemplatesReactivateTitle;

  /// Deactivate-template confirmation body
  ///
  /// In en, this message translates to:
  /// **'\"{description}\" will stop generating bills. Already-issued bills are untouched.'**
  String billTemplatesDeactivateBody(String description);

  /// Reactivate-template confirmation body
  ///
  /// In en, this message translates to:
  /// **'\"{description}\" will resume generating bills every month.'**
  String billTemplatesReactivateBody(String description);

  /// No description provided for @billTemplatesDeactivateAction.
  ///
  /// In en, this message translates to:
  /// **'Deactivate'**
  String get billTemplatesDeactivateAction;

  /// No description provided for @billTemplatesReactivateAction.
  ///
  /// In en, this message translates to:
  /// **'Reactivate'**
  String get billTemplatesReactivateAction;

  /// No description provided for @billTemplatesDeactivatedSnack.
  ///
  /// In en, this message translates to:
  /// **'Template deactivated'**
  String get billTemplatesDeactivatedSnack;

  /// No description provided for @billTemplatesReactivatedSnack.
  ///
  /// In en, this message translates to:
  /// **'Template reactivated'**
  String get billTemplatesReactivatedSnack;

  /// No description provided for @billTemplatesWholeHouse.
  ///
  /// In en, this message translates to:
  /// **'Whole house'**
  String get billTemplatesWholeHouse;

  /// No description provided for @billTemplatesSingleTenant.
  ///
  /// In en, this message translates to:
  /// **'Single tenant'**
  String get billTemplatesSingleTenant;

  /// No description provided for @billTemplatesActiveStatus.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get billTemplatesActiveStatus;

  /// No description provided for @billTemplatesInactiveStatus.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get billTemplatesInactiveStatus;

  /// No description provided for @billTemplatesChooseTenantError.
  ///
  /// In en, this message translates to:
  /// **'Choose a tenant for this template'**
  String get billTemplatesChooseTenantError;

  /// No description provided for @billTemplatesEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit recurring charge'**
  String get billTemplatesEditTitle;

  /// No description provided for @billTemplatesNewTitle.
  ///
  /// In en, this message translates to:
  /// **'New recurring charge'**
  String get billTemplatesNewTitle;

  /// No description provided for @billTemplatesNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Electricity'**
  String get billTemplatesNameHint;

  /// No description provided for @billTemplatesFieldRequired.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get billTemplatesFieldRequired;

  /// No description provided for @billTemplatesNameTooLong.
  ///
  /// In en, this message translates to:
  /// **'Keep it under 200 characters'**
  String get billTemplatesNameTooLong;

  /// No description provided for @billTemplatesAmountLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount (₱)'**
  String get billTemplatesAmountLabel;

  /// No description provided for @billTemplatesInvalidAmount.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid amount'**
  String get billTemplatesInvalidAmount;

  /// No description provided for @billTemplatesDueDayLabel.
  ///
  /// In en, this message translates to:
  /// **'Due day'**
  String get billTemplatesDueDayLabel;

  /// No description provided for @billTemplatesDueDayHelper.
  ///
  /// In en, this message translates to:
  /// **'Day of the month the generated bill falls due (1–28)'**
  String get billTemplatesDueDayHelper;

  /// No description provided for @billTemplatesDueDayInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a day from 1 to 28'**
  String get billTemplatesDueDayInvalid;

  /// No description provided for @billTemplatesScopeLabel.
  ///
  /// In en, this message translates to:
  /// **'Scope'**
  String get billTemplatesScopeLabel;

  /// No description provided for @billTemplatesWholeHouseDesc.
  ///
  /// In en, this message translates to:
  /// **'Whole house — bills every active tenant each period.'**
  String get billTemplatesWholeHouseDesc;

  /// No description provided for @billTemplatesSingleTenantFixedDesc.
  ///
  /// In en, this message translates to:
  /// **'A single tenant — fixed at creation, cannot be changed.'**
  String get billTemplatesSingleTenantFixedDesc;

  /// No description provided for @billTemplatesSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get billTemplatesSaveChanges;

  /// No description provided for @billTemplatesUpdatedSnack.
  ///
  /// In en, this message translates to:
  /// **'Template updated'**
  String get billTemplatesUpdatedSnack;

  /// No description provided for @billTemplatesAddedSnack.
  ///
  /// In en, this message translates to:
  /// **'Template added'**
  String get billTemplatesAddedSnack;

  /// No description provided for @billTemplatesWholeHouseHint.
  ///
  /// In en, this message translates to:
  /// **'Bills every active tenant each period.'**
  String get billTemplatesWholeHouseHint;

  /// No description provided for @billTemplatesSingleTenantHint.
  ///
  /// In en, this message translates to:
  /// **'Bills only the tenant you pick below.'**
  String get billTemplatesSingleTenantHint;

  /// No description provided for @billTemplatesNoActiveTenants.
  ///
  /// In en, this message translates to:
  /// **'No active tenants in this house.'**
  String get billTemplatesNoActiveTenants;

  /// No description provided for @billTemplatesTenantLabel.
  ///
  /// In en, this message translates to:
  /// **'Tenant'**
  String get billTemplatesTenantLabel;

  /// No description provided for @faqTitle.
  ///
  /// In en, this message translates to:
  /// **'FAQs'**
  String get faqTitle;

  /// No description provided for @faqQ1.
  ///
  /// In en, this message translates to:
  /// **'How does a tenant join a boarding house?'**
  String get faqQ1;

  /// No description provided for @faqA1.
  ///
  /// In en, this message translates to:
  /// **'Owners create an invite when adding a tenant to a room — a one-time code with an expiry date, shown in a copyable dialog. The tenant enters that code on the registration screen, along with their name, email, and password, to activate their account and link it to the room.'**
  String get faqA1;

  /// No description provided for @faqQ2.
  ///
  /// In en, this message translates to:
  /// **'How do I submit a rent payment?'**
  String get faqQ2;

  /// No description provided for @faqA2.
  ///
  /// In en, this message translates to:
  /// **'Open the bill from Bills and tap Submit payment. Enter the amount paid and attach a photo of your receipt or deposit slip — a proof photo is required. Partial payments are allowed; if you pay more than the remaining balance, the extra still needs your owner\'s approval. The payment shows as Pending review until your owner decides.'**
  String get faqA2;

  /// No description provided for @faqQ3.
  ///
  /// In en, this message translates to:
  /// **'Why is my payment still pending, or why was it rejected?'**
  String get faqQ3;

  /// No description provided for @faqA3.
  ///
  /// In en, this message translates to:
  /// **'Every submitted payment waits for your owner to check the proof before it posts to the bill. If it\'s rejected, the reason your owner gave appears right on the payment row so you know what to fix before resubmitting.'**
  String get faqA3;

  /// No description provided for @faqQ4.
  ///
  /// In en, this message translates to:
  /// **'How do I get a receipt for a payment?'**
  String get faqQ4;

  /// No description provided for @faqA4.
  ///
  /// In en, this message translates to:
  /// **'Once your owner accepts a payment, a receipt icon appears on that payment\'s row in the bill detail — tap it to generate and share a PDF receipt.'**
  String get faqA4;

  /// No description provided for @faqQ5.
  ///
  /// In en, this message translates to:
  /// **'Can I see a full statement of my account?'**
  String get faqQ5;

  /// No description provided for @faqA5.
  ///
  /// In en, this message translates to:
  /// **'Tap the document icon at the top of Bills for your Statement of Account — a dated ledger of every charge and payment, with a PDF export. It\'s available when your owner is on the Pro plan.'**
  String get faqA5;

  /// No description provided for @faqQ6.
  ///
  /// In en, this message translates to:
  /// **'How do I report a maintenance issue or ask a billing question?'**
  String get faqQ6;

  /// No description provided for @faqA6.
  ///
  /// In en, this message translates to:
  /// **'Tap + on Tickets, pick a category, add a title and description, and optionally attach up to 3 photos. Your owner is notified and can reply on the same thread — track it from Open to In progress to Resolved.'**
  String get faqA6;

  /// No description provided for @faqQ7.
  ///
  /// In en, this message translates to:
  /// **'Who adds guests staying with me, and is there a fee?'**
  String get faqQ7;

  /// No description provided for @faqA7.
  ///
  /// In en, this message translates to:
  /// **'Your owner adds guests against your tenancy — a name, an optional photo, and usually a monthly fee added to your room. If you need a guest added or removed, ask your owner; it isn\'t self-service.'**
  String get faqA7;

  /// No description provided for @faqQ8.
  ///
  /// In en, this message translates to:
  /// **'How do I review a submitted payment?'**
  String get faqQ8;

  /// No description provided for @faqA8.
  ///
  /// In en, this message translates to:
  /// **'Open it from the Payments tab\'s Pending list. Accept posts it to the bill\'s ledger and notifies the tenant; Reject requires a reason, which the tenant then sees on their end.'**
  String get faqA8;

  /// No description provided for @faqQ9.
  ///
  /// In en, this message translates to:
  /// **'How do I move a tenant to a different room?'**
  String get faqQ9;

  /// No description provided for @faqA9.
  ///
  /// In en, this message translates to:
  /// **'Open the tenant\'s detail and choose Transfer room, then pick the new room and an effective date. The old room gets a prorated close-out bill and the new room a prorated bill at its rate — bills that already have accepted payments are never touched.'**
  String get faqA9;

  /// No description provided for @faqQ10.
  ///
  /// In en, this message translates to:
  /// **'How does moving a tenant out work?'**
  String get faqQ10;

  /// No description provided for @faqA10.
  ///
  /// In en, this message translates to:
  /// **'From the tenant\'s detail, use the move-out action. You can apply any deposit or advance held toward outstanding bills and add a note; the room slot frees up immediately and the tenancy is archived with its history kept.'**
  String get faqA10;

  /// No description provided for @faqQ11.
  ///
  /// In en, this message translates to:
  /// **'Can I cancel or correct a bill after issuing it?'**
  String get faqQ11;

  /// No description provided for @faqA11.
  ///
  /// In en, this message translates to:
  /// **'Yes — void it from the bill detail with a reason the tenant will see. Any accepted payments on that bill are removed from the tenant\'s ledger and statements; pending ones are auto-rejected and the tenant is notified.'**
  String get faqA11;

  /// No description provided for @faqQ12.
  ///
  /// In en, this message translates to:
  /// **'Where do I set grace periods, accepted payment methods, or late-payment rules?'**
  String get faqQ12;

  /// No description provided for @faqA12.
  ///
  /// In en, this message translates to:
  /// **'On each tenant\'s detail screen, under Payment terms. Whatever you set there — grace period, accepted methods, late rules — also shows to that tenant on their own My Room screen.'**
  String get faqA12;

  /// No description provided for @updateGateBannerBody.
  ///
  /// In en, this message translates to:
  /// **'A new version of StayNa is available.'**
  String get updateGateBannerBody;

  /// No description provided for @updateGateLaterAction.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get updateGateLaterAction;

  /// No description provided for @updateGateUpdateAction.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get updateGateUpdateAction;

  /// No description provided for @updateGateRequiredTitle.
  ///
  /// In en, this message translates to:
  /// **'Update required'**
  String get updateGateRequiredTitle;

  /// No description provided for @updateGateRequiredBody.
  ///
  /// In en, this message translates to:
  /// **'This version of StayNa is no longer supported. Please update to the latest version to continue.'**
  String get updateGateRequiredBody;

  /// No description provided for @updateGateGetUpdateAction.
  ///
  /// In en, this message translates to:
  /// **'Get the update'**
  String get updateGateGetUpdateAction;

  /// No description provided for @updateGateInstallFallback.
  ///
  /// In en, this message translates to:
  /// **'Install the latest version from where you got the app.'**
  String get updateGateInstallFallback;

  /// Section header for the language picker on the Appearance screen
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageTitle;

  /// Language option that follows the device's system language
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get languageSystemDefault;

  /// Language option label
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// Language option label (Filipino endonym)
  ///
  /// In en, this message translates to:
  /// **'Filipino'**
  String get languageFilipino;

  /// No description provided for @commonErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get commonErrorTitle;

  /// No description provided for @commonShow.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get commonShow;

  /// No description provided for @commonHide.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get commonHide;

  /// No description provided for @welcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Bahay, organisado.'**
  String get welcomeTitle;

  /// No description provided for @welcomeHaveInviteCode.
  ///
  /// In en, this message translates to:
  /// **'I have an invite code'**
  String get welcomeHaveInviteCode;

  /// No description provided for @welcomeFootnote.
  ///
  /// In en, this message translates to:
  /// **'Owners get their login from the StayNa team. Tenants join with a code from their owner.'**
  String get welcomeFootnote;

  /// No description provided for @loginTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get loginTitle;

  /// No description provided for @loginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Log in to your boarding house.'**
  String get loginSubtitle;

  /// No description provided for @loginPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Your password'**
  String get loginPasswordHint;

  /// No description provided for @expensesTotalLabel.
  ///
  /// In en, this message translates to:
  /// **'Total spent'**
  String get expensesTotalLabel;

  /// No description provided for @expensesTotalNote.
  ///
  /// In en, this message translates to:
  /// **'{count} expenses listed'**
  String expensesTotalNote(String count);

  /// No description provided for @imageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This photo could not be loaded.'**
  String get imageUnavailable;

  /// No description provided for @catalogIntro.
  ///
  /// In en, this message translates to:
  /// **'Tenants can order what is switched on.'**
  String get catalogIntro;

  /// No description provided for @catalogSwipeHint.
  ///
  /// In en, this message translates to:
  /// **'Swipe a row right to edit it, left to archive it.'**
  String get catalogSwipeHint;

  /// No description provided for @catalogItemNotFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Item not found'**
  String get catalogItemNotFoundTitle;

  /// No description provided for @catalogItemNotFoundMessage.
  ///
  /// In en, this message translates to:
  /// **'It may have been archived. Open it from the catalog.'**
  String get catalogItemNotFoundMessage;

  /// No description provided for @houseRulesSwipeHint.
  ///
  /// In en, this message translates to:
  /// **'Swipe a rule right to edit it, left to delete it.'**
  String get houseRulesSwipeHint;

  /// No description provided for @billTemplatesNotFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Recurring charge not found'**
  String get billTemplatesNotFoundTitle;

  /// No description provided for @billTemplatesNotFoundMessage.
  ///
  /// In en, this message translates to:
  /// **'Open it from the recurring charges list.'**
  String get billTemplatesNotFoundMessage;

  /// No description provided for @expensesNotFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Expense not found'**
  String get expensesNotFoundTitle;

  /// No description provided for @expensesNotFoundMessage.
  ///
  /// In en, this message translates to:
  /// **'It may have been deleted. Open it from the expenses list.'**
  String get expensesNotFoundMessage;

  /// No description provided for @orderTotalWord.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get orderTotalWord;

  /// No description provided for @dashboardCollectedThisMonthLabel.
  ///
  /// In en, this message translates to:
  /// **'Collected this month'**
  String get dashboardCollectedThisMonthLabel;

  /// No description provided for @dashboardPaymentsToReviewCount.
  ///
  /// In en, this message translates to:
  /// **'Payments to review: {count}'**
  String dashboardPaymentsToReviewCount(String count);

  /// No description provided for @dashboardReviewAction.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get dashboardReviewAction;

  /// No description provided for @dashboardOccupiedOfCapacity.
  ///
  /// In en, this message translates to:
  /// **'{occupied} of {capacity}'**
  String dashboardOccupiedOfCapacity(String occupied, String capacity);

  /// No description provided for @arrearsTotalOverdueLabel.
  ///
  /// In en, this message translates to:
  /// **'Total overdue'**
  String get arrearsTotalOverdueLabel;

  /// No description provided for @arrearsBucketDays.
  ///
  /// In en, this message translates to:
  /// **'{range} days'**
  String arrearsBucketDays(String range);

  /// No description provided for @billsTicketLeftToPay.
  ///
  /// In en, this message translates to:
  /// **'Left to pay'**
  String get billsTicketLeftToPay;

  /// No description provided for @billsTicketPaidCaption.
  ///
  /// In en, this message translates to:
  /// **'{amount} paid'**
  String billsTicketPaidCaption(String amount);

  /// No description provided for @billsTicketOfTotal.
  ///
  /// In en, this message translates to:
  /// **'of {amount}'**
  String billsTicketOfTotal(String amount);

  /// No description provided for @billsTicketDueLabel.
  ///
  /// In en, this message translates to:
  /// **'Due'**
  String get billsTicketDueLabel;

  /// No description provided for @billsTicketBilledLabel.
  ///
  /// In en, this message translates to:
  /// **'Billed'**
  String get billsTicketBilledLabel;

  /// No description provided for @billsTicketPaymentsCount.
  ///
  /// In en, this message translates to:
  /// **'Payments: {count}'**
  String billsTicketPaymentsCount(String count);

  /// No description provided for @tenancyRentHeroNote.
  ///
  /// In en, this message translates to:
  /// **'monthly, due {dueDay} · moved in {date}'**
  String tenancyRentHeroNote(String dueDay, String date);

  /// No description provided for @tenancyStatementButton.
  ///
  /// In en, this message translates to:
  /// **'Statement'**
  String get tenancyStatementButton;

  /// No description provided for @roomsHeroNote.
  ///
  /// In en, this message translates to:
  /// **'monthly · {occupancy}'**
  String roomsHeroNote(String occupancy);

  /// No description provided for @profileReplayTour.
  ///
  /// In en, this message translates to:
  /// **'Replay app tour'**
  String get profileReplayTour;

  /// No description provided for @profileReplayTourSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show the guided tips again on each screen'**
  String get profileReplayTourSubtitle;

  /// No description provided for @profileTourReset.
  ///
  /// In en, this message translates to:
  /// **'Tour reset. It will show again as you revisit each screen.'**
  String get profileTourReset;

  /// No description provided for @appearanceBrightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get appearanceBrightness;

  /// No description provided for @appearanceLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get appearanceLight;

  /// No description provided for @appearanceSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get appearanceSystem;

  /// No description provided for @appearanceDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get appearanceDark;

  /// No description provided for @appearanceTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get appearanceTheme;

  /// No description provided for @appearanceAccent.
  ///
  /// In en, this message translates to:
  /// **'Accent colour'**
  String get appearanceAccent;

  /// No description provided for @appearanceAccentSwatch.
  ///
  /// In en, this message translates to:
  /// **'Accent colour {number}'**
  String appearanceAccentSwatch(String number);

  /// No description provided for @appearanceUseThemeAccent.
  ///
  /// In en, this message translates to:
  /// **'Use the theme\'s accent'**
  String get appearanceUseThemeAccent;

  /// No description provided for @appearanceTenantsNote.
  ///
  /// In en, this message translates to:
  /// **'Your theme applies to your tenants too.'**
  String get appearanceTenantsNote;

  /// No description provided for @appearanceSetByLandlord.
  ///
  /// In en, this message translates to:
  /// **'Set by your landlord'**
  String get appearanceSetByLandlord;

  /// No description provided for @statementsBalanceLabel.
  ///
  /// In en, this message translates to:
  /// **'Balance {amount}'**
  String statementsBalanceLabel(String amount);

  /// No description provided for @paymentsReviewHeroLabel.
  ///
  /// In en, this message translates to:
  /// **'{tenant} paid'**
  String paymentsReviewHeroLabel(String tenant);

  /// No description provided for @paymentsReviewHeroNote.
  ///
  /// In en, this message translates to:
  /// **'toward {bill} of {amount}'**
  String paymentsReviewHeroNote(String bill, String amount);

  /// No description provided for @notificationsUnread.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get notificationsUnread;

  /// No description provided for @myRoomBedsLabel.
  ///
  /// In en, this message translates to:
  /// **'Beds'**
  String get myRoomBedsLabel;

  /// No description provided for @myRoomBedsValue.
  ///
  /// In en, this message translates to:
  /// **'{occupied} of {capacity}'**
  String myRoomBedsValue(String occupied, String capacity);

  /// No description provided for @myRoomDueDayValue.
  ///
  /// In en, this message translates to:
  /// **'Day {day}'**
  String myRoomDueDayValue(String day);

  /// No description provided for @ticketsAddPhotoTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add photo'**
  String get ticketsAddPhotoTooltip;

  /// No description provided for @ticketsRemovePhotoTooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get ticketsRemovePhotoTooltip;

  /// No description provided for @catalogAddOneTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add one more {name}'**
  String catalogAddOneTooltip(String name);

  /// No description provided for @catalogRemoveOneTooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove one {name}'**
  String catalogRemoveOneTooltip(String name);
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
      <String>['en', 'fil'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fil':
      return AppLocalizationsFil();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
