import '../../core/startup/lazy_load.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../core/utils/error_helper.dart';
import '../../data/services/google_sheets_service.dart';
import 'auth_controller.dart';

/// Sheet columns: whatsapp, telegram, instagram, facebook, tiktok, youtube,
/// updatedAt, youtubeHandle, youtubeApiKey, tiktokPosts, instagramPosts,
/// facebookPosts.
///
/// Every platform cell may hold several links separated by '|'.
///
/// tiktokPosts / instagramPosts / facebookPosts hold links to INDIVIDUAL
/// posts the owner types in manually (admin Social Links screen) — the old
/// external RSS "feed URL" approach was removed. The Media Hub renders each
/// saved link as a card that opens the post in its app/browser.
class SocialLinksController extends GetxController with LazyLoadMixin {
  final GoogleSheetsService _sheets = GoogleSheetsService();
  AuthController get _auth => Get.find<AuthController>();

  static SocialLinksController get to {
    if (Get.isRegistered<SocialLinksController>()) return Get.find<SocialLinksController>()..ensureLoaded();
    return Get.put(SocialLinksController(), permanent: true)..ensureLoaded();
  }

  var whatsapp = ''.obs;
  var telegram = ''.obs;
  var instagram = ''.obs;
  var facebook = ''.obs;
  var tiktok = ''.obs;
  var youtube = ''.obs;
  var youtubeHandle = ''.obs;
  var youtubeApiKey = ''.obs;

  /// Links to individual posts, entered manually by the admin
  /// (admin Social Links screen). No external feed provider involved.
  var tiktokPosts = ''.obs;
  var instagramPosts = ''.obs;
  var facebookPosts = ''.obs;

  var isLoading = false.obs;

  static const List<String> _headers = [
    'whatsapp', 'telegram', 'instagram', 'facebook', 'tiktok', 'youtube',
    'updatedAt', 'youtubeHandle', 'youtubeApiKey',
    'tiktokPosts', 'instagramPosts', 'facebookPosts',
  ];

  bool get isAdmin => _auth.isAdmin;

  bool get canFetchYouTubeFeed =>
      youtubeHandle.value.trim().isNotEmpty && youtubeApiKey.value.trim().isNotEmpty;

  // ── multi-link helpers ──

  static List<String> split(String raw) =>
      raw.split('|').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  RxString _linkRx(String platform) {
    switch (platform) {
      case 'whatsapp': return whatsapp;
      case 'telegram': return telegram;
      case 'instagram': return instagram;
      case 'facebook': return facebook;
      case 'tiktok': return tiktok;
      default: return youtube;
    }
  }

  /// All profile links of a platform (for "Open channel").
  List<String> linksFor(String platform) => split(_linkRx(platform).value);

  /// First link, or '' — use this anywhere a single URL is needed.
  String firstLink(String platform) {
    final l = linksFor(platform);
    return l.isEmpty ? '' : l.first;
  }

  /// The observable the LIVE feed depends on: YouTube and Telegram read the
  /// channel link itself. (TikTok / Instagram / Facebook now use manual
  /// post links instead — see [postsRxFor].)
  RxString feedRxFor(String platform) => _linkRx(platform);

  List<String> feedSourcesFor(String platform) => split(feedRxFor(platform).value);

  // ── manual post links (TikTok / Instagram / Facebook) ──

  /// The observable holding the manually entered post links of a platform.
  RxString postsRxFor(String platform) {
    switch (platform) {
      case 'tiktok': return tiktokPosts;
      case 'instagram': return instagramPosts;
      case 'facebook': return facebookPosts;
      default: return _linkRx(platform);
    }
  }

  /// All manually entered post links of a platform, in saved order.
  List<String> manualPostsFor(String platform) => split(postsRxFor(platform).value);

  @override
  Future<void> performInitialLoad() async {
    await loadLinks();
  }

  Future<void> loadLinks() async {
    try {
      isLoading.value = true;
      await _sheets.init();
      await _sheets.createSheetIfNotExists('SocialLinks');

      final data = await _sheets.getSheetDataWithHeaders('SocialLinks');
      String at(String key) =>
          (data[key]?.isNotEmpty ?? false) ? (data[key]!.last?.toString() ?? '') : '';

      whatsapp.value = at('whatsapp');
      telegram.value = at('telegram');
      instagram.value = at('instagram');
      facebook.value = at('facebook');
      tiktok.value = at('tiktok');
      youtube.value = at('youtube');
      youtubeHandle.value = at('youtubeHandle');
      youtubeApiKey.value = at('youtubeApiKey');

      // New column names, falling back to the pre-manual-posts names
      // ('tiktokFeed' etc.) so rows saved by an older build still load.
      String postAt(String key, String legacyKey) {
        final v = at(key);
        return v.isNotEmpty ? v : at(legacyKey);
      }

      tiktokPosts.value = postAt('tiktokPosts', 'tiktokFeed');
      instagramPosts.value = postAt('instagramPosts', 'instagramFeed');
      facebookPosts.value = postAt('facebookPosts', 'facebookFeed');
    } catch (e) {
      debugPrint('Error loading social links: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> saveLinks({
    required String whatsapp,
    required String telegram,
    required String instagram,
    required String facebook,
    required String tiktok,
    required String youtube,
    String youtubeHandle = '',
    String youtubeApiKey = '',
    String tiktokPosts = '',
    String instagramPosts = '',
    String facebookPosts = '',
  }) async {
    if (!isAdmin) return;
    try {
      isLoading.value = true;
      await _sheets.init();
      await _sheets.createSheetIfNotExists('SocialLinks');

      final row = [
        whatsapp.trim(), telegram.trim(), instagram.trim(),
        facebook.trim(), tiktok.trim(), youtube.trim(),
        DateTime.now().toIso8601String(),
        youtubeHandle.trim(), youtubeApiKey.trim(),
        tiktokPosts.trim(), instagramPosts.trim(), facebookPosts.trim(),
      ];
      await _sheets.clearSheet('SocialLinks');
      await _sheets.writeToSheet(sheetName: 'SocialLinks', values: [_headers, row]);

      this.whatsapp.value = whatsapp.trim();
      this.telegram.value = telegram.trim();
      this.instagram.value = instagram.trim();
      this.facebook.value = facebook.trim();
      this.tiktok.value = tiktok.trim();
      this.youtube.value = youtube.trim();
      this.youtubeHandle.value = youtubeHandle.trim();
      this.youtubeApiKey.value = youtubeApiKey.trim();
      this.tiktokPosts.value = tiktokPosts.trim();
      this.instagramPosts.value = instagramPosts.trim();
      this.facebookPosts.value = facebookPosts.trim();

      Get.snackbar('Success', 'Social links updated'.tr,
          colorText: Colors.green, snackPosition: SnackPosition.BOTTOM);
    } catch (e) {
      debugPrint('Failed to save social links: $e');
      Get.snackbar('Error', 'Failed to save social links: ${ErrorHelper.friendly(e)}',
          colorText: Colors.red, snackPosition: SnackPosition.BOTTOM);
    } finally {
      isLoading.value = false;
    }
  }

  /// One (first) link per filled-in platform, for icons that open a single URL.
  List<MapEntry<String, String>> get activeLinks {
    const platforms = ['whatsapp', 'telegram', 'instagram', 'facebook', 'tiktok', 'youtube'];
    return [
      for (final p in platforms)
        if (firstLink(p).isNotEmpty) MapEntry(p, firstLink(p)),
    ];
  }
}