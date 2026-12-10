/// Every location in the app.
///
/// * Paths under a tab (`/home`, `/farms`, `/activities`, `/reports`,
///   `/profile`) open inside that tab, with the navigation bar visible.
/// * Paths outside the tabs are full-screen flows (forms, onboarding)
///   shown above the shell, without the navigation bar.
abstract final class Routes {
  // Entry & setup
  static const splash = '/splash';
  static const onboarding = '/onboarding';
  static const welcome = '/welcome';
  static const signUp = '/sign-up';
  static const signIn = '/sign-in';
  static const forgotPassword = '/forgot-password';
  static const verifyEmail = '/verify-email';

  /// Shown after signing in while the account's profile loads.
  static const accountLoading = '/loading';

  /// Right after signing in: asks for location access (local weather).
  static const locationAccess = '/location-access';

  /// Sign-in or password reset with the email field already filled in.
  static String signInWith(String email) => email.trim().isEmpty
      ? signIn
      : Uri(path: signIn, queryParameters: {'email': email.trim()}).toString();
  static String forgotPasswordFor(String email) => email.trim().isEmpty
      ? forgotPassword
      : Uri(
          path: forgotPassword,
          queryParameters: {'email': email.trim()},
        ).toString();
  static const setupProfile = '/setup/profile';
  static const setupFarmSize = '/setup/farm-size';
  static const setupFarm = '/setup/farm';
  static const setupCrops = '/setup/crops';
  static const setupPreferences = '/setup/preferences';
  static const setupComplete = '/setup/complete';

  // Tabs
  static const home = '/home';
  static const farms = '/farms';
  static const activities = '/activities';
  static const reports = '/reports';
  static const profile = '/profile';

  // Full-screen flows
  static const editProfile = '/edit-profile';
  static const notifications = '/notifications';
  static const newFarm = '/farm/new';
  static String editFarm(String farmId) => '/farm/$farmId/edit';
  static String newField(String farmId) => '/farm/$farmId/field/new';
  static String editField(String farmId, String fieldId) =>
      '/farm/$farmId/field/$fieldId/edit';
  static String editActivity(String id) => '/activity/$id/edit';
  static const newInventoryItem = '/inventory/new';
  static String stockIn(String itemId) => '/inventory/$itemId/stock/in';
  static String stockOut(String itemId) => '/inventory/$itemId/stock/out';
  static const newWorker = '/workers/new';
  static const newEquipment = '/equipment/new';
  static const newListing = '/listing/new';
  static const inviteMember = '/members/invite';

  // Home → modules
  static const finance = '/home/finance';
  static const expenses = '/home/finance/expenses';
  static const income = '/home/finance/income';
  static const transactions = '/home/finance/transactions';
  static String transaction(String id) => '/home/finance/transactions/$id';
  static const expenseCategories = '/home/finance/categories';

  static const inventory = '/home/inventory';
  static const inventoryItems = '/home/inventory/items';
  static String inventoryItem(String id) => '/home/inventory/items/$id';
  static const purchases = '/home/inventory/purchases';
  static const suppliers = '/home/inventory/suppliers';
  static String supplier(String id) => '/home/inventory/suppliers/$id';
  static const lowStock = '/home/inventory/low-stock';

  static const workforce = '/home/workforce';
  static const workers = '/home/workforce/workers';
  static String worker(String id) => '/home/workforce/workers/$id';
  static const attendance = '/home/workforce/attendance';
  static const laborPayments = '/home/workforce/payments';
  static const assignedTasks = '/home/workforce/tasks';

  static const equipment = '/home/equipment';
  static const equipmentList = '/home/equipment/list';
  static String equipmentItem(String id) => '/home/equipment/unit/$id';
  static const maintenanceHistory = '/home/equipment/maintenance';
  static const maintenanceSchedule = '/home/equipment/schedule';

  static const weather = '/home/weather';
  static String weatherDay(int index) => '/home/weather/day/$index';
  static const irrigation = '/home/irrigation';
  static const irrigationSchedule = '/home/irrigation/schedule';
  static const irrigationHistory = '/home/irrigation/history';

  static const marketplace = '/home/market';
  static String products({String? category}) => category == null
      ? '/home/market/products'
      : '/home/market/products?category=$category';
  static String product(String id) => '/home/market/products/$id';
  static String seller(String id) => '/home/market/sellers/$id';
  static const buyerRequests = '/home/market/requests';
  static const myListings = '/home/market/listings';
  static const marketCategories = '/home/market/categories';

  static const prices = '/home/prices';
  static String cropPrice(String cropId) => '/home/prices/crop/$cropId';
  static String priceHistory(String cropId) =>
      '/home/prices/crop/$cropId/history';
  static const marketComparison = '/home/prices/compare';
  static const savedMarkets = '/home/prices/saved';

  // Farms tab
  static String farm(String farmId) => '/farms/$farmId';
  static String farmMap(String farmId) => '/farms/$farmId/map';
  static String fields(String farmId) => '/farms/$farmId/fields';
  static String field(String farmId, String fieldId) =>
      '/farms/$farmId/fields/$fieldId';
  static String fieldHistory(String farmId, String fieldId) =>
      '/farms/$farmId/fields/$fieldId/history';
  static const crops = '/farms/crops';
  static const myCrops = '/farms/crops/all';
  static const harvests = '/farms/crops/harvests';
  static String crop(String cropId) => '/farms/crops/$cropId';
  static String cropTimeline(String cropId) => '/farms/crops/$cropId/timeline';
  static String cropStages(String cropId) => '/farms/crops/$cropId/stages';
  static String cropActivities(String cropId) =>
      '/farms/crops/$cropId/activities';
  static String cropPerformance(String cropId) =>
      '/farms/crops/$cropId/performance';

  // Activities tab
  static const allActivities = '/activities/all';
  static const upcomingTasks = '/activities/upcoming';
  static const completedTasks = '/activities/completed';
  static const taskCalendar = '/activities/calendar';
  static String activity(String id) => '/activities/$id';

  // Reports tab
  static const cropPerformanceReport = '/reports/crops';
  static const expenseAnalysis = '/reports/expenses';
  static const revenueAnalysis = '/reports/revenue';
  static const yieldComparison = '/reports/yield';
  static const seasonalComparison = '/reports/seasons';
  static const profitability = '/reports/profitability';
  static const cropProfitability = '/reports/profitability/crops';
  static const financialReports = '/reports/financial';

  // Profile tab
  static const accountSettings = '/profile/account';
  static const members = '/profile/members';
  static const plans = '/profile/plans';
  static const notificationSettings = '/profile/notifications';
  static const language = '/profile/language';
  static const units = '/profile/units';
  static const security = '/profile/security';
  static const help = '/profile/help';
  static const about = '/profile/about';
}
