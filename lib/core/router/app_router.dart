import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../icons/phosphor_icons.dart';
import '../widgets/state_widgets.dart';

import '../../features/activities/activities_screen.dart';
import '../../features/activities/activity_screens.dart';
import '../../features/auth/forgot_password_screen.dart';
import '../../features/auth/sign_in_screen.dart';
import '../../features/auth/sign_up_screen.dart';
import '../../features/auth/verify_email_screen.dart';
import '../../features/auth/welcome_screen.dart';
import '../../features/crops/crop_screens.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/dashboard/notifications_screen.dart';
import '../../features/equipment/equipment_screens.dart';
import '../../features/farms/farm_details_screen.dart';
import '../../features/finance/finance_screens.dart';
import '../../features/farms/farm_forms.dart';
import '../../features/farms/field_screens.dart';
import '../../features/farms/my_farms_screen.dart';
import '../../features/inventory/inventory_screens.dart';
import '../../features/market/market_screens.dart';
import '../../features/market/prices_screens.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/profile/edit_profile_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/profile/settings_screens.dart';
import '../../features/reports/analytics_screens.dart';
import '../../features/reports/reports_screen.dart';
import '../../features/setup/crop_selection_screen.dart';
import '../../features/setup/farm_setup_screen.dart';
import '../../features/setup/farm_size_screen.dart';
import '../../features/setup/preferences_screen.dart';
import '../../features/setup/profile_setup_screen.dart';
import '../../features/setup/setup_complete_screen.dart';
import '../../features/shell/main_shell.dart';
import '../../features/splash/account_loading_screen.dart';
import '../../features/location/location_access_screen.dart';
import '../../features/splash/splash_screen.dart';
import '../../features/weather/weather_screens.dart';
import '../../features/workforce/workforce_screens.dart';
import '../../data/models/models.dart' show StockDirection;
import '../../state/auth_state.dart';
import 'auth_guard.dart';
import 'routes.dart';

export 'routes.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

CustomTransitionPage<void> _fadePage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 600),
    reverseTransitionDuration: const Duration(milliseconds: 400),
    transitionsBuilder: (context, animation, secondary, child) =>
        FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: child,
        ),
  );
}

/// Full-screen forms rise from the bottom like a sheet, signalling a
/// focused task that ends by saving or closing.
CustomTransitionPage<void> _modalPage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 420),
    reverseTransitionDuration: const Duration(milliseconds: 300),
    transitionsBuilder: (context, animation, secondary, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.08),
          end: Offset.zero,
        ).animate(curved),
        child: FadeTransition(opacity: curved, child: child),
      );
    },
  );
}

GoRoute _form(String path, Widget Function(GoRouterState s) build) => GoRoute(
  path: path,
  parentNavigatorKey: rootNavigatorKey,
  pageBuilder: (context, state) => _modalPage(state, build(state)),
);

GoRoute _page(
  String path,
  Widget Function(GoRouterState s) build, {
  List<RouteBase> routes = const [],
}) => GoRoute(
  path: path,
  builder: (context, state) => build(state),
  routes: routes,
);

String _p(GoRouterState s, String name) => s.pathParameters[name]!;

/// Builds the app's router. [session] is the live auth session and
/// [account] whether its profile is loaded and set up: whenever either
/// changes, every open route is re-checked against [authRedirect].
GoRouter createRouter({
  String initialLocation = Routes.splash,
  required ValueListenable<AuthSession> session,
  ValueListenable<AccountStatus>? account,
  ValueListenable<bool>? locationGate,
}) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: initialLocation,
    refreshListenable: Listenable.merge([session, ?account, ?locationGate]),
    // A link to a screen that doesn't exist (e.g. from an older version):
    // explain it and offer a way back instead of a raw error page.
    errorBuilder: (context, state) => Scaffold(
      body: SafeArea(
        child: Center(
          child: EmptyStateWidget(
            icon: PhosphorIconsRegular.compass,
            title: 'Page not found',
            message: 'This screen isn\'t available. It may have moved.',
            actionLabel: 'Go to home',
            onAction: () => context.go(Routes.home),
          ),
        ),
      ),
    ),
    redirect: (context, state) => authRedirect(
      session.value,
      state.matchedLocation,
      account: account?.value ?? AccountStatus.ready,
      locationGate: locationGate?.value ?? false,
    ),
    routes: [
      GoRoute(path: '/', redirect: (_, _) => Routes.splash),
      GoRoute(
        path: Routes.splash,
        pageBuilder: (context, state) => _fadePage(state, const SplashScreen()),
      ),
      GoRoute(
        path: Routes.onboarding,
        pageBuilder: (context, state) =>
            _fadePage(state, const OnboardingScreen()),
      ),
      GoRoute(
        path: Routes.welcome,
        pageBuilder: (context, state) =>
            _fadePage(state, const WelcomeScreen()),
      ),
      _page(Routes.signUp, (_) => const SignUpScreen()),
      _page(
        Routes.signIn,
        (s) => SignInScreen(initialEmail: s.uri.queryParameters['email']),
      ),
      _page(
        Routes.forgotPassword,
        (s) =>
            ForgotPasswordScreen(initialEmail: s.uri.queryParameters['email']),
      ),
      GoRoute(
        path: Routes.verifyEmail,
        pageBuilder: (context, state) =>
            _fadePage(state, const VerifyEmailScreen()),
      ),
      GoRoute(
        path: Routes.locationAccess,
        pageBuilder: (context, state) =>
            _fadePage(state, const LocationAccessScreen()),
      ),
      GoRoute(
        path: Routes.accountLoading,
        pageBuilder: (context, state) =>
            _fadePage(state, const AccountLoadingScreen()),
      ),
      _page(Routes.setupProfile, (_) => const ProfileSetupScreen()),
      _page(Routes.setupFarmSize, (_) => const FarmSizeScreen()),
      _page(Routes.setupFarm, (_) => const FarmSetupScreen()),
      _page(Routes.setupCrops, (_) => const CropSelectionScreen()),
      _page(Routes.setupPreferences, (_) => const PreferencesScreen()),
      GoRoute(
        path: Routes.setupComplete,
        pageBuilder: (context, state) =>
            _fadePage(state, const SetupCompleteScreen()),
      ),

      // Full-screen flows (above the tabs, no navigation bar).
      GoRoute(
        path: Routes.editProfile,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const EditProfileScreen(),
      ),
      _form('/activity/:id/edit', (s) => ActivityFormScreen(id: _p(s, 'id'))),
      GoRoute(
        path: Routes.notifications,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const NotificationsScreen(),
      ),
      _form(Routes.newInventoryItem, (_) => const InventoryFormScreen()),
      _form(
        '/inventory/:itemId/stock/:direction',
        (s) => StockMovementScreen(
          itemId: _p(s, 'itemId'),
          direction: _p(s, 'direction') == 'in'
              ? StockDirection.stockIn
              : StockDirection.stockOut,
        ),
      ),
      _form(Routes.newWorker, (_) => const WorkerFormScreen()),
      _form(Routes.newEquipment, (_) => const EquipmentFormScreen()),
      _form(Routes.newListing, (_) => const ListingFormScreen()),
      _form(Routes.inviteMember, (_) => const InviteMemberScreen()),
      _form(Routes.newFarm, (_) => const FarmFormScreen()),
      _form(
        '/farm/:farmId/edit',
        (s) => FarmFormScreen(farmId: _p(s, 'farmId')),
      ),
      _form(
        '/farm/:farmId/field/new',
        (s) => FieldFormScreen(farmId: _p(s, 'farmId')),
      ),
      _form(
        '/farm/:farmId/field/:fieldId/edit',
        (s) =>
            FieldFormScreen(farmId: _p(s, 'farmId'), fieldId: _p(s, 'fieldId')),
      ),

      StatefulShellRoute(
        builder: (context, state, navigationShell) => navigationShell,
        navigatorContainerBuilder: (context, navigationShell, children) =>
            MainShell(navigationShell: navigationShell, children: children),
        branches: [
          StatefulShellBranch(
            routes: [
              _page(
                Routes.home,
                (_) => const DashboardScreen(),
                routes: [
                  _page(
                    'finance',
                    (_) => const FinanceDashboardScreen(),
                    routes: [
                      _page(
                        'expenses',
                        (_) => const CashflowScreen(income: false),
                      ),
                      _page(
                        'income',
                        (_) => const CashflowScreen(income: true),
                      ),
                      _page(
                        'transactions',
                        transactionsFromState,
                        routes: [
                          _page(
                            ':id',
                            (s) => TransactionDetailsScreen(id: _p(s, 'id')),
                          ),
                        ],
                      ),
                      _page(
                        'categories',
                        (_) => const ExpenseCategoriesScreen(),
                      ),
                    ],
                  ),
                  _page(
                    'inventory',
                    (_) => const InventoryDashboardScreen(),
                    routes: [
                      _page(
                        'items',
                        (_) => const InventoryItemsScreen(),
                        routes: [
                          _page(
                            ':id',
                            (s) => InventoryDetailsScreen(id: _p(s, 'id')),
                          ),
                        ],
                      ),
                      _page('purchases', (_) => const PurchaseHistoryScreen()),
                      _page(
                        'suppliers',
                        (_) => const SuppliersScreen(),
                        routes: [
                          _page(
                            ':id',
                            (s) => SupplierDetailsScreen(id: _p(s, 'id')),
                          ),
                        ],
                      ),
                      _page('low-stock', (_) => const LowStockScreen()),
                    ],
                  ),
                  _page(
                    'workforce',
                    (_) => const WorkforceScreen(),
                    routes: [
                      _page(
                        'workers',
                        (_) => const WorkersScreen(),
                        routes: [
                          _page(
                            ':id',
                            (s) => WorkerDetailsScreen(id: _p(s, 'id')),
                          ),
                        ],
                      ),
                      _page('attendance', (_) => const AttendanceScreen()),
                      _page('payments', (_) => const LaborPaymentsScreen()),
                      _page('tasks', (_) => const AssignedTasksScreen()),
                    ],
                  ),
                  _page(
                    'equipment',
                    (_) => const EquipmentOverviewScreen(),
                    routes: [
                      _page('list', (_) => const EquipmentListScreen()),
                      _page(
                        'unit/:id',
                        (s) => EquipmentDetailsScreen(id: _p(s, 'id')),
                      ),
                      _page(
                        'maintenance',
                        (_) => const MaintenanceHistoryScreen(),
                      ),
                      _page(
                        'schedule',
                        (_) => const MaintenanceScheduleScreen(),
                      ),
                    ],
                  ),
                  _page(
                    'weather',
                    (_) => const WeatherScreen(),
                    routes: [
                      _page(
                        'day/:index',
                        (s) => WeatherDayScreen(
                          index: int.tryParse(_p(s, 'index')) ?? 0,
                        ),
                      ),
                    ],
                  ),
                  _page(
                    'irrigation',
                    (_) => const IrrigationScreen(),
                    routes: [
                      _page(
                        'schedule',
                        (_) => const IrrigationScheduleScreen(),
                      ),
                      _page('history', (_) => const IrrigationHistoryScreen()),
                    ],
                  ),
                  _page(
                    'market',
                    (_) => const MarketplaceScreen(),
                    routes: [
                      _page(
                        'products',
                        (s) => ProductsScreen(
                          category: s.uri.queryParameters['category'],
                        ),
                        routes: [
                          _page(
                            ':id',
                            (s) => ProductDetailsScreen(id: _p(s, 'id')),
                          ),
                        ],
                      ),
                      _page(
                        'sellers/:id',
                        (s) => SellerScreen(id: _p(s, 'id')),
                      ),
                      _page('requests', (_) => const BuyerRequestsScreen()),
                      _page('listings', (_) => const MyListingsScreen()),
                      _page(
                        'categories',
                        (_) => const MarketCategoriesScreen(),
                      ),
                    ],
                  ),
                  _page(
                    'prices',
                    (_) => const MarketPricesScreen(),
                    routes: [
                      _page(
                        'crop/:cropId',
                        (s) => CropPriceScreen(cropId: _p(s, 'cropId')),
                        routes: [
                          _page(
                            'history',
                            (s) => PriceHistoryScreen(cropId: _p(s, 'cropId')),
                          ),
                        ],
                      ),
                      _page('compare', (_) => const MarketComparisonScreen()),
                      _page('saved', (_) => const SavedMarketsScreen()),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              _page(
                Routes.farms,
                (_) => const MyFarmsScreen(),
                routes: [
                  // Static segments first so they win over ':farmId'.
                  _page(
                    'crops',
                    (_) => const CropOverviewScreen(),
                    routes: [
                      _page('all', (_) => const MyCropsScreen()),
                      _page('harvests', (_) => const HarvestRecordsScreen()),
                      _page(
                        ':cropId',
                        (s) => CropDetailsScreen(cropId: _p(s, 'cropId')),
                        routes: [
                          _page(
                            'timeline',
                            (s) => CropTimelineScreen(cropId: _p(s, 'cropId')),
                          ),
                          _page(
                            'stages',
                            (s) => CropStagesScreen(cropId: _p(s, 'cropId')),
                          ),
                          _page(
                            'activities',
                            (s) => CropActivityScreen(cropId: _p(s, 'cropId')),
                          ),
                          _page(
                            'performance',
                            (s) =>
                                CropPerformanceScreen(cropId: _p(s, 'cropId')),
                          ),
                        ],
                      ),
                    ],
                  ),
                  _page(
                    ':farmId',
                    (s) => FarmDetailsScreen(farmId: _p(s, 'farmId')),
                    routes: [
                      _page(
                        'map',
                        (s) => FarmMapScreen(farmId: _p(s, 'farmId')),
                      ),
                      _page(
                        'fields',
                        (s) => FieldsScreen(farmId: _p(s, 'farmId')),
                        routes: [
                          _page(
                            ':fieldId',
                            (s) => FieldDetailsScreen(
                              farmId: _p(s, 'farmId'),
                              fieldId: _p(s, 'fieldId'),
                            ),
                            routes: [
                              _page(
                                'history',
                                (s) => FieldHistoryScreen(
                                  farmId: _p(s, 'farmId'),
                                  fieldId: _p(s, 'fieldId'),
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
            ],
          ),
          StatefulShellBranch(
            routes: [
              _page(
                Routes.activities,
                (_) => const ActivitiesScreen(),
                routes: [
                  _page(
                    'all',
                    (_) => const ActivityListScreen(kind: ActivityListKind.all),
                  ),
                  _page(
                    'upcoming',
                    (_) => const ActivityListScreen(
                      kind: ActivityListKind.upcoming,
                    ),
                  ),
                  _page(
                    'completed',
                    (_) => const ActivityListScreen(
                      kind: ActivityListKind.completed,
                    ),
                  ),
                  _page('calendar', (_) => const TaskCalendarScreen()),
                  _page(':id', (s) => ActivityDetailsScreen(id: _p(s, 'id'))),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              _page(
                Routes.reports,
                (_) => const ReportsScreen(),
                routes: [
                  _page('crops', (_) => const CropPerformanceReportScreen()),
                  _page('expenses', (_) => const ExpenseAnalysisScreen()),
                  _page('revenue', (_) => const RevenueAnalysisScreen()),
                  _page('yield', (_) => const YieldComparisonScreen()),
                  _page('seasons', (_) => const SeasonalComparisonScreen()),
                  _page(
                    'profitability',
                    (_) => const ProfitabilityScreen(),
                    routes: [
                      _page('crops', (_) => const CropProfitabilityScreen()),
                    ],
                  ),
                  _page('financial', (_) => const FinancialReportsScreen()),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              _page(
                Routes.profile,
                (_) => const ProfileScreen(),
                routes: [
                  _page('account', (_) => const AccountSettingsScreen()),
                  _page('members', (_) => const MembersScreen()),
                  _page('plans', (_) => const PlansScreen()),
                  _page(
                    'notifications',
                    (_) => const NotificationSettingsScreen(),
                  ),
                  _page('language', (_) => const LanguageScreen()),
                  _page('units', (_) => const UnitsScreen()),
                  _page('security', (_) => const SecurityScreen()),
                  _page('help', (_) => const HelpScreen()),
                  _page('about', (_) => const AboutScreen()),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
