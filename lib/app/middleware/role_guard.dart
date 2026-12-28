import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../data/services/shared_preferences_service.dart';
import '../routes/app_routes.dart';

/// Protects only the NEW sales routes (existing routes are untouched).
/// Reads the role saved on the device at login.
class RoleGuard extends GetMiddleware {
  final Set<String> allowed;
  RoleGuard(this.allowed);

  @override
  RouteSettings? redirect(String? route) {
    String role = 'customer';
    try {
      final prefs = Get.find<SharedPreferencesService>();
      if (prefs.isLoggedIn()) role = prefs.getRole() ?? 'customer';
    } catch (_) {}
    if (allowed.contains(role)) return null;
    return RouteSettings(
        name: role == 'admin' ? AppRoutes.dashboard : AppRoutes.customerHome);
  }
}
