import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/domain/auth_user.dart';
import '../../features/auth/presentation/change_password_screen.dart';
import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/splash_screen.dart';
import '../../features/auth/presentation/verify_email_screen.dart';
import '../../features/auth/presentation/welcome_screen.dart';
import '../../features/branding/application/branding_providers.dart';
import '../../features/bill_templates/domain/models.dart';
import '../../features/bill_templates/presentation/bill_template_form_screen.dart';
import '../../features/bill_templates/presentation/owner_bill_templates_screen.dart';
import '../../features/bills/domain/models.dart';
import '../../features/bills/presentation/add_charge_screen.dart';
import '../../features/bills/presentation/bill_detail_screen.dart';
import '../../features/bills/presentation/bills_screen.dart';
import '../../features/bills/presentation/owner_bills_screen.dart';
import '../../features/bills/presentation/submit_payment_screen.dart';
import '../../features/expenses/domain/models.dart';
import '../../features/expenses/presentation/expense_form_screen.dart';
import '../../features/expenses/presentation/owner_expenses_screen.dart';
import '../../features/house_rules/presentation/owner_house_rules_screen.dart';
import '../../features/house_rules/presentation/tenant_house_rules_screen.dart';
import '../../features/my_room/presentation/my_room_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/payments/domain/models.dart';
import '../../features/payments/presentation/payment_review_screen.dart';
import '../../features/payments/presentation/payments_screen.dart';
import '../../features/profile/presentation/delete_account_screen.dart';
import '../../features/profile/presentation/edit_profile_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/rooms/domain/models.dart';
import '../../features/ordering/domain/models.dart' as ordering;
import '../../features/ordering/presentation/catalog_item_form_screen.dart';
import '../../features/ordering/presentation/owner_catalog_screen.dart';
import '../../features/ordering/presentation/owner_orders_screen.dart';
import '../../features/ordering/presentation/tenant_catalog_screen.dart';
import '../../features/ordering/presentation/tenant_orders_screen.dart';
import '../../features/rooms/presentation/house_detail_screen.dart';
import '../../features/rooms/presentation/house_form_screen.dart';
import '../../features/rooms/presentation/room_detail_screen.dart';
import '../../features/rooms/presentation/room_form_screen.dart';
import '../../features/rooms/presentation/rooms_screen.dart';
import '../../features/rooms/presentation/guest_form_screen.dart';
import '../../features/rooms/presentation/tenant_detail_screen.dart';
import '../../features/rooms/presentation/tenant_form_screen.dart';
import '../../features/rooms/presentation/tenant_identity_screen.dart';
import '../../features/rooms/presentation/transfer_room_screen.dart';
import '../../features/settings/presentation/appearance_screen.dart';
import '../../features/statements/presentation/statement_screen.dart';
import '../../features/reports/presentation/arrears_aging_screen.dart';
import '../../features/reports/presentation/pnl_report_screen.dart';
import '../../features/reports/presentation/revenue_report_screen.dart';
import '../../features/subscription/domain/models.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/faq/presentation/faq_screen.dart';
import '../../features/subscription/presentation/request_downgrade_screen.dart';
import '../../features/subscription/presentation/request_upgrade_screen.dart';
import '../../features/tickets/presentation/new_ticket_screen.dart';
import '../../features/tickets/presentation/owner_tickets_screen.dart';
import '../../features/tickets/presentation/ticket_detail_screen.dart';
import '../../features/tickets/presentation/tickets_screen.dart';
import '../../features/visitor_passes/presentation/new_visitor_pass_screen.dart';
import '../../features/visitor_passes/presentation/owner_visitor_passes_screen.dart';
import '../../features/visitor_passes/presentation/visitor_passes_screen.dart';
import '../../l10n/gen/app_localizations.dart';
import '../observability/sentry.dart';
import '../widgets/swipeable_shell_body.dart';
import 'bubble_transition.dart';
import 'role_shell.dart';
import 'unknown_route_screen.dart';

// Create and edit flows push onto the root navigator (`parentNavigatorKey`)
// so they cover the shell: full-screen, no tab bar. Their paths are unchanged.
final _rootNavigatorKey = GlobalKey<NavigatorState>();

// One navigator key per branch, shared between each StatefulShellBranch and the
// SwipeableShellBody so the pager can read a branch's `canPop` (root-only swipe
// gate). Length must equal the tab count of the matching shell.
final _tenantBranchKeys = List.generate(5, (_) => GlobalKey<NavigatorState>());
final _ownerBranchKeys = List.generate(5, (_) => GlobalKey<NavigatorState>());

/// Maps the `?status=` deep-link query to a [BillStatus]; unknown/absent → null
/// ("All"). Accepts the API casing the owner-wide bills screen emits.
BillStatus? _billStatusFromQuery(String? value) =>
    switch (value?.toUpperCase()) {
      'UNPAID' => BillStatus.unpaid,
      'PARTIAL' => BillStatus.partial,
      'PAID' => BillStatus.paid,
      'OVERDUE' => BillStatus.overdue,
      _ => null,
    };

// Tab labels resolve through the ARB at build time; constant tear-offs keep
// the tab lists `const` (see [ShellTab.label]).
String _homeLabel(AppLocalizations l10n) => l10n.tabHome;
String _billsLabel(AppLocalizations l10n) => l10n.tabBills;
String _ticketsLabel(AppLocalizations l10n) => l10n.tabTickets;
String _alertsLabel(AppLocalizations l10n) => l10n.tabAlerts;
String _profileLabel(AppLocalizations l10n) => l10n.tabProfile;
String _dashboardLabel(AppLocalizations l10n) => l10n.tabDashboard;
String _roomsLabel(AppLocalizations l10n) => l10n.tabRooms;
String _paymentsLabel(AppLocalizations l10n) => l10n.tabPayments;

const _tenantTabs = [
  ShellTab(
    label: _homeLabel,
    icon: Icons.home_outlined,
    selectedIcon: Icons.home,
  ),
  ShellTab(
    label: _billsLabel,
    icon: Icons.receipt_long_outlined,
    selectedIcon: Icons.receipt_long,
  ),
  ShellTab(
    label: _ticketsLabel,
    icon: Icons.support_agent_outlined,
    selectedIcon: Icons.support_agent,
  ),
  ShellTab(
    label: _alertsLabel,
    icon: Icons.notifications_outlined,
    selectedIcon: Icons.notifications,
    showsUnreadBadge: true,
  ),
  ShellTab(
    label: _profileLabel,
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
  ),
];

/// The auth-driven route decision, extracted from the [GoRouter] `redirect`
/// closure so it can be unit-tested. Returns where to send the user, or null
/// to stay put.
@visibleForTesting
String? authRedirect({
  required AsyncValue<AuthUser?> auth,
  required String location,
  bool welcomeSeen = true,
}) {
  // Screens reachable while signed out.
  final onAuthScreen =
      location == '/welcome' ||
      location == '/login' ||
      location == '/register' ||
      location == '/forgot-password';

  // Stay put on auth screens while a login/register attempt is in flight (or
  // just failed), so the failure shows its inline error on the same screen.
  //
  // Anywhere else, `isLoading` means the cold-start restore is running and
  // `hasError` means it failed TRANSIENTLY (offline, 5xx): that is NOT
  // signed-out — valid tokens may still sit in secure storage — so hold on
  // /splash, which shows the retry treatment. A genuine 401 during restore
  // resolves to `AsyncData(null)` instead and falls through to /login below.
  if (auth.isLoading || auth.hasError) {
    return onAuthScreen || location == '/splash' ? null : '/splash';
  }

  final user = auth.valueOrNull;
  // Signed out: a first launch lands on the welcome screen, after that on
  // the login screen.
  if (user == null) {
    return onAuthScreen ? null : (welcomeSeen ? '/login' : '/welcome');
  }

  // Admin-issued temporary password: hold the user on the change-password
  // screen until they set their own. Runs before the shell/home routing so no
  // tab is reachable with a temp password; the flag clears with the fresh
  // session a successful change returns.
  if (user.mustChangePassword) {
    return location == '/profile/change-password'
        ? null
        : '/profile/change-password';
  }

  final home = user.role == UserRole.owner ? '/o/dashboard' : '/t/home';
  if (onAuthScreen || location == '/splash') return home;
  if (user.role == UserRole.owner && location.startsWith('/t/')) {
    return home;
  }
  if (user.role == UserRole.tenant && location.startsWith('/o/')) {
    return home;
  }
  return null;
}

const _ownerTabs = [
  ShellTab(
    label: _dashboardLabel,
    icon: Icons.space_dashboard_outlined,
    selectedIcon: Icons.space_dashboard,
  ),
  ShellTab(
    label: _roomsLabel,
    icon: Icons.meeting_room_outlined,
    selectedIcon: Icons.meeting_room,
  ),
  ShellTab(
    label: _paymentsLabel,
    icon: Icons.payments_outlined,
    selectedIcon: Icons.payments,
  ),
  ShellTab(
    label: _ticketsLabel,
    icon: Icons.support_agent_outlined,
    selectedIcon: Icons.support_agent,
  ),
  ShellTab(
    label: _profileLabel,
    icon: Icons.person_outline,
    selectedIcon: Icons.person,
  ),
];

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(authControllerProvider, (_, __) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: refresh,
    // Capture navigation breadcrumbs only when Sentry is active (non-empty DSN);
    // with the dev no-op build this stays an empty list so no observer runs.
    observers: [if (sentryEnabled) SentryNavigatorObserver()],
    redirect: (context, state) => authRedirect(
      auth: ref.read(authControllerProvider),
      location: state.matchedLocation,
      welcomeSeen: ref.read(sharedPrefsProvider).getBool(welcomeSeenKey) ?? false,
    ),
    // Stale/mistyped deep links land on a branded screen with a way home
    // instead of the stock error page.
    errorBuilder: (context, state) => const UnknownRouteScreen(),
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      // Neutral path (no /t/ or /o/ prefix) so either role can push it — the
      // owner's bell surface; the tenant uses the Alerts tab instead.
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      // Neutral path (no /t/ or /o/ prefix) so both roles reach a tenancy's
      // Statement of Account: the owner from a tenant's detail (Pro-gated),
      // the tenant from their bills screen.
      GoRoute(
        path: '/statement/:tenancyId',
        builder: (context, state) =>
            StatementScreen(tenancyId: state.pathParameters['tenancyId']!),
      ),
      // Neutral path so either role can edit their own profile.
      GoRoute(
        path: '/profile/edit',
        pageBuilder: (context, state) => MaterialPage(
          fullscreenDialog: true,
          // `extra` is the fast path; a cold deep link (no extra) resolves the
          // signed-in user inside the screen instead of crashing on the cast.
          child: EditProfileScreen(user: state.extra as AuthUser?),
        ),
      ),
      // Neutral path so either role can change their own password.
      GoRoute(
        path: '/profile/change-password',
        pageBuilder: (context, state) => const MaterialPage(
          fullscreenDialog: true,
          child: ChangePasswordScreen(),
        ),
      ),
      // Neutral path so either role can verify their email — entered via
      // go() right after registration (nothing to pop; "Skip for now" lands
      // on the role home) or push()ed from the profile's unverified row.
      GoRoute(
        path: '/verify-email',
        builder: (context, state) => const VerifyEmailScreen(),
      ),
      // Neutral path so either role can delete their own account.
      GoRoute(
        path: '/profile/delete-account',
        pageBuilder: (context, state) => const MaterialPage(
          fullscreenDialog: true,
          child: DeleteAccountScreen(),
        ),
      ),
      // Neutral path so either role reaches Appearance settings; pushes over the
      // current tab. Not under /t/ or /o/, so the role redirect won't bounce it.
      GoRoute(
        path: '/appearance',
        builder: (context, state) => const AppearanceScreen(),
      ),
      // Neutral path so either role reaches the shared FAQ screen from
      // Profile → Help & support (IMPROVEMENTS.md §2).
      GoRoute(path: '/faq', builder: (context, state) => const FaqScreen()),
      StatefulShellRoute(
        builder: (context, state, navigationShell) =>
            RoleShell(navigationShell: navigationShell, tabs: _tenantTabs),
        navigatorContainerBuilder: (context, navigationShell, children) =>
            SwipeableShellBody(
              navigationShell: navigationShell,
              branches: children,
              branchKeys: _tenantBranchKeys,
            ),
        branches: [
          StatefulShellBranch(
            navigatorKey: _tenantBranchKeys[0],
            routes: [
              GoRoute(
                path: '/t/home',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: MyRoomScreen()),
                routes: [
                  // `extra` carries the tenant's own tenancy id (fast path);
                  // null on a cold deep link — the screens then resolve it via
                  // the my-room provider instead of crashing on the cast.
                  GoRoute(
                    path: 'order',
                    pageBuilder: (context, state) => bubbleRevealPage(
                      state: state,
                      child: TenantCatalogScreen(
                        tenancyId: state.extra as String?,
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'orders',
                    pageBuilder: (context, state) => bubbleRevealPage(
                      state: state,
                      child: TenantOrdersScreen(
                        tenancyId: state.extra as String?,
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'house-rules',
                    pageBuilder: (context, state) => bubbleRevealPage(
                      state: state,
                      child: const TenantHouseRulesScreen(),
                    ),
                  ),
                  GoRoute(
                    path: 'visitor-passes',
                    pageBuilder: (context, state) => bubbleRevealPage(
                      state: state,
                      child: const VisitorPassesScreen(),
                    ),
                    routes: [
                      GoRoute(
                        path: 'new',
                        parentNavigatorKey: _rootNavigatorKey,
                        pageBuilder: (context, state) => const MaterialPage(
                          fullscreenDialog: true,
                          child: NewVisitorPassScreen(),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _tenantBranchKeys[1],
            routes: [
              GoRoute(
                path: '/t/bills',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: BillsScreen()),
                routes: [
                  GoRoute(
                    path: 'bill/:billId',
                    pageBuilder: (context, state) => bubbleRevealPage(
                      state: state,
                      child: BillDetailScreen(
                        billId: state.pathParameters['billId']!,
                      ),
                    ),
                    routes: [
                      GoRoute(
                        path: 'pay',
                        parentNavigatorKey: _rootNavigatorKey,
                        pageBuilder: (context, state) => MaterialPage(
                          fullscreenDialog: true,
                          child: SubmitPaymentScreen(
                            billId: state.pathParameters['billId']!,
                            bill: state.extra as Bill?,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _tenantBranchKeys[2],
            routes: [
              GoRoute(
                path: '/t/tickets',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: TicketsScreen()),
                routes: [
                  GoRoute(
                    path: 'new',
                    parentNavigatorKey: _rootNavigatorKey,
                    pageBuilder: (context, state) => const MaterialPage(
                      fullscreenDialog: true,
                      child: NewTicketScreen(),
                    ),
                  ),
                  GoRoute(
                    path: 'ticket/:ticketId',
                    pageBuilder: (context, state) => bubbleRevealPage(
                      state: state,
                      child: TicketDetailScreen(
                        ticketId: state.pathParameters['ticketId']!,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _tenantBranchKeys[3],
            routes: [
              GoRoute(
                path: '/t/alerts',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: NotificationsScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _tenantBranchKeys[4],
            routes: [
              GoRoute(
                path: '/t/profile',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: ProfileScreen()),
              ),
            ],
          ),
        ],
      ),
      StatefulShellRoute(
        builder: (context, state, navigationShell) =>
            RoleShell(navigationShell: navigationShell, tabs: _ownerTabs),
        navigatorContainerBuilder: (context, navigationShell, children) =>
            SwipeableShellBody(
              navigationShell: navigationShell,
              branches: children,
              branchKeys: _ownerBranchKeys,
            ),
        branches: [
          StatefulShellBranch(
            navigatorKey: _ownerBranchKeys[0],
            routes: [
              GoRoute(
                path: '/o/dashboard',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: DashboardScreen()),
                routes: [
                  GoRoute(
                    path: 'upgrade',
                    parentNavigatorKey: _rootNavigatorKey,
                    pageBuilder: (context, state) => MaterialPage(
                      fullscreenDialog: true,
                      child: RequestUpgradeScreen(
                        subscription: state.extra as Subscription?,
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'downgrade',
                    parentNavigatorKey: _rootNavigatorKey,
                    pageBuilder: (context, state) => MaterialPage(
                      fullscreenDialog: true,
                      child: RequestDowngradeScreen(
                        subscription: state.extra as Subscription?,
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'arrears',
                    pageBuilder: (context, state) => bubbleRevealPage(
                      state: state,
                      child: const ArrearsAgingScreen(),
                    ),
                  ),
                  GoRoute(
                    path: 'revenue',
                    pageBuilder: (context, state) => bubbleRevealPage(
                      state: state,
                      child: const RevenueReportScreen(),
                    ),
                  ),
                  GoRoute(
                    path: 'pnl',
                    pageBuilder: (context, state) => bubbleRevealPage(
                      state: state,
                      child: const PnlReportScreen(),
                    ),
                  ),
                ],
              ),
              // Owner-wide bills, optionally pre-filtered via ?status= (still
              // reachable from other surfaces; the dashboard's overdue attention
              // row now deep-links to /o/dashboard/arrears).
              GoRoute(
                path: '/o/bills',
                pageBuilder: (context, state) => bubbleRevealPage(
                  state: state,
                  child: OwnerBillsScreen(
                    initialStatus: _billStatusFromQuery(
                      state.uri.queryParameters['status'],
                    ),
                  ),
                ),
                routes: [
                  GoRoute(
                    path: 'bill/:billId',
                    pageBuilder: (context, state) => bubbleRevealPage(
                      state: state,
                      child: BillDetailScreen(
                        billId: state.pathParameters['billId']!,
                        canSubmitPayment: false,
                        canVoid: true,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _ownerBranchKeys[1],
            routes: [
              GoRoute(
                path: '/o/rooms',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: RoomsScreen()),
                routes: [
                  GoRoute(
                    path: 'new-house',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) =>
                        HouseFormScreen(existing: state.extra as House?),
                  ),
                  GoRoute(
                    path: 'new-room',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => RoomFormScreen(
                      houseId: state.uri.queryParameters['houseId'],
                    ),
                  ),
                  GoRoute(
                    path: 'house/:houseId',
                    pageBuilder: (context, state) => bubbleRevealPage(
                      state: state,
                      child: HouseDetailScreen(
                        houseId: state.pathParameters['houseId']!,
                      ),
                    ),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) =>
                            HouseFormScreen(existing: state.extra as House?),
                      ),
                      GoRoute(
                        path: 'catalog',
                        pageBuilder: (context, state) => bubbleRevealPage(
                          state: state,
                          child: OwnerCatalogScreen(
                            houseId: state.pathParameters['houseId']!,
                          ),
                        ),
                        routes: [
                          GoRoute(
                            path: 'new',
                            parentNavigatorKey: _rootNavigatorKey,
                            pageBuilder: (context, state) => MaterialPage(
                              fullscreenDialog: true,
                              child: CatalogItemFormScreen(
                                houseId: state.pathParameters['houseId']!,
                              ),
                            ),
                          ),
                          GoRoute(
                            path: ':itemId/edit',
                            parentNavigatorKey: _rootNavigatorKey,
                            pageBuilder: (context, state) => MaterialPage(
                              fullscreenDialog: true,
                              child: CatalogItemFormScreen(
                                houseId: state.pathParameters['houseId']!,
                                existing: state.extra as ordering.CatalogItem?,
                              ),
                            ),
                          ),
                        ],
                      ),
                      GoRoute(
                        path: 'orders',
                        pageBuilder: (context, state) => bubbleRevealPage(
                          state: state,
                          child: OwnerOrdersScreen(
                            houseId: state.pathParameters['houseId']!,
                          ),
                        ),
                      ),
                      GoRoute(
                        path: 'rules',
                        pageBuilder: (context, state) => bubbleRevealPage(
                          state: state,
                          child: OwnerHouseRulesScreen(
                            houseId: state.pathParameters['houseId']!,
                          ),
                        ),
                      ),
                      GoRoute(
                        path: 'bill-templates',
                        pageBuilder: (context, state) => bubbleRevealPage(
                          state: state,
                          child: OwnerBillTemplatesScreen(
                            houseId: state.pathParameters['houseId']!,
                          ),
                        ),
                        routes: [
                          GoRoute(
                            path: 'new',
                            parentNavigatorKey: _rootNavigatorKey,
                            pageBuilder: (context, state) => MaterialPage(
                              fullscreenDialog: true,
                              child: BillTemplateFormScreen(
                                houseId: state.pathParameters['houseId']!,
                              ),
                            ),
                          ),
                          GoRoute(
                            path: ':templateId/edit',
                            parentNavigatorKey: _rootNavigatorKey,
                            pageBuilder: (context, state) => MaterialPage(
                              fullscreenDialog: true,
                              child: BillTemplateFormScreen(
                                houseId: state.pathParameters['houseId']!,
                                existing: state.extra as BillTemplate?,
                              ),
                            ),
                          ),
                        ],
                      ),
                      GoRoute(
                        path: 'expenses',
                        pageBuilder: (context, state) => bubbleRevealPage(
                          state: state,
                          child: OwnerExpensesScreen(
                            houseId: state.pathParameters['houseId']!,
                          ),
                        ),
                        routes: [
                          GoRoute(
                            path: 'new',
                            parentNavigatorKey: _rootNavigatorKey,
                            pageBuilder: (context, state) => MaterialPage(
                              fullscreenDialog: true,
                              child: ExpenseFormScreen(
                                houseId: state.pathParameters['houseId']!,
                              ),
                            ),
                          ),
                          GoRoute(
                            path: ':expenseId/edit',
                            parentNavigatorKey: _rootNavigatorKey,
                            pageBuilder: (context, state) => MaterialPage(
                              fullscreenDialog: true,
                              child: ExpenseFormScreen(
                                houseId: state.pathParameters['houseId']!,
                                existing: state.extra as Expense?,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'room/:roomId',
                    pageBuilder: (context, state) => bubbleRevealPage(
                      state: state,
                      child: RoomDetailScreen(
                        roomId: state.pathParameters['roomId']!,
                      ),
                    ),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => RoomFormScreen(
                          existing: state.extra as RoomSummary?,
                        ),
                      ),
                      GoRoute(
                        path: 'add-tenant',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => TenantFormScreen(
                          roomId: state.pathParameters['roomId']!,
                          room: state.extra as RoomSummary?,
                        ),
                      ),
                      GoRoute(
                        path: 'tenancy/:tenancyId/edit',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) => TenantFormScreen(
                          roomId: state.pathParameters['roomId']!,
                          existing: state.extra as Tenancy?,
                        ),
                      ),
                      GoRoute(
                        path: 'tenancy/:tenancyId',
                        pageBuilder: (context, state) => bubbleRevealPage(
                          state: state,
                          child: TenantDetailScreen(
                            tenancyId: state.pathParameters['tenancyId']!,
                          ),
                        ),
                        routes: [
                          GoRoute(
                            path: 'identity',
                            parentNavigatorKey: _rootNavigatorKey,
                            // `extra` is the fast path; a cold deep link fetches
                            // the detail by the :tenancyId param instead.
                            builder: (context, state) => TenantIdentityScreen(
                              tenancyId: state.pathParameters['tenancyId']!,
                              detail: state.extra as TenancyDetail?,
                            ),
                          ),
                          GoRoute(
                            path: 'add-guest',
                            parentNavigatorKey: _rootNavigatorKey,
                            pageBuilder: (context, state) => MaterialPage(
                              fullscreenDialog: true,
                              child: GuestFormScreen(
                                tenancyId: state.pathParameters['tenancyId']!,
                                roomId: state.pathParameters['roomId']!,
                              ),
                            ),
                          ),
                          GoRoute(
                            path: 'add-charge',
                            parentNavigatorKey: _rootNavigatorKey,
                            pageBuilder: (context, state) => MaterialPage(
                              fullscreenDialog: true,
                              child: AddChargeScreen(
                                tenancyId: state.pathParameters['tenancyId']!,
                              ),
                            ),
                          ),
                          GoRoute(
                            path: 'transfer',
                            parentNavigatorKey: _rootNavigatorKey,
                            pageBuilder: (context, state) => MaterialPage(
                              fullscreenDialog: true,
                              child: TransferRoomScreen(
                                tenancyId: state.pathParameters['tenancyId']!,
                              ),
                            ),
                          ),
                          GoRoute(
                            path: 'guest/:guestId',
                            parentNavigatorKey: _rootNavigatorKey,
                            builder: (context, state) => GuestFormScreen(
                              tenancyId: state.pathParameters['tenancyId']!,
                              roomId: state.pathParameters['roomId']!,
                              existing: state.extra as Guest?,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _ownerBranchKeys[2],
            routes: [
              GoRoute(
                path: '/o/payments',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: PaymentsScreen()),
                routes: [
                  GoRoute(
                    path: 'review/:paymentId',
                    pageBuilder: (context, state) => bubbleRevealPage(
                      state: state,
                      child: PaymentReviewScreen(
                        paymentId: state.pathParameters['paymentId']!,
                        payment: state.extra as PaymentReview?,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _ownerBranchKeys[3],
            routes: [
              GoRoute(
                path: '/o/tickets',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: OwnerTicketsScreen()),
                routes: [
                  GoRoute(
                    path: 'ticket/:ticketId',
                    pageBuilder: (context, state) => bubbleRevealPage(
                      state: state,
                      child: TicketDetailScreen(
                        ticketId: state.pathParameters['ticketId']!,
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'visitor-passes',
                    pageBuilder: (context, state) => bubbleRevealPage(
                      state: state,
                      child: const OwnerVisitorPassesScreen(),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _ownerBranchKeys[4],
            routes: [
              GoRoute(
                path: '/o/profile',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: ProfileScreen()),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
