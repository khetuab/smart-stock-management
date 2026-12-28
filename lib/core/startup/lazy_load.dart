import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

/// Gives a controller an explicit, run-once "first data load".
///
/// WHY THIS EXISTS
/// Every controller used to fetch its Google Sheet inside `onInit()`, and
/// `AppBindings` created ~24 of them at launch — so the app downloaded
/// Sales, Purchases, Users, Debts, Orders… all at once, even for a
/// customer who only wants to see products. Controllers stay registered
/// exactly as before (so every `Get.find<X>()` keeps working) but they now
/// load their data only when something actually needs it:
///   • the route that shows them (see `app_pages.dart` bindings),
///   • their static `.to` accessor, or
///   • [StartupLoader], for what the very first screen of this role shows.
mixin LazyLoadMixin on GetxController {
  Future<void>? _initialLoad;

  /// The controller's first fetch (what `onInit` used to do).
  Future<void> performInitialLoad();

  /// Called when the signed-in account changes (login / logout) so data that
  /// depends on WHO is using the app is fetched again for the new account.
  void resetLoad() {
    _initialLoad = null;
    onLoadReset();
  }

  /// Hook for [resetLoad]: clear role-scoped in-memory data here.
  void onLoadReset() {}

  /// Idempotent: the first call starts the load, later calls share it.
  Future<void> ensureLoaded() {
    return _initialLoad ??=
        Future<void>.sync(performInitialLoad).catchError((Object e) {
      debugPrint('Initial load failed for $runtimeType: $e');
    });
  }
}

/// Starts [T]'s first load if [T] is registered. No-op otherwise.
void warmUp<T extends LazyLoadMixin>() {
  if (Get.isRegistered<T>()) {
    Get.find<T>().ensureLoaded();
  }
}
