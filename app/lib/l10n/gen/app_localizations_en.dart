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

  @override
  String get billsStatementOfAccountAction => 'Statement of account';

  @override
  String get billsDownloadStatementTooltip => 'Download statement (PDF)';

  @override
  String get billsEmptyTitle => 'No bills yet';

  @override
  String get billsEmptyMessage =>
      'Your rent bill appears here about a week before it is due.';

  @override
  String get billsSectionOutstanding => 'Outstanding';

  @override
  String get billsSectionSettled => 'Settled';

  @override
  String get billsTourOutstandingTitle => 'Outstanding bills';

  @override
  String get billsTourOutstandingBody =>
      'Bills you still owe show up here, soonest due date first. Tap one to see the breakdown and submit a payment.';

  @override
  String get billsTourStatementBody =>
      'Tap here anytime for a full, dated statement of your charges and payments.';

  @override
  String get billsTourSettledTitle => 'Settled bills';

  @override
  String get billsTourSettledBody =>
      'Bills you\'ve fully paid move down here — open one to share a PDF receipt for any accepted payment.';

  @override
  String billsAmountDue(String amount, String date) {
    return '$amount · due $date';
  }

  @override
  String get billsDetailTitle => 'Bill';

  @override
  String get billsVoidBillAction => 'Void bill';

  @override
  String get billsBillVoided => 'Bill voided';

  @override
  String get billsDetailsSectionTitle => 'Details';

  @override
  String get billsFieldType => 'Type';

  @override
  String get billsFieldBilledAmount => 'Billed amount';

  @override
  String get billsFieldDueDate => 'Due date';

  @override
  String get billsFieldPaymentsSubmitted => 'Payments submitted';

  @override
  String get billsSectionPaymentHistory => 'Payment history';

  @override
  String get billsSubmitPaymentAction => 'Submit payment';

  @override
  String get billsHeroPaidInFull => 'Paid in full';

  @override
  String billsHeroRemainingOfTotal(String amount) {
    return 'Remaining of $amount total';
  }

  @override
  String get billsHeroTotalDue => 'Total due';

  @override
  String get billsLegendPaid => 'Paid';

  @override
  String get billsPendingReviewLabel => 'Pending review';

  @override
  String get billsLegendRemaining => 'Remaining';

  @override
  String billsPaymentProgressSemantics(String approved, String total) {
    return 'Payment progress: $approved of $total paid';
  }

  @override
  String get billsNoPaymentsYetTitle => 'No payments yet';

  @override
  String get billsNoPaymentsYetBody =>
      'When you submit a payment, it appears here with its review status.';

  @override
  String get billsVoidDialogTitle => 'Void this bill?';

  @override
  String get billsVoidDialogBody =>
      'The bill is removed from the tenant\'s bills and statements. This cannot be undone.';

  @override
  String get billsVoidWarningAccepted =>
      'This bill has accepted payments. Voiding removes a paid bill from the tenant\'s ledger and statements.';

  @override
  String get billsVoidWarningPending =>
      'Pending payment submissions are auto-rejected and the tenant is notified.';

  @override
  String get billsVoidReasonLabel => 'Reason (shown to the tenant)';

  @override
  String get billsVoidReasonHint =>
      'Wrong amount — re-issued as a corrected bill.';

  @override
  String get billsAddChargeAction => 'Add charge';

  @override
  String get billsDescriptionLabel => 'Description';

  @override
  String get billsDescriptionHint => 'Electricity — May 2026';

  @override
  String get billsDescriptionRequired => 'Description is required';

  @override
  String get billsAmountLabel => 'Amount (₱)';

  @override
  String get billsAmountInvalid => 'Enter a valid amount';

  @override
  String get billsAllBillsTitle => 'All bills';

  @override
  String get billsSearchByTenantHint => 'Search by tenant name';

  @override
  String billsNoStatusBills(String status) {
    return 'No $status bills';
  }

  @override
  String get billsAllBillsEmptyMessage =>
      'Rent and other charges across your tenancies appear here.';

  @override
  String get billsFilterEmptyMessage =>
      'Nothing matches this filter right now.';

  @override
  String get billsSearchNoMatchesMessage => 'No bills match your search.';

  @override
  String get billsStatusAll => 'All';

  @override
  String get billsStatusUnpaid => 'Unpaid';

  @override
  String get billsStatusPartial => 'Partial';

  @override
  String get billsStatusPaid => 'Paid';

  @override
  String get billsStatusOverdue => 'Overdue';

  @override
  String get billsTypeLabelRent => 'Monthly rent';

  @override
  String get billsTypeLabelGuest => 'Guest fee';

  @override
  String get billsTypeLabelExtra => 'Other charge';

  @override
  String get billsTypeLabelOrder => 'Order';

  @override
  String get billsTypeSubtitleRent => 'Rent bill';

  @override
  String get billsTypeSubtitleExtra => 'One-time bill';

  @override
  String get billsTypeSubtitleOrder => 'Order bill';

  @override
  String get billsNoBillsForTenancy => 'No bills for this tenancy yet.';

  @override
  String billsTypeAndDue(String type, String date) {
    return '$type · due $date';
  }

  @override
  String get billsShowLess => 'Show less';

  @override
  String billsShowAllCount(int count) {
    return 'Show all ($count)';
  }

  @override
  String billsDueOnDate(String date) {
    return 'Due $date';
  }

  @override
  String get paymentsShareReceiptTooltip => 'Share receipt';

  @override
  String get paymentsDepositSettlementSubtitle =>
      'Held deposit/advance applied at move-out';

  @override
  String paymentsSubmittedOn(String date) {
    return 'Submitted $date';
  }

  @override
  String paymentsSubmittedAndReviewed(String submitted, String reviewed) {
    return 'Submitted $submitted · Reviewed $reviewed';
  }

  @override
  String get paymentsStatusPending => 'Pending';

  @override
  String get paymentsStatusAccepted => 'Accepted';

  @override
  String get paymentsStatusRejected => 'Rejected';

  @override
  String get paymentsProofRequired => 'A proof photo is required';

  @override
  String get paymentsAmountPaidLabel => 'Amount paid (₱)';

  @override
  String get paymentsPartialAllowedHelper => 'Partial payments are allowed';

  @override
  String paymentsRemainingBalanceHelper(String amount) {
    return 'Remaining balance: $amount — partial payments are allowed';
  }

  @override
  String paymentsOverpayWarning(String amount) {
    return 'More than the remaining $amount — the extra will still need owner approval';
  }

  @override
  String get paymentsProofOfPaymentLabel => 'Proof of payment';

  @override
  String get paymentsSubmittedSnackbar => 'Payment submitted for review';

  @override
  String get paymentsSubmitForReviewButton => 'Submit for review';

  @override
  String get paymentsAddProofPhotoHint =>
      'Add a photo of your receipt or deposit slip';

  @override
  String get paymentsChangePhotoLabel => 'Change photo';

  @override
  String get paymentsReviewTitle => 'Review payment';

  @override
  String get paymentsGenericTitle => 'Payment';

  @override
  String get paymentsNotFoundEmptyTitle => 'Payment not found';

  @override
  String get paymentsNotFoundEmptyMessage =>
      'It may have been decided already. Open it from the Payments tab.';

  @override
  String get paymentsAcceptDialogTitle => 'Accept payment?';

  @override
  String paymentsAcceptDialogBody(String amount, String tenant, String bill) {
    return 'Accept $amount from $tenant for \"$bill\". This posts to the bill and the tenant is notified.';
  }

  @override
  String get paymentsAcceptButton => 'Accept';

  @override
  String get paymentsAcceptedSnackbar => 'Payment accepted';

  @override
  String get paymentsRejectedSnackbar => 'Payment rejected';

  @override
  String get paymentsFieldTenant => 'Tenant';

  @override
  String get paymentsFieldRoom => 'Room';

  @override
  String get paymentsFieldBill => 'Bill';

  @override
  String get paymentsFieldBillDue => 'Bill due';

  @override
  String get paymentsFieldSubmitted => 'Submitted';

  @override
  String get paymentsFieldDecided => 'Decided';

  @override
  String get paymentsRejectButton => 'Reject…';

  @override
  String get paymentsRejectReasonRequired =>
      'A reason is required — the tenant will see it';

  @override
  String get paymentsRejectReasonLabel => 'Why is this payment rejected?';

  @override
  String get paymentsRejectReasonHint =>
      'e.g. Amount on the receipt does not match';

  @override
  String get paymentsRejectPaymentButton => 'Reject payment';

  @override
  String get paymentsTourSegmentTitle => 'Pending vs. history';

  @override
  String get paymentsTourSegmentBody =>
      'Switch between proofs waiting for your review and every payment you\'ve already decided.';

  @override
  String get paymentsTourSearchTitle => 'Search the queue';

  @override
  String get paymentsTourSearchBody =>
      'Find a submission by the tenant\'s name or the amount they paid.';

  @override
  String get paymentsTourBellTitle => 'Get notified';

  @override
  String get paymentsTourBellBody => 'New payment submissions notify you here.';

  @override
  String get paymentsFilterHistory => 'History';

  @override
  String get paymentsEmptyPendingTitle => 'No pending payments';

  @override
  String get paymentsEmptyPendingMessage =>
      'Payment proofs submitted by tenants appear here for your review.';

  @override
  String get paymentsSearchHint => 'Search by tenant or amount';

  @override
  String get paymentsSearchNoMatchesMessage =>
      'No pending payments match your search.';

  @override
  String get paymentsHistoryEmptyTitle => 'No decided payments yet';

  @override
  String get paymentsHistoryEmptyMessage =>
      'Accepted and rejected payments appear here.';

  @override
  String get statementsTitle => 'Statement of Account';

  @override
  String get statementsExportPdfTooltip => 'Export PDF';

  @override
  String get statementsLedgerSection => 'Ledger';

  @override
  String get statementsMemosSection => 'Memos';

  @override
  String get statementsFieldOwner => 'Owner';

  @override
  String statementsGeneratedOn(String date) {
    return 'Generated $date';
  }

  @override
  String get statementsChangeRangeButton => 'Change';

  @override
  String get statementsOpeningBalance => 'Opening balance';

  @override
  String get statementsNoEntriesMessage =>
      'No charges or payments in this period.';

  @override
  String get statementsClosingBalance => 'Closing balance';

  @override
  String get statementsTotalCharges => 'Total Charges';

  @override
  String get statementsTotalPayments => 'Total Payments';

  @override
  String get statementsDepositHeldLabel => 'Deposit held';

  @override
  String get statementsAdvanceHeldLabel => 'Advance held';

  @override
  String get statementsPendingNone => 'None';

  @override
  String get statementsMemosFootnote =>
      'Memos are informational and not part of the running balance. Payments still in review are excluded until accepted.';

  @override
  String get roomsAddButton => 'Add';

  @override
  String get roomsArchiveAction => 'Archive';

  @override
  String get roomsArchivedBadge => 'Archived';

  @override
  String get roomsFullBadge => 'Full';

  @override
  String roomsFreeSlots(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count free',
      one: '1 free',
    );
    return '$_temp0';
  }

  @override
  String roomsOccupiedOfTotal(int occupied, int total) {
    return '$occupied/$total occupied';
  }

  @override
  String roomsMonthlyOccupied(String rate, int occupied, int capacity) {
    return '$rate monthly · $occupied/$capacity occupied';
  }

  @override
  String roomsRatePerMonth(String rate) {
    return '$rate / month';
  }

  @override
  String roomsCapacityOccupied(int capacity, int occupied) {
    return 'Capacity $capacity · $occupied occupied';
  }

  @override
  String get roomsNoRoomsYet => 'No rooms yet — add the first one.';

  @override
  String roomsAddRoomToHouse(String houseName) {
    return 'Add room to $houseName';
  }

  @override
  String get roomsSearchHint => 'Search houses and rooms';

  @override
  String get roomsNoMatchesBody => 'No house or room matches your search.';

  @override
  String get roomsTourAddTitle => 'Add a house or room';

  @override
  String get roomsTourAddBody =>
      'Start here to add a boarding house, then add its rooms.';

  @override
  String get roomsTourSearchTitle => 'Search everything';

  @override
  String get roomsTourSearchBody =>
      'Find a house or room by name or address across your whole portfolio.';

  @override
  String get roomsTourHousesTitle => 'Houses and rooms';

  @override
  String get roomsTourHousesBody =>
      'Tap a house for its rooms, rules, and catalog; tap a room to see who\'s staying there.';

  @override
  String get roomsDefaultTitle => 'Room';

  @override
  String get roomsEditTooltip => 'Edit room';

  @override
  String get roomsArchiveRoomMenuItem => 'Archive room';

  @override
  String get roomsInventorySectionTitle => 'Inventory';

  @override
  String get roomsInventoryEmpty =>
      'Nothing listed yet. Add beds, fans, lockers…';

  @override
  String roomsItemNameQuantity(String name, int quantity) {
    return '$name ×$quantity';
  }

  @override
  String get roomsAddItemTitle => 'Add item';

  @override
  String get roomsEditItemTitle => 'Edit item';

  @override
  String get roomsItemFieldLabel => 'Item';

  @override
  String get roomsItemFieldHint => 'e.g. Electric fan';

  @override
  String get roomsItemNameRequired => 'Item name is required';

  @override
  String get roomsQuantityLabel => 'Quantity';

  @override
  String get roomsQuantityValidator => 'Enter a quantity of 1+';

  @override
  String get roomsConditionNoteLabel => 'Condition note (optional)';

  @override
  String get roomsConditionNoteHint => 'e.g. Slight scratch on side';

  @override
  String get roomsRemoveItemButton => 'Remove item';

  @override
  String get roomsRemoveAction => 'Remove';

  @override
  String roomsRemoveItemConfirmTitle(String name) {
    return 'Remove $name?';
  }

  @override
  String get roomsRemoveItemConfirmBody =>
      'The item is removed from the room\'s inventory list.';

  @override
  String get roomsArchiveConfirmTitle => 'Archive this room?';

  @override
  String get roomsArchiveConfirmBody =>
      'The room is hidden from lists but its history is kept. Only empty rooms can be archived.';

  @override
  String get roomsArchivedSnack => 'Room archived';

  @override
  String get roomsFormEditTitle => 'Edit room';

  @override
  String get roomsFormNewTitle => 'New room';

  @override
  String get roomsNameLabel => 'Room name';

  @override
  String get roomsNameHint => 'e.g. Room 2A';

  @override
  String get roomsCapacityLabel => 'Capacity (beds)';

  @override
  String get roomsCapacityHelper => 'How many tenants can share this room';

  @override
  String get roomsCapacityValidator => 'Enter a number from 1 to 20';

  @override
  String get roomsMonthlyRateLabel => 'Monthly rate (₱)';

  @override
  String get roomsMonthlyRateHelper =>
      'Default rent for new tenants in this room';

  @override
  String get roomsInvalidAmountValidator => 'Enter a valid amount';

  @override
  String get roomsNotesLabel => 'Notes (optional)';

  @override
  String get roomsNotesHint => 'e.g. Window facing street';

  @override
  String get roomsCreateRoomButton => 'Create room';

  @override
  String get houseAddBoardingHouseAction => 'Add boarding house';

  @override
  String get houseEmptyTitle => 'No boarding house yet';

  @override
  String get houseEmptyBody =>
      'Create your boarding house first, then add its rooms and tenants.';

  @override
  String get houseDefaultTitle => 'House';

  @override
  String get houseNotFound => 'House not found';

  @override
  String get houseEditTooltip => 'Edit house';

  @override
  String get houseArchiveMenuItem => 'Archive house';

  @override
  String get houseDetailsSectionTitle => 'Details';

  @override
  String get houseAddressLabel => 'Address';

  @override
  String get housePoliciesSectionTitle => 'Policies';

  @override
  String get houseRulesOwnerSubtitle => 'What tenants see and acknowledge';

  @override
  String get houseBillingSectionTitle => 'Billing';

  @override
  String get houseRecurringChargesTitle => 'Recurring charges';

  @override
  String get houseRecurringChargesSubtitle =>
      'Electricity, water, wifi — billed automatically each month';

  @override
  String get houseExpensesTitle => 'Expenses';

  @override
  String get houseExpensesSubtitle =>
      'Repairs, utilities, supplies — track what this house costs you';

  @override
  String get houseOrderingSectionTitle => 'Ordering';

  @override
  String get houseEnableOrderingTitle => 'Enable ordering';

  @override
  String get houseOrderingEnabledSubtitle =>
      'Tenants can browse this house\'s catalog and place orders.';

  @override
  String get houseOrderingDisabledSubtitle =>
      'Turn on to sell water, food, or load to this house\'s tenants. (Pro)';

  @override
  String get houseCatalogTitle => 'Catalog';

  @override
  String get houseOrdersTitle => 'Orders';

  @override
  String get houseArchiveConfirmTitle => 'Archive this house?';

  @override
  String get houseArchiveConfirmBody =>
      'The house is hidden from lists but its history is kept. Only houses without active tenants can be archived.';

  @override
  String get houseArchivedSnack => 'House archived';

  @override
  String get houseFormEditTitle => 'Edit boarding house';

  @override
  String get houseFormNewTitle => 'New boarding house';

  @override
  String get houseNameHint => 'e.g. Mabini Street House';

  @override
  String get houseAddressRequired => 'Address is required';

  @override
  String get houseFormCreateButton => 'Create house';

  @override
  String tenancySectionTitle(int occupied, int capacity) {
    return 'Tenants ($occupied/$capacity)';
  }

  @override
  String get tenancyNoneYet => 'No tenants in this room yet.';

  @override
  String tenancyRentDue(String rate, String dueDay) {
    return '$rate · due $dueDay';
  }

  @override
  String get tenancyMovedInLabel => 'Moved in';

  @override
  String tenancyMovedInSentence(String date) {
    return 'Moved in $date';
  }

  @override
  String get tenancyViewDetailsTitle => 'View tenant, address & guests';

  @override
  String get tenancyEditDetailsTitle => 'Edit details';

  @override
  String get tenancyMoveOutAction => 'Move out';

  @override
  String tenancyMoveOutConfirmTitle(String tenantName) {
    return 'Move out $tenantName?';
  }

  @override
  String get tenancyMoveOutConfirmBody =>
      'The tenancy is archived: the slot is freed and history is kept. Settle the deposit offline and note it here.';

  @override
  String tenancyApplyHeldFundsTitle(String amount) {
    return 'Apply held funds ($amount) to outstanding bills';
  }

  @override
  String get tenancyMoveOutNoteLabel => 'Note (optional)';

  @override
  String get tenancyMoveOutNoteHint => 'e.g. Deposit returned in cash';

  @override
  String get tenancyKeepAction => 'Keep';

  @override
  String tenancyMovedOutSnack(String tenantName) {
    return '$tenantName moved out';
  }

  @override
  String tenancyMovedOutWithSettlementSnack(String tenantName, String applied) {
    return '$tenantName moved out · $applied applied to bills';
  }

  @override
  String tenancyRefundDueSuffix(String refund) {
    return ', $refund refund due';
  }

  @override
  String get tenancyInvitedBadge => 'Invited';

  @override
  String get tenancyActiveBadge => 'Active';

  @override
  String tenancyRentDueDay(String rate, int day) {
    return '$rate · due day $day';
  }

  @override
  String get tenancyCheckingOutstanding => 'Checking outstanding bills…';

  @override
  String get tenancyAppliedOldestFirst =>
      'Applied to unpaid bills, oldest first.';

  @override
  String tenancyOutstandingAmount(String amount) {
    return 'Outstanding: $amount — oldest bills are covered first; any remainder is refund due.';
  }

  @override
  String get tenancyNoOutstanding =>
      'No outstanding bills — the full amount becomes refund due.';

  @override
  String get tenancyDefaultTitle => 'Tenant';

  @override
  String get tenancyPaymentTermsSectionTitle => 'Payment terms';

  @override
  String get tenancyNotRegisteredHint =>
      'The tenant has not registered an account yet. Address and ID can be added once they sign up.';

  @override
  String get tenancyEmailNotRegistered => 'Not registered yet';

  @override
  String get tenancyPhoneLabel => 'Phone';

  @override
  String get tenancyRentLabel => 'Rent';

  @override
  String get tenancyGracePeriodLabel => 'Grace period';

  @override
  String get tenancyGracePeriodNone => 'None';

  @override
  String tenancyDaysCount(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get tenancyPaymentMethodsLabel => 'Payment methods';

  @override
  String get tenancyLateRulesLabel => 'Late payment rules';

  @override
  String get tenancyPermanentAddressLabel => 'Permanent address';

  @override
  String get tenancyNotSet => 'Not set';

  @override
  String get tenancyIdLabel => 'ID';

  @override
  String get tenancyFormEditTitle => 'Edit tenant';

  @override
  String get tenancyFormAddTitle => 'Add tenant';

  @override
  String get tenancyNameLabel => 'Tenant name';

  @override
  String get tenancyRentFieldLabel => 'Monthly rent (₱)';

  @override
  String get tenancyAmountRequired => 'Amount is required';

  @override
  String get tenancyDueDayLabel => 'Rent due day';

  @override
  String get tenancyDueDayHelper => 'Day of the month (1–28)';

  @override
  String get tenancyDueDayValidator => 'Enter a day from 1 to 28';

  @override
  String get tenancyMoveInDateLabel => 'Move-in date';

  @override
  String get tenancyGracePeriodFieldLabel => 'Grace period (days)';

  @override
  String get tenancyGracePeriodHelper =>
      'Days after the due date before a bill counts as overdue';

  @override
  String get tenancyGraceDaysValidator => 'Enter a value from 0 to 30';

  @override
  String get tenancyAcceptedMethodsLabel =>
      'Accepted payment methods (optional)';

  @override
  String get tenancyAcceptedMethodsHint => 'e.g. GCash, cash';

  @override
  String get tenancyAcceptedMethodsValidator => 'Keep it under 300 characters';

  @override
  String get tenancyLateRulesFieldLabel => 'Late payment rules (optional)';

  @override
  String get tenancyLateRulesHint => 'e.g. 5% penalty after 7 days overdue';

  @override
  String get tenancyLateRulesValidator => 'Keep it under 500 characters';

  @override
  String get tenancyDepositLabel => 'Deposit held (₱, optional)';

  @override
  String get tenancyLeaveZeroHelper => 'Leave 0 if none';

  @override
  String get tenancyAdvanceLabel => 'Advance held (₱, optional)';

  @override
  String get tenancyInviteCodeNotice =>
      'An invite code will be generated for the tenant to create their account.';

  @override
  String get tenancyAddressIdTitle => 'Address & ID';

  @override
  String get tenancyIdentityIntro =>
      'These details are private — visible only to you. Use them for your own records (e.g. collected on paper at move-in).';

  @override
  String get tenancyAddressHint => 'e.g. 123 Mabini St, Quezon City';

  @override
  String get tenancyIdTypeLabel => 'ID type';

  @override
  String get tenancyIdTypeHint => 'e.g. Driver\'s License';

  @override
  String get tenancyIdNumberLabel => 'ID number';

  @override
  String get tenancyIdNumberHint => 'e.g. N01-23-456789';

  @override
  String get tenancyDetailsUpdatedSnack => 'Tenant details updated';

  @override
  String get tenancyStatementSectionTitle => 'Statement of account';

  @override
  String get tenancyViewStatementTitle => 'View statement';

  @override
  String get tenancyStatementSubtitle =>
      'A dated ledger of charges and payments, with PDF export.';

  @override
  String get tenancyStatementProTitle => 'Statements are a Pro feature';

  @override
  String get tenancyStatementProBody =>
      'Upgrade to Pro to generate a Statement of Account for each tenant, with a printable PDF.';

  @override
  String get tenancyRequestUpgradeButton => 'Request upgrade';

  @override
  String get guestSectionTitle => 'Guests';

  @override
  String get guestNoneYet => 'No guests added to this tenancy.';

  @override
  String guestRemoveConfirmTitle(String name) {
    return 'Remove $name?';
  }

  @override
  String get guestRemoveConfirmBody =>
      'The guest is removed, the room slot is freed, and the recurring guest fee stops on the next bill.';

  @override
  String guestRemovedSnack(String name) {
    return '$name removed';
  }

  @override
  String get guestFormEditTitle => 'Edit guest';

  @override
  String get guestFormAddTitle => 'Add guest';

  @override
  String get guestNameLabel => 'Guest name';

  @override
  String get guestFeeLabel => 'Monthly fee (₱, optional)';

  @override
  String get guestFeeHelperEdit =>
      'Updates the snapshotted fee for this guest.';

  @override
  String get guestFeeHelperAdd =>
      'Leave blank to use the room or house default.';

  @override
  String get inviteNoActiveCode => 'No active invite code';

  @override
  String inviteCopyCodeTitle(String code) {
    return 'Copy invite code ($code)';
  }

  @override
  String get inviteCodeCopied => 'Invite code copied';

  @override
  String get inviteGenerateNewTitle => 'Generate new invite code';

  @override
  String get inviteCancelAction => 'Cancel invitation';

  @override
  String inviteCancelConfirmTitle(String tenantName) {
    return 'Cancel invitation for $tenantName?';
  }

  @override
  String get inviteCancelConfirmBody =>
      'The invite code stops working and the slot is freed.';

  @override
  String get inviteCancelledSnack => 'Invitation cancelled';

  @override
  String inviteCodeForTitle(String tenantName) {
    return 'Invite code for $tenantName';
  }

  @override
  String inviteShareText(String date) {
    return 'Share this code with the tenant. They use it once to create their account. Expires $date.';
  }

  @override
  String get inviteDoneAction => 'Done';

  @override
  String get inviteCopyCodeButton => 'Copy code';

  @override
  String get transferRoomTitle => 'Transfer room';

  @override
  String get transferRoomSubtitle =>
      'Move to another room; rent is prorated by the date';

  @override
  String get transferPickRoomError => 'Pick the room to transfer into.';

  @override
  String transferConfirmTitle(String tenantName) {
    return 'Transfer $tenantName?';
  }

  @override
  String transferConfirmBody(
    String tenantName,
    String fromRoom,
    String toRoom,
    String date,
    String rate,
  ) {
    return 'Moves $tenantName from $fromRoom to $toRoom effective $date.\n\nBilling: that month\'\'s unpaid rent bill is replaced by a prorated close-out for $fromRoom and a prorated bill for $toRoom at $rate/month. Bills that already have accepted payments are never changed. Following months bill at the new rent.';
  }

  @override
  String get transferAction => 'Transfer';

  @override
  String transferSuccessSnack(String tenantName, String roomName) {
    return '$tenantName transferred to $roomName';
  }

  @override
  String transferBillsIssuedSuffix(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: ' · $count bills issued',
      one: ' · 1 bill issued',
    );
    return '$_temp0';
  }

  @override
  String transferCurrentlyInLabel(
    String tenantName,
    String roomName,
    String houseName,
    String rate,
  ) {
    return '$tenantName · currently in $roomName ($houseName) at $rate/month';
  }

  @override
  String transferRoomNameRate(String name, String rate) {
    return '$name · $rate/month';
  }

  @override
  String get transferNewRoomLabel => 'New room';

  @override
  String get transferCurrentRoomLabel => 'Current room';

  @override
  String transferRoomFullLabel(int occupied, int capacity) {
    return 'Full ($occupied/$capacity)';
  }

  @override
  String get transferEffectiveDateLabel => 'Effective date';

  @override
  String get transferNewRentLabel => 'New monthly rent (₱)';

  @override
  String get transferProratedNote =>
      'The old room is billed up to the day before the transfer; the new room from the transfer date — both prorated by days of use.';

  @override
  String get myRoomTitle => 'My room';

  @override
  String get myRoomEmptyTitle => 'No active room';

  @override
  String get myRoomEmptyBody =>
      'Your account is not linked to a room right now. Contact your boarding house owner.';

  @override
  String get myRoomTourWelcomeTitle => 'Welcome to StayNa';

  @override
  String get myRoomTourWelcomeBody =>
      'This is your room at a glance — rent, house, and when it\'s due.';

  @override
  String get myRoomTourLeaseTitle => 'Lease details';

  @override
  String get myRoomTourLeaseBody =>
      'Move-in date, deposit/advance held, and any payment terms your owner has set for you.';

  @override
  String get myRoomTourPoliciesTitle => 'House rules & visitor passes';

  @override
  String get myRoomTourPoliciesBody =>
      'Check the house rules and request permission for a visitor from here.';

  @override
  String get myRoomItemsSectionTitle => 'What\'s in your room';

  @override
  String get myRoomNoItems => 'No items listed for this room.';

  @override
  String get myRoomHouseRulesSubtitle => 'What applies in your house';

  @override
  String get myRoomVisitorPassesTitle => 'Visitor passes';

  @override
  String get myRoomVisitorPassesSubtitle => 'Request permission for a visitor';

  @override
  String get myRoomOrderTitle => 'Order food & supplies';

  @override
  String get myRoomOrderSubtitle => 'Browse available items';

  @override
  String get myRoomMyOrdersTitle => 'My orders';

  @override
  String get myRoomMyOrdersSubtitle => 'Track your order history';

  @override
  String myRoomDueBadge(String dueDay) {
    return 'Due $dueDay';
  }

  @override
  String get myRoomMonthlyRentLabel => 'Monthly rent';

  @override
  String get myRoomRoomSharingLabel => 'Room sharing';

  @override
  String myRoomSlotsOccupied(int occupied, int capacity) {
    return '$occupied of $capacity slots occupied';
  }

  @override
  String get myRoomDepositHeldLabel => 'Deposit held';

  @override
  String get myRoomAdvanceHeldLabel => 'Advance held';

  @override
  String get myRoomVacanciesSectionTitle => 'Other rooms available';

  @override
  String myRoomRatePerMonthShort(String rate) {
    return '$rate/mo';
  }

  @override
  String get myRoomTransferInterestNote =>
      'Interested in transferring? Talk to your owner.';

  @override
  String get ticketsNewTicketTitle => 'New ticket';

  @override
  String get ticketsCategoryLabel => 'Category';

  @override
  String get ticketsCategoryMaintenance => 'Maintenance';

  @override
  String get ticketsCategoryNeighbor => 'Neighbor / noise';

  @override
  String get ticketsCategoryBilling => 'Billing';

  @override
  String get ticketsCategoryOther => 'Other';

  @override
  String get ticketsStatusOpen => 'Open';

  @override
  String get ticketsStatusInProgress => 'In progress';

  @override
  String get ticketsStatusResolved => 'Resolved';

  @override
  String get ticketsTitleFieldLabel => 'Title';

  @override
  String get ticketsTitleFieldHint => 'e.g. Leaking faucet in the bathroom';

  @override
  String get ticketsTitleRequired => 'A title is required';

  @override
  String get ticketsDescriptionFieldLabel => 'Description';

  @override
  String get ticketsDescriptionFieldHint =>
      'What happened, since when, where exactly?';

  @override
  String get ticketsDescriptionRequired => 'A description is required';

  @override
  String ticketsPhotosLabel(int max) {
    return 'Photos (optional, up to $max)';
  }

  @override
  String get ticketsFileButton => 'File ticket';

  @override
  String get ticketsFiledSnackbar => 'Ticket filed — the owner was notified';

  @override
  String get ticketsVisitorPassesTooltip => 'Visitor passes';

  @override
  String get ticketsTourSearchTitle => 'Search the queue';

  @override
  String get ticketsTourSearchBody =>
      'Find a ticket by its title or the tenant who filed it.';

  @override
  String get ticketsTourFilterTitle => 'Active vs. resolved';

  @override
  String get ticketsTourFilterBody =>
      'Switch between tickets that still need attention and ones you\'ve closed out.';

  @override
  String get ticketsTourVisitorBody =>
      'Review visitor pass requests your tenants send in, right from here.';

  @override
  String get ticketsSearchHint => 'Search by title or tenant';

  @override
  String get ticketsFilterActive => 'Active';

  @override
  String ticketsFilterActiveCount(int count) {
    return 'Active ($count)';
  }

  @override
  String get ticketsFilterResolved => 'Resolved';

  @override
  String ticketsFilterResolvedCount(int count) {
    return 'Resolved ($count)';
  }

  @override
  String get ticketsEmptyActiveTitle => 'No active tickets';

  @override
  String get ticketsEmptyActiveBody =>
      'Issues your tenants report appear here.';

  @override
  String get ticketsEmptyResolvedTitle => 'No resolved tickets yet';

  @override
  String get ticketsEmptyResolvedBody => 'Tickets you resolve appear here.';

  @override
  String get ticketsNoMatchesBody => 'No tickets match your search.';

  @override
  String get ticketsEmptyTitle => 'No tickets yet';

  @override
  String get ticketsEmptyBody =>
      'Report maintenance issues, noise complaints or billing questions here.';

  @override
  String get ticketsTourFileTitle => 'File a ticket';

  @override
  String get ticketsTourFileBody =>
      'Report a maintenance issue, a noise complaint, or a billing question — your owner is notified right away.';

  @override
  String get ticketsTourTrackTitle => 'Track its status';

  @override
  String get ticketsTourTrackBody =>
      'Open tickets show up here and move from Open to In progress to Resolved — tap one to add photos or chat with your owner.';

  @override
  String get ticketsDetailTitle => 'Ticket';

  @override
  String get ticketsReopenedSnackbar => 'Ticket reopened';

  @override
  String get ticketsMarkedInProgressSnackbar => 'Marked in progress';

  @override
  String get ticketsResolvedSnackbar => 'Ticket resolved';

  @override
  String ticketsFiledOn(String date) {
    return 'Filed $date';
  }

  @override
  String get ticketsCommentsHeader => 'Comments';

  @override
  String get ticketsNoCommentsOwner =>
      'No comments yet — reply to keep the tenant posted.';

  @override
  String get ticketsNoCommentsTenant =>
      'No comments yet — the owner will reply here.';

  @override
  String ticketsAuthorOwnerSuffix(String name) {
    return '$name · Owner';
  }

  @override
  String get ticketsCommentHint => 'Add a comment…';

  @override
  String get ticketsSendTooltip => 'Send';

  @override
  String get ticketsStartProgressButton => 'Start progress';

  @override
  String get ticketsMarkResolvedButton => 'Mark resolved';

  @override
  String get ticketsReopenButton => 'Reopen ticket';

  @override
  String get houseRulesTitle => 'House rules';

  @override
  String get houseRulesAddButton => 'Add rule';

  @override
  String get houseRulesEmptyTitle => 'No rules yet';

  @override
  String get houseRulesEmptyArchivedBody =>
      'This house has no rules on record.';

  @override
  String get houseRulesEmptyBody =>
      'Write down your house rules — curfew, visitors, noise — so tenants know what applies.';

  @override
  String get houseRulesDeleteConfirmTitle => 'Delete rule?';

  @override
  String houseRulesDeleteConfirmBody(String title) {
    return '\"$title\" will be removed for all tenants of this house.';
  }

  @override
  String get houseRulesDeletedSnackbar => 'Rule deleted';

  @override
  String get houseRulesEditTitle => 'Edit rule';

  @override
  String get houseRulesTitleFieldLabel => 'Title';

  @override
  String get houseRulesTitleFieldHint => 'e.g. Quiet hours';

  @override
  String get houseRulesRequiredValidator => 'Required';

  @override
  String houseRulesMaxLengthError(int max) {
    return 'Keep it under $max characters';
  }

  @override
  String get houseRulesBodyFieldLabel => 'Rule';

  @override
  String get houseRulesBodyFieldHint =>
      'e.g. No loud music or noise from 10 PM to 6 AM.';

  @override
  String get houseRulesAddedSnackbar => 'Rule added';

  @override
  String get houseRulesUpdatedSnackbar => 'Rule updated';

  @override
  String get houseRulesTenantEmptyTitle => 'No house rules';

  @override
  String get houseRulesTenantEmptyBody =>
      'Your boarding house has not published any rules yet.';

  @override
  String get houseRulesAcknowledgeConfirmTitle => 'Acknowledge house rules?';

  @override
  String get houseRulesAcknowledgeConfirmBody =>
      'You confirm that you have read and understood the house rules above. Your owner will be notified.';

  @override
  String get houseRulesAcknowledgeButton => 'Acknowledge';

  @override
  String get houseRulesAcknowledgedSnackbar => 'House rules acknowledged';

  @override
  String houseRulesAcknowledgedOn(String date) {
    return 'Acknowledged on $date';
  }

  @override
  String get houseRulesAcknowledgeCaption =>
      'Confirm that you have read and understood these rules.';

  @override
  String get visitorPassRequestTitle => 'Request visitor pass';

  @override
  String get visitorPassRequestedSnackbar =>
      'Visitor pass requested — the owner was notified';

  @override
  String get visitorPassNameFieldLabel => 'Visitor name';

  @override
  String get visitorPassNameFieldHint => 'e.g. Maria Santos';

  @override
  String get visitorPassNameRequired => 'A visitor name is required';

  @override
  String get visitorPassDateLabel => 'Visit date';

  @override
  String get visitorPassDurationFieldLabel => 'Duration (days)';

  @override
  String visitorPassDurationHelper(int max) {
    return 'Up to $max days';
  }

  @override
  String visitorPassDurationRangeError(int max) {
    return 'Enter 1–$max days';
  }

  @override
  String get visitorPassNoteFieldLabel => 'Note (optional)';

  @override
  String get visitorPassNoteFieldHint =>
      'e.g. My cousin visiting for the fiesta';

  @override
  String get visitorPassRequestButton => 'Request pass';

  @override
  String get visitorPassesTitle => 'Visitor passes';

  @override
  String get visitorPassFilterPending => 'Pending';

  @override
  String visitorPassFilterPendingCount(int count) {
    return 'Pending ($count)';
  }

  @override
  String get visitorPassFilterDecided => 'Decided';

  @override
  String visitorPassFilterDecidedCount(int count) {
    return 'Decided ($count)';
  }

  @override
  String get visitorPassEmptyPendingTitle => 'No pending visitor passes';

  @override
  String get visitorPassEmptyPendingBody =>
      'Visitor passes your tenants request appear here for your review.';

  @override
  String get visitorPassEmptyDecidedTitle => 'No decided visitor passes yet';

  @override
  String get visitorPassEmptyDecidedBody =>
      'Approved, denied and cancelled passes appear here.';

  @override
  String get visitorPassNounPlural => 'visitor passes';

  @override
  String get visitorPassApproveConfirmTitle => 'Approve visitor pass?';

  @override
  String get visitorPassDefaultTenantLabel => 'your tenant';

  @override
  String visitorPassApproveConfirmBody(
    String visitor,
    String tenant,
    String date,
    String duration,
  ) {
    return 'Allow $visitor to visit $tenant on $date for $duration. The tenant is notified.';
  }

  @override
  String get visitorPassApproveButton => 'Approve';

  @override
  String get visitorPassApprovedSnackbar => 'Visitor pass approved';

  @override
  String get visitorPassDenyNoteLabel => 'Why is this pass denied? (optional)';

  @override
  String get visitorPassDenyNoteHint => 'e.g. House is full that weekend';

  @override
  String get visitorPassDenyButton => 'Deny pass';

  @override
  String get visitorPassDenyEllipsisButton => 'Deny…';

  @override
  String get visitorPassDeniedSnackbar => 'Visitor pass denied';

  @override
  String visitorPassVisitSummary(String date, String duration) {
    return 'Visit $date · $duration';
  }

  @override
  String visitorPassRequestedBy(String tenant) {
    return 'Requested by $tenant';
  }

  @override
  String visitorPassDeniedNotePrefix(String note) {
    return 'Denied: $note';
  }

  @override
  String visitorPassDurationDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get visitorPassKeepButton => 'Keep';

  @override
  String get visitorPassCancelConfirmTitle => 'Cancel visitor pass?';

  @override
  String get visitorPassCancelConfirmBody => 'This request will be withdrawn.';

  @override
  String get visitorPassCancelButton => 'Cancel pass';

  @override
  String get visitorPassCancelledSnackbar => 'Visitor pass cancelled';

  @override
  String get visitorPassEmptyTitle => 'No visitor passes yet';

  @override
  String get visitorPassEmptyBody =>
      'Request permission for a short-stay visitor — the owner approves or denies it.';

  @override
  String get visitorPassStatusPending => 'Pending';

  @override
  String get visitorPassStatusApproved => 'Approved';

  @override
  String get visitorPassStatusDenied => 'Denied';

  @override
  String get visitorPassStatusCancelled => 'Cancelled';

  @override
  String get dashboardSectionYourPlan => 'Your plan';

  @override
  String get dashboardSectionUsage => 'Usage';

  @override
  String get dashboardAddFirstHouseHint =>
      'Add your first boarding house from the Rooms tab to get started.';

  @override
  String get dashboardActiveHousesLabel => 'Active houses';

  @override
  String get dashboardLockedBadge => 'Locked';

  @override
  String get dashboardRoomsLabel => 'Rooms';

  @override
  String dashboardRoomName(String name) {
    return 'Room $name';
  }

  @override
  String get dashboardOccupiedLabel => 'Occupied';

  @override
  String get dashboardLockTooltip => 'Lock';

  @override
  String get dashboardUnlockTooltip => 'Unlock';

  @override
  String dashboardUsedUnlimited(int used) {
    return '$used · Unlimited';
  }

  @override
  String dashboardUsedOfCap(int used, int cap) {
    return '$used / $cap';
  }

  @override
  String get dashboardSectionThisMonth => 'This month';

  @override
  String get dashboardCollectedLabel => 'Collected';

  @override
  String get dashboardOutstandingLabel => 'Outstanding';

  @override
  String get dashboardActiveTenantsLabel => 'Active tenants';

  @override
  String get dashboardSectionReports => 'Reports';

  @override
  String get dashboardSectionNeedsAttention => 'Needs attention';

  @override
  String get dashboardOccupancyLabel => 'Occupancy';

  @override
  String get dashboardRevenueChartTitle => 'Revenue · last 6 months';

  @override
  String get dashboardPaymentsToReviewLabel => 'Payments to review';

  @override
  String get dashboardOverdueBillsLabel => 'Overdue bills';

  @override
  String get dashboardOpenTicketsLabel => 'Open tickets';

  @override
  String get dashboardAllCaughtUpMessage =>
      'All caught up — nothing needs your attention.';

  @override
  String dashboardAttentionCountAndAmount(int count, String amount) {
    return '$count · $amount';
  }

  @override
  String get subscriptionTierFree => 'Free';

  @override
  String get subscriptionTierStandard => 'Standard';

  @override
  String get subscriptionTierPro => 'Pro';

  @override
  String get subscriptionPriceFree => 'Free';

  @override
  String get subscriptionPriceStandard => '₱99 / month';

  @override
  String get subscriptionPricePro => '₱299 / month';

  @override
  String get subscriptionAllowanceFree => 'Up to 1 house, 5 rooms per house';

  @override
  String get subscriptionAllowanceStandard => 'Up to 5 houses, unlimited rooms';

  @override
  String get subscriptionAllowancePro => 'Unlimited houses and rooms';

  @override
  String get subscriptionCurrentPlanLabel => 'Current plan';

  @override
  String get subscriptionTopTierBadge => 'Top tier';

  @override
  String subscriptionCancelsOnDate(String date) {
    return 'Cancels on $date — drops to Free';
  }

  @override
  String get subscriptionCancelsAtNextBilling =>
      'Cancels at your next billing check — drops to Free';

  @override
  String subscriptionPaidThrough(String date) {
    return 'Paid through $date';
  }

  @override
  String get subscriptionManagePlanButton => 'Manage plan';

  @override
  String get subscriptionRequestUpgradeAction => 'Request upgrade';

  @override
  String get subscriptionDowngradePlanAction => 'Downgrade plan';

  @override
  String get subscriptionResumeAction => 'Resume subscription';

  @override
  String get subscriptionCancelAction => 'Cancel subscription';

  @override
  String get subscriptionCancelConfirmTitle => 'Cancel subscription?';

  @override
  String get subscriptionKeepAction => 'Keep subscription';

  @override
  String get subscriptionNextBillingCheck => 'your next billing check';

  @override
  String subscriptionCancelDialogBody(String when) {
    return 'You\'ll drop to the Free plan on $when. Free allows up to 1 house and 5 rooms — vacant houses/rooms over that limit will be locked automatically. Occupied ones stay, but you won\'t be able to add more until you upgrade again.';
  }

  @override
  String get subscriptionResumedSnack => 'Subscription resumed';

  @override
  String subscriptionSetToCancelOn(String when) {
    return 'Subscription set to cancel on $when';
  }

  @override
  String get subscriptionOverPlanLimitTitle => 'You\'re over your plan limit';

  @override
  String get subscriptionNeedMoreRoomTitle => 'Need more room?';

  @override
  String subscriptionOverLimitBody(String tier) {
    return 'You\'re over your $tier limit. Lock unused houses or rooms below to fit your plan, or upgrade for more.';
  }

  @override
  String get subscriptionUpgradeUpsellBody =>
      'Upgrade for more boarding houses and rooms as you grow.';

  @override
  String get subscriptionSeePlansPricing => 'See plans & pricing';

  @override
  String get subscriptionRequestDowngradeTitle => 'Request downgrade';

  @override
  String subscriptionAlreadyLowestBody(String tier) {
    return 'You\'re already on the $tier plan — the lowest tier, so there\'s nothing to downgrade to.';
  }

  @override
  String subscriptionAlreadyHighestBody(String tier) {
    return 'You\'re already on the $tier plan — the highest tier, so there\'s nothing to upgrade to.';
  }

  @override
  String subscriptionPickLowerTierBody(String tier) {
    return 'You\'re currently on the $tier plan. Pick a lower tier — an admin will confirm and handle the change with you.';
  }

  @override
  String subscriptionPickHigherTierBody(String tier) {
    return 'You\'re currently on the $tier plan. Pick a higher tier — an admin will confirm and arrange payment with you.';
  }

  @override
  String get subscriptionNoteLabel => 'Note (optional)';

  @override
  String get subscriptionDowngradeNoteHint => 'e.g. Scaling back to one house.';

  @override
  String get subscriptionUpgradeNoteHint =>
      'e.g. Expanding to a second house next month.';

  @override
  String subscriptionRequestTierButton(String tier) {
    return 'Request $tier';
  }

  @override
  String get subscriptionDowngradeRequestSentSnack =>
      'Downgrade request sent. We\'ll be in touch to arrange it.';

  @override
  String get subscriptionUpgradeRequestSentSnack =>
      'Upgrade request sent. We\'ll be in touch to arrange payment.';

  @override
  String get reportsArrearsAgingTitle => 'Arrears aging';

  @override
  String get reportsRevenueReportTitle => 'Revenue report';

  @override
  String get reportsPnlTitle => 'Profit & loss';

  @override
  String get reportsExportTooltip => 'Export';

  @override
  String get reportsExportAsPdf => 'Export as PDF';

  @override
  String get reportsExportAsCsv => 'Export as CSV';

  @override
  String get reportsExportAsXlsx => 'Export as XLSX';

  @override
  String get reportsPreparingExport => 'Preparing export…';

  @override
  String get reportsSectionMonthlyBreakdown => 'Monthly breakdown';

  @override
  String get reportsSectionByHouse => 'By house';

  @override
  String get reportsPreset3Months => '3 months';

  @override
  String get reportsPreset6Months => '6 months';

  @override
  String get reportsPreset12Months => '12 months';

  @override
  String get reportsPresetCustom => 'Custom';

  @override
  String get reportsHouseFilterLabel => 'House';

  @override
  String get reportsAllHousesOption => 'All houses';

  @override
  String get reportsMonthJan => 'Jan';

  @override
  String get reportsMonthFeb => 'Feb';

  @override
  String get reportsMonthMar => 'Mar';

  @override
  String get reportsMonthApr => 'Apr';

  @override
  String get reportsMonthMay => 'May';

  @override
  String get reportsMonthJun => 'Jun';

  @override
  String get reportsMonthJul => 'Jul';

  @override
  String get reportsMonthAug => 'Aug';

  @override
  String get reportsMonthSep => 'Sep';

  @override
  String get reportsMonthOct => 'Oct';

  @override
  String get reportsMonthNov => 'Nov';

  @override
  String get reportsMonthDec => 'Dec';

  @override
  String get arrearsEmptyTitle => 'No arrears';

  @override
  String get arrearsEmptyMessage =>
      'Everyone\'s paid up — no overdue balances.';

  @override
  String arrearsTotalOverdue(String amount) {
    return 'Total overdue $amount';
  }

  @override
  String get arrearsBucket0to30 => '0–30';

  @override
  String get arrearsBucket31to60 => '31–60';

  @override
  String get arrearsBucket61to90 => '61–90';

  @override
  String get arrearsBucket90plus => '90+';

  @override
  String arrearsHouseOverdue(String amount) {
    return 'Overdue $amount';
  }

  @override
  String get arrearsUnclaimedTenancy => 'Unclaimed tenancy';

  @override
  String get arrearsMovedOutBadge => 'Moved out';

  @override
  String arrearsOwesAmount(String amount) {
    return 'Owes $amount';
  }

  @override
  String arrearsBillDue(String type, String date) {
    return '$type · due $date';
  }

  @override
  String get arrearsBucket90Suffix => ' · 90+';

  @override
  String get pnlEmptyTitle => 'No activity yet';

  @override
  String get pnlEmptyMessage =>
      'Revenue and expenses in this range will show up here.';

  @override
  String get pnlKpiRevenue => 'Revenue';

  @override
  String get pnlKpiExpenses => 'Expenses';

  @override
  String get pnlKpiNet => 'Net';

  @override
  String pnlMonthRevenueExpenses(String revenue, String expenses) {
    return 'Revenue $revenue · Expenses $expenses';
  }

  @override
  String pnlHouseNet(String amount) {
    return 'Net $amount';
  }

  @override
  String get revenueEmptyTitle => 'No revenue yet';

  @override
  String get revenueEmptyMessage =>
      'Accepted payments in this range will show up here.';

  @override
  String get revenueKpiTotalRevenue => 'Total revenue';

  @override
  String get revenueKpiAvgOccupancy => 'Avg occupancy';

  @override
  String get revenueEmailMonthlyToggleTitle => 'Email me monthly reports';

  @override
  String get revenueEmailMonthlyToggleSubtitle =>
      'Revenue + arrears spreadsheets on the 1st of each month';

  @override
  String revenueOccupiedPercent(int percent) {
    return '$percent% occupied';
  }

  @override
  String revenueHouseTotal(String amount) {
    return 'Total $amount';
  }

  @override
  String get expensesEditTitle => 'Edit expense';

  @override
  String get expensesNewTitle => 'New expense';

  @override
  String get expensesAmountLabel => 'Amount (₱)';

  @override
  String get expensesAmountInvalid => 'Enter a valid amount';

  @override
  String get expensesCategoryLabel => 'Category';

  @override
  String get expensesCategoryRepairs => 'Repairs';

  @override
  String get expensesCategoryUtilities => 'Utilities';

  @override
  String get expensesCategorySupplies => 'Supplies';

  @override
  String get expensesCategoryTaxes => 'Taxes';

  @override
  String get expensesCategoryOther => 'Other';

  @override
  String get expensesDateIncurredLabel => 'Date incurred';

  @override
  String get expensesNoteLabel => 'Note (optional)';

  @override
  String get expensesNoteHint => 'e.g. Plumber — bathroom leak';

  @override
  String get expensesNoteTooLong => 'Keep it under 500 characters';

  @override
  String get expensesUpdatedSnack => 'Expense updated';

  @override
  String get expensesAddedSnack => 'Expense added';

  @override
  String get expensesAddButton => 'Add expense';

  @override
  String get expensesTitle => 'Expenses';

  @override
  String get expensesEmptyTitle => 'No expenses yet';

  @override
  String get expensesEmptyArchivedMessage =>
      'This house has no expenses on record.';

  @override
  String get expensesEmptyMessage =>
      'Log repairs, utilities, supplies and other house costs here to track them against revenue.';

  @override
  String get expensesAllFilterChip => 'All';

  @override
  String get expensesDeleteTitle => 'Delete expense?';

  @override
  String expensesDeleteBody(String category, String amount) {
    return 'This will permanently remove this $category expense of $amount.';
  }

  @override
  String get expensesDeletedSnack => 'Expense deleted';

  @override
  String get expensesNounPlural => 'expenses';

  @override
  String get catalogTitle => 'Catalog';

  @override
  String get catalogOrderTitle => 'Order';

  @override
  String get catalogAddItem => 'Add item';

  @override
  String get catalogOwnerEmptyTitle => 'No items yet';

  @override
  String get catalogOwnerEmptyBody =>
      'Add water, food, or load that tenants can order.';

  @override
  String get catalogArchiveConfirmTitle => 'Archive item?';

  @override
  String catalogArchiveConfirmBody(String name) {
    return '\"$name\" will be hidden from tenants. Existing orders keep their record.';
  }

  @override
  String get catalogArchiveAction => 'Archive';

  @override
  String get catalogPromoBadge => 'Promo';

  @override
  String get catalogPromoScheduledBadge => 'Promo scheduled';

  @override
  String catalogPriceWasPrice(String effectivePrice, String price) {
    return '$effectivePrice (was $price)';
  }

  @override
  String get catalogOutOfStock => 'Out of stock';

  @override
  String catalogStockCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count in stock',
      one: '1 in stock',
    );
    return '$_temp0';
  }

  @override
  String catalogStockLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count left',
      one: '1 left',
    );
    return '$_temp0';
  }

  @override
  String get catalogTenantEmptyTitle => 'Nothing available';

  @override
  String get catalogTenantEmptyBody =>
      'Your landlord hasn\'t listed any items yet.';

  @override
  String get catalogAddToCart => 'Add';

  @override
  String get catalogEditItemTitle => 'Edit item';

  @override
  String get catalogNameHint => 'e.g. Mineral water 500ml';

  @override
  String get catalogFieldRequired => 'Required';

  @override
  String get catalogPriceLabel => 'Price';

  @override
  String get catalogInvalidPriceError => 'Enter a valid price';

  @override
  String get catalogPriceMustBePositive => 'Must be greater than zero';

  @override
  String get catalogCategoryLabel => 'Category (optional)';

  @override
  String get catalogCategoryHint => 'e.g. Food, Load, Water';

  @override
  String get catalogStockCountLabel => 'Stock count (optional)';

  @override
  String get catalogStockCountHint => 'e.g. 20';

  @override
  String get catalogStockCountHelper => 'Leave empty for unlimited';

  @override
  String get catalogStockCountInvalid => 'Enter a whole number, 0 or more';

  @override
  String get catalogPromoPriceLabel => 'Promo price (optional)';

  @override
  String get catalogPromoPriceHelper => 'Leave empty for no promo';

  @override
  String get catalogPromoPriceTooHigh => 'Must be less than the regular price';

  @override
  String get catalogPromoStartsLabel => 'Promo starts (optional)';

  @override
  String get catalogPromoEndsLabel => 'Promo ends (optional)';

  @override
  String get catalogClearDate => 'Clear';

  @override
  String get catalogSaveChanges => 'Save changes';

  @override
  String cartReviewButton(int count, String total) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '$count item',
    );
    return 'Review · $_temp0 · $total';
  }

  @override
  String get cartTitle => 'Your order';

  @override
  String get cartNoteLabel => 'Note (optional)';

  @override
  String get cartDeliveryTimeLabel => 'Delivery time (optional)';

  @override
  String get orderNoneOption => 'None';

  @override
  String get orderSlotMorning => 'Morning';

  @override
  String get orderSlotAfternoon => 'Afternoon';

  @override
  String get orderSlotEvening => 'Evening';

  @override
  String get orderPlaceButton => 'Place order';

  @override
  String get orderMyOrdersTitle => 'My orders';

  @override
  String get orderOwnerListTitle => 'Orders';

  @override
  String orderPendingBanner(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count awaiting confirmation',
      one: '1 awaiting confirmation',
    );
    return '$_temp0';
  }

  @override
  String get orderEmptyTitle => 'No orders yet';

  @override
  String get orderOwnerEmptyBody =>
      'Orders from your tenants will appear here.';

  @override
  String get orderTenantEmptyBody =>
      'Place an order from the catalog and track it here.';

  @override
  String get orderConfirmTitle => 'Confirm order?';

  @override
  String orderConfirmBody(String amount) {
    return 'A bill for $amount will be created for the tenant.';
  }

  @override
  String get orderConfirmAction => 'Confirm';

  @override
  String get orderDeclineTitle => 'Decline order?';

  @override
  String get orderDeclineReasonLabel => 'Reason (optional)';

  @override
  String get orderDeclineAction => 'Decline';

  @override
  String get orderCancelTitle => 'Cancel order?';

  @override
  String orderCancelBody(String amount) {
    return 'This voids the linked bill ($amount). This cannot be undone.';
  }

  @override
  String get orderCancelAction => 'Cancel order';

  @override
  String get orderCancelWithdrawBody => 'This request will be withdrawn.';

  @override
  String get orderCancelKeepAction => 'Keep';

  @override
  String get orderRefundConfirmTitle => 'Refund order?';

  @override
  String get orderRefundConfirmBody =>
      'The order will be marked refunded and its unpaid bill voided. If the tenant already paid, you still owe them that amount back.';

  @override
  String get orderRefundConfirmAction => 'Refund order';

  @override
  String get orderRefundAction => 'Refund';

  @override
  String orderRefundedWithDueSnack(String amount) {
    return 'Order refunded — $amount due back to tenant';
  }

  @override
  String get orderRefundedSnack => 'Order refunded';

  @override
  String orderNoteLabel(String note) {
    return 'Note: $note';
  }

  @override
  String orderRequestedLabel(String slot) {
    return 'Requested: $slot';
  }

  @override
  String orderTotalLabel(String amount) {
    return 'Total $amount';
  }

  @override
  String get orderMarkDeliveredAction => 'Mark delivered';

  @override
  String orderDeclineReasonDisplay(String reason) {
    return 'Reason: $reason';
  }

  @override
  String orderDeclinedReasonDisplay(String reason) {
    return 'Declined: $reason';
  }

  @override
  String get orderPayAction => 'Pay';

  @override
  String get orderNoActiveRoomTitle => 'No active room';

  @override
  String get orderNoActiveRoomBody =>
      'Your account is not linked to a room right now. Contact your boarding house owner.';

  @override
  String get orderStatusPending => 'Pending';

  @override
  String get orderStatusConfirmed => 'Confirmed';

  @override
  String get orderStatusFulfilled => 'Delivered';

  @override
  String get orderStatusDeclined => 'Declined';

  @override
  String get orderStatusCancelled => 'Cancelled';

  @override
  String get orderStatusRefunded => 'Refunded';

  @override
  String get billTemplatesTitle => 'Recurring charges';

  @override
  String get billTemplatesAddAction => 'Add template';

  @override
  String get billTemplatesEmptyTitle => 'No recurring charges yet';

  @override
  String get billTemplatesEmptyArchivedBody =>
      'This house has no recurring charges on record.';

  @override
  String get billTemplatesEmptyBody =>
      'Set up electricity, water or wifi once and StayNa bills it automatically every month.';

  @override
  String get billTemplatesDeactivateTitle => 'Deactivate template?';

  @override
  String get billTemplatesReactivateTitle => 'Reactivate template?';

  @override
  String billTemplatesDeactivateBody(String description) {
    return '\"$description\" will stop generating bills. Already-issued bills are untouched.';
  }

  @override
  String billTemplatesReactivateBody(String description) {
    return '\"$description\" will resume generating bills every month.';
  }

  @override
  String get billTemplatesDeactivateAction => 'Deactivate';

  @override
  String get billTemplatesReactivateAction => 'Reactivate';

  @override
  String get billTemplatesDeactivatedSnack => 'Template deactivated';

  @override
  String get billTemplatesReactivatedSnack => 'Template reactivated';

  @override
  String get billTemplatesWholeHouse => 'Whole house';

  @override
  String get billTemplatesSingleTenant => 'Single tenant';

  @override
  String get billTemplatesActiveStatus => 'Active';

  @override
  String get billTemplatesInactiveStatus => 'Inactive';

  @override
  String get billTemplatesChooseTenantError =>
      'Choose a tenant for this template';

  @override
  String get billTemplatesEditTitle => 'Edit recurring charge';

  @override
  String get billTemplatesNewTitle => 'New recurring charge';

  @override
  String get billTemplatesNameHint => 'e.g. Electricity';

  @override
  String get billTemplatesFieldRequired => 'Required';

  @override
  String get billTemplatesNameTooLong => 'Keep it under 200 characters';

  @override
  String get billTemplatesAmountLabel => 'Amount (₱)';

  @override
  String get billTemplatesInvalidAmount => 'Enter a valid amount';

  @override
  String get billTemplatesDueDayLabel => 'Due day';

  @override
  String get billTemplatesDueDayHelper =>
      'Day of the month the generated bill falls due (1–28)';

  @override
  String get billTemplatesDueDayInvalid => 'Enter a day from 1 to 28';

  @override
  String get billTemplatesScopeLabel => 'Scope';

  @override
  String get billTemplatesWholeHouseDesc =>
      'Whole house — bills every active tenant each period.';

  @override
  String get billTemplatesSingleTenantFixedDesc =>
      'A single tenant — fixed at creation, cannot be changed.';

  @override
  String get billTemplatesSaveChanges => 'Save changes';

  @override
  String get billTemplatesUpdatedSnack => 'Template updated';

  @override
  String get billTemplatesAddedSnack => 'Template added';

  @override
  String get billTemplatesWholeHouseHint =>
      'Bills every active tenant each period.';

  @override
  String get billTemplatesSingleTenantHint =>
      'Bills only the tenant you pick below.';

  @override
  String get billTemplatesNoActiveTenants => 'No active tenants in this house.';

  @override
  String get billTemplatesTenantLabel => 'Tenant';

  @override
  String get faqTitle => 'FAQs';

  @override
  String get faqQ1 => 'How does a tenant join a boarding house?';

  @override
  String get faqA1 =>
      'Owners create an invite when adding a tenant to a room — a one-time code with an expiry date, shown in a copyable dialog. The tenant enters that code on the registration screen, along with their name, email, and password, to activate their account and link it to the room.';

  @override
  String get faqQ2 => 'How do I submit a rent payment?';

  @override
  String get faqA2 =>
      'Open the bill from Bills and tap Submit payment. Enter the amount paid and attach a photo of your receipt or deposit slip — a proof photo is required. Partial payments are allowed; if you pay more than the remaining balance, the extra still needs your owner\'s approval. The payment shows as Pending review until your owner decides.';

  @override
  String get faqQ3 =>
      'Why is my payment still pending, or why was it rejected?';

  @override
  String get faqA3 =>
      'Every submitted payment waits for your owner to check the proof before it posts to the bill. If it\'s rejected, the reason your owner gave appears right on the payment row so you know what to fix before resubmitting.';

  @override
  String get faqQ4 => 'How do I get a receipt for a payment?';

  @override
  String get faqA4 =>
      'Once your owner accepts a payment, a receipt icon appears on that payment\'s row in the bill detail — tap it to generate and share a PDF receipt.';

  @override
  String get faqQ5 => 'Can I see a full statement of my account?';

  @override
  String get faqA5 =>
      'Tap the document icon at the top of Bills for your Statement of Account — a dated ledger of every charge and payment, with a PDF export. It\'s available when your owner is on the Pro plan.';

  @override
  String get faqQ6 =>
      'How do I report a maintenance issue or ask a billing question?';

  @override
  String get faqA6 =>
      'Tap + on Tickets, pick a category, add a title and description, and optionally attach up to 3 photos. Your owner is notified and can reply on the same thread — track it from Open to In progress to Resolved.';

  @override
  String get faqQ7 => 'Who adds guests staying with me, and is there a fee?';

  @override
  String get faqA7 =>
      'Your owner adds guests against your tenancy — a name, an optional photo, and usually a monthly fee added to your room. If you need a guest added or removed, ask your owner; it isn\'t self-service.';

  @override
  String get faqQ8 => 'How do I review a submitted payment?';

  @override
  String get faqA8 =>
      'Open it from the Payments tab\'s Pending list. Accept posts it to the bill\'s ledger and notifies the tenant; Reject requires a reason, which the tenant then sees on their end.';

  @override
  String get faqQ9 => 'How do I move a tenant to a different room?';

  @override
  String get faqA9 =>
      'Open the tenant\'s detail and choose Transfer room, then pick the new room and an effective date. The old room gets a prorated close-out bill and the new room a prorated bill at its rate — bills that already have accepted payments are never touched.';

  @override
  String get faqQ10 => 'How does moving a tenant out work?';

  @override
  String get faqA10 =>
      'From the tenant\'s detail, use the move-out action. You can apply any deposit or advance held toward outstanding bills and add a note; the room slot frees up immediately and the tenancy is archived with its history kept.';

  @override
  String get faqQ11 => 'Can I cancel or correct a bill after issuing it?';

  @override
  String get faqA11 =>
      'Yes — void it from the bill detail with a reason the tenant will see. Any accepted payments on that bill are removed from the tenant\'s ledger and statements; pending ones are auto-rejected and the tenant is notified.';

  @override
  String get faqQ12 =>
      'Where do I set grace periods, accepted payment methods, or late-payment rules?';

  @override
  String get faqA12 =>
      'On each tenant\'s detail screen, under Payment terms. Whatever you set there — grace period, accepted methods, late rules — also shows to that tenant on their own My Room screen.';

  @override
  String get updateGateBannerBody => 'A new version of StayNa is available.';

  @override
  String get updateGateLaterAction => 'Later';

  @override
  String get updateGateUpdateAction => 'Update';

  @override
  String get updateGateRequiredTitle => 'Update required';

  @override
  String get updateGateRequiredBody =>
      'This version of StayNa is no longer supported. Please update to the latest version to continue.';

  @override
  String get updateGateGetUpdateAction => 'Get the update';

  @override
  String get updateGateInstallFallback =>
      'Install the latest version from where you got the app.';

  @override
  String get languageTitle => 'Language';

  @override
  String get languageSystemDefault => 'System default';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageFilipino => 'Filipino';

  @override
  String get commonErrorTitle => 'Something went wrong';

  @override
  String get commonShow => 'Show';

  @override
  String get commonHide => 'Hide';

  @override
  String get welcomeTitle => 'Bahay, organisado.';

  @override
  String get welcomeHaveInviteCode => 'I have an invite code';

  @override
  String get welcomeFootnote =>
      'Owners get their login from the StayNa team. Tenants join with a code from their owner.';

  @override
  String get loginTitle => 'Welcome back';

  @override
  String get loginSubtitle => 'Log in to your boarding house.';

  @override
  String get loginPasswordHint => 'Your password';

  @override
  String get expensesTotalLabel => 'Total spent';

  @override
  String expensesTotalNote(String count) {
    return '$count expenses listed';
  }

  @override
  String get imageUnavailable => 'This photo could not be loaded.';

  @override
  String get catalogIntro => 'Tenants can order what is switched on.';

  @override
  String get catalogSwipeHint =>
      'Swipe a row right to edit it, left to archive it.';

  @override
  String get catalogItemNotFoundTitle => 'Item not found';

  @override
  String get catalogItemNotFoundMessage =>
      'It may have been archived. Open it from the catalog.';

  @override
  String get houseRulesSwipeHint =>
      'Swipe a rule right to edit it, left to delete it.';

  @override
  String get billTemplatesNotFoundTitle => 'Recurring charge not found';

  @override
  String get billTemplatesNotFoundMessage =>
      'Open it from the recurring charges list.';

  @override
  String get expensesNotFoundTitle => 'Expense not found';

  @override
  String get expensesNotFoundMessage =>
      'It may have been deleted. Open it from the expenses list.';

  @override
  String get orderTotalWord => 'Total';

  @override
  String get dashboardCollectedThisMonthLabel => 'Collected this month';

  @override
  String dashboardPaymentsToReviewCount(String count) {
    return 'Payments to review: $count';
  }

  @override
  String get dashboardReviewAction => 'Review';

  @override
  String dashboardOccupiedOfCapacity(String occupied, String capacity) {
    return '$occupied of $capacity';
  }

  @override
  String get arrearsTotalOverdueLabel => 'Total overdue';

  @override
  String arrearsBucketDays(String range) {
    return '$range days';
  }

  @override
  String get billsTicketLeftToPay => 'Left to pay';

  @override
  String billsTicketPaidCaption(String amount) {
    return '$amount paid';
  }

  @override
  String billsTicketOfTotal(String amount) {
    return 'of $amount';
  }

  @override
  String get billsTicketDueLabel => 'Due';

  @override
  String get billsTicketBilledLabel => 'Billed';

  @override
  String billsTicketPaymentsCount(String count) {
    return 'Payments: $count';
  }

  @override
  String tenancyRentHeroNote(String dueDay, String date) {
    return 'monthly, due $dueDay · moved in $date';
  }

  @override
  String get tenancyStatementButton => 'Statement';

  @override
  String roomsHeroNote(String occupancy) {
    return 'monthly · $occupancy';
  }

  @override
  String get profileReplayTour => 'Replay app tour';

  @override
  String get profileReplayTourSubtitle =>
      'Show the guided tips again on each screen';

  @override
  String get profileTourReset =>
      'Tour reset. It will show again as you revisit each screen.';

  @override
  String get appearanceBrightness => 'Brightness';

  @override
  String get appearanceLight => 'Light';

  @override
  String get appearanceSystem => 'System';

  @override
  String get appearanceDark => 'Dark';

  @override
  String get appearanceTheme => 'Theme';

  @override
  String get appearanceAccent => 'Accent colour';

  @override
  String appearanceAccentSwatch(String number) {
    return 'Accent colour $number';
  }

  @override
  String get appearanceUseThemeAccent => 'Use the theme\'s accent';

  @override
  String get appearanceTenantsNote => 'Your theme applies to your tenants too.';

  @override
  String get appearanceSetByLandlord => 'Set by your landlord';

  @override
  String statementsBalanceLabel(String amount) {
    return 'Balance $amount';
  }

  @override
  String paymentsReviewHeroLabel(String tenant) {
    return '$tenant paid';
  }

  @override
  String paymentsReviewHeroNote(String bill, String amount) {
    return 'toward $bill of $amount';
  }

  @override
  String get notificationsUnread => 'Unread';

  @override
  String get myRoomBedsLabel => 'Beds';

  @override
  String myRoomBedsValue(String occupied, String capacity) {
    return '$occupied of $capacity';
  }

  @override
  String myRoomDueDayValue(String day) {
    return 'Day $day';
  }

  @override
  String get ticketsAddPhotoTooltip => 'Add photo';

  @override
  String get ticketsRemovePhotoTooltip => 'Remove photo';

  @override
  String catalogAddOneTooltip(String name) {
    return 'Add one more $name';
  }

  @override
  String catalogRemoveOneTooltip(String name) {
    return 'Remove one $name';
  }
}
