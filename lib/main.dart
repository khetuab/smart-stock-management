import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:smart_stock/presentation/controllers/azan_controller.dart';
import 'package:smart_stock/data/services/shared_preferences_service.dart';
import 'package:smart_stock/app/routes/app_pages.dart';
import 'package:smart_stock/app/routes/app_routes.dart';
import 'package:smart_stock/app/bindings/app_bindings.dart';
import 'package:smart_stock/presentation/controllers/theme_controller.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/route_observer.dart';
import 'core/startup/route_warmup.dart';
import 'core/startup/startup_loader.dart';
import 'data/services/google_sheets_service.dart';
import 'localization/app_localization.dart';
import 'localization/locale_controller.dart';
import 'presentation/widgets/quran_audio_overlay.dart';

void main() {
  // `print` is slow on devices and the app logs a lot; keep it for debug
  // builds only.
  runZonedGuarded<Future<void>>(
    _bootstrap,
    (error, stack) => debugPrint('Uncaught error: $error\n$stack'),
    zoneSpecification: ZoneSpecification(
      print: (self, parent, zone, line) {
        if (kDebugMode) parent.print(zone, line);
      },
    ),
  );
}

Future<void> _bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = SharedPreferencesService();
  await prefs.init();
  Get.put(prefs);
  Get.put(LocaleController(), permanent: true);
  Get.put(GoogleSheetsService());
  Get.put(ThemeController(), permanent: true);
  Get.put(AzanController(), permanent: true);

  final isLoggedIn = prefs.isLoggedIn();
  final role = (prefs.getRole() ?? 'customer').trim().toLowerCase();

  // FIRST-RUN LANGUAGE GATE — the very first launch asks the user to pick
  // their language (English / አማርኛ / العربية / Afaan Oromoo) on an
  // illustrated welcome screen, then flows on to the normal destination.
  final languageChosen = prefs.getBool('languageChosen') ?? false;

  String initialRoute;
  if (!languageChosen) {
    initialRoute = AppRoutes.languageSelection;
  } else if (isLoggedIn && role == 'admin') {
    initialRoute = AppRoutes.dashboard;
  } else if (isLoggedIn && role == 'sales') {
    initialRoute = AppRoutes.salesHome;
  } else {
    initialRoute = AppRoutes.customerHome;
  }

  // The first frame is drawn immediately. Data downloads are scheduled by
  // StartupLoader / RouteWarmup AFTER that frame (see core/startup).
  runApp(MyApp(initialRoute: initialRoute));
  WidgetsBinding.instance.addPostFrameCallback((_) => StartupLoader.start());
}

class MyApp extends StatelessWidget {
  final String initialRoute;

  const MyApp({super.key, required this.initialRoute});

  @override
  Widget build(BuildContext context) {
    final themeController = Get.find<ThemeController>();

    return Obx(() {
      return GetMaterialApp(
        title: 'Sadat Mejlis',
        initialRoute: initialRoute,
        getPages: AppPages.pages,
        initialBinding: AppBindings(),
        debugShowCheckedModeBanner: false,
        theme: themeController.lightTheme,     // re-read fresh every rebuild
        darkTheme: themeController.darkTheme,  // re-read fresh every rebuild
        themeMode: themeController.themeMode.value,
        translations: AppLocalization(),
        locale: LocaleController.initialLocale,
        fallbackLocale: const Locale('en', 'US'),
        supportedLocales: const [
          Locale('en', 'US'),
          Locale('am', 'ET'),
          Locale('ar', 'SA'),
          // NOTE: Afaan Oromoo ('om_ET') is fully supported through GetX
          // translations (AppLocalization). It is intentionally NOT listed
          // in supportedLocales because flutter_localizations does not ship
          // built-in Material widgets for 'om' — listing it would crash at
          // startup. All .tr strings work in Oromo regardless.
        ],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        navigatorObservers: [mediaRouteObserver],
        // Starts each screen's data the moment the screen opens.
        routingCallback: (routing) {
          final current = routing?.current;
          if (current == null) return;
          QuranAudioOverlayState.route.value = current;
          RouteWarmup.apply(current);
        },
        // Floating Quran audio controls, available on every screen.
        builder: (context, child) => QuranAudioOverlay(child: child),
      );
    });
  }
}
