// lib/presentation/controllers/order_controller.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/startup/lazy_load.dart';
import '../../core/utils/helpers.dart';
import '../../data/models/order_assignment_model.dart';
import '../../data/models/order_model.dart';
import '../../data/repositories/order_assignment_repository.dart';
import '../../data/services/google_sheets_service.dart';
import 'auth_controller.dart';
import 'notification_controller.dart';
import 'product_controller.dart';

class OrderController extends GetxController with LazyLoadMixin {
  final GoogleSheetsService _sheets = GoogleSheetsService();
  final OrderAssignmentRepository _assignments = OrderAssignmentRepository();

  AuthController get _auth => Get.find<AuthController>();
  ProductController get _products => Get.find<ProductController>();
  NotificationController get _notificationController => Get.find<NotificationController>();

  var orders = <Order>[].obs;
  var filteredOrders = <Order>[].obs;
  var isLoading = false.obs;
  var isSendingMessage = false.obs;
  var selectedOrder = Rxn<Order>();
  var searchQuery = ''.obs;


  // Filters
  var statusFilter = 'all'.obs;
  final List<String> statusOptions = ['all', 'pending', 'approved', 'rejected', 'completed', 'cancelled'];

  static const List<String> _headers = [
    'id', 'productId', 'productName', 'customerName', 'customerPhone', 'customerUsername',
    'quantity', 'offeredPrice', 'total', 'status', 'notes', 'stockReduced', 'createdAt',
    'updatedAt', 'messages',
  ];

  Timer? _poll;
  bool _headersChecked = false;
  Set<String>? _knownOrderIds;

  static OrderController get to {
    final c = Get.isRegistered<OrderController>()
        ? Get.find<OrderController>()
        : Get.put(OrderController(), permanent: true);
    c.ensureLoaded();
    return c;
  }

  /// True ADMIN only (owner). Use [isStaff] for "shop side" behaviour.
  bool get isAdmin => _auth.isAdmin;
  bool get isSales => _auth.isSales;

  /// Admin or salesperson — the "shop side" of every order conversation.
  bool get isStaff => _auth.isStaff;

  String get _me => _auth.username.value.trim();

  bool _sameUser(String a, String b) =>
      a.trim().toLowerCase() == b.trim().toLowerCase() && a.trim().isNotEmpty;

  /// Whether the signed-in staff member may act on (approve / reject /
  /// negotiate / complete) [order]. The admin can act on everything; a
  /// salesperson only on orders nobody has taken yet, or their own.
  bool canManage(Order order) {
    if (isAdmin) return true;
    if (isSales) return !order.isAssigned || _sameUser(order.assignedTo, _me);
    return false;
  }

  /// True when [order] is open for a salesperson to take.
  bool canClaim(Order order) => isSales && order.isPending && !order.isAssigned;

  /// Name stamped on messages sent by the current staff member.
  String get staffSenderName => isAdmin ? 'Admin' : _me;

  @override
  void onInit() {
    super.onInit();
    // Data is loaded lazily — see LazyLoadMixin.
  }

  @override
  Future<void> performInitialLoad() async {
    await loadOrders();
    _startPolling();
  }

  @override
  void onLoadReset() {
    // A different account is now using the app: never leave the previous
    // account's orders in memory.
    _poll?.cancel();
    _poll = null;
    _knownOrderIds = null;
    orders.clear();
    filteredOrders.clear();
    selectedOrder.value = null;
  }

  @override
  void onClose() {
    _poll?.cancel();
    super.onClose();
  }

  /// Staff devices quietly re-check for new orders so a salesperson sees an
  /// incoming order without having to pull-to-refresh.
  void _startPolling() {
    _poll?.cancel();
    if (!isStaff) return;
    _poll = Timer.periodic(const Duration(seconds: 75), (timer) {
      if (!_auth.isStaff) {
        timer.cancel();
        return;
      }
      if (!isLoading.value) loadOrders(silent: true);
    });
  }

  /// Marks every message the CURRENT viewer hasn't yet seen as seen.
  /// Idempotent — if nothing changed, it doesn't write to the sheet at
  /// all, so calling this on every chat-screen rebuild is safe.
  Future<void> markMessagesSeen(String orderId) async {
    final index = orders.indexWhere((o) => o.id == orderId);
    if (index == -1) return;
    final order = orders[index];

    bool changed = false;
    final updatedMessages = order.messages.map((m) {
      if (isStaff && !m.seenByAdmin) {
        changed = true;
        return m.copyWith(seenByAdmin: true);
      }
      if (!isStaff && !m.seenByCustomer) {
        changed = true;
        return m.copyWith(seenByCustomer: true);
      }
      return m;
    }).toList();

    if (!changed) return;

    final updated = order.copyWith(messages: updatedMessages);
    await _persistOrder(updated);
    _applyLocally(updated);
  }

  bool isOwnMessage(OrderMessage m) {
    if (!isStaff) return !m.isAdmin;
    // Staff messages are signed with the sender's name, so one salesperson
    // can't edit or delete another's (or the admin's) messages.
    return m.isAdmin && _sameUser(m.sender, staffSenderName);
  }

  /// Only the sender of a message can edit it — enforced here too, not
  /// just hidden in the UI.
  Future<void> editMessage(String orderId, String messageId, String newText) async {
    if (newText.trim().isEmpty) return;
    final index = orders.indexWhere((o) => o.id == orderId);
    if (index == -1) return;
    final order = orders[index];

    final target = order.messages.firstWhere((m) => m.id == messageId, orElse: () => order.messages.first);
    if (!isOwnMessage(target) || target.deleted) return;

    final updatedMessages = order.messages.map((m) {
      return m.id == messageId ? m.copyWith(text: newText.trim(), edited: true) : m;
    }).toList();

    final updated = order.copyWith(messages: updatedMessages, updatedAt: DateTime.now().toIso8601String());
    await _persistOrder(updated);
    _applyLocally(updated);
  }

  /// Soft-delete — keeps a "This message was deleted" tombstone in place
  /// (same behavior as Telegram) instead of removing the message and
  /// shifting the conversation around.
  Future<void> deleteMessage(String orderId, String messageId) async {
    final index = orders.indexWhere((o) => o.id == orderId);
    if (index == -1) return;
    final order = orders[index];

    final target = order.messages.firstWhere((m) => m.id == messageId, orElse: () => order.messages.first);
    if (!isOwnMessage(target)) return;

    final updatedMessages = order.messages.map((m) {
      return m.id == messageId ? m.copyWith(deleted: true, text: '') : m;
    }).toList();

    final updated = order.copyWith(messages: updatedMessages, updatedAt: DateTime.now().toIso8601String());
    await _persistOrder(updated);
    _applyLocally(updated);
  }

  /// Makes sure the Orders header row is current. Reads ONLY row 1 (not the
  /// whole sheet) and, when it is stale, rewrites ONLY row 1 — it used to
  /// clear and re-upload the entire sheet, which could lose orders if the
  /// request failed half-way. Runs once per app session.
  Future<void> _ensureHeadersExist() async {
    if (_headersChecked) return;

    final currentHeaders = await _sheets.getHeaders('Orders');

    if (currentHeaders.isEmpty) {
      await _sheets.writeToSheet(sheetName: 'Orders', values: [_headers]);
      _headersChecked = true;
      return;
    }

    final isUpToDate = currentHeaders.length == _headers.length &&
        List.generate(_headers.length, (i) => currentHeaders[i] == _headers[i])
            .every((match) => match);

    if (!isUpToDate) {
      // The header row predates 'customerUsername' / 'stockReduced' being
      // added to the code. Every data row is ALREADY written in the newer,
      // longer format by _rowFor() — only row 1's labels are stale.
      await _sheets.writeToSheet(
        sheetName: 'Orders',
        values: [_headers],
        range: 'Orders!A1',
      );
    }
    _headersChecked = true;
  }

  Future<void> loadOrders({bool silent = false}) async {
    try {
      if (!silent) isLoading.value = true;
      await _sheets.init();
      await _sheets.createSheetIfNotExists('Orders');
      await _ensureHeadersExist();

      final data = await _sheets.getSheetDataWithHeaders('Orders');
      var all = _parseOrders(data);

      List<Order> visible;
      if (isAdmin || isSales) {
        // Merge in who is handling each order (separate sheet — see
        // OrderAssignment for why).
        final assignments = await _assignments.loadAll();
        all = all.map((o) {
          final a = assignments[o.id];
          return (a != null && a.isAssigned) ? o.copyWith(assignedTo: a.salesUsername) : o;
        }).toList();

        // The admin sees everything. A salesperson sees orders nobody has
        // taken yet plus their own — never a colleague's.
        visible = isAdmin
            ? all
            : all.where((o) => !o.isAssigned || _sameUser(o.assignedTo, _me)).toList();
      } else if (_auth.isLoggedIn.value && _auth.username.value.isNotEmpty) {
        // Enforced here, not just in the UI: a customer account only ever
        // gets its own orders back.
        visible = all.where((o) => o.customerUsername == _auth.username.value).toList();
      } else {
        // Not logged in — never show anyone's orders, not even ones with a
        // blank customerUsername.
        visible = [];
      }

      _announceNewOrders(visible);
      orders.value = visible;
      applyFilters();
    } catch (e) {
      debugPrint('Error loading orders: $e');
      if (!silent) {
        Get.snackbar('Error', 'Failed to load orders', colorText: Colors.red, snackPosition: SnackPosition.BOTTOM);
      }
    } finally {
      if (!silent) isLoading.value = false;
    }
  }

  /// Tells staff when a brand-new pending order shows up after the first load.
  void _announceNewOrders(List<Order> latest) {
    final previous = _knownOrderIds;
    _knownOrderIds = latest.map((o) => o.id).toSet();
    if (previous == null || !isStaff) return;

    final fresh = latest.where((o) => o.isPending && !previous.contains(o.id)).toList();
    if (fresh.isEmpty) return;

    for (final o in fresh) {
      try {
        _notificationController.addNotification(
          title: 'New Order Received',
          body: '${o.customerName} ordered ${o.quantity}x ${o.productName}',
          type: 'order',
          orderId: o.id,
        );
      } catch (_) {}
    }
    Get.snackbar(
      'New Order Received',
      fresh.length == 1
          ? '${fresh.first.customerName} · ${fresh.first.productName}'
          : '${fresh.length} new orders are waiting',
      snackPosition: SnackPosition.BOTTOM,
      duration: const Duration(seconds: 4),
    );
  }

  List<Order> _parseOrders(Map<String, List<dynamic>> data) {
    final list = <Order>[];
    if (data.isEmpty) return list;

    List<dynamic> col(String key) => data[key] ?? [];
    String at(List<dynamic> c, int i) => i < c.length ? (c[i]?.toString() ?? '') : '';

    final ids = col('id');
    final productIds = col('productId');
    final productNames = col('productName');
    final customerNames = col('customerName');
    final customerPhones = col('customerPhone');
    final customerUsernames = col('customerUsername');
    final quantities = col('quantity');
    final offeredPrices = col('offeredPrice');
    final totals = col('total');
    final statuses = col('status');
    final notes = col('notes');
    final stockReducedCol = col('stockReduced');
    final createdAts = col('createdAt');
    final updatedAts = col('updatedAt');
    final messagesCol = col('messages');

    for (int i = 0; i < ids.length; i++) {
      final status = at(statuses, i);
      list.add(Order(
        id: at(ids, i),
        productId: at(productIds, i),
        productName: at(productNames, i),
        customerName: at(customerNames, i),
        customerPhone: at(customerPhones, i),
        customerUsername: at(customerUsernames, i),
        quantity: double.tryParse(at(quantities, i)) ?? 0.0,
        offeredPrice: double.tryParse(at(offeredPrices, i)) ?? 0.0,
        total: double.tryParse(at(totals, i)) ?? 0.0,
        status: status.isEmpty ? 'pending' : status,
        notes: at(notes, i),
        stockReduced: at(stockReducedCol, i).toLowerCase() == 'true',
        createdAt: at(createdAts, i),
        updatedAt: at(updatedAts, i),
        messages: Order.decodeMessages(at(messagesCol, i)),
      ));
    }
    return list;
  }

  List<dynamic> _rowFor(Order o) => [
    o.id,
    o.productId,
    o.productName,
    o.customerName,
    o.customerPhone,
    o.customerUsername,
    o.quantity,
    o.offeredPrice,
    o.total,
    o.status,
    o.notes,
    o.stockReduced.toString(),
    o.createdAt,
    o.updatedAt,
    Order.encodeMessages(o.messages),
  ];

  /// Writes [order] to its existing row if one is found, otherwise
  /// appends it as new. Replaces the old pattern of rewriting the whole
  /// sheet on every status change / message / price update.
  Future<void> _persistOrder(Order order) async {
    final rowIndex = await _sheets.findRowIndexById(
      sheetName: 'Orders',
      idColumn: 'id',
      id: order.id,
    );
    if (rowIndex != null) {
      await _sheets.updateRow(sheetName: 'Orders', rowIndex: rowIndex, rowData: _rowFor(order));
    } else {
      await _sheets.appendToSheet(sheetName: 'Orders', rowData: _rowFor(order));
    }
  }

  void _applyLocally(Order updated) {
    final index = orders.indexWhere((o) => o.id == updated.id);
    if (index != -1) {
      orders[index] = updated;
    } else {
      orders.add(updated);
    }
    if (selectedOrder.value?.id == updated.id) selectedOrder.value = updated;
    applyFilters();
  }

  void applyFilters() {
    var filtered = List<Order>.from(orders);

    if (statusFilter.value != 'all') {
      filtered = filtered.where((o) => o.status == statusFilter.value).toList();
    }

    if (searchQuery.value.isNotEmpty) {
      final query = searchQuery.value.toLowerCase();
      filtered = filtered.where((o) =>
      o.productName.toLowerCase().contains(query) ||
          o.customerName.toLowerCase().contains(query)
      ).toList();
    }

    filteredOrders.value = filtered;
  }

  void search(String query) {
    searchQuery.value = query;
    applyFilters();
  }

  void filterByStatus(String status) {
    statusFilter.value = status;
    applyFilters();
  }

  void selectOrder(Order order) => selectedOrder.value = order;

  Future<void> createOrder({
    required String productId,
    required String productName,
    required String customerName,
    String customerPhone = '',
    required double quantity,
    required double offeredPrice,
    String notes = '',
  }) async {
    try {
      isLoading.value = true;
      await _sheets.init();
      await _sheets.createSheetIfNotExists('Orders');
      await _ensureHeadersExist();

      final now = DateTime.now().toIso8601String();
      final order = Order(
        id: Helpers.generateId(),
        productId: productId,
        productName: productName,
        customerName: customerName.trim(),
        customerPhone: customerPhone.trim(),
        customerUsername: _auth.username.value,
        quantity: quantity,
        offeredPrice: offeredPrice,
        total: quantity * offeredPrice,
        status: 'pending',
        notes: notes.trim(),
        stockReduced: false,
        createdAt: now,
        updatedAt: now,
      );

      await _sheets.appendToSheet(sheetName: 'Orders', rowData: _rowFor(order));

      orders.add(order);
      applyFilters();

      Get.snackbar(
        'Order Placed',
        'Your order has been submitted successfully!',
        colorText: Colors.green,
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 3),
      );
    } catch (e) {
      Get.snackbar('Error', 'Failed to place order: $e', colorText: Colors.red, snackPosition: SnackPosition.BOTTOM);
    } finally {
      isLoading.value = false;
    }
  }

  // ─────────────────────── SALES TEAM: claim / assign ───────────────────────

  /// A salesperson takes an open order. The assignment is re-read from the
  /// sheet right before and right after writing, so if two salespeople tap
  /// "Take order" at the same moment only one of them ends up owning it.
  Future<void> claimOrder(String orderId) async {
    if (!isSales) return;
    final index = orders.indexWhere((o) => o.id == orderId);
    if (index == -1) return;
    final order = orders[index];
    if (!order.isPending) return;
    if (order.isAssigned && !_sameUser(order.assignedTo, _me)) {
      _showTaken(order.assignedTo);
      return;
    }
    if (_sameUser(order.assignedTo, _me)) return; // already mine

    try {
      isLoading.value = true;
      final before = (await _assignments.loadAll(fresh: true))[orderId];
      if (before != null && before.isAssigned && !_sameUser(before.salesUsername, _me)) {
        _showTaken(before.salesUsername);
        await loadOrders(silent: true);
        return;
      }

      final now = DateTime.now().toIso8601String();
      await _assignments.save((before ?? OrderAssignment(orderId: orderId)).copyWith(
        salesUsername: _me,
        assignedAt: now,
        assignedBy: 'self',
      ));

      final after = (await _assignments.loadAll(fresh: true))[orderId];
      if (after == null || !_sameUser(after.salesUsername, _me)) {
        _showTaken(after?.salesUsername ?? '');
        await loadOrders(silent: true);
        return;
      }

      _applyLocally(order.copyWith(assignedTo: _me));
      Get.snackbar(
        'Order Taken',
        'This order is now yours — you can negotiate and approve it.',
        colorText: Colors.green,
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (e) {
      Get.snackbar('Error', 'Could not take the order: $e', colorText: Colors.red, snackPosition: SnackPosition.BOTTOM);
    } finally {
      isLoading.value = false;
    }
  }

  void _showTaken(String by) {
    Get.snackbar(
      'Already Taken',
      by.isEmpty ? 'Another salesperson took this order.' : '$by is already handling this order.',
      colorText: Colors.orange,
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  /// Admin: hand an order to a salesperson ([salesUsername]) or take it back
  /// ('' = no salesperson). A salesperson may also release their OWN order.
  Future<void> assignOrder(String orderId, String salesUsername) async {
    final index = orders.indexWhere((o) => o.id == orderId);
    if (index == -1) return;
    final order = orders[index];

    final releasingOwn = isSales && salesUsername.isEmpty && _sameUser(order.assignedTo, _me);
    if (!isAdmin && !releasingOwn) return;
    if (order.isApproved || order.isCompleted) {
      Get.snackbar('Not Allowed', 'An approved order stays with the salesperson who sold it.',
          colorText: Colors.orange, snackPosition: SnackPosition.BOTTOM);
      return;
    }

    try {
      isLoading.value = true;
      final existing = (await _assignments.loadAll(fresh: true))[orderId];
      final now = DateTime.now().toIso8601String();
      await _assignments.save((existing ?? OrderAssignment(orderId: orderId)).copyWith(
        salesUsername: salesUsername,
        assignedAt: salesUsername.isEmpty ? '' : now,
        assignedBy: salesUsername.isEmpty ? '' : (isAdmin ? 'admin' : 'self'),
      ));

      if (isSales && salesUsername.isEmpty) {
        // Released: it is no longer mine, but it is still open for others.
        _applyLocally(order.copyWith(assignedTo: ''));
      } else {
        _applyLocally(order.copyWith(assignedTo: salesUsername));
      }
      Get.snackbar(
        'Order Updated',
        salesUsername.isEmpty ? 'The order is open for any salesperson.' : 'Assigned to $salesUsername.',
        colorText: Colors.green,
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (e) {
      Get.snackbar('Error', 'Could not update the assignment: $e', colorText: Colors.red, snackPosition: SnackPosition.BOTTOM);
    } finally {
      isLoading.value = false;
    }
  }

  /// Stamps the sale on the assignment sheet. A salesperson who approves an
  /// order nobody had taken becomes its owner, so every sale is credited.
  Future<void> _recordApproval(Order approved) async {
    try {
      final existing = (await _assignments.loadAll(fresh: true))[approved.id];
      final now = DateTime.now().toIso8601String();
      final owner = approved.assignedTo;
      final base = existing ?? OrderAssignment(orderId: approved.id);
      await _assignments.save(base.copyWith(
        salesUsername: owner,
        assignedAt: base.assignedAt.isNotEmpty ? base.assignedAt : (owner.isEmpty ? '' : now),
        assignedBy: base.assignedBy.isNotEmpty ? base.assignedBy : (isSales ? 'self' : 'admin'),
        approvedAt: now,
        approvedBy: isAdmin ? 'Admin' : _me,
      ));
    } catch (e) {
      // The approval itself already succeeded; only the sales-team
      // statistics would miss this sale, so don't undo anything.
      debugPrint('Could not record approval for ${approved.id}: $e');
    }
  }

  bool _guard(Order order) {
    if (!isStaff) return false;
    if (canManage(order)) return true;
    Get.snackbar(
      'Not Your Order',
      '${order.assignedTo} is handling this order.',
      colorText: Colors.orange,
      snackPosition: SnackPosition.BOTTOM,
    );
    return false;
  }

  /// Staff-only. Approves a pending order at its current (negotiated)
  /// price and deducts the matching stock from the product in the same
  /// step. [Order.stockReduced] guards against deducting twice if this
  /// gets called again (double-tap, retry after a flaky write, etc).
  Future<void> approveOrder(String orderId) async {
    final index = orders.indexWhere((o) => o.id == orderId);
    if (index == -1) return;
    final order = orders[index];
    if (!_guard(order)) return;
    if (order.status != 'pending') return;

    try {
      isLoading.value = true;

      if (!order.stockReduced) {
        await _products.reduceStock(order.productId, order.quantity);
      }

      final updated = order.copyWith(
        status: 'approved',
        stockReduced: true,
        updatedAt: DateTime.now().toIso8601String(),
        // A salesperson who approves an untaken order owns the sale.
        assignedTo: (isSales && !order.isAssigned) ? _me : order.assignedTo,
      );
      await _persistOrder(updated);
      _applyLocally(updated);
      await _recordApproval(updated);

      _notificationController.addNotification(
        title: 'Order Approved',
        body: 'Your order #${updated.id.substring(0, 8).toUpperCase()} was approved.',
        type: 'order',
        orderId: orderId,
      );

      Get.snackbar(
        'Order Approved',
        'Stock updated and the customer has been notified.',
        colorText: Colors.green,
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (e) {
      // Most commonly: not enough stock left. Order stays pending so the
      // staff member can renegotiate quantity/price instead of it silently
      // going through.
      Get.snackbar('Cannot Approve', '$e', colorText: Colors.red, snackPosition: SnackPosition.BOTTOM);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> rejectOrder(String orderId, {String reason = ''}) async {
    final order = _byId(orderId);
    if (order == null || !_guard(order)) return;
    await updateOrderStatus(orderId, 'rejected', extraNote: reason);
  }

  Future<void> markCompleted(String orderId) async {
    final order = _byId(orderId);
    if (order == null || !_guard(order)) return;
    await updateOrderStatus(orderId, 'completed');
  }

  Future<void> cancelOrder(String orderId) async {
    await updateOrderStatus(orderId, 'cancelled');
  }

  Order? _byId(String id) {
    final i = orders.indexWhere((o) => o.id == id);
    return i == -1 ? null : orders[i];
  }

  Future<void> updateOrderStatus(String orderId, String newStatus, {String extraNote = ''}) async {
    try {
      isLoading.value = true;
      final index = orders.indexWhere((o) => o.id == orderId);
      if (index == -1) return;
      final current = orders[index];

      final updated = current.copyWith(
        status: newStatus,
        updatedAt: DateTime.now().toIso8601String(),
        notes: extraNote.trim().isEmpty ? current.notes : '${current.notes}\n${extraNote.trim()}'.trim(),
      );

      await _persistOrder(updated);
      _applyLocally(updated);

      _notificationController.addNotification(
        title: 'Order Update',
        body: 'Order #${updated.id.substring(0, 8).toUpperCase()} is now $newStatus',
        type: 'order',
        orderId: orderId,
      );

      Get.snackbar('Status Updated', 'Order status changed to $newStatus', colorText: Colors.green, snackPosition: SnackPosition.BOTTOM);
    } catch (e) {
      debugPrint('Error updating order status: $e');
      Get.snackbar('Error', 'Failed to update order: $e', colorText: Colors.red, snackPosition: SnackPosition.BOTTOM);
    } finally {
      isLoading.value = false;
    }
  }

  /// Staff-only. Lets staff propose a new unit price mid-negotiation
  /// without changing the order's status — it stays 'pending' until
  /// explicitly approved.
  Future<void> proposeNewPrice(String orderId, double newPrice) async {
    if (!isStaff || newPrice <= 0) return;
    final order = _byId(orderId);
    if (order == null || !_guard(order)) return;
    try {
      isLoading.value = true;

      final updated = order.copyWith(
        offeredPrice: newPrice,
        total: newPrice * order.quantity,
        updatedAt: DateTime.now().toIso8601String(),
      );
      await _persistOrder(updated);
      _applyLocally(updated);

      Get.snackbar('Price Updated', 'New offer sent to the customer.', colorText: Colors.green, snackPosition: SnackPosition.BOTTOM);
    } catch (e) {
      Get.snackbar('Error', 'Failed to update price: $e', colorText: Colors.red, snackPosition: SnackPosition.BOTTOM);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> sendMessage(String orderId, String message) async {
    if (message.trim().isEmpty) return;

    try {
      isSendingMessage.value = true;
      final index = orders.indexWhere((o) => o.id == orderId);
      if (index == -1) return;
      final order = orders[index];

      // A salesperson who writes in an order nobody has taken yet takes it
      // (so two sellers never negotiate with the same customer at once).
      if (isSales && !order.isAssigned && order.isPending) {
        await claimOrder(orderId);
        final claimed = _byId(orderId);
        if (claimed == null || !_sameUser(claimed.assignedTo, _me)) return;
      } else if (isStaff && !canManage(order)) {
        _guard(order);
        return;
      }

      final current = _byId(orderId) ?? order;

      // Sender identity reflects who's actually logged in.
      final senderName = isStaff
          ? staffSenderName
          : (current.customerName.isNotEmpty ? current.customerName : _auth.username.value);

      final newMessage = OrderMessage(
        id: Helpers.generateId(),
        sender: senderName,
        text: message.trim(),
        timestamp: DateTime.now().toIso8601String(),
        isAdmin: isStaff,
      );

      final updated = current.copyWith(
        messages: [...current.messages, newMessage],
        updatedAt: DateTime.now().toIso8601String(),
      );
      await _persistOrder(updated);
      _applyLocally(updated);
    } catch (e) {
      Get.snackbar('Error', 'Failed to send message: $e', colorText: Colors.red, snackPosition: SnackPosition.BOTTOM);
    } finally {
      isSendingMessage.value = false;
    }
  }

  int get pendingCount => orders.where((o) => o.status == 'pending').length;

  bool get hasUnreadForAdmin {
    final hasPending = orders.any((o) => o.status == 'pending');
    final hasUnreadMessage = orders.any(
          (o) => o.messages.any((m) => !m.isAdmin && !m.seenByAdmin),
    );
    return hasPending || hasUnreadMessage;
  }

  Future<void> refresh() => loadOrders();
}
