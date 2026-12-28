import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/services/google_sheets_service.dart';
import '../../data/services/sheet_header_initializer.dart';
import '../../data/services/shared_preferences_service.dart';
import '../../presentation/controllers/dashboard_controller.dart';
import '../../presentation/controllers/debt_controller.dart';
import '../../presentation/controllers/order_controller.dart';
import '../../presentation/controllers/product_controller.dart';
import '../../presentation/controllers/promotion_controller.dart';
import 'lazy_load.dart';

/// Decides WHAT gets downloaded right after the first frame, in what order,
/// based on who is using the device. Everything else loads on demand.
///
///  Tier 1 (immediately)  – what the first screen of every role shows.
///  Tier 2 (~0.9 s later) – signed-in users' orders; the owner's debts.
///  Tier 3 (~6 s later)   – one-time sheet header housekeeping.
class StartupLoader {
  StartupLoader._();

  static bool _started = false;

  static void start() {
    if (_started) return;
    _started = true;
    unawaited(_run());
  }

  static Future<void> _run() async {
    try {
      final prefs = SharedPreferencesService();
      final loggedIn = prefs.isLoggedIn();
      final role = (prefs.getRole() ?? 'customer').trim().toLowerCase();
      final isAdmin = loggedIn && role == 'admin';

      // ── Tier 1: first screen ──
      warmUp<ProductController>();
      warmUp<PromotionController>();
      warmUp<DashboardController>();

      await Future<void>.delayed(const Duration(milliseconds: 900));

      // ── Tier 2 ──
      if (loggedIn) warmUp<OrderController>();
      if (isAdmin) warmUp<DebtController>();

      await Future<void>.delayed(const Duration(seconds: 5));

      // ── Tier 3: headers are only needed before the first WRITE, so this
      // no longer sits in front of the first frame. ──
      await SheetHeaderInitializer(GoogleSheetsService()).ensureHeadersExist();
    } catch (e) {
      debugPrint('StartupLoader error: $e');
    }
  }
}
