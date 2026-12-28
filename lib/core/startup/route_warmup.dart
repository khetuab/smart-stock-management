import '../../app/routes/app_routes.dart';
import '../../presentation/controllers/category_controller.dart';
import '../../presentation/controllers/dashboard_controller.dart';
import '../../presentation/controllers/debt_controller.dart';
import '../../presentation/controllers/islamic_controller.dart';
import '../../presentation/controllers/media_controller.dart';
import '../../presentation/controllers/order_controller.dart';
import '../../presentation/controllers/product_controller.dart';
import '../../presentation/controllers/promotion_controller.dart';
import '../../presentation/controllers/quran_mushaf_controller.dart';
import '../../presentation/controllers/quran_page_controller.dart';
import '../../presentation/controllers/report_controller.dart';
import '../../presentation/controllers/sale_controller.dart';
import '../../presentation/controllers/purchase_controller.dart';
import '../../presentation/controllers/sales_team_controller.dart';
import '../../presentation/controllers/social_links_controller.dart';
import '../../presentation/controllers/user_management_controller.dart';
import 'lazy_load.dart';

/// Single place that says which controllers a screen needs loaded.
///
/// Controllers are all registered up front (so every `Get.find` keeps
/// working) but fetch their data lazily. [RouteWarmup.apply] is called by
/// `GetMaterialApp.routingCallback` every time a route opens, so a screen's
/// data starts downloading the moment it appears — and not before.
class RouteWarmup {
  RouteWarmup._();

  static final Map<String, List<void Function()>> _byRoute = {
    // Home screens
    AppRoutes.dashboard: [
      warmUp<DashboardController>,
      warmUp<ProductController>,
      warmUp<PromotionController>,
      warmUp<DebtController>,
      warmUp<OrderController>,
    ],
    AppRoutes.customerHome: [
      warmUp<DashboardController>,
      warmUp<ProductController>,
      warmUp<PromotionController>,
      warmUp<SocialLinksController>,
      warmUp<OrderController>,
    ],
    AppRoutes.customerSettings: [warmUp<DashboardController>],
    AppRoutes.settings: [warmUp<DashboardController>],
    AppRoutes.salesHome: [
      warmUp<DashboardController>,
      warmUp<ProductController>,
      warmUp<OrderController>,
      warmUp<SalesTeamController>,
    ],
    AppRoutes.salesTeam: [
      warmUp<DashboardController>,
      warmUp<SalesTeamController>,
    ],

    // Products & categories
    AppRoutes.products: [warmUp<ProductController>, warmUp<DashboardController>],
    AppRoutes.allProducts: [warmUp<ProductController>, warmUp<DashboardController>],
    AppRoutes.addProduct: [warmUp<ProductController>, warmUp<CategoryController>],
    AppRoutes.productDetail: [warmUp<ProductController>, warmUp<DashboardController>],
    AppRoutes.lowStock: [warmUp<ProductController>, warmUp<DashboardController>],
    AppRoutes.categories: [warmUp<CategoryController>, warmUp<ProductController>],
    AppRoutes.addCategory: [warmUp<CategoryController>],
    AppRoutes.categoryProducts: [warmUp<ProductController>, warmUp<CategoryController>],

    // Sales / purchases / money
    AppRoutes.sales: [
      warmUp<SaleController>,
      warmUp<ProductController>,
      warmUp<DebtController>,
      warmUp<DashboardController>,
    ],
    AppRoutes.saleHistory: [warmUp<SaleController>, warmUp<DashboardController>],
    AppRoutes.saleDetail: [warmUp<SaleController>, warmUp<DashboardController>],
    AppRoutes.debt: [
      warmUp<DebtController>,
      warmUp<SaleController>,
      warmUp<DashboardController>,
    ],
    AppRoutes.purchases: [
      warmUp<PurchaseController>,
      warmUp<ProductController>,
      warmUp<DebtController>,
      warmUp<DashboardController>,
    ],
    AppRoutes.purchaseHistory: [
      warmUp<PurchaseController>,
      warmUp<DashboardController>,
    ],
    AppRoutes.reports: [warmUp<ReportController>, warmUp<DashboardController>],
    AppRoutes.reportDetail: [warmUp<ReportController>, warmUp<DashboardController>],
    AppRoutes.zakat: [warmUp<ProductController>, warmUp<DashboardController>],

    // Orders
    AppRoutes.orders: [
      warmUp<OrderController>,
      warmUp<ProductController>,
      warmUp<DashboardController>,
    ],
    AppRoutes.orderDetail: [warmUp<OrderController>, warmUp<DashboardController>],
    AppRoutes.createOrder: [
      warmUp<OrderController>,
      warmUp<ProductController>,
      warmUp<DashboardController>,
    ],
    AppRoutes.orderChat: [warmUp<OrderController>],
    AppRoutes.customerOrder: [warmUp<OrderController>, warmUp<DashboardController>],

    // Admin tools & content
    AppRoutes.userManagement: [warmUp<UserManagementController>],
    AppRoutes.promotions: [warmUp<PromotionController>, warmUp<DashboardController>],
    AppRoutes.socialLinks: [warmUp<SocialLinksController>],
    AppRoutes.contactUs: [warmUp<SocialLinksController>],
    AppRoutes.mediaFeed: [warmUp<MediaController>, warmUp<DashboardController>],
    AppRoutes.createPostScreen: [warmUp<MediaController>],
    AppRoutes.mediaHub: [warmUp<MediaController>, warmUp<SocialLinksController>],

    // Islamic
    AppRoutes.islamicHub: [warmUp<IslamicController>],
    AppRoutes.islamicHubc: [warmUp<IslamicController>],
    AppRoutes.tasbih: [warmUp<IslamicController>],
    AppRoutes.prayerTimes: [warmUp<IslamicController>],
    AppRoutes.qibla: [warmUp<IslamicController>],
    AppRoutes.hijriCalendar: [warmUp<IslamicController>],
    AppRoutes.azkar: [warmUp<IslamicController>],
    AppRoutes.salawat: [warmUp<IslamicController>],
    AppRoutes.namesOfAllah: [warmUp<IslamicController>],
    AppRoutes.quran: [warmUp<QuranReaderController>],
    AppRoutes.quranReader: [warmUp<QuranReaderController>],
    AppRoutes.quranmushaf: [warmUp<QuranMushafController>],
  };

  static void apply(String? route) {
    if (route == null) return;
    final path = route.split('?').first;
    final jobs = _byRoute[path];
    if (jobs == null) return;
    for (final job in jobs) {
      job();
    }
  }
}
