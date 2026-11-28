// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Filipino Pilipino (`fil`).
class AppLocalizationsFil extends AppLocalizations {
  AppLocalizationsFil([String locale = 'fil']) : super(locale);

  @override
  String get appTitle => 'StayNa';

  @override
  String get brandTagline => 'Mga kwarto, renta, at pag-aayos sa iisang lugar';

  @override
  String get commonRetry => 'Subukan ulit';

  @override
  String get commonRetryShort => 'Subukan ulit';

  @override
  String get commonCancel => 'Kanselahin';

  @override
  String get commonClose => 'Isara';

  @override
  String get commonEdit => 'I-edit';

  @override
  String get commonDelete => 'Burahin';

  @override
  String get commonLogOut => 'Mag-log out';

  @override
  String get commonLogOutQuestion => 'Mag-log out?';

  @override
  String get commonLoadMore => 'Mag-load pa';

  @override
  String commonLoadMoreFailed(String noun) {
    return 'Hindi ma-load ang karagdagang $noun';
  }

  @override
  String commonNoMore(String noun) {
    return 'Wala nang $noun';
  }

  @override
  String get commonClearSearch => 'I-clear ang paghahanap';

  @override
  String get nounItems => 'mga item';

  @override
  String get nounBills => 'mga bill';

  @override
  String get nounTickets => 'mga ticket';

  @override
  String get nounNotifications => 'mga notification';

  @override
  String get nounPayments => 'mga bayad';

  @override
  String get tabHome => 'Home';

  @override
  String get tabBills => 'Mga Bill';

  @override
  String get tabTickets => 'Mga Ticket';

  @override
  String get tabAlerts => 'Mga Alerto';

  @override
  String get tabProfile => 'Profile';

  @override
  String get tabDashboard => 'Dashboard';

  @override
  String get tabRooms => 'Mga Kwarto';

  @override
  String get tabPayments => 'Mga Bayad';

  @override
  String get errorNetwork =>
      'Hindi ma-reach ang server. I-check ang connection mo at subukan ulit.';

  @override
  String get errorGeneric => 'May nangyaring mali. Pakisubukan ulit.';

  @override
  String get unknownRouteTitle => 'Hindi mahanap ang page';

  @override
  String get unknownRouteMessage =>
      'Walang tumutugmang screen sa link na iyon. Baka luma na ito o mali ang pagkaka-type.';

  @override
  String get unknownRouteGoHome => 'Bumalik sa Home';

  @override
  String get validatorEmail => 'Maglagay ng valid na email address';

  @override
  String get validatorNewPassword =>
      'Dapat hindi bababa sa 8 characters ang password';

  @override
  String get validatorNameRequired => 'Kailangan ang pangalan';

  @override
  String get validatorPasswordRequired => 'Kailangan ang password';

  @override
  String get relativeJustNow => 'Ngayon lang';

  @override
  String relativeMinutesAgo(int minutes) {
    return '${minutes}m ang nakalipas';
  }

  @override
  String relativeHoursAgo(int hours) {
    return '${hours}h ang nakalipas';
  }

  @override
  String relativeDaysAgo(int days) {
    return '${days}d ang nakalipas';
  }

  @override
  String dueDayOfEachMonth(String dayOrdinal) {
    return '$dayOrdinal ng bawat buwan';
  }

  @override
  String dueInDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Due sa $days araw',
      one: 'Due bukas',
      zero: 'Due ngayon',
    );
    return '$_temp0';
  }

  @override
  String daysOverdue(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days araw nang overdue',
      one: '1 araw nang overdue',
    );
    return '$_temp0';
  }

  @override
  String get imagePickCameraDenied =>
      'Naka-off ang camera access. I-allow ang camera access sa Settings, pagkatapos ay subukan ulit.';

  @override
  String get imagePickPhotosDenied =>
      'Naka-off ang photo access. I-allow ang photo access sa Settings, pagkatapos ay subukan ulit.';

  @override
  String get imagePickCameraFailed =>
      'Hindi mabuksan ang camera. Pakisubukan ulit.';

  @override
  String get imagePickPhotosFailed =>
      'Hindi mabuksan ang iyong mga photo. Pakisubukan ulit.';

  @override
  String get fieldEmailLabel => 'Email';

  @override
  String get fieldEmailHint => 'ikaw@example.com';

  @override
  String get fieldPasswordLabel => 'Password';

  @override
  String get fieldNameLabel => 'Pangalan';

  @override
  String get fieldPhoneOptionalLabel => 'Phone (opsyonal)';

  @override
  String get showPassword => 'Ipakita ang password';

  @override
  String get hidePassword => 'Itago ang password';

  @override
  String get loginEnterYourPassword => 'Ilagay ang password mo';

  @override
  String get loginForgotPassword => 'Nakalimutan ang password?';

  @override
  String get loginButton => 'Mag-log in';

  @override
  String get loginHaveInviteCode => 'May invite code ka na? ';

  @override
  String get loginRegisterLink => 'Mag-register';

  @override
  String get registerTitle => 'Gumawa ng account';

  @override
  String get registerInviteCodeLabel => 'Invite code';

  @override
  String get registerInviteCodeHint =>
      'Code mula sa owner ng boarding house mo';

  @override
  String get registerInviteCodeHelper => 'Hingin sa owner ang invite code mo';

  @override
  String get registerInviteCodeRequired => 'Kailangan ang invite code';

  @override
  String get registerFullNameLabel => 'Buong pangalan';

  @override
  String get authPasswordHelper => 'Hindi bababa sa 8 characters';

  @override
  String get forgotPasswordTitle => 'Nakalimutan ang password';

  @override
  String get forgotIntro =>
      'Ilagay ang email ng account mo at magpapadala kami ng 6-digit na reset code.';

  @override
  String get forgotSendCode => 'Ipadala ang code';

  @override
  String authCodeSentTo(String email) {
    return 'Nagpadala kami ng 6-digit code sa $email. Mag-e-expire ito sa loob ng 15 minuto.';
  }

  @override
  String get authCodeLabel => 'Code';

  @override
  String get authCodeHint => '6-digit na code';

  @override
  String get authCodeValidator => 'Ilagay ang 6-digit code mula sa email';

  @override
  String get authNewPasswordLabel => 'Bagong password';

  @override
  String get authConfirmNewPasswordLabel => 'Kumpirmahin ang bagong password';

  @override
  String get authPasswordsDoNotMatch => 'Hindi magkatugma ang mga password';

  @override
  String get forgotResetButton => 'I-reset ang password';

  @override
  String get forgotResetSuccess =>
      'Na-reset ang password — mag-log in gamit ang bago mong password';

  @override
  String get authResendCode => 'Ipadala ulit ang code';

  @override
  String get authNewCodeSent =>
      'Naipadala na ang bagong code — tingnan ang email mo';

  @override
  String get changePasswordTitle => 'Baguhin ang password';

  @override
  String get changePasswordForcedIntro =>
      'Binigyan ang account mo ng pansamantalang password, kaya kailangan mo munang gumawa ng bagong password bago magpatuloy. Ilagay ang pansamantalang password bilang iyong kasalukuyang password.';

  @override
  String get changePasswordIntro =>
      'Kapag binago mo ang password mo, ma-lo-log out ka sa iba mong device.';

  @override
  String get changePasswordCurrentLabel => 'Kasalukuyang password';

  @override
  String get changePasswordCurrentRequired =>
      'Ilagay ang kasalukuyan mong password';

  @override
  String get changePasswordSuccess => 'Nabago ang password';

  @override
  String get verifyEmailTitle => 'I-verify ang iyong email';

  @override
  String get verifyButton => 'I-verify';

  @override
  String verifyResendCooldown(int seconds) {
    return 'Ipadala ulit ang code (${seconds}s)';
  }

  @override
  String get verifyWrongEmail => 'Maling email?';

  @override
  String get verifySkipForNow => 'Laktawan muna';

  @override
  String get verifySuccess => 'Na-verify ang email — salamat!';

  @override
  String get verifyChangeEmailIntro =>
      'Nagkamali sa pag-type ng email? Ilagay ang tamang address at ang password mo — doon na lang namin ipapadala ang code.';

  @override
  String get verifyNewEmailLabel => 'Bagong email';

  @override
  String get verifyPasswordHelper =>
      'Kinukumpirma nito na ikaw talaga ang nagbabago ng address';

  @override
  String get verifyUpdateEmailButton =>
      'I-update ang email at ipadala ulit ang code';

  @override
  String get verifyBackToCodeEntry => 'Bumalik sa paglalagay ng code';

  @override
  String verifyCodeSentTo(String email) {
    return 'Naipadala ang code sa $email';
  }

  @override
  String get splashLogOutConfirmBody =>
      'Mawawala ang naka-save na session sa device na ito. Puwede kang mag-log in ulit anumang oras.';

  @override
  String get profileTitle => 'Profile';

  @override
  String get profileEditTitle => 'I-edit ang profile';

  @override
  String get profileEmailNotVerified => 'Hindi pa na-verify ang email';

  @override
  String get profileVerifyNudge => 'I-verify para protektahan ang account mo';

  @override
  String get profileAppearance => 'Itsura';

  @override
  String get profileHelpSupport => 'Tulong at suporta';

  @override
  String get profileTerms => 'Mga tuntunin ng serbisyo';

  @override
  String get profilePrivacy => 'Patakaran sa privacy';

  @override
  String get profileAbout => 'Tungkol dito';

  @override
  String get profileLogOutBody => 'Puwede kang mag-log in ulit anumang oras.';

  @override
  String get profileCouldNotOpenLink => 'Hindi mabuksan ang link.';

  @override
  String get profileNotSignedIn => 'Hindi naka-log in';

  @override
  String get profileLogInToEdit => 'Mag-log in para i-edit ang profile mo.';

  @override
  String get profileTakePhoto => 'Kumuha ng larawan';

  @override
  String get profileChooseFromGallery => 'Pumili mula sa gallery';

  @override
  String get profileSaveChanges => 'I-save ang mga pagbabago';

  @override
  String get profileUpdated => 'Na-update ang profile';

  @override
  String get deleteAccountTitle => 'Burahin ang account';

  @override
  String get deleteAccountHeadline => 'Permanenteng mabubura ang account mo';

  @override
  String get deleteAccountConsequenceSignIn =>
      'Permanenteng hindi na puwedeng mag-log in gamit ang account na ito — hindi na ito maibabalik.';

  @override
  String get deleteAccountConsequencePersonal =>
      'Aalisin ang personal na impormasyon mo (pangalan, email, phone, mga larawan).';

  @override
  String get deleteAccountConsequenceRecords =>
      'Mananatili ang mga record ng bayad at billing, gaya ng nakasaad sa patakaran sa privacy.';

  @override
  String get deleteAccountPasswordHelper => 'Kinukumpirma nito na ikaw talaga';

  @override
  String deleteAccountTypeToConfirm(String word) {
    return 'I-type ang $word para kumpirmahin';
  }

  @override
  String deleteAccountTypeToConfirmError(String word) {
    return 'I-type ang $word (sa malalaking letra) para kumpirmahin';
  }

  @override
  String get deleteAccountSubmit => 'Burahin ang account ko';

  @override
  String get deleteAccountDone => 'Nabura na ang account mo.';

  @override
  String get notificationsTitle => 'Mga Notification';

  @override
  String notificationsBellTooltip(int unread) {
    String _temp0 = intl.Intl.pluralLogic(
      unread,
      locale: localeName,
      other: 'Mga Notification, $unread bago',
      zero: 'Mga Notification',
    );
    return '$_temp0';
  }

  @override
  String get notificationsMarkAllRead => 'Markahan lahat bilang nabasa';

  @override
  String get notificationsMarkRead => 'Markahan bilang nabasa';

  @override
  String get notificationsDismiss => 'I-dismiss';

  @override
  String get notificationsDismissTitle => 'I-dismiss ang notification na ito?';

  @override
  String get notificationsDismissBody =>
      'Permanente itong maaalis sa listahan.';

  @override
  String get notificationsDismissed => 'Na-dismiss ang notification';

  @override
  String get notificationsEmptyTitle => 'Walang notification';

  @override
  String get notificationsEmptyBody =>
      'Lalabas dito ang mga paalala, update sa bayad, at aktibidad ng ticket.';

  @override
  String get notificationsSearchHint => 'Maghanap ng notification';

  @override
  String get notificationsNoMatchesBody =>
      'Walang notification na tumutugma sa hinanap mo.';

  @override
  String get searchNoMatchesTitle => 'Walang tugma';

  @override
  String get billsStatementOfAccountAction => 'Statement ng account';

  @override
  String get billsDownloadStatementTooltip => 'I-download ang statement (PDF)';

  @override
  String get billsEmptyTitle => 'Wala pang bill';

  @override
  String get billsEmptyMessage =>
      'Lalabas dito ang bill ng renta mo mga isang linggo bago ang due date.';

  @override
  String get billsSectionOutstanding => 'Hindi pa bayad';

  @override
  String get billsSectionSettled => 'Bayad na';

  @override
  String get billsTourOutstandingTitle => 'Mga hindi pa bayad na bill';

  @override
  String get billsTourOutstandingBody =>
      'Makikita rito ang mga bill na may utang ka pa, pinakamalapit na due date muna. I-tap ang isa para makita ang breakdown at magsumite ng bayad.';

  @override
  String get billsTourStatementBody =>
      'I-tap dito anumang oras para makita ang buong statement ng mga charge at bayad mo, kasama ang mga petsa.';

  @override
  String get billsTourSettledTitle => 'Mga bayad na bill';

  @override
  String get billsTourSettledBody =>
      'Ang mga bill na fully bayad mo na ay lilipat dito — buksan ang isa para mag-share ng PDF receipt para sa anumang tinanggap na bayad.';

  @override
  String billsAmountDue(String amount, String date) {
    return '$amount · due $date';
  }

  @override
  String get billsDetailTitle => 'Bill';

  @override
  String get billsVoidBillAction => 'I-void ang bill';

  @override
  String get billsBillVoided => 'Na-void ang bill';

  @override
  String get billsDetailsSectionTitle => 'Detalye';

  @override
  String get billsFieldType => 'Uri';

  @override
  String get billsFieldBilledAmount => 'Halagang sinisingil';

  @override
  String get billsFieldDueDate => 'Due date';

  @override
  String get billsFieldPaymentsSubmitted => 'Mga bayad na isinumite';

  @override
  String get billsSectionPaymentHistory => 'History ng bayad';

  @override
  String get billsSubmitPaymentAction => 'I-submit ang bayad';

  @override
  String get billsHeroPaidInFull => 'Bayad na nang buo';

  @override
  String billsHeroRemainingOfTotal(String amount) {
    return 'Natitira sa kabuuang $amount';
  }

  @override
  String get billsHeroTotalDue => 'Kabuuang dapat bayaran';

  @override
  String get billsLegendPaid => 'Bayad na';

  @override
  String get billsPendingReviewLabel => 'Nire-review pa';

  @override
  String get billsLegendRemaining => 'Natitira';

  @override
  String billsPaymentProgressSemantics(String approved, String total) {
    return 'Progress ng bayad: $approved sa $total ang bayad na';
  }

  @override
  String get billsNoPaymentsYetTitle => 'Wala pang bayad';

  @override
  String get billsNoPaymentsYetBody =>
      'Kapag nag-submit ka ng bayad, lalabas ito dito kasama ang status ng review.';

  @override
  String get billsVoidDialogTitle => 'I-void ang bill na ito?';

  @override
  String get billsVoidDialogBody =>
      'Aalisin ang bill sa mga bill at statement ng tenant. Hindi na ito mababawi.';

  @override
  String get billsVoidWarningAccepted =>
      'May mga tinanggap na bayad ang bill na ito. Ang pag-void ay nag-aalis ng bayad na bill sa ledger at statement ng tenant.';

  @override
  String get billsVoidWarningPending =>
      'Awtomatikong tatanggihan ang mga nakabinbing submission ng bayad at aabisuhan ang tenant.';

  @override
  String get billsVoidReasonLabel => 'Dahilan (makikita ng tenant)';

  @override
  String get billsVoidReasonHint =>
      'Maling halaga — muling inisyu bilang corrected na bill.';

  @override
  String get billsAddChargeAction => 'Magdagdag ng charge';

  @override
  String get billsDescriptionLabel => 'Deskripsyon';

  @override
  String get billsDescriptionHint => 'Kuryente — Mayo 2026';

  @override
  String get billsDescriptionRequired => 'Kailangan ang deskripsyon';

  @override
  String get billsAmountLabel => 'Halaga (₱)';

  @override
  String get billsAmountInvalid => 'Maglagay ng valid na halaga';

  @override
  String get billsAllBillsTitle => 'Lahat ng bill';

  @override
  String get billsSearchByTenantHint => 'Maghanap gamit ang pangalan ng tenant';

  @override
  String billsNoStatusBills(String status) {
    return 'Walang $status na bill';
  }

  @override
  String get billsAllBillsEmptyMessage =>
      'Lalabas dito ang renta at ibang charge sa lahat ng tenancy mo.';

  @override
  String get billsFilterEmptyMessage =>
      'Walang tumutugma sa filter na ito ngayon.';

  @override
  String get billsSearchNoMatchesMessage =>
      'Walang bill na tumutugma sa hanap mo.';

  @override
  String get billsStatusAll => 'Lahat';

  @override
  String get billsStatusUnpaid => 'Hindi pa bayad';

  @override
  String get billsStatusPartial => 'Bahagyang bayad';

  @override
  String get billsStatusPaid => 'Bayad na';

  @override
  String get billsStatusOverdue => 'Overdue';

  @override
  String get billsTypeLabelRent => 'Buwanang renta';

  @override
  String get billsTypeLabelGuest => 'Bayad sa guest';

  @override
  String get billsTypeLabelExtra => 'Ibang charge';

  @override
  String get billsTypeLabelOrder => 'Order';

  @override
  String get billsTypeSubtitleRent => 'Bill sa renta';

  @override
  String get billsTypeSubtitleExtra => 'Minsanang bill';

  @override
  String get billsTypeSubtitleOrder => 'Bill sa order';

  @override
  String get billsNoBillsForTenancy => 'Wala pang bill para sa tenancy na ito.';

  @override
  String billsTypeAndDue(String type, String date) {
    return '$type · due $date';
  }

  @override
  String get billsShowLess => 'Ipakita ang mas kaunti';

  @override
  String billsShowAllCount(int count) {
    return 'Ipakita lahat ($count)';
  }

  @override
  String billsDueOnDate(String date) {
    return 'Due $date';
  }

  @override
  String get paymentsShareReceiptTooltip => 'I-share ang receipt';

  @override
  String get paymentsDepositSettlementSubtitle =>
      'Na-apply ang naka-hold na deposit/advance nang lumipat';

  @override
  String paymentsSubmittedOn(String date) {
    return 'Isinumite noong $date';
  }

  @override
  String paymentsSubmittedAndReviewed(String submitted, String reviewed) {
    return 'Isinumite noong $submitted · Na-review noong $reviewed';
  }

  @override
  String get paymentsStatusPending => 'Naghihintay';

  @override
  String get paymentsStatusAccepted => 'Tinanggap';

  @override
  String get paymentsStatusRejected => 'Tinanggihan';

  @override
  String get paymentsProofRequired => 'Kailangan ng litrato ng proof';

  @override
  String get paymentsAmountPaidLabel => 'Halagang binayad (₱)';

  @override
  String get paymentsPartialAllowedHelper => 'Pwede ang bahagyang bayad';

  @override
  String paymentsRemainingBalanceHelper(String amount) {
    return 'Natitirang balanse: $amount — pwede ang bahagyang bayad';
  }

  @override
  String paymentsOverpayWarning(String amount) {
    return 'Higit pa sa natitirang $amount — kailangan pa rin ng approval ng owner ang sobra';
  }

  @override
  String get paymentsProofOfPaymentLabel => 'Proof ng bayad';

  @override
  String get paymentsSubmittedSnackbar => 'Naisumite ang bayad para sa review';

  @override
  String get paymentsSubmitForReviewButton => 'I-submit para sa review';

  @override
  String get paymentsAddProofPhotoHint =>
      'Magdagdag ng litrato ng resibo o deposit slip mo';

  @override
  String get paymentsChangePhotoLabel => 'Palitan ang litrato';

  @override
  String get paymentsReviewTitle => 'I-review ang bayad';

  @override
  String get paymentsGenericTitle => 'Bayad';

  @override
  String get paymentsNotFoundEmptyTitle => 'Hindi nahanap ang bayad';

  @override
  String get paymentsNotFoundEmptyMessage =>
      'Baka na-decide na ito. Buksan na lang sa Payments tab.';

  @override
  String get paymentsAcceptDialogTitle => 'Tanggapin ang bayad?';

  @override
  String paymentsAcceptDialogBody(String amount, String tenant, String bill) {
    return 'Tatanggapin ang $amount mula kay $tenant para sa \"$bill\". Mapopost ito sa bill at aabisuhan ang tenant.';
  }

  @override
  String get paymentsAcceptButton => 'Tanggapin';

  @override
  String get paymentsAcceptedSnackbar => 'Tinanggap ang bayad';

  @override
  String get paymentsRejectedSnackbar => 'Tinanggihan ang bayad';

  @override
  String get paymentsFieldTenant => 'Tenant';

  @override
  String get paymentsFieldRoom => 'Kwarto';

  @override
  String get paymentsFieldBill => 'Bill';

  @override
  String get paymentsFieldBillDue => 'Due ng bill';

  @override
  String get paymentsFieldSubmitted => 'Isinumite';

  @override
  String get paymentsFieldDecided => 'Na-decide';

  @override
  String get paymentsRejectButton => 'Tanggihan…';

  @override
  String get paymentsRejectReasonRequired =>
      'Kailangan ng dahilan — makikita ito ng tenant';

  @override
  String get paymentsRejectReasonLabel => 'Bakit tinanggihan ang bayad na ito?';

  @override
  String get paymentsRejectReasonHint =>
      'hal. Hindi tugma ang halaga sa resibo';

  @override
  String get paymentsRejectPaymentButton => 'Tanggihan ang bayad';

  @override
  String get paymentsTourSegmentTitle => 'Naghihintay vs. history';

  @override
  String get paymentsTourSegmentBody =>
      'Lumipat sa pagitan ng mga proof na naghihintay ng review mo at bawat bayad na na-decide mo na.';

  @override
  String get paymentsTourSearchTitle => 'Hanapin sa queue';

  @override
  String get paymentsTourSearchBody =>
      'Hanapin ang submission gamit ang pangalan ng tenant o ang halagang binayad nila.';

  @override
  String get paymentsTourBellTitle => 'Makatanggap ng notification';

  @override
  String get paymentsTourBellBody =>
      'Aabisuhan ka dito sa mga bagong submission ng bayad.';

  @override
  String get paymentsFilterHistory => 'History';

  @override
  String get paymentsEmptyPendingTitle => 'Walang naghihintay na bayad';

  @override
  String get paymentsEmptyPendingMessage =>
      'Lalabas dito ang mga proof ng bayad na isinumite ng mga tenant para sa review mo.';

  @override
  String get paymentsSearchHint => 'Maghanap gamit ang tenant o halaga';

  @override
  String get paymentsSearchNoMatchesMessage =>
      'Walang naghihintay na bayad na tumutugma sa hanap mo.';

  @override
  String get paymentsHistoryEmptyTitle => 'Wala pang na-decide na bayad';

  @override
  String get paymentsHistoryEmptyMessage =>
      'Lalabas dito ang mga tinanggap at tinanggihan na bayad.';

  @override
  String get statementsTitle => 'Statement ng Account';

  @override
  String get statementsExportPdfTooltip => 'I-export ang PDF';

  @override
  String get statementsLedgerSection => 'Ledger';

  @override
  String get statementsMemosSection => 'Memos';

  @override
  String get statementsFieldOwner => 'Owner';

  @override
  String statementsGeneratedOn(String date) {
    return 'Ginawa noong $date';
  }

  @override
  String get statementsChangeRangeButton => 'Palitan';

  @override
  String get statementsOpeningBalance => 'Simulang balanse';

  @override
  String get statementsNoEntriesMessage =>
      'Walang charge o bayad sa panahong ito.';

  @override
  String get statementsClosingBalance => 'Panghuling balanse';

  @override
  String get statementsTotalCharges => 'Kabuuang Charges';

  @override
  String get statementsTotalPayments => 'Kabuuang Bayad';

  @override
  String get statementsDepositHeldLabel => 'Naka-hold na deposit';

  @override
  String get statementsAdvanceHeldLabel => 'Naka-hold na advance';

  @override
  String get statementsPendingNone => 'Wala';

  @override
  String get statementsMemosFootnote =>
      'Ang mga memo ay para sa impormasyon lang at hindi bahagi ng running balance. Hindi kasama ang mga bayad na nire-review pa hangga\'t hindi tinatanggap.';

  @override
  String get roomsAddButton => 'Idagdag';

  @override
  String get roomsArchiveAction => 'I-archive';

  @override
  String get roomsArchivedBadge => 'Naka-archive';

  @override
  String get roomsFullBadge => 'Puno';

  @override
  String roomsFreeSlots(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bakante',
      one: '1 bakante',
    );
    return '$_temp0';
  }

  @override
  String roomsOccupiedOfTotal(int occupied, int total) {
    return '$occupied/$total may nakatira';
  }

  @override
  String roomsMonthlyOccupied(String rate, int occupied, int capacity) {
    return '$rate buwanang · $occupied/$capacity may nakatira';
  }

  @override
  String roomsRatePerMonth(String rate) {
    return '$rate / buwan';
  }

  @override
  String roomsCapacityOccupied(int capacity, int occupied) {
    return 'Kapasidad $capacity · $occupied may nakatira';
  }

  @override
  String get roomsNoRoomsYet => 'Wala pang kwarto — idagdag ang una.';

  @override
  String roomsAddRoomToHouse(String houseName) {
    return 'Magdagdag ng kwarto sa $houseName';
  }

  @override
  String get roomsSearchHint => 'Maghanap ng boarding house at kwarto';

  @override
  String get roomsNoMatchesBody =>
      'Walang boarding house o kwarto na tugma sa hinahanap mo.';

  @override
  String get roomsTourAddTitle => 'Magdagdag ng boarding house o kwarto';

  @override
  String get roomsTourAddBody =>
      'Magsimula dito para magdagdag ng boarding house, tapos idagdag ang mga kwarto nito.';

  @override
  String get roomsTourSearchTitle => 'Hanapin ang lahat';

  @override
  String get roomsTourSearchBody =>
      'Hanapin ang boarding house o kwarto ayon sa pangalan o address sa buo mong portfolio.';

  @override
  String get roomsTourHousesTitle => 'Mga boarding house at kwarto';

  @override
  String get roomsTourHousesBody =>
      'I-tap ang boarding house para sa mga kwarto, rules, at catalog nito; i-tap ang kwarto para makita kung sino ang nakatira doon.';

  @override
  String get roomsDefaultTitle => 'Kwarto';

  @override
  String get roomsEditTooltip => 'I-edit ang kwarto';

  @override
  String get roomsArchiveRoomMenuItem => 'I-archive ang kwarto';

  @override
  String get roomsInventorySectionTitle => 'Inventory';

  @override
  String get roomsInventoryEmpty =>
      'Wala pang naka-list. Magdagdag ng kama, bentilador, locker…';

  @override
  String roomsItemNameQuantity(String name, int quantity) {
    return '$name ×$quantity';
  }

  @override
  String get roomsAddItemTitle => 'Magdagdag ng item';

  @override
  String get roomsEditItemTitle => 'I-edit ang item';

  @override
  String get roomsItemFieldLabel => 'Item';

  @override
  String get roomsItemFieldHint => 'hal. Electric fan';

  @override
  String get roomsItemNameRequired => 'Kailangan ang pangalan ng item';

  @override
  String get roomsQuantityLabel => 'Quantity';

  @override
  String get roomsQuantityValidator => 'Maglagay ng quantity na 1 pataas';

  @override
  String get roomsConditionNoteLabel => 'Note sa kondisyon (optional)';

  @override
  String get roomsConditionNoteHint => 'hal. May bahagyang gasgas sa gilid';

  @override
  String get roomsRemoveItemButton => 'Alisin ang item';

  @override
  String get roomsRemoveAction => 'Alisin';

  @override
  String roomsRemoveItemConfirmTitle(String name) {
    return 'Alisin ang $name?';
  }

  @override
  String get roomsRemoveItemConfirmBody =>
      'Aalisin ang item sa inventory list ng kwarto.';

  @override
  String get roomsArchiveConfirmTitle => 'I-archive ang kwartong ito?';

  @override
  String get roomsArchiveConfirmBody =>
      'Maitatago ang kwarto mula sa listahan pero mananatili ang history nito. Mga bakanteng kwarto lang ang puwedeng i-archive.';

  @override
  String get roomsArchivedSnack => 'Na-archive ang kwarto';

  @override
  String get roomsFormEditTitle => 'I-edit ang kwarto';

  @override
  String get roomsFormNewTitle => 'Bagong kwarto';

  @override
  String get roomsNameLabel => 'Pangalan ng kwarto';

  @override
  String get roomsNameHint => 'hal. Room 2A';

  @override
  String get roomsCapacityLabel => 'Kapasidad (kama)';

  @override
  String get roomsCapacityHelper =>
      'Ilang tenant ang puwedeng maghati sa kwartong ito';

  @override
  String get roomsCapacityValidator => 'Maglagay ng bilang mula 1 hanggang 20';

  @override
  String get roomsMonthlyRateLabel => 'Buwanang renta (₱)';

  @override
  String get roomsMonthlyRateHelper =>
      'Default na renta para sa bagong tenant sa kwartong ito';

  @override
  String get roomsInvalidAmountValidator => 'Maglagay ng valid na halaga';

  @override
  String get roomsNotesLabel => 'Notes (optional)';

  @override
  String get roomsNotesHint => 'hal. Nakaharap sa kalye ang bintana';

  @override
  String get roomsCreateRoomButton => 'Gumawa ng kwarto';

  @override
  String get houseAddBoardingHouseAction => 'Magdagdag ng boarding house';

  @override
  String get houseEmptyTitle => 'Wala pa kang boarding house';

  @override
  String get houseEmptyBody =>
      'Gawin muna ang iyong boarding house, tapos idagdag ang mga kwarto at tenant nito.';

  @override
  String get houseDefaultTitle => 'Boarding house';

  @override
  String get houseNotFound => 'Hindi mahanap ang boarding house';

  @override
  String get houseEditTooltip => 'I-edit ang boarding house';

  @override
  String get houseArchiveMenuItem => 'I-archive ang boarding house';

  @override
  String get houseDetailsSectionTitle => 'Detalye';

  @override
  String get houseAddressLabel => 'Address';

  @override
  String get housePoliciesSectionTitle => 'Policies';

  @override
  String get houseRulesOwnerSubtitle => 'Ang makikita at aakuin ng mga tenant';

  @override
  String get houseBillingSectionTitle => 'Billing';

  @override
  String get houseRecurringChargesTitle => 'Paulit-ulit na singil';

  @override
  String get houseRecurringChargesSubtitle =>
      'Kuryente, tubig, wifi — awtomatikong sisingilin bawat buwan';

  @override
  String get houseExpensesTitle => 'Mga Gastos';

  @override
  String get houseExpensesSubtitle =>
      'Repairs, utilities, supplies — subaybayan ang gastos ng boarding house na ito';

  @override
  String get houseOrderingSectionTitle => 'Ordering';

  @override
  String get houseEnableOrderingTitle => 'I-enable ang ordering';

  @override
  String get houseOrderingEnabledSubtitle =>
      'Puwedeng mag-browse ng catalog at mag-order ang mga tenant sa boarding house na ito.';

  @override
  String get houseOrderingDisabledSubtitle =>
      'I-on para makapagbenta ng tubig, pagkain, o load sa mga tenant ng boarding house na ito. (Pro)';

  @override
  String get houseCatalogTitle => 'Catalog';

  @override
  String get houseOrdersTitle => 'Mga Order';

  @override
  String get houseArchiveConfirmTitle => 'I-archive ang boarding house na ito?';

  @override
  String get houseArchiveConfirmBody =>
      'Maitatago ang boarding house mula sa listahan pero mananatili ang history nito. Mga boarding house na walang aktibong tenant lang ang puwedeng i-archive.';

  @override
  String get houseArchivedSnack => 'Na-archive ang boarding house';

  @override
  String get houseFormEditTitle => 'I-edit ang boarding house';

  @override
  String get houseFormNewTitle => 'Bagong boarding house';

  @override
  String get houseNameHint => 'hal. Mabini Street House';

  @override
  String get houseAddressRequired => 'Kailangan ang address';

  @override
  String get houseFormCreateButton => 'Gumawa ng boarding house';

  @override
  String tenancySectionTitle(int occupied, int capacity) {
    return 'Mga Tenant ($occupied/$capacity)';
  }

  @override
  String get tenancyNoneYet => 'Wala pang tenant sa kwartong ito.';

  @override
  String tenancyRentDue(String rate, String dueDay) {
    return '$rate · due $dueDay';
  }

  @override
  String get tenancyMovedInLabel => 'Petsa ng paglipat';

  @override
  String tenancyMovedInSentence(String date) {
    return 'Lumipat noong $date';
  }

  @override
  String get tenancyViewDetailsTitle =>
      'Tingnan ang tenant, address, at guests';

  @override
  String get tenancyEditDetailsTitle => 'I-edit ang details';

  @override
  String get tenancyMoveOutAction => 'Mag-move out';

  @override
  String tenancyMoveOutConfirmTitle(String tenantName) {
    return 'I-move out si $tenantName?';
  }

  @override
  String get tenancyMoveOutConfirmBody =>
      'Ia-archive ang tenancy: mababakante ang slot at mananatili ang history. Ayusin ang deposit offline at i-note dito.';

  @override
  String tenancyApplyHeldFundsTitle(String amount) {
    return 'I-apply ang hawak na pondo ($amount) sa mga hindi pa bayad na bill';
  }

  @override
  String get tenancyMoveOutNoteLabel => 'Note (optional)';

  @override
  String get tenancyMoveOutNoteHint => 'hal. Naibalik na ang deposit in cash';

  @override
  String get tenancyKeepAction => 'Panatilihin';

  @override
  String tenancyMovedOutSnack(String tenantName) {
    return 'Na-move out si $tenantName';
  }

  @override
  String tenancyMovedOutWithSettlementSnack(String tenantName, String applied) {
    return 'Na-move out si $tenantName · $applied ang na-apply sa bills';
  }

  @override
  String tenancyRefundDueSuffix(String refund) {
    return ', $refund ang refund due';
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
  String get tenancyCheckingOutstanding =>
      'Chine-check ang mga hindi pa bayad na bill…';

  @override
  String get tenancyAppliedOldestFirst =>
      'Ina-apply sa mga hindi pa bayad na bill, pinakauna muna.';

  @override
  String tenancyOutstandingAmount(String amount) {
    return 'Hindi pa bayad: $amount — ang pinakalumang bills ang sasakupin muna; anumang natira ay magiging refund due.';
  }

  @override
  String get tenancyNoOutstanding =>
      'Walang hindi pa bayad na bill — ang buong halaga ay magiging refund due.';

  @override
  String get tenancyDefaultTitle => 'Tenant';

  @override
  String get tenancyPaymentTermsSectionTitle => 'Payment terms';

  @override
  String get tenancyNotRegisteredHint =>
      'Hindi pa nagrerehistro ng account ang tenant. Puwede nang idagdag ang address at ID kapag nag-sign up na sila.';

  @override
  String get tenancyEmailNotRegistered => 'Hindi pa rehistrado';

  @override
  String get tenancyPhoneLabel => 'Phone';

  @override
  String get tenancyRentLabel => 'Renta';

  @override
  String get tenancyGracePeriodLabel => 'Grace period';

  @override
  String get tenancyGracePeriodNone => 'Wala';

  @override
  String tenancyDaysCount(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days araw',
      one: '1 araw',
    );
    return '$_temp0';
  }

  @override
  String get tenancyPaymentMethodsLabel => 'Paraan ng bayad';

  @override
  String get tenancyLateRulesLabel => 'Rules sa late payment';

  @override
  String get tenancyPermanentAddressLabel => 'Permanenteng address';

  @override
  String get tenancyNotSet => 'Wala pang nakalagay';

  @override
  String get tenancyIdLabel => 'ID';

  @override
  String get tenancyFormEditTitle => 'I-edit ang tenant';

  @override
  String get tenancyFormAddTitle => 'Magdagdag ng tenant';

  @override
  String get tenancyNameLabel => 'Pangalan ng tenant';

  @override
  String get tenancyRentFieldLabel => 'Buwanang renta (₱)';

  @override
  String get tenancyAmountRequired => 'Kailangan ang halaga';

  @override
  String get tenancyDueDayLabel => 'Due day ng renta';

  @override
  String get tenancyDueDayHelper => 'Araw ng buwan (1–28)';

  @override
  String get tenancyDueDayValidator => 'Maglagay ng araw mula 1 hanggang 28';

  @override
  String get tenancyMoveInDateLabel => 'Petsa ng paglipat';

  @override
  String get tenancyGracePeriodFieldLabel => 'Grace period (araw)';

  @override
  String get tenancyGracePeriodHelper =>
      'Bilang ng araw pagkatapos ng due date bago mabilang na overdue ang bill';

  @override
  String get tenancyGraceDaysValidator =>
      'Maglagay ng value mula 0 hanggang 30';

  @override
  String get tenancyAcceptedMethodsLabel =>
      'Tinatanggap na paraan ng bayad (optional)';

  @override
  String get tenancyAcceptedMethodsHint => 'hal. GCash, cash';

  @override
  String get tenancyAcceptedMethodsValidator =>
      'Panatilihing hindi lalagpas sa 300 characters';

  @override
  String get tenancyLateRulesFieldLabel => 'Rules sa late payment (optional)';

  @override
  String get tenancyLateRulesHint =>
      'hal. 5% penalty pagkatapos ng 7 araw na overdue';

  @override
  String get tenancyLateRulesValidator =>
      'Panatilihing hindi lalagpas sa 500 characters';

  @override
  String get tenancyDepositLabel => 'Hawak na deposit (₱, optional)';

  @override
  String get tenancyLeaveZeroHelper => 'Iwanang 0 kung wala';

  @override
  String get tenancyAdvanceLabel => 'Hawak na advance (₱, optional)';

  @override
  String get tenancyInviteCodeNotice =>
      'May magiging invite code para sa tenant para gumawa ng account.';

  @override
  String get tenancyAddressIdTitle => 'Address & ID';

  @override
  String get tenancyIdentityIntro =>
      'Pribado ang mga detalyeng ito — ikaw lang ang makakakita. Gamitin mo ito para sa sarili mong record (hal. kinolekta sa papel noong move-in).';

  @override
  String get tenancyAddressHint => 'hal. 123 Mabini St, Quezon City';

  @override
  String get tenancyIdTypeLabel => 'Uri ng ID';

  @override
  String get tenancyIdTypeHint => 'hal. Driver\'s License';

  @override
  String get tenancyIdNumberLabel => 'Numero ng ID';

  @override
  String get tenancyIdNumberHint => 'hal. N01-23-456789';

  @override
  String get tenancyDetailsUpdatedSnack => 'Na-update ang detalye ng tenant';

  @override
  String get tenancyStatementSectionTitle => 'Statement of account';

  @override
  String get tenancyViewStatementTitle => 'Tingnan ang statement';

  @override
  String get tenancyStatementSubtitle =>
      'Isang may petsang ledger ng mga charge at bayad, may PDF export.';

  @override
  String get tenancyStatementProTitle => 'Pro feature ang statements';

  @override
  String get tenancyStatementProBody =>
      'Mag-upgrade sa Pro para makagawa ng Statement of Account para sa bawat tenant, na may printable PDF.';

  @override
  String get tenancyRequestUpgradeButton => 'Mag-request ng upgrade';

  @override
  String get guestSectionTitle => 'Guests';

  @override
  String get guestNoneYet => 'Walang guest na naidagdag sa tenancy na ito.';

  @override
  String guestRemoveConfirmTitle(String name) {
    return 'Alisin si $name?';
  }

  @override
  String get guestRemoveConfirmBody =>
      'Aalisin ang guest, mababakante ang slot ng kwarto, at titigil ang recurring guest fee sa susunod na bill.';

  @override
  String guestRemovedSnack(String name) {
    return 'Naalis si $name';
  }

  @override
  String get guestFormEditTitle => 'I-edit ang guest';

  @override
  String get guestFormAddTitle => 'Magdagdag ng guest';

  @override
  String get guestNameLabel => 'Pangalan ng guest';

  @override
  String get guestFeeLabel => 'Buwanang fee (₱, optional)';

  @override
  String get guestFeeHelperEdit =>
      'Ina-update ang naka-snapshot na fee ng guest na ito.';

  @override
  String get guestFeeHelperAdd =>
      'Iwanang blangko para gamitin ang default ng kwarto o boarding house.';

  @override
  String get inviteNoActiveCode => 'Walang aktibong invite code';

  @override
  String inviteCopyCodeTitle(String code) {
    return 'I-copy ang invite code ($code)';
  }

  @override
  String get inviteCodeCopied => 'Na-copy ang invite code';

  @override
  String get inviteGenerateNewTitle => 'Bumuo ng bagong invite code';

  @override
  String get inviteCancelAction => 'Kanselahin ang invite';

  @override
  String inviteCancelConfirmTitle(String tenantName) {
    return 'Kanselahin ang invite para kay $tenantName?';
  }

  @override
  String get inviteCancelConfirmBody =>
      'Titigil ang paggana ng invite code at mababakante ang slot.';

  @override
  String get inviteCancelledSnack => 'Nakansela ang invite';

  @override
  String inviteCodeForTitle(String tenantName) {
    return 'Invite code para kay $tenantName';
  }

  @override
  String inviteShareText(String date) {
    return 'Ibahagi ang code na ito sa tenant. Isang beses lang nila itong gagamitin para gumawa ng account. Mag-e-expire $date.';
  }

  @override
  String get inviteDoneAction => 'Tapos na';

  @override
  String get inviteCopyCodeButton => 'I-copy ang code';

  @override
  String get transferRoomTitle => 'I-transfer ang kwarto';

  @override
  String get transferRoomSubtitle =>
      'Ilipat sa ibang kwarto; naka-prorate ang renta ayon sa petsa';

  @override
  String get transferPickRoomError => 'Piliin ang kwartong lilipatan.';

  @override
  String transferConfirmTitle(String tenantName) {
    return 'I-transfer si $tenantName?';
  }

  @override
  String transferConfirmBody(
    String tenantName,
    String fromRoom,
    String toRoom,
    String date,
    String rate,
  ) {
    return 'Ililipat si $tenantName mula sa $fromRoom papunta sa $toRoom epektibo $date.\n\nBilling: papalitan ang hindi pa bayad na rent bill ng buwang iyon ng prorated close-out para sa $fromRoom at prorated bill para sa $toRoom sa $rate/buwan. Hindi babaguhin ang mga bill na may tinanggap nang bayad. Sa bagong renta bibilhin ang mga susunod na buwan.';
  }

  @override
  String get transferAction => 'I-transfer';

  @override
  String transferSuccessSnack(String tenantName, String roomName) {
    return 'Na-transfer si $tenantName sa $roomName';
  }

  @override
  String transferBillsIssuedSuffix(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: ' · $count bills ang na-isyu',
      one: ' · 1 bill ang na-isyu',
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
    return '$tenantName · kasalukuyang nasa $roomName ($houseName) sa $rate/buwan';
  }

  @override
  String transferRoomNameRate(String name, String rate) {
    return '$name · $rate/buwan';
  }

  @override
  String get transferNewRoomLabel => 'Bagong kwarto';

  @override
  String get transferCurrentRoomLabel => 'Kasalukuyang kwarto';

  @override
  String transferRoomFullLabel(int occupied, int capacity) {
    return 'Puno ($occupied/$capacity)';
  }

  @override
  String get transferEffectiveDateLabel => 'Petsang magiging epektibo';

  @override
  String get transferNewRentLabel => 'Bagong buwanang renta (₱)';

  @override
  String get transferProratedNote =>
      'Ang lumang kwarto ay babayaran hanggang sa araw bago ang transfer; ang bagong kwarto naman mula sa petsa ng transfer — parehong naka-prorate ayon sa araw ng paggamit.';

  @override
  String get myRoomTitle => 'Ang kwarto ko';

  @override
  String get myRoomEmptyTitle => 'Walang aktibong kwarto';

  @override
  String get myRoomEmptyBody =>
      'Hindi naka-link ang account mo sa kwarto ngayon. Makipag-ugnayan sa owner ng boarding house mo.';

  @override
  String get myRoomTourWelcomeTitle => 'Welcome sa StayNa';

  @override
  String get myRoomTourWelcomeBody =>
      'Ito ang buod ng kwarto mo — renta, boarding house, at kung kailan ito due.';

  @override
  String get myRoomTourLeaseTitle => 'Detalye ng lease';

  @override
  String get myRoomTourLeaseBody =>
      'Petsa ng paglipat, hawak na deposit/advance, at anumang payment terms na itinakda ng owner mo.';

  @override
  String get myRoomTourPoliciesTitle => 'House rules at visitor passes';

  @override
  String get myRoomTourPoliciesBody =>
      'Tingnan ang house rules at mag-request ng permiso para sa bisita mula dito.';

  @override
  String get myRoomItemsSectionTitle => 'Ano ang nasa kwarto mo';

  @override
  String get myRoomNoItems => 'Walang naka-list na item para sa kwartong ito.';

  @override
  String get myRoomHouseRulesSubtitle => 'Ang naaangkop sa boarding house mo';

  @override
  String get myRoomVisitorPassesTitle => 'Visitor passes';

  @override
  String get myRoomVisitorPassesSubtitle =>
      'Mag-request ng permiso para sa bisita';

  @override
  String get myRoomOrderTitle => 'Mag-order ng pagkain at supplies';

  @override
  String get myRoomOrderSubtitle => 'I-browse ang mga available na item';

  @override
  String get myRoomMyOrdersTitle => 'Mga order ko';

  @override
  String get myRoomMyOrdersSubtitle => 'Subaybayan ang history ng order mo';

  @override
  String myRoomDueBadge(String dueDay) {
    return 'Due $dueDay';
  }

  @override
  String get myRoomMonthlyRentLabel => 'Buwanang renta';

  @override
  String get myRoomRoomSharingLabel => 'Paghahati ng kwarto';

  @override
  String myRoomSlotsOccupied(int occupied, int capacity) {
    return '$occupied sa $capacity na slots ang may nakatira';
  }

  @override
  String get myRoomDepositHeldLabel => 'Hawak na deposit';

  @override
  String get myRoomAdvanceHeldLabel => 'Hawak na advance';

  @override
  String get myRoomVacanciesSectionTitle => 'Ibang available na kwarto';

  @override
  String myRoomRatePerMonthShort(String rate) {
    return '$rate/buwan';
  }

  @override
  String get myRoomTransferInterestNote =>
      'Interesado kang mag-transfer? Kausapin ang owner mo.';

  @override
  String get ticketsNewTicketTitle => 'Bagong ticket';

  @override
  String get ticketsCategoryLabel => 'Kategorya';

  @override
  String get ticketsCategoryMaintenance => 'Maintenance';

  @override
  String get ticketsCategoryNeighbor => 'Kapitbahay / ingay';

  @override
  String get ticketsCategoryBilling => 'Billing';

  @override
  String get ticketsCategoryOther => 'Iba pa';

  @override
  String get ticketsStatusOpen => 'Bukas';

  @override
  String get ticketsStatusInProgress => 'Ginagawa na';

  @override
  String get ticketsStatusResolved => 'Resolved';

  @override
  String get ticketsTitleFieldLabel => 'Pamagat';

  @override
  String get ticketsTitleFieldHint => 'hal. Tumutulong gripo sa banyo';

  @override
  String get ticketsTitleRequired => 'Kailangan ng pamagat';

  @override
  String get ticketsDescriptionFieldLabel => 'Deskripsyon';

  @override
  String get ticketsDescriptionFieldHint =>
      'Ano ang nangyari, kailan pa, at saan exactly?';

  @override
  String get ticketsDescriptionRequired => 'Kailangan ng deskripsyon';

  @override
  String ticketsPhotosLabel(int max) {
    return 'Mga photo (optional, hanggang $max)';
  }

  @override
  String get ticketsFileButton => 'I-file ang ticket';

  @override
  String get ticketsFiledSnackbar => 'Na-file ang ticket — na-notify ang owner';

  @override
  String get ticketsVisitorPassesTooltip => 'Mga visitor pass';

  @override
  String get ticketsTourSearchTitle => 'Hanapin sa queue';

  @override
  String get ticketsTourSearchBody =>
      'Hanapin ang ticket gamit ang pamagat nito o ang tenant na nag-file.';

  @override
  String get ticketsTourFilterTitle => 'Active kumpara sa resolved';

  @override
  String get ticketsTourFilterBody =>
      'Lumipat sa pagitan ng mga ticket na kailangan pa ng atensyon at mga na-close mo na.';

  @override
  String get ticketsTourVisitorBody =>
      'I-review dito mismo ang mga hiling ng visitor pass ng iyong mga tenant.';

  @override
  String get ticketsSearchHint => 'Maghanap gamit ang pamagat o tenant';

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
  String get ticketsEmptyActiveTitle => 'Walang active na ticket';

  @override
  String get ticketsEmptyActiveBody =>
      'Lalabas dito ang mga isyung inirereport ng iyong mga tenant.';

  @override
  String get ticketsEmptyResolvedTitle => 'Wala pang resolved na ticket';

  @override
  String get ticketsEmptyResolvedBody =>
      'Lalabas dito ang mga ticket na na-resolve mo.';

  @override
  String get ticketsNoMatchesBody =>
      'Walang ticket na tumutugma sa iyong hinanap.';

  @override
  String get ticketsEmptyTitle => 'Wala ka pang ticket';

  @override
  String get ticketsEmptyBody =>
      'I-report dito ang mga isyu sa maintenance, reklamo sa ingay, o tanong tungkol sa bayarin.';

  @override
  String get ticketsTourFileTitle => 'Mag-file ng ticket';

  @override
  String get ticketsTourFileBody =>
      'I-report ang isyu sa maintenance, reklamo sa ingay, o tanong sa bayarin — agad na mano-notify ang owner mo.';

  @override
  String get ticketsTourTrackTitle => 'Subaybayan ang status nito';

  @override
  String get ticketsTourTrackBody =>
      'Lalabas dito ang mga bukas na ticket at aandar mula Open patungong In progress hanggang Resolved — i-tap ang isa para magdagdag ng photo o mag-chat sa owner mo.';

  @override
  String get ticketsDetailTitle => 'Ticket';

  @override
  String get ticketsReopenedSnackbar => 'Nabuksan muli ang ticket';

  @override
  String get ticketsMarkedInProgressSnackbar => 'Namarkahang ginagawa na';

  @override
  String get ticketsResolvedSnackbar => 'Na-resolve ang ticket';

  @override
  String ticketsFiledOn(String date) {
    return 'Na-file $date';
  }

  @override
  String get ticketsCommentsHeader => 'Mga komento';

  @override
  String get ticketsNoCommentsOwner =>
      'Wala pang komento — sumagot para ma-update ang tenant.';

  @override
  String get ticketsNoCommentsTenant =>
      'Wala pang komento — sasagot ang owner dito.';

  @override
  String ticketsAuthorOwnerSuffix(String name) {
    return '$name · Owner';
  }

  @override
  String get ticketsCommentHint => 'Magdagdag ng komento…';

  @override
  String get ticketsSendTooltip => 'Ipadala';

  @override
  String get ticketsStartProgressButton => 'Simulan ang progress';

  @override
  String get ticketsMarkResolvedButton => 'Markahang resolved';

  @override
  String get ticketsReopenButton => 'Buksan muli ang ticket';

  @override
  String get houseRulesTitle => 'Mga patakaran ng boarding house';

  @override
  String get houseRulesAddButton => 'Magdagdag ng patakaran';

  @override
  String get houseRulesEmptyTitle => 'Wala pang patakaran';

  @override
  String get houseRulesEmptyArchivedBody =>
      'Walang naka-record na patakaran ang boarding house na ito.';

  @override
  String get houseRulesEmptyBody =>
      'Isulat ang mga patakaran ng boarding house mo — curfew, bisita, ingay — para alam ng mga tenant kung ano ang applicable.';

  @override
  String get houseRulesDeleteConfirmTitle => 'Burahin ang patakaran?';

  @override
  String houseRulesDeleteConfirmBody(String title) {
    return 'Aalisin ang \"$title\" para sa lahat ng tenant ng boarding house na ito.';
  }

  @override
  String get houseRulesDeletedSnackbar => 'Nabura ang patakaran';

  @override
  String get houseRulesEditTitle => 'I-edit ang patakaran';

  @override
  String get houseRulesTitleFieldLabel => 'Pamagat';

  @override
  String get houseRulesTitleFieldHint => 'hal. Quiet hours';

  @override
  String get houseRulesRequiredValidator => 'Kailangan';

  @override
  String houseRulesMaxLengthError(int max) {
    return 'Huwag lumampas sa $max na character';
  }

  @override
  String get houseRulesBodyFieldLabel => 'Patakaran';

  @override
  String get houseRulesBodyFieldHint =>
      'hal. Walang malakas na musika o ingay mula 10 PM hanggang 6 AM.';

  @override
  String get houseRulesAddedSnackbar => 'Naidagdag ang patakaran';

  @override
  String get houseRulesUpdatedSnackbar => 'Na-update ang patakaran';

  @override
  String get houseRulesTenantEmptyTitle => 'Walang patakaran ng boarding house';

  @override
  String get houseRulesTenantEmptyBody =>
      'Wala pang na-publish na patakaran ang boarding house mo.';

  @override
  String get houseRulesAcknowledgeConfirmTitle =>
      'Kilalanin ang mga patakaran ng boarding house?';

  @override
  String get houseRulesAcknowledgeConfirmBody =>
      'Kinukumpirma mong nabasa at naintindihan mo ang mga patakaran sa itaas. Mano-notify ang owner mo.';

  @override
  String get houseRulesAcknowledgeButton => 'Kinikilala ko';

  @override
  String get houseRulesAcknowledgedSnackbar =>
      'Nakilala na ang mga patakaran ng boarding house';

  @override
  String houseRulesAcknowledgedOn(String date) {
    return 'Kinilala noong $date';
  }

  @override
  String get houseRulesAcknowledgeCaption =>
      'Kumpirmahing nabasa at naintindihan mo ang mga patakarang ito.';

  @override
  String get visitorPassRequestTitle => 'Humiling ng visitor pass';

  @override
  String get visitorPassRequestedSnackbar =>
      'Na-request ang visitor pass — na-notify ang owner';

  @override
  String get visitorPassNameFieldLabel => 'Pangalan ng bisita';

  @override
  String get visitorPassNameFieldHint => 'hal. Maria Santos';

  @override
  String get visitorPassNameRequired => 'Kailangan ng pangalan ng bisita';

  @override
  String get visitorPassDateLabel => 'Petsa ng pagbisita';

  @override
  String get visitorPassDurationFieldLabel => 'Tagal (araw)';

  @override
  String visitorPassDurationHelper(int max) {
    return 'Hanggang $max na araw';
  }

  @override
  String visitorPassDurationRangeError(int max) {
    return 'Maglagay ng 1–$max na araw';
  }

  @override
  String get visitorPassNoteFieldLabel => 'Note (optional)';

  @override
  String get visitorPassNoteFieldHint =>
      'hal. Bibisita ang pinsan ko para sa fiesta';

  @override
  String get visitorPassRequestButton => 'Humiling ng pass';

  @override
  String get visitorPassesTitle => 'Mga visitor pass';

  @override
  String get visitorPassFilterPending => 'Pending';

  @override
  String visitorPassFilterPendingCount(int count) {
    return 'Pending ($count)';
  }

  @override
  String get visitorPassFilterDecided => 'Desisyon na';

  @override
  String visitorPassFilterDecidedCount(int count) {
    return 'Desisyon na ($count)';
  }

  @override
  String get visitorPassEmptyPendingTitle => 'Walang pending na visitor pass';

  @override
  String get visitorPassEmptyPendingBody =>
      'Lalabas dito ang mga hiling ng visitor pass ng iyong mga tenant para sa review mo.';

  @override
  String get visitorPassEmptyDecidedTitle =>
      'Wala pang na-desisyunan na visitor pass';

  @override
  String get visitorPassEmptyDecidedBody =>
      'Lalabas dito ang mga pass na na-approve, na-deny, at na-cancel.';

  @override
  String get visitorPassNounPlural => 'mga visitor pass';

  @override
  String get visitorPassApproveConfirmTitle => 'Aprubahan ang visitor pass?';

  @override
  String get visitorPassDefaultTenantLabel => 'iyong tenant';

  @override
  String visitorPassApproveConfirmBody(
    String visitor,
    String tenant,
    String date,
    String duration,
  ) {
    return 'Payagan si $visitor na bisitahin si $tenant sa $date nang $duration. Mano-notify ang tenant.';
  }

  @override
  String get visitorPassApproveButton => 'Aprubahan';

  @override
  String get visitorPassApprovedSnackbar => 'Na-approve ang visitor pass';

  @override
  String get visitorPassDenyNoteLabel =>
      'Bakit tinatanggihan ang pass na ito? (optional)';

  @override
  String get visitorPassDenyNoteHint =>
      'hal. Puno na ang boarding house sa weekend na iyon';

  @override
  String get visitorPassDenyButton => 'Tanggihan ang pass';

  @override
  String get visitorPassDenyEllipsisButton => 'Tanggihan…';

  @override
  String get visitorPassDeniedSnackbar => 'Tinanggihan ang visitor pass';

  @override
  String visitorPassVisitSummary(String date, String duration) {
    return 'Bisita $date · $duration';
  }

  @override
  String visitorPassRequestedBy(String tenant) {
    return 'Hiniling ni $tenant';
  }

  @override
  String visitorPassDeniedNotePrefix(String note) {
    return 'Tinanggihan: $note';
  }

  @override
  String visitorPassDurationDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days na araw',
      one: '1 araw',
    );
    return '$_temp0';
  }

  @override
  String get visitorPassKeepButton => 'Panatilihin';

  @override
  String get visitorPassCancelConfirmTitle => 'Kanselahin ang visitor pass?';

  @override
  String get visitorPassCancelConfirmBody => 'Ito ay iuurong.';

  @override
  String get visitorPassCancelButton => 'Kanselahin ang pass';

  @override
  String get visitorPassCancelledSnackbar => 'Nakansela ang visitor pass';

  @override
  String get visitorPassEmptyTitle => 'Wala ka pang visitor pass';

  @override
  String get visitorPassEmptyBody =>
      'Humiling ng pahintulot para sa panandaliang bisita — aaprubahan o tatanggihan ito ng owner.';

  @override
  String get visitorPassStatusPending => 'Pending';

  @override
  String get visitorPassStatusApproved => 'Approved';

  @override
  String get visitorPassStatusDenied => 'Denied';

  @override
  String get visitorPassStatusCancelled => 'Cancelled';

  @override
  String get dashboardSectionYourPlan => 'Ang plano mo';

  @override
  String get dashboardSectionUsage => 'Paggamit';

  @override
  String get dashboardAddFirstHouseHint =>
      'Idagdag ang unang boarding house mo mula sa Rooms tab para makapagsimula.';

  @override
  String get dashboardActiveHousesLabel => 'Aktibong boarding house';

  @override
  String get dashboardLockedBadge => 'Naka-lock';

  @override
  String get dashboardRoomsLabel => 'Mga kwarto';

  @override
  String dashboardRoomName(String name) {
    return 'Kwarto $name';
  }

  @override
  String get dashboardOccupiedLabel => 'May tenant';

  @override
  String get dashboardLockTooltip => 'I-lock';

  @override
  String get dashboardUnlockTooltip => 'I-unlock';

  @override
  String dashboardUsedUnlimited(int used) {
    return '$used · Walang limitasyon';
  }

  @override
  String dashboardUsedOfCap(int used, int cap) {
    return '$used / $cap';
  }

  @override
  String get dashboardSectionThisMonth => 'Ngayong buwan';

  @override
  String get dashboardCollectedLabel => 'Nakolekta';

  @override
  String get dashboardOutstandingLabel => 'Balanse';

  @override
  String get dashboardActiveTenantsLabel => 'Aktibong tenant';

  @override
  String get dashboardSectionReports => 'Mga Report';

  @override
  String get dashboardSectionNeedsAttention => 'Kailangan ng atensyon';

  @override
  String get dashboardOccupancyLabel => 'Occupancy';

  @override
  String get dashboardRevenueChartTitle => 'Revenue · huling 6 na buwan';

  @override
  String get dashboardPaymentsToReviewLabel => 'Bayad na dapat i-review';

  @override
  String get dashboardOverdueBillsLabel => 'Overdue na bills';

  @override
  String get dashboardOpenTicketsLabel => 'Bukas na tickets';

  @override
  String get dashboardAllCaughtUpMessage =>
      'Wala nang kailangang asikasuhin — updated ka na sa lahat.';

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
  String get subscriptionPriceFree => 'Libre';

  @override
  String get subscriptionPriceStandard => '₱99 / buwan';

  @override
  String get subscriptionPricePro => '₱299 / buwan';

  @override
  String get subscriptionAllowanceFree =>
      'Hanggang 1 boarding house, 5 kwarto bawat boarding house';

  @override
  String get subscriptionAllowanceStandard =>
      'Hanggang 5 boarding house, walang limitasyong kwarto';

  @override
  String get subscriptionAllowancePro =>
      'Walang limitasyong boarding house at kwarto';

  @override
  String get subscriptionCurrentPlanLabel => 'Kasalukuyang plan';

  @override
  String get subscriptionTopTierBadge => 'Top tier';

  @override
  String subscriptionCancelsOnDate(String date) {
    return 'Kakanselahin sa $date — babalik sa Free';
  }

  @override
  String get subscriptionCancelsAtNextBilling =>
      'Kakanselahin sa susunod na billing check — babalik sa Free';

  @override
  String subscriptionPaidThrough(String date) {
    return 'Bayad hanggang $date';
  }

  @override
  String get subscriptionManagePlanButton => 'I-manage ang plan';

  @override
  String get subscriptionRequestUpgradeAction => 'Mag-request ng upgrade';

  @override
  String get subscriptionDowngradePlanAction => 'I-downgrade ang plan';

  @override
  String get subscriptionResumeAction => 'I-resume ang subscription';

  @override
  String get subscriptionCancelAction => 'Kanselahin ang subscription';

  @override
  String get subscriptionCancelConfirmTitle => 'Kanselahin ang subscription?';

  @override
  String get subscriptionKeepAction => 'Panatilihin ang subscription';

  @override
  String get subscriptionNextBillingCheck => 'sa susunod na billing check';

  @override
  String subscriptionCancelDialogBody(String when) {
    return 'Babalik ka sa Free plan sa $when. Ang Free ay hanggang 1 boarding house at 5 kwarto lang — awtomatikong ma-lo-lock ang mga bakanteng boarding house/kwarto na lagpas dito. Mananatili ang mga may tenant, pero hindi ka makakapagdagdag pa hangga\'t hindi ka nag-a-upgrade ulit.';
  }

  @override
  String get subscriptionResumedSnack => 'Na-resume ang subscription';

  @override
  String subscriptionSetToCancelOn(String when) {
    return 'Naka-set na kakanselahin ang subscription sa $when';
  }

  @override
  String get subscriptionOverPlanLimitTitle =>
      'Sobra ka na sa limit ng plan mo';

  @override
  String get subscriptionNeedMoreRoomTitle => 'Kailangan pa ng espasyo?';

  @override
  String subscriptionOverLimitBody(String tier) {
    return 'Sobra ka na sa limit ng $tier. I-lock ang mga hindi ginagamit na boarding house o kwarto sa baba para bumagay sa plan mo, o mag-upgrade para sa mas marami.';
  }

  @override
  String get subscriptionUpgradeUpsellBody =>
      'Mag-upgrade para sa mas maraming boarding house at kwarto habang lumalaki ang negosyo mo.';

  @override
  String get subscriptionSeePlansPricing => 'Tingnan ang mga plan at presyo';

  @override
  String get subscriptionRequestDowngradeTitle => 'Mag-request ng downgrade';

  @override
  String subscriptionAlreadyLowestBody(String tier) {
    return 'Nasa $tier plan ka na — ang pinakamababang tier, kaya wala nang mai-downgrade.';
  }

  @override
  String subscriptionAlreadyHighestBody(String tier) {
    return 'Nasa $tier plan ka na — ang pinakamataas na tier, kaya wala nang mai-upgrade.';
  }

  @override
  String subscriptionPickLowerTierBody(String tier) {
    return 'Nasa $tier plan ka ngayon. Pumili ng mas mababang tier — kukumpirmahin at aasikasuhin ito ng admin kasama ka.';
  }

  @override
  String subscriptionPickHigherTierBody(String tier) {
    return 'Nasa $tier plan ka ngayon. Pumili ng mas mataas na tier — kukumpirmahin ng admin at aasikasuhin ang bayad kasama ka.';
  }

  @override
  String get subscriptionNoteLabel => 'Note (optional)';

  @override
  String get subscriptionDowngradeNoteHint =>
      'hal. Magbabawas ng isang boarding house na lang.';

  @override
  String get subscriptionUpgradeNoteHint =>
      'hal. Magdadagdag ng pangalawang boarding house next month.';

  @override
  String subscriptionRequestTierButton(String tier) {
    return 'I-request ang $tier';
  }

  @override
  String get subscriptionDowngradeRequestSentSnack =>
      'Naipadala na ang downgrade request. Makikipag-ugnayan kami para aasikasuhin ito.';

  @override
  String get subscriptionUpgradeRequestSentSnack =>
      'Naipadala na ang upgrade request. Makikipag-ugnayan kami para aasikasuhin ang bayad.';

  @override
  String get reportsArrearsAgingTitle => 'Arrears aging';

  @override
  String get reportsRevenueReportTitle => 'Revenue report';

  @override
  String get reportsPnlTitle => 'Profit & loss';

  @override
  String get reportsExportTooltip => 'I-export';

  @override
  String get reportsExportAsPdf => 'I-export bilang PDF';

  @override
  String get reportsExportAsCsv => 'I-export bilang CSV';

  @override
  String get reportsExportAsXlsx => 'I-export bilang XLSX';

  @override
  String get reportsPreparingExport => 'Inihahanda ang export…';

  @override
  String get reportsSectionMonthlyBreakdown => 'Buwanang breakdown';

  @override
  String get reportsSectionByHouse => 'Ayon sa boarding house';

  @override
  String get reportsPreset3Months => '3 buwan';

  @override
  String get reportsPreset6Months => '6 na buwan';

  @override
  String get reportsPreset12Months => '12 buwan';

  @override
  String get reportsPresetCustom => 'Custom';

  @override
  String get reportsHouseFilterLabel => 'Boarding house';

  @override
  String get reportsAllHousesOption => 'Lahat ng boarding house';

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
  String get arrearsEmptyTitle => 'Walang overdue';

  @override
  String get arrearsEmptyMessage =>
      'Bayad na lahat — walang natitirang balanse.';

  @override
  String arrearsTotalOverdue(String amount) {
    return 'Kabuuang overdue $amount';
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
  String get arrearsUnclaimedTenancy => 'Walang tenant';

  @override
  String get arrearsMovedOutBadge => 'Umalis na';

  @override
  String arrearsOwesAmount(String amount) {
    return 'May utang na $amount';
  }

  @override
  String arrearsBillDue(String type, String date) {
    return '$type · due $date';
  }

  @override
  String get arrearsBucket90Suffix => ' · 90+';

  @override
  String get pnlEmptyTitle => 'Wala pang aktibidad';

  @override
  String get pnlEmptyMessage =>
      'Lalabas dito ang revenue at gastos sa range na ito.';

  @override
  String get pnlKpiRevenue => 'Revenue';

  @override
  String get pnlKpiExpenses => 'Gastos';

  @override
  String get pnlKpiNet => 'Netong kita';

  @override
  String pnlMonthRevenueExpenses(String revenue, String expenses) {
    return 'Revenue $revenue · Gastos $expenses';
  }

  @override
  String pnlHouseNet(String amount) {
    return 'Netong kita $amount';
  }

  @override
  String get revenueEmptyTitle => 'Wala pang revenue';

  @override
  String get revenueEmptyMessage =>
      'Lalabas dito ang mga tinanggap na bayad sa range na ito.';

  @override
  String get revenueKpiTotalRevenue => 'Kabuuang revenue';

  @override
  String get revenueKpiAvgOccupancy => 'Avg occupancy';

  @override
  String get revenueEmailMonthlyToggleTitle =>
      'I-email sa akin ang buwanang report';

  @override
  String get revenueEmailMonthlyToggleSubtitle =>
      'Revenue at arrears spreadsheets tuwing ika-1 ng buwan';

  @override
  String revenueOccupiedPercent(int percent) {
    return '$percent% occupied';
  }

  @override
  String revenueHouseTotal(String amount) {
    return 'Total $amount';
  }

  @override
  String get expensesEditTitle => 'I-edit ang gastos';

  @override
  String get expensesNewTitle => 'Bagong gastos';

  @override
  String get expensesAmountLabel => 'Halaga (₱)';

  @override
  String get expensesAmountInvalid => 'Maglagay ng valid na halaga';

  @override
  String get expensesCategoryLabel => 'Kategorya';

  @override
  String get expensesCategoryRepairs => 'Pagkukumpuni';

  @override
  String get expensesCategoryUtilities => 'Utilities';

  @override
  String get expensesCategorySupplies => 'Supplies';

  @override
  String get expensesCategoryTaxes => 'Buwis';

  @override
  String get expensesCategoryOther => 'Iba pa';

  @override
  String get expensesDateIncurredLabel => 'Petsa ng gastos';

  @override
  String get expensesNoteLabel => 'Note (optional)';

  @override
  String get expensesNoteHint => 'hal. Plumber — tulo sa banyo';

  @override
  String get expensesNoteTooLong => 'Dapat hindi lalagpas sa 500 characters';

  @override
  String get expensesUpdatedSnack => 'Na-update ang gastos';

  @override
  String get expensesAddedSnack => 'Naidagdag ang gastos';

  @override
  String get expensesAddButton => 'Idagdag ang gastos';

  @override
  String get expensesTitle => 'Mga Gastos';

  @override
  String get expensesEmptyTitle => 'Wala pang gastos';

  @override
  String get expensesEmptyArchivedMessage =>
      'Walang naitalang gastos ang boarding house na ito.';

  @override
  String get expensesEmptyMessage =>
      'I-log dito ang pagkukumpuni, utilities, supplies, at iba pang gastos ng boarding house para ma-track laban sa revenue.';

  @override
  String get expensesAllFilterChip => 'Lahat';

  @override
  String get expensesDeleteTitle => 'Burahin ang gastos?';

  @override
  String expensesDeleteBody(String category, String amount) {
    return 'Permanenteng aalisin ang $category na gastos na $amount.';
  }

  @override
  String get expensesDeletedSnack => 'Nabura ang gastos';

  @override
  String get expensesNounPlural => 'gastos';

  @override
  String get catalogTitle => 'Catalog';

  @override
  String get catalogOrderTitle => 'Order';

  @override
  String get catalogAddItem => 'Magdagdag ng item';

  @override
  String get catalogOwnerEmptyTitle => 'Wala pang mga item';

  @override
  String get catalogOwnerEmptyBody =>
      'Magdagdag ng tubig, pagkain, o load na puwedeng i-order ng mga tenant.';

  @override
  String get catalogArchiveConfirmTitle => 'I-archive ang item?';

  @override
  String catalogArchiveConfirmBody(String name) {
    return 'Itatago ang \"$name\" mula sa mga tenant. Mananatili ang record ng mga umiiral na order.';
  }

  @override
  String get catalogArchiveAction => 'I-archive';

  @override
  String get catalogPromoBadge => 'Promo';

  @override
  String get catalogPromoScheduledBadge => 'May naka-iskedyul na promo';

  @override
  String catalogPriceWasPrice(String effectivePrice, String price) {
    return '$effectivePrice (dati\'y $price)';
  }

  @override
  String get catalogOutOfStock => 'Ubos na ang stock';

  @override
  String catalogStockCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count na stock',
      one: '1 na stock',
    );
    return '$_temp0';
  }

  @override
  String catalogStockLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count na natitira',
      one: '1 na natitira',
    );
    return '$_temp0';
  }

  @override
  String get catalogTenantEmptyTitle => 'Walang available';

  @override
  String get catalogTenantEmptyBody =>
      'Wala pa munang na-list na item ang owner mo.';

  @override
  String get catalogAddToCart => 'Idagdag';

  @override
  String get catalogEditItemTitle => 'I-edit ang item';

  @override
  String get catalogNameHint => 'hal. Mineral water 500ml';

  @override
  String get catalogFieldRequired => 'Kailangan';

  @override
  String get catalogPriceLabel => 'Presyo';

  @override
  String get catalogInvalidPriceError => 'Maglagay ng valid na presyo';

  @override
  String get catalogPriceMustBePositive => 'Dapat mas malaki sa zero';

  @override
  String get catalogCategoryLabel => 'Kategorya (optional)';

  @override
  String get catalogCategoryHint => 'hal. Pagkain, Load, Tubig';

  @override
  String get catalogStockCountLabel => 'Bilang ng stock (optional)';

  @override
  String get catalogStockCountHint => 'hal. 20';

  @override
  String get catalogStockCountHelper => 'Iwanang blangko kung unlimited';

  @override
  String get catalogStockCountInvalid => 'Maglagay ng buong numero, 0 pataas';

  @override
  String get catalogPromoPriceLabel => 'Presyong promo (optional)';

  @override
  String get catalogPromoPriceHelper => 'Iwanang blangko kung walang promo';

  @override
  String get catalogPromoPriceTooHigh =>
      'Dapat mas mababa sa regular na presyo';

  @override
  String get catalogPromoStartsLabel => 'Simula ng promo (optional)';

  @override
  String get catalogPromoEndsLabel => 'Katapusan ng promo (optional)';

  @override
  String get catalogClearDate => 'I-clear';

  @override
  String get catalogSaveChanges => 'I-save ang mga pagbabago';

  @override
  String cartReviewButton(int count, String total) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count na item',
      one: '$count item',
    );
    return 'I-review · $_temp0 · $total';
  }

  @override
  String get cartTitle => 'Ang order mo';

  @override
  String get cartNoteLabel => 'Note (optional)';

  @override
  String get cartDeliveryTimeLabel => 'Oras ng delivery (optional)';

  @override
  String get orderNoneOption => 'Wala';

  @override
  String get orderSlotMorning => 'Umaga';

  @override
  String get orderSlotAfternoon => 'Hapon';

  @override
  String get orderSlotEvening => 'Gabi';

  @override
  String get orderPlaceButton => 'I-place ang order';

  @override
  String get orderMyOrdersTitle => 'Mga order ko';

  @override
  String get orderOwnerListTitle => 'Mga Order';

  @override
  String orderPendingBanner(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ang naghihintay ng kumpirmasyon',
      one: '1 ang naghihintay ng kumpirmasyon',
    );
    return '$_temp0';
  }

  @override
  String get orderEmptyTitle => 'Wala pang order';

  @override
  String get orderOwnerEmptyBody =>
      'Lalabas dito ang mga order ng iyong mga tenant.';

  @override
  String get orderTenantEmptyBody =>
      'Mag-order mula sa catalog at subaybayan ito dito.';

  @override
  String get orderConfirmTitle => 'Kumpirmahin ang order?';

  @override
  String orderConfirmBody(String amount) {
    return 'Gagawa ng bill na $amount para sa tenant.';
  }

  @override
  String get orderConfirmAction => 'Kumpirmahin';

  @override
  String get orderDeclineTitle => 'Tanggihan ang order?';

  @override
  String get orderDeclineReasonLabel => 'Dahilan (optional)';

  @override
  String get orderDeclineAction => 'Tanggihan';

  @override
  String get orderCancelTitle => 'Kanselahin ang order?';

  @override
  String orderCancelBody(String amount) {
    return 'Mavo-void nito ang naka-link na bill ($amount). Hindi na ito puwedeng bawiin.';
  }

  @override
  String get orderCancelAction => 'Kanselahin ang order';

  @override
  String get orderCancelWithdrawBody => 'Ire-withdraw ang request na ito.';

  @override
  String get orderCancelKeepAction => 'Panatilihin';

  @override
  String get orderRefundConfirmTitle => 'I-refund ang order?';

  @override
  String get orderRefundConfirmBody =>
      'Mama-mark ang order bilang refunded at mavo-void ang hindi pa bayad nitong bill. Kung nakabayad na ang tenant, utang mo pa rin sa kanila ang halagang iyon.';

  @override
  String get orderRefundConfirmAction => 'I-refund ang order';

  @override
  String get orderRefundAction => 'I-refund';

  @override
  String orderRefundedWithDueSnack(String amount) {
    return 'Na-refund ang order — $amount ang dapat ibalik sa tenant';
  }

  @override
  String get orderRefundedSnack => 'Na-refund ang order';

  @override
  String orderNoteLabel(String note) {
    return 'Note: $note';
  }

  @override
  String orderRequestedLabel(String slot) {
    return 'Hiniling: $slot';
  }

  @override
  String orderTotalLabel(String amount) {
    return 'Total $amount';
  }

  @override
  String get orderMarkDeliveredAction => 'I-mark na delivered';

  @override
  String orderDeclineReasonDisplay(String reason) {
    return 'Dahilan: $reason';
  }

  @override
  String orderDeclinedReasonDisplay(String reason) {
    return 'Tinanggihan: $reason';
  }

  @override
  String get orderPayAction => 'Magbayad';

  @override
  String get orderNoActiveRoomTitle => 'Walang aktibong kwarto';

  @override
  String get orderNoActiveRoomBody =>
      'Hindi naka-link ang account mo sa kwarto ngayon. Makipag-ugnayan sa owner ng boarding house mo.';

  @override
  String get orderStatusPending => 'Pending';

  @override
  String get orderStatusConfirmed => 'Nakumpirma';

  @override
  String get orderStatusFulfilled => 'Na-deliver';

  @override
  String get orderStatusDeclined => 'Tinanggihan';

  @override
  String get orderStatusCancelled => 'Nakansela';

  @override
  String get orderStatusRefunded => 'Na-refund';

  @override
  String get billTemplatesTitle => 'Paulit-ulit na singil';

  @override
  String get billTemplatesAddAction => 'Magdagdag ng template';

  @override
  String get billTemplatesEmptyTitle => 'Wala pang paulit-ulit na singil';

  @override
  String get billTemplatesEmptyArchivedBody =>
      'Walang naka-record na paulit-ulit na singil ang boarding house na ito.';

  @override
  String get billTemplatesEmptyBody =>
      'I-set up ang kuryente, tubig, o wifi minsan lang at awtomatiko nang sisingilin ito ng StayNa bawat buwan.';

  @override
  String get billTemplatesDeactivateTitle => 'I-deactivate ang template?';

  @override
  String get billTemplatesReactivateTitle => 'I-reactivate ang template?';

  @override
  String billTemplatesDeactivateBody(String description) {
    return 'Hihinto na ang \"$description\" sa paggawa ng mga bill. Hindi maaapektuhan ang mga bill na na-issue na.';
  }

  @override
  String billTemplatesReactivateBody(String description) {
    return 'Magpapatuloy ulit ang \"$description\" sa paggawa ng bill bawat buwan.';
  }

  @override
  String get billTemplatesDeactivateAction => 'I-deactivate';

  @override
  String get billTemplatesReactivateAction => 'I-reactivate';

  @override
  String get billTemplatesDeactivatedSnack => 'Na-deactivate ang template';

  @override
  String get billTemplatesReactivatedSnack => 'Na-reactivate ang template';

  @override
  String get billTemplatesWholeHouse => 'Buong boarding house';

  @override
  String get billTemplatesSingleTenant => 'Iisang tenant';

  @override
  String get billTemplatesActiveStatus => 'Aktibo';

  @override
  String get billTemplatesInactiveStatus => 'Hindi aktibo';

  @override
  String get billTemplatesChooseTenantError =>
      'Pumili ng tenant para sa template na ito';

  @override
  String get billTemplatesEditTitle => 'I-edit ang paulit-ulit na singil';

  @override
  String get billTemplatesNewTitle => 'Bagong paulit-ulit na singil';

  @override
  String get billTemplatesNameHint => 'hal. Kuryente';

  @override
  String get billTemplatesFieldRequired => 'Kailangan';

  @override
  String get billTemplatesNameTooLong =>
      'Panatilihing hindi lalagpas sa 200 characters';

  @override
  String get billTemplatesAmountLabel => 'Halaga (₱)';

  @override
  String get billTemplatesInvalidAmount => 'Maglagay ng valid na halaga';

  @override
  String get billTemplatesDueDayLabel => 'Due day';

  @override
  String get billTemplatesDueDayHelper =>
      'Araw ng buwan kung kailan due ang nabuong bill (1–28)';

  @override
  String get billTemplatesDueDayInvalid =>
      'Maglagay ng araw mula 1 hanggang 28';

  @override
  String get billTemplatesScopeLabel => 'Saklaw';

  @override
  String get billTemplatesWholeHouseDesc =>
      'Buong boarding house — sinisingil ang bawat aktibong tenant kada period.';

  @override
  String get billTemplatesSingleTenantFixedDesc =>
      'Iisang tenant — naka-fix na sa paggawa, hindi na puwedeng baguhin.';

  @override
  String get billTemplatesSaveChanges => 'I-save ang mga pagbabago';

  @override
  String get billTemplatesUpdatedSnack => 'Na-update ang template';

  @override
  String get billTemplatesAddedSnack => 'Naidagdag ang template';

  @override
  String get billTemplatesWholeHouseHint =>
      'Sinisingil ang bawat aktibong tenant kada period.';

  @override
  String get billTemplatesSingleTenantHint =>
      'Sinisingil lang ang tenant na pipiliin mo sa baba.';

  @override
  String get billTemplatesNoActiveTenants =>
      'Walang aktibong tenant sa boarding house na ito.';

  @override
  String get billTemplatesTenantLabel => 'Tenant';

  @override
  String get faqTitle => 'Mga FAQ';

  @override
  String get faqQ1 => 'Paano sumali ang isang tenant sa isang boarding house?';

  @override
  String get faqA1 =>
      'Gumagawa ang mga owner ng invite kapag nagdadagdag ng tenant sa isang kwarto — isang one-time code na may expiry date, ipinapakita sa isang copyable dialog. Ilalagay ng tenant ang code na iyon sa registration screen, kasama ang kanilang pangalan, email, at password, para i-activate ang kanilang account at i-link ito sa kwarto.';

  @override
  String get faqQ2 => 'Paano ako magsu-submit ng bayad sa renta?';

  @override
  String get faqA2 =>
      'Buksan ang bill mula sa Bills at i-tap ang Submit payment. Ilagay ang halagang binayad at mag-attach ng litrato ng resibo o deposit slip mo — required ang proof photo. Puwede ang partial payment; kung magbabayad ka nang higit sa natitirang balanse, kailangan pa rin ng approval ng owner mo ang sobra. Lalabas ang bayad bilang Pending review hanggang magdesisyon ang owner mo.';

  @override
  String get faqQ3 =>
      'Bakit pending pa rin ang bayad ko, o bakit ito na-reject?';

  @override
  String get faqA3 =>
      'Hinihintay muna ng bawat na-submit na bayad na i-check ng owner mo ang proof bago ito mai-post sa bill. Kung na-reject ito, lalabas ang dahilan na binigay ng owner mo mismo sa row ng bayad para malaman mo kung ano ang aayusin bago mag-resubmit.';

  @override
  String get faqQ4 => 'Paano ako makakakuha ng resibo para sa isang bayad?';

  @override
  String get faqA4 =>
      'Kapag tinanggap na ng owner mo ang bayad, lalabas ang receipt icon sa row ng bayad na iyon sa bill detail — i-tap ito para makagawa at maka-share ng PDF receipt.';

  @override
  String get faqQ5 =>
      'Puwede ko bang makita ang buong statement ng account ko?';

  @override
  String get faqA5 =>
      'I-tap ang document icon sa itaas ng Bills para sa iyong Statement of Account — isang dated na ledger ng bawat singil at bayad, may kasamang PDF export. Available ito kung nasa Pro plan ang owner mo.';

  @override
  String get faqQ6 =>
      'Paano ako mag-report ng maintenance issue o magtanong tungkol sa bill?';

  @override
  String get faqA6 =>
      'I-tap ang + sa Tickets, pumili ng kategorya, maglagay ng title at description, at puwede ring mag-attach ng hanggang 3 litrato. Mano-notify ang owner mo at puwede siyang sumagot sa parehong thread — subaybayan ito mula Open patungong In progress hanggang Resolved.';

  @override
  String get faqQ7 =>
      'Sino ang nagdadagdag ng guest na kasama ko, at may bayad ba ito?';

  @override
  String get faqA7 =>
      'Ang owner mo ang nagdadagdag ng guest sa tenancy mo — pangalan, optional na litrato, at kadalasang buwanang bayad na idinadagdag sa kwarto mo. Kung kailangan mong magdagdag o mag-alis ng guest, sabihin sa owner mo; hindi ito self-service.';

  @override
  String get faqQ8 => 'Paano ko ire-review ang isang na-submit na bayad?';

  @override
  String get faqA8 =>
      'Buksan ito mula sa Pending list ng Payments tab. Ipo-post ito ng Accept sa ledger ng bill at mano-notify ang tenant; kailangan ng dahilan sa Reject, at makikita ito ng tenant sa kanilang side.';

  @override
  String get faqQ9 => 'Paano ko ililipat ang isang tenant sa ibang kwarto?';

  @override
  String get faqA9 =>
      'Buksan ang detail ng tenant at piliin ang Transfer room, pagkatapos pumili ng bagong kwarto at effective date. Makakatanggap ang lumang kwarto ng prorated close-out bill at ang bagong kwarto ng prorated bill ayon sa rate nito — hindi kailanman naaapektuhan ang mga bill na may accepted na bayad na.';

  @override
  String get faqQ10 =>
      'Paano gumagana ang paglipat ng tenant palabas (move-out)?';

  @override
  String get faqA10 =>
      'Mula sa detail ng tenant, gamitin ang move-out action. Puwede mong i-apply ang anumang deposit o advance na hawak papunta sa mga hindi pa bayad na bill at magdagdag ng note; agad na mabakante ang room slot at ma-archive ang tenancy pero mananatili ang history nito.';

  @override
  String get faqQ11 =>
      'Puwede ko bang kanselahin o itama ang isang bill matapos itong ma-issue?';

  @override
  String get faqA11 =>
      'Oo — i-void ito mula sa bill detail kasama ang dahilan na makikita ng tenant. Aalisin sa ledger at statement ng tenant ang anumang accepted na bayad sa bill na iyon; ang mga pending naman ay awtomatikong ire-reject at mano-notify ang tenant.';

  @override
  String get faqQ12 =>
      'Saan ko ise-set ang grace period, accepted payment methods, o mga patakaran sa late payment?';

  @override
  String get faqA12 =>
      'Sa detail screen ng bawat tenant, sa ilalim ng Payment terms. Anuman ang i-set mo doon — grace period, accepted methods, late rules — makikita rin ito ng tenant na iyon sa sarili nilang My Room screen.';

  @override
  String get updateGateBannerBody => 'May bagong version na ng StayNa.';

  @override
  String get updateGateLaterAction => 'Mamaya na';

  @override
  String get updateGateUpdateAction => 'I-update';

  @override
  String get updateGateRequiredTitle => 'Kailangan ng update';

  @override
  String get updateGateRequiredBody =>
      'Hindi na suportado ang version na ito ng StayNa. Mangyaring i-update sa pinakabagong version para magpatuloy.';

  @override
  String get updateGateGetUpdateAction => 'Kunin ang update';

  @override
  String get updateGateInstallFallback =>
      'I-install ang pinakabagong version mula sa pinagkunan mo ng app.';

  @override
  String get languageTitle => 'Wika';

  @override
  String get languageSystemDefault => 'Default ng system';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageFilipino => 'Filipino';

  @override
  String get commonErrorTitle => 'May nagkaproblema';

  @override
  String get commonShow => 'Ipakita';

  @override
  String get commonHide => 'Itago';

  @override
  String get welcomeTitle => 'Bahay, organisado.';

  @override
  String get welcomeHaveInviteCode => 'May invite code ako';

  @override
  String get welcomeFootnote =>
      'Ang mga may-ari ay binibigyan ng login ng StayNa team. Ang mga nangungupahan ay sumasali gamit ang code mula sa may-ari.';

  @override
  String get loginTitle => 'Maligayang pagbabalik';

  @override
  String get loginSubtitle => 'Mag-log in sa iyong boarding house.';

  @override
  String get loginPasswordHint => 'Iyong password';

  @override
  String get expensesTotalLabel => 'Kabuuang gastos';

  @override
  String expensesTotalNote(String count) {
    return '$count gastos na nakalista';
  }

  @override
  String get imageUnavailable => 'Hindi ma-load ang larawang ito.';

  @override
  String get catalogIntro => 'Mao-order ng mga tenant ang mga naka-on.';

  @override
  String get catalogSwipeHint =>
      'I-swipe pakanan para i-edit, pakaliwa para i-archive.';

  @override
  String get catalogItemNotFoundTitle => 'Hindi nahanap ang item';

  @override
  String get catalogItemNotFoundMessage =>
      'Maaaring na-archive na ito. Buksan ito mula sa catalog.';

  @override
  String get houseRulesSwipeHint =>
      'I-swipe pakanan para i-edit, pakaliwa para burahin.';

  @override
  String get billTemplatesNotFoundTitle =>
      'Hindi nahanap ang paulit-ulit na singil';

  @override
  String get billTemplatesNotFoundMessage =>
      'Buksan ito mula sa listahan ng paulit-ulit na singil.';

  @override
  String get expensesNotFoundTitle => 'Hindi nahanap ang gastos';

  @override
  String get expensesNotFoundMessage =>
      'Maaaring nabura na ito. Buksan ito mula sa listahan ng gastos.';

  @override
  String get orderTotalWord => 'Kabuuan';

  @override
  String get dashboardCollectedThisMonthLabel => 'Nakolekta ngayong buwan';

  @override
  String dashboardPaymentsToReviewCount(String count) {
    return 'Bayad na dapat i-review: $count';
  }

  @override
  String get dashboardReviewAction => 'I-review';

  @override
  String dashboardOccupiedOfCapacity(String occupied, String capacity) {
    return '$occupied sa $capacity';
  }

  @override
  String get arrearsTotalOverdueLabel => 'Kabuuang overdue';

  @override
  String arrearsBucketDays(String range) {
    return '$range araw';
  }

  @override
  String get billsTicketLeftToPay => 'Natitirang babayaran';

  @override
  String billsTicketPaidCaption(String amount) {
    return '$amount bayad na';
  }

  @override
  String billsTicketOfTotal(String amount) {
    return 'sa $amount';
  }

  @override
  String get billsTicketDueLabel => 'Due';

  @override
  String get billsTicketBilledLabel => 'Siningil';

  @override
  String billsTicketPaymentsCount(String count) {
    return 'Mga bayad: $count';
  }

  @override
  String tenancyRentHeroNote(String dueDay, String date) {
    return 'buwanan, due $dueDay · lumipat noong $date';
  }

  @override
  String get tenancyStatementButton => 'Statement';

  @override
  String roomsHeroNote(String occupancy) {
    return 'buwanan · $occupancy';
  }

  @override
  String get profileReplayTour => 'Ulitin ang app tour';

  @override
  String get profileReplayTourSubtitle =>
      'Ipakita muli ang mga gabay sa bawat screen';

  @override
  String get profileTourReset =>
      'Na-reset ang tour. Lalabas itong muli sa bawat screen na babalikan mo.';

  @override
  String get appearanceBrightness => 'Liwanag';

  @override
  String get appearanceLight => 'Maliwanag';

  @override
  String get appearanceSystem => 'System';

  @override
  String get appearanceDark => 'Madilim';

  @override
  String get appearanceTheme => 'Tema';

  @override
  String get appearanceAccent => 'Kulay ng accent';

  @override
  String appearanceAccentSwatch(String number) {
    return 'Kulay ng accent $number';
  }

  @override
  String get appearanceUseThemeAccent => 'Gamitin ang kulay ng tema';

  @override
  String get appearanceTenantsNote =>
      'Nalalapat din ang tema mo sa mga tenant mo.';

  @override
  String get appearanceSetByLandlord => 'Itinakda ng iyong landlord';

  @override
  String statementsBalanceLabel(String amount) {
    return 'Balanse $amount';
  }

  @override
  String paymentsReviewHeroLabel(String tenant) {
    return 'Nagbayad si $tenant';
  }

  @override
  String paymentsReviewHeroNote(String bill, String amount) {
    return 'para sa $bill na $amount';
  }

  @override
  String get notificationsUnread => 'Hindi pa nababasa';

  @override
  String get myRoomBedsLabel => 'Higaan';

  @override
  String myRoomBedsValue(String occupied, String capacity) {
    return '$occupied sa $capacity';
  }

  @override
  String myRoomDueDayValue(String day) {
    return 'Ika-$day';
  }

  @override
  String get ticketsAddPhotoTooltip => 'Magdagdag ng larawan';

  @override
  String get ticketsRemovePhotoTooltip => 'Alisin ang larawan';

  @override
  String catalogAddOneTooltip(String name) {
    return 'Dagdagan ng isa ang $name';
  }

  @override
  String catalogRemoveOneTooltip(String name) {
    return 'Bawasan ng isa ang $name';
  }
}
