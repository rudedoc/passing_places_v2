/// How this build reaches the server, fixed when it is compiled.
///
/// * No base URL: the bundled Phoenix Park fixture.
/// * A base URL: the Rails app at the repository root. Nobody signs in; a
///   release build must reach it over https.
class RuntimeConfig {
  const RuntimeConfig({required this.apiBaseUrl, this.debugBuild = false});

  factory RuntimeConfig.fromEnvironment({required bool debugBuild}) {
    return RuntimeConfig(
      apiBaseUrl: const String.fromEnvironment('PASSING_PLACES_API_BASE_URL'),
      debugBuild: debugBuild,
    );
  }

  final String apiBaseUrl;
  final bool debugBuild;

  bool get usesApi => apiBaseUrl.isNotEmpty;

  Uri get apiBaseUri => Uri.parse(apiBaseUrl);

  /// What is wrong with how this build was configured, or null.
  String? get problem {
    if (!usesApi) return null;
    final uri = Uri.tryParse(apiBaseUrl);
    if (uri == null || !uri.hasAuthority) {
      return 'PASSING_PLACES_API_BASE_URL is not a URL.';
    }
    if (!debugBuild && uri.scheme != 'https') {
      return 'A release build must reach the server over https.';
    }
    return null;
  }
}
