import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Central AdMob service managing all ad formats.
class AdService {
  AdService._internal();
  static final AdService _instance = AdService._internal();
  factory AdService() => _instance;

  // ============================================================
  // Banner
  // ============================================================
  BannerAd? _bannerAd;
  bool _bannerIsLoaded = false;

  static const String _bannerAdUnitId = '/6490979942255437/6706180893';

  bool _bannerInitialized = false;

  void initialize() {
    if (_bannerInitialized) return;
    _bannerInitialized = true;
  }

  void loadBanner() {
    if (_bannerAd != null && _bannerIsLoaded) return;
    _bannerAd = BannerAd(
      adUnitId: _bannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) => _bannerIsLoaded = true,
        onAdFailedToLoad: (Ad ad, LoadAdError err) {
          print('Banner ad failed: $err');
          _bannerIsLoaded = false;
        },
        onAdOpened: (_) {},
        onAdClosed: (_) {},
        onAdImpression: (_) {},
      ),
    );
    _bannerAd!.load();
  }

  BannerAd? get banner => _bannerAd;
  bool get bannerIsLoaded => _bannerIsLoaded;

  void disposeBanner() {
    _bannerAd?.dispose();
    _bannerAd = null;
    _bannerIsLoaded = false;
  }

  // ============================================================
  // Interstitial
  // ============================================================
  InterstitialAd? _interstitialAd;
  bool _interstitialIsLoading = true;

  static const String _interstitialAdUnitId = '/6490979942255437/6058158687';

  bool _interstitialInitialized = false;

  void initializeInterstitial() {
    if (_interstitialInitialized) return;
    _interstitialInitialized = true;
  }

  void loadInterstitial() {
    if (_interstitialAd != null && !_interstitialIsLoading) return;
    _interstitialAd = InterstitialAd.load(
      adUnitId: _interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (Ad ad) {
          _interstitialAd?.show();
        },
        onAdFailedToLoad: (LoadAdError err) {
          print('Interstitial failed to load: $err');
          _interstitialAd?.dispose();
          _interstitialAd = null;
        },
      ),
    );
  }

  bool get interstitialIsLoading => _interstitialIsLoading;

  void disposeInterstitial() {
    _interstitialAd?.dispose();
    _interstitialAd = null;
    _interstitialIsLoading = true;
  }

  // ============================================================
  // Rewarded
  // ============================================================
  RewardedAd? _rewardedAd;

  static const String _rewardedAdUnitId = '/6490979942255437/6086078844';

  bool _rewardedInitialized = false;

  void initializeRewarded() {
    if (_rewardedInitialized) return;
    _rewardedInitialized = true;
  }

  void loadRewarded() {
    if (_rewardedAd != null) return;
    _rewardedAd = RewardedAd.load(
      adUnitId: _rewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (RewardedAd ad) => _rewardedAd = ad,
        onAdFailedToLoad: (LoadAdError err) {
          print('Rewarded failed to load: $err');
          _rewardedAd = null;
        },
      ),
    );
  }

  RewardedAd? get rewarded => _rewardedAd;

  void disposeRewarded() {
    _rewardedAd?.dispose();
    _rewardedAd = null;
  }

  // ============================================================
  // App Open
  // ============================================================
  AppOpenAd? _appOpenAd;
  bool _appOpenIsLoading = false;

  static const String _appOpenAdUnitId = '/6490979942255437/7223513651';

  bool _appOpenInitialized = false;
  bool _appOpenPresented = false;

  void initializeAppOpen() {
    if (_appOpenInitialized) return;
    _appOpenInitialized = true;
  }

  void loadAppOpen() {
    if (_appOpenAd != null && !_appOpenIsLoading) return;
    _appOpenAd = AppOpenAd.load(
      adUnitId: _appOpenAdUnitId,
      request: const AdRequest(),
      adLoadCallback: AppOpenAdLoadCallback(
        onAdLoaded: (AppOpenAd ad) {
          _appOpenAd = ad;
          _appOpenPresented = true;
        },
        onAdFailedToLoad: (LoadAdError err) {
          print('App open ad failed to load: $err');
        },
      ),
      orientation: AppOpenAd.orientationPortrait,
    );
  }

  void _presentAppOpen() {
    if (_appOpenPresented) return;
    _appOpenPresented = true;
    _appOpenAd?.show();
    _appOpenAd?.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (AppOpenAd ad) {},
      onAdFailedToShowFullScreenContent:
          (AppOpenAd ad, AdError error) {
        ad.dispose();
        _appOpenAd = null;
        _appOpenPresented = false;
      },
      onAdDismissedFullScreenContent: (AppOpenAd ad) {
        _appOpenAd?.dispose();
        _appOpenAd = null;
        _appOpenPresented = false;
        loadAppOpen();
      },
    );
  }

  void disposeAppOpen() {
    _appOpenAd?.dispose();
    _appOpenAd = null;
    _appOpenIsLoading = false;
    _appOpenPresented = false;
  }

  void dispose() {
    disposeBanner();
    disposeInterstitial();
    disposeRewarded();
    disposeAppOpen();
  }
}