import 'dart:ui' show VoidCallback;

import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'analytics.dart';

/// Central AdMob service.
///
/// Two formats only: a banner on the game screen, and one rewarded video for
/// an extra heart. Nothing else is ever loaded, so a single tap can never
/// produce a second full-screen ad.
class AdService {
  AdService._internal();
  static final AdService _instance = AdService._internal();
  factory AdService() => _instance;

  // ============================================================
  // Banner
  // ============================================================
  BannerAd? _bannerAd;
  bool _bannerIsLoaded = false;

  static const String bannerAdUnitId = 'ca-app-pub-6490979942255437/4505473679';
  static const String nativeAdUnitId = 'ca-app-pub-6490979942255437/5311735993';
  static const String _bannerAdUnitId = bannerAdUnitId;

  bool _bannerInitialized = false;
  bool _mobileAdsReady = false;

  /// True once the Google Mobile Ads SDK is initialized. Ads are skipped
  /// rather than throwing when this fails (no network, unsupported platform).
  bool get isReady => _mobileAdsReady;

  /// Initializes the SDK once. Never throws: if AdMob is unavailable the
  /// game keeps running, it just shows no ads.
  Future<void> initialize() async {
    if (_bannerInitialized) return;
    _bannerInitialized = true;
    try {
      await MobileAds.instance.initialize();
      _mobileAdsReady = true;
    } catch (e) {
      _mobileAdsReady = false;
      Analytics.capture('ads_init_failed', {'error': _short('$e')});
      print('MobileAds init failed: $e');
    }
  }

  /// Call once at startup: initialize the SDK, then preload the video.
  Future<void> bootstrap() async {
    await initialize();
    if (!_mobileAdsReady) return;
    loadRewarded();
  }

  void loadBanner() {
    if (_bannerAd != null && _bannerIsLoaded) return;
    _bannerAd = BannerAd(
      adUnitId: _bannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          _bannerIsLoaded = true;
          Analytics.capture('ad_banner_loaded', {'placement': 'game_screen'});
        },
        onAdFailedToLoad: (Ad ad, LoadAdError err) {
          Analytics.capture('ad_banner_failed', {
            'placement': 'game_screen',
            'error_code': err.code,
            'error': _short(err.message),
          });
          print('Banner ad failed: $err');
        },
      ),
    )..load();
  }

  BannerAd? get banner => _bannerAd;
  bool get bannerIsLoaded => _bannerIsLoaded;

  void disposeBanner() {
    _bannerAd?.dispose();
    _bannerAd = null;
    _bannerIsLoaded = false;
  }

  // ============================================================
  // Rewarded video — the only full-screen ad in the app
  // ============================================================
  RewardedAd? _rewardedAd;

  static const String _rewardedAdUnitId =
      'ca-app-pub-6490979942255437/7678431926';

  /// True while a video is on screen. Blocks a second request from a double
  /// tap or a queued callback.
  bool _fullScreenBusy = false;

  void loadRewarded() {
    if (_rewardedAd != null || _fullScreenBusy) return;
    // Ignore return value (Future<void>); ad assigned via callback
    RewardedAd.load(
      adUnitId: _rewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (RewardedAd ad) {
          _rewardedAd = ad;
          Analytics.capture('ad_rewarded_loaded', {
            'placement': 'extra_hearts',
          });
        },
        onAdFailedToLoad: (LoadAdError err) {
          Analytics.capture('ad_rewarded_load_failed', {
            'placement': 'extra_hearts',
            'error_code': err.code,
            'error': _short(err.message),
          });
          print('Rewarded failed to load: $err');
          _rewardedAd = null;
        },
      ),
    );
  }

  RewardedAd? get rewarded => _rewardedAd;
  bool get hasRewarded => _rewardedAd != null;
  bool get fullScreenBusy => _fullScreenBusy;

  /// Shows exactly one rewarded video.
  ///
  /// [onEarned] fires once, from the SDK's reward callback. [onClosed] fires
  /// when the video is gone, whether or not a reward was granted.
  /// [onUnavailable] fires when no video is ready, so the caller can say so
  /// instead of leaving a dead button.
  void showRewarded({
    required VoidCallback onEarned,
    String placement = 'rewarded',
    VoidCallback? onClosed,
    VoidCallback? onUnavailable,
  }) {
    if (_fullScreenBusy) {
      Analytics.capture('ad_rewarded_unavailable', {
        'placement': placement,
        'reason': 'busy',
      });
      onUnavailable?.call();
      return;
    }
    final ad = _rewardedAd;
    if (ad == null) {
      Analytics.capture('ad_rewarded_unavailable', {
        'placement': placement,
        'reason': 'not_loaded',
      });
      loadRewarded();
      onUnavailable?.call();
      return;
    }

    _fullScreenBusy = true;
    _rewardedAd = null;
    var earned = false;
    Analytics.capture('ad_rewarded_shown', {'placement': placement});

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _fullScreenBusy = false;
        Analytics.capture('ad_rewarded_dismissed', {
          'placement': placement,
          'earned': earned,
        });
        loadRewarded();
        onClosed?.call();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _fullScreenBusy = false;
        Analytics.capture('ad_rewarded_failed_to_show', {
          'placement': placement,
          'error_code': error.code,
          'error': _short(error.message),
        });
        loadRewarded();
        onClosed?.call();
      },
    );
    ad.show(
      onUserEarnedReward: (_, _) {
        if (earned) return;
        earned = true;
        Analytics.capture('ad_rewarded_earned', {'placement': placement});
        onEarned();
      },
    );
  }

  static String _short(String text, [int max = 160]) =>
      text.length <= max ? text : '${text.substring(0, max)}...';

  void disposeRewarded() {
    _rewardedAd?.dispose();
    _rewardedAd = null;
    _fullScreenBusy = false;
  }

  void dispose() {
    disposeBanner();
    disposeRewarded();
  }
}
