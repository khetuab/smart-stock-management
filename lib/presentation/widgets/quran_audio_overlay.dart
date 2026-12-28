import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../controllers/quran_page_controller.dart';

/// Tracks the current route so the floating Quran controls can hide
/// themselves on the Quran reader (which already has its own controls).
class QuranAudioOverlayState {
  QuranAudioOverlayState._();
  static final RxString route = ''.obs;
}

/// Small floating pill that appears on EVERY screen while a Quran recitation
/// is playing or paused, so it can always be stopped without going back to
/// the Quran. Wrapped around the app in `GetMaterialApp.builder`.
class QuranAudioOverlay extends StatelessWidget {
  final Widget? child;
  const QuranAudioOverlay({super.key, this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        if (child != null) Positioned.fill(child: child!),
        const _Pill(),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill();

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<QuranReaderController>()) {
      return const SizedBox.shrink();
    }
    final c = Get.find<QuranReaderController>();
    final scheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Obx(() {
      final route = QuranAudioOverlayState.route.value;
      final onQuran =
          route == AppRoutes.quran || route == AppRoutes.quranReader;
      final active = c.playingAyahIndex.value != -1 || c.isAudioLoading.value;
      if (!active || onQuran) return const SizedBox.shrink();

      final playing = c.isAudioPlaying.value;
      final loading = c.isAudioLoading.value;

      return Positioned(
        left: 0,
        right: 0,
        bottom: bottomInset + 84, // sits above the bottom navigation bar
        child: Center(
          child: Material(
            type: MaterialType.transparency,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(30),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.28),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Icon(Icons.menu_book_rounded,
                        color: Colors.white, size: 18),
                  ),
                  _Btn(Icons.skip_previous_rounded, c.previousAyah),
                  loading
                      ? const SizedBox(
                          width: 40,
                          height: 40,
                          child: Padding(
                            padding: EdgeInsets.all(11),
                            child: CircularProgressIndicator(
                                strokeWidth: 2.2, color: Colors.white),
                          ),
                        )
                      : _Btn(
                          playing
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          c.toggleRecitation,
                        ),
                  _Btn(Icons.skip_next_rounded, c.nextAyah),
                  _Btn(Icons.stop_rounded, c.stopRecitation),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}

class _Btn extends StatelessWidget {
  final IconData icon;
  final Future<void> Function() onTap;
  const _Btn(this.icon, this.onTap);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 40,
      height: 40,
      child: IconButton(
        padding: EdgeInsets.zero,
        icon: Icon(icon, color: Colors.white, size: 24),
        onPressed: () => onTap(),
      ),
    );
  }
}
