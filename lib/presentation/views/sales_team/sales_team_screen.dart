import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/dashboard_controller.dart';
import '../../controllers/sales_team_controller.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/bottom_nav_bar.dart';

/// Admin: who sells best, how many, and who is on the team.
class SalesTeamScreen extends StatelessWidget {
  const SalesTeamScreen({super.key});

  String _periodLabel(String p) {
    switch (p) {
      case 'today':
        return 'Today'.tr;
      case 'week':
        return 'This week'.tr;
      case 'month':
        return 'This month'.tr;
      default:
        return 'All time'.tr;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = SalesTeamController.to;
    final scheme = Theme.of(context).colorScheme;
    final money = Get.find<DashboardController>().formatCurrency;

    return Scaffold(
      drawer: const AppDrawer(),
      appBar: AppBar(
        title: Text('Sales Team'.tr),
        actions: [
          IconButton(
              icon: const Icon(Icons.refresh_rounded), onPressed: c.refresh),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddSheet(context, c),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: Text('Add salesperson'.tr),
      ),
      bottomNavigationBar: const BottomNavBar(currentIndex: 0),
      body: RefreshIndicator(
        onRefresh: c.refresh,
        child: Obx(() {
          final board = c.leaderboard;
          final store = c.storeStats.value;
          final best = c.bestSeller;

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final p in SalesTeamController.periods)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ChoiceChip(
                          label: Text(_periodLabel(p)),
                          selected: c.period.value == p,
                          onSelected: (_) => c.setPeriod(p),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (c.isLoading.value && board.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else ...[
                Row(
                  children: [
                    Expanded(
                        child: _Tile(
                            icon: Icons.payments_rounded,
                            label: 'Team revenue'.tr,
                            value: money(c.teamRevenue))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _Tile(
                            icon: Icons.handshake_rounded,
                            label: 'Deals closed'.tr,
                            value: '${c.teamDeals}')),
                  ],
                ),
                const SizedBox(height: 12),
                if (best != null && best.totalDeals > 0)
                  Card(
                    color: scheme.primaryContainer,
                    child: ListTile(
                      leading: const Icon(Icons.emoji_events_rounded,
                          color: Color(0xFFF59E0B), size: 32),
                      title: Text('Best seller'.tr),
                      subtitle: Text(
                          '${best.username} • ${best.totalDeals} ${'deals'.tr} • ${money(best.revenue)}'),
                    ),
                  ),
                const SizedBox(height: 8),
                if (board.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Column(
                      children: [
                        Icon(Icons.groups_rounded,
                            size: 56, color: scheme.outline),
                        const SizedBox(height: 8),
                        Text('No salespeople yet'.tr,
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 4),
                        Text('Tap "Add salesperson" to create the first one.'.tr,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: scheme.outline)),
                      ],
                    ),
                  ),
                for (var i = 0; i < board.length; i++)
                  _SellerCard(
                    rank: i + 1,
                    stats: board[i],
                    money: money,
                    onRemove: () => _confirmRemove(context, c, board[i]),
                  ),
                if (store != null && store.totalDeals > 0) ...[
                  const SizedBox(height: 8),
                  _SellerCard(
                    rank: 0,
                    stats: store,
                    money: money,
                    title: 'Store (owner)'.tr,
                  ),
                ],
              ],
            ],
          );
        }),
      ),
    );
  }

  void _confirmRemove(
      BuildContext context, SalesTeamController c, SellerStats s) {
    final user = c.sellers.firstWhereOrNull((u) => u.username == s.username);
    if (user == null) return;
    Get.dialog(AlertDialog(
      title: Text('Remove salesperson'.tr),
      content: Text(
          '${s.username} ${'will become a normal customer account and lose seller access. Their open orders go back to the pool.'.tr}'),
      actions: [
        TextButton(onPressed: Get.back, child: Text('Cancel'.tr)),
        FilledButton(
          onPressed: () async {
            Get.back();
            await c.removeSalesperson(user);
          },
          child: Text('Remove'.tr),
        ),
      ],
    ));
  }

  void _showAddSheet(BuildContext context, SalesTeamController c) {
    final name = TextEditingController();
    final pass = TextEditingController();
    final phone = TextEditingController();
    final error = RxnString();

    Get.bottomSheet(
      Container(
        padding: EdgeInsets.fromLTRB(
            20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Add salesperson'.tr,
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              TextField(
                controller: name,
                decoration: InputDecoration(
                    labelText: 'Username'.tr,
                    prefixIcon: const Icon(Icons.person_rounded),
                    border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                    labelText: 'Phone'.tr,
                    prefixIcon: const Icon(Icons.phone_rounded),
                    border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: pass,
                decoration: InputDecoration(
                    labelText: 'Password (min 6)'.tr,
                    prefixIcon: const Icon(Icons.lock_rounded),
                    border: const OutlineInputBorder()),
              ),
              Obx(() => error.value == null
                  ? const SizedBox(height: 8)
                  : Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(error.value!,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error)),
                    )),
              const SizedBox(height: 8),
              Obx(() => FilledButton(
                    onPressed: c.isSaving.value
                        ? null
                        : () async {
                            final err = await c.addSalesperson(
                              username: name.text.trim(),
                              password: pass.text.trim(),
                              phone: phone.text.trim(),
                            );
                            if (err == null) {
                              Get.back();
                              Get.snackbar('Success'.tr,
                                  'Salesperson added'.tr,
                                  snackPosition: SnackPosition.BOTTOM);
                            } else {
                              error.value = err;
                            }
                          },
                    child: c.isSaving.value
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : Text('Create account'.tr),
                  )),
            ],
          ),
        ),
      ),
      isScrollControlled: true,
    );
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _Tile({required this.icon, required this.label, required this.value});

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

class _SellerCard extends StatelessWidget {
  final int rank;
  final SellerStats stats;
  final String Function(double) money;
  final String? title;
  final VoidCallback? onRemove;
  const _SellerCard({
    required this.rank,
    required this.stats,
    required this.money,
    this.title,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor:
                      rank == 1 ? const Color(0xFFF59E0B) : scheme.primary,
                  foregroundColor: Colors.white,
                  child: rank == 0
                      ? const Icon(Icons.store_rounded)
                      : Text('$rank'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title ?? stats.username,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16)),
                      if (stats.phone.isNotEmpty)
                        Text(stats.phone,
                            style:
                                TextStyle(color: scheme.outline, fontSize: 12)),
                    ],
                  ),
                ),
                Text(money(stats.revenue),
                    style: TextStyle(
                        fontWeight: FontWeight.bold, color: scheme.primary)),
                if (onRemove != null)
                  IconButton(
                    icon: const Icon(Icons.person_remove_rounded),
                    onPressed: onRemove,
                  ),
              ],
            ),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _Mini('Orders won'.tr, '${stats.ordersWon}'),
                _Mini('Direct sales'.tr, '${stats.directSales}'),
                _Mini('Units'.tr, stats.units.toStringAsFixed(
                    stats.units == stats.units.roundToDouble() ? 0 : 1)),
                _Mini('Open'.tr, '${stats.ordersOpen}'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  final String label;
  final String value;
  const _Mini(this.label, this.value);

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(value,
              style:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          Text(label,
              style: TextStyle(
                  color: Theme.of(context).colorScheme.outline, fontSize: 11)),
        ],
      );
}
