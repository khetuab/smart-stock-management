import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../controllers/auth_controller.dart';
import '../../controllers/dashboard_controller.dart';
import '../../controllers/order_controller.dart';
import '../../controllers/sales_team_controller.dart';
import '../../widgets/bottom_nav_bar.dart';

/// Home for a salesperson: their own numbers, orders waiting for someone to
/// take them, and shortcuts to selling.
class SalesHomeScreen extends StatelessWidget {
  const SalesHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthController>();
    final team = SalesTeamController.to;
    final orders = OrderController.to;
    final money = Get.find<DashboardController>().formatCurrency;
    final scheme = Theme.of(context).colorScheme;

    Future<void> refresh() async {
      await orders.refresh();
      await team.refresh();
    }

    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Obx(() => Text('${'Hello'.tr}, ${auth.username.value}')),
          actions: [
            IconButton(
                icon: const Icon(Icons.refresh_rounded), onPressed: refresh),
            IconButton(
              icon: const Icon(Icons.lock_reset_rounded),
              tooltip: 'Change password'.tr,
              onPressed: () => Get.toNamed(AppRoutes.changePassword),
            ),
            IconButton(
              icon: const Icon(Icons.logout_rounded),
              tooltip: 'Logout'.tr,
              onPressed: auth.logout,
            ),
          ],
        ),
        bottomNavigationBar: const BottomNavBar.sales(currentIndex: 0),
        body: RefreshIndicator(
          onRefresh: refresh,
          child: Obx(() {
            final me = team.myStats.value;
            final open = orders.orders
                .where((o) => o.isPending && (!o.isAssigned || orders.canManage(o)))
                .toList();
            final mine = open.where((o) => o.isAssigned).length;
            final free = open.length - mine;

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    Expanded(
                        child: _Stat(Icons.payments_rounded, 'My revenue'.tr,
                            money(me?.revenue ?? 0))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _Stat(Icons.handshake_rounded, 'Deals closed'.tr,
                            '${me?.totalDeals ?? 0}')),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                        child: _Stat(Icons.inventory_rounded, 'Units sold'.tr,
                            (me?.units ?? 0).toStringAsFixed(0))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _Stat(Icons.hourglass_top_rounded,
                            'My open orders'.tr, '$mine')),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => Get.toNamed(AppRoutes.sales),
                        icon: const Icon(Icons.point_of_sale_rounded),
                        label: Text('New Sale'.tr),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => Get.offAllNamed(AppRoutes.orders),
                        icon: const Icon(Icons.receipt_long_rounded),
                        label: Text('Orders'.tr),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                    '${'Orders waiting for you'.tr} (${open.length})',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                if (orders.isLoading.value && open.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (open.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Center(
                      child: Text('No orders waiting right now'.tr,
                          style: TextStyle(color: scheme.outline)),
                    ),
                  )
                else
                  for (final o in open)
                    Card(
                      child: ListTile(
                        leading: Icon(
                            o.isAssigned
                                ? Icons.person_rounded
                                : Icons.inbox_rounded,
                            color: scheme.primary),
                        title: Text('#${o.id}'),
                        subtitle: Text(o.isAssigned
                            ? 'Yours'.tr
                            : 'Unclaimed — open it to take it'.tr),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () {
                          orders.selectOrder(o);
                          Get.toNamed(AppRoutes.orderDetail);
                        },
                      ),
                    ),
                if (free > 0) const SizedBox(height: 4),
              ],
            );
          }),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _Stat(this.icon, this.label, this.value);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: scheme.primary),
            const SizedBox(height: 8),
            Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold)),
            Text(label, style: TextStyle(color: scheme.outline, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
