/// Where the online duel server lives.
///
/// The default points at the Railway deployment, so a normal build has online
/// play with no flags. Override it for a local server:
///
///   flutter run --dart-define=DUEL_WS_URL=ws://127.0.0.1:8080/ws
///
/// Nothing secret lives here: the URL is a public socket endpoint.
class OnlineConfig {
  const OnlineConfig._();

  static const String url = String.fromEnvironment(
    'DUEL_WS_URL',
    defaultValue: 'wss://arrow-duel-server-production.up.railway.app/ws',
  );

  /// When false the game stays fully offline and the online lobby says so.
  static bool get configured => url.isNotEmpty;

  static String get missingHint =>
      'Online duels are not configured in this build. Pass DUEL_WS_URL at '
      'build time, or use bot practice.';
}
