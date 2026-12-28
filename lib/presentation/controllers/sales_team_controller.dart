// lib/presentation/controllers/sales_team_controller.dart

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/startup/lazy_load.dart';
import '../../data/models/order_assignment_model.dart';
import '../../data/models/user_model.dart';
import '../../data/repositories/order_assignment_repository.dart';
import '../../data/services/google_sheets_service.dart';
import 'auth_controller.dart';
import 'order_controller.dart';

/// One row of the leaderboard.
class SellerStats {
  /// Display name. Empty for the "Store (owner)" bucket.
  final String username;
  final String phone;

  /// Orders this person approved / that were completed (period-filtered).
  int ordersWon = 0;

  /// Orders currently assigned to them and still waiting (not period-filtered).
  int ordersOpen = 0;

  /// Orders they rejected (period-filtered).
  int ordersRejected = 0;

  /// Distinct direct sales they recorded on the sale screen (period-filtered).
  final Set<String> _saleIds = {};
  int get directSales => _saleIds.length;

  double units = 0;
  double revenue = 0;

  SellerStats({required this.username, this.phone = ''});

  bool get isStore => username.isEmpty;

  /// Every closed deal: approved orders + direct sales.
  int get totalDeals => ordersWon + directSales;
  double get averageDeal => totalDeals == 0 ? 0 : revenue / totalDeals;
}

/// Powers BOTH sides of the sales feature:
///  • the admin's "Sales Team" screen (everybody's numbers, best seller, add
///    / remove salespeople), and
///  • a salesperson's own home screen (only their numbers).
///
/// Numbers come from two places that already exist in the app, so nothing
/// existing is changed or double-counted:
///  1. ORDERS approved or completed, credited to the salesperson handling
///     them (see OrderAssignment), and
///  2. DIRECT SALES recorded on the sale screen, credited via `soldBy`.
class SalesTeamController extends GetxController with LazyLoadMixin {
  final GoogleSheetsService _sheets = GoogleSheetsService();
  final OrderAssignmentRepository _assignments = OrderAssignmentRepository();

  AuthController get _auth => Get.find<AuthController>();

  /// Accounts with the sales role (admin only — sellers never download users).
  final sellers = <User>[].obs;

  /// Salespeople, best first.
  final leaderboard = <SellerStats>[].obs;

  /// Sales that belong to nobody on the team (the owner's own sales).
  final storeStats = Rxn<SellerStats>();

  /// The signed-in salesperson's own numbers.
  final myStats = Rxn<SellerStats>();

  final isLoading = false.obs;
  final isSaving = false.obs;

  /// 'all' | 'today' | 'week' | 'month'
  final period = 'all'.obs;
  static const List<String> periods = ['all', 'today', 'week', 'month'];

  Map<String, OrderAssignment> _approvals = {};
  Map<String, List<dynamic>> _salesRows = {};

  static SalesTeamController get to {
    final c = Get.isRegistered<SalesTeamController>()
        ? Get.find<SalesTeamController>()
        : Get.put(SalesTeamController(), permanent: true);
    c.ensureLoaded();
    return c;
  }

  @override
  Future<void> performInitialLoad() => load();

  @override
  void onLoadReset() {
    sellers.clear();
    leaderboard.clear();
    storeStats.value = null;
    myStats.value = null;
    _approvals = {};
    _salesRows = {};
  }

  /// Best salesperson for the current period (null when nobody sold yet).
  SellerStats? get bestSeller {
    if (leaderboard.isEmpty) return null;
    final top = leaderboard.first;
    return top.revenue > 0 ? top : null;
  }

  double get teamRevenue => leaderboard.fold(0.0, (sum, s) => sum + s.revenue);
  int get teamDeals => leaderboard.fold(0, (sum, s) => sum + s.totalDeals);

  Future<void> load() async {
    try {
      isLoading.value = true;
      await _sheets.init();

      final orders = Get.find<OrderController>();
      await orders.ensureLoaded();

      if (_auth.isAdmin) {
        final users = await _auth.getAllUsers();
        sellers.value =
            users.where((u) => u.role.trim().toLowerCase() == 'sales').toList();
      }

      _approvals = await _assignments.loadAll();
      _salesRows = await _sheets.getSheetDataWithHeaders('Sales');
      _compute();
    } catch (e) {
      debugPrint('SalesTeamController.load error: $e');
    } finally {
      isLoading.value = false;
    }
  }

  void setPeriod(String value) {
    period.value = value;
    _compute();
  }

  DateTime? get _periodStart {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    switch (period.value) {
      case 'today':
        return today;
      case 'week':
        return today.subtract(const Duration(days: 6));
      case 'month':
        return DateTime(now.year, now.month, 1);
      default:
        return null;
    }
  }

  void _compute() {
    final start = _periodStart;
    bool inRange(DateTime? d) =>
        start == null || (d != null && !d.isBefore(start));

    final me = _auth.username.value.trim();
    final meKey = me.toLowerCase();

    // Everyone who can own a sale: the team (admin) or just me (salesperson).
    final names = <String, User?>{};
    if (_auth.isAdmin) {
      for (final u in sellers) {
        names[u.username.trim().toLowerCase()] = u;
      }
    } else if (_auth.isSales && meKey.isNotEmpty) {
      names[meKey] = null;
    }

    final buckets = <String, SellerStats>{};
    for (final entry in names.entries) {
      final user = entry.value;
      buckets[entry.key] = SellerStats(
        username: user?.username.trim() ?? me,
        phone: user?.phone ?? '',
      );
    }
    final store = SellerStats(username: '');

    // Which bucket a given username belongs to (null = ignore it).
    SellerStats? bucketFor(String username) {
      final key = username.trim().toLowerCase();
      if (key.isNotEmpty && buckets.containsKey(key)) return buckets[key];
      return _auth.isAdmin ? store : null;
    }

    // ── 1. Orders ──
    final orders = Get.find<OrderController>().orders;
    for (final o in orders) {
      final b = bucketFor(o.assignedTo);
      if (b == null) continue;

      if (o.isApproved || o.isCompleted) {
        final when = DateTime.tryParse(_approvals[o.id]?.approvedAt ?? '') ??
            DateTime.tryParse(o.updatedAt);
        if (!inRange(when)) continue;
        b.ordersWon++;
        b.units += o.quantity;
        b.revenue += o.total;
      } else if (o.isPending) {
        if (o.isAssigned) b.ordersOpen++;
      } else if (o.status == 'rejected') {
        if (inRange(DateTime.tryParse(o.updatedAt))) b.ordersRejected++;
      }
    }

    // ── 2. Direct sales (Sales sheet) ──
    final ids = _salesRows['id'] ?? [];
    List<dynamic> col(String k) => _salesRows[k] ?? [];
    String at(String k, int i) {
      final c = col(k);
      return i < c.length ? (c[i]?.toString() ?? '') : '';
    }

    for (var i = 0; i < ids.length; i++) {
      if (at('status', i).toLowerCase() == 'cancelled') continue;
      final b = bucketFor(at('soldBy', i));
      if (b == null) continue;
      if (!inRange(DateTime.tryParse(at('date', i)))) continue;
      b._saleIds.add(at('id', i));
      b.units += double.tryParse(at('quantity', i)) ?? 0;
      b.revenue += double.tryParse(at('total', i)) ?? 0;
    }

    final ranked = buckets.values.toList()
      ..sort((a, b) {
        final byRevenue = b.revenue.compareTo(a.revenue);
        if (byRevenue != 0) return byRevenue;
        return b.totalDeals.compareTo(a.totalDeals);
      });

    leaderboard.value = _auth.isAdmin ? ranked : <SellerStats>[];
    storeStats.value = _auth.isAdmin ? store : null;
    myStats.value = _auth.isSales ? buckets[meKey] : null;
  }

  // ───────────────────────── admin actions ─────────────────────────

  /// Returns null on success, otherwise a message for the admin.
  Future<String?> addSalesperson({
    required String username,
    required String password,
    required String phone,
  }) async {
    try {
      isSaving.value = true;
      final error = await _auth.createSalesAccount(
        username: username,
        password: password,
        phone: phone,
      );
      if (error == null) await load();
      return error;
    } finally {
      isSaving.value = false;
    }
  }

  /// Turns a salesperson back into an ordinary customer and re-opens any
  /// order they were still holding so a colleague (or the admin) can take it.
  Future<void> removeSalesperson(User user) async {
    if (!_auth.isAdmin) return;
    try {
      isSaving.value = true;
      final ok = await _auth.setUserRole(user.username, 'customer');
      if (!ok) {
        Get.snackbar('Error', 'Could not change this account. Please try again.',
            colorText: Colors.red, snackPosition: SnackPosition.BOTTOM);
        return;
      }

      final orderCtrl = Get.find<OrderController>();
      final held = orderCtrl.orders
          .where((o) =>
              o.isPending &&
              o.assignedTo.trim().toLowerCase() ==
                  user.username.trim().toLowerCase())
          .toList();
      for (final o in held) {
        await orderCtrl.assignOrder(o.id, '');
      }

      await load();
      Get.snackbar('Removed', '${user.username} is no longer a salesperson.',
          colorText: Colors.green, snackPosition: SnackPosition.BOTTOM);
    } finally {
      isSaving.value = false;
    }
  }

  /// Make an existing customer account a salesperson.
  Future<bool> promoteToSales(User user) async {
    if (!_auth.isAdmin) return false;
    try {
      isSaving.value = true;
      final ok = await _auth.setUserRole(user.username, 'sales');
      if (ok) await load();
      return ok;
    } finally {
      isSaving.value = false;
    }
  }

  @override
  Future<void> refresh() => load();
}
