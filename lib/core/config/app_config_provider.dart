import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_config.dart';
import 'app_config_service.dart';

/// Provider exposing the [AppConfigService].
final appConfigServiceProvider = Provider<AppConfigService>((ref) {
  return const AppConfigService();
});

/// Asynchronous loader verifying the cryptographic HMAC signature and integrity of [AppConfig].
final appConfigResultProvider = FutureProvider<AppConfigResult>((ref) async {
  final service = ref.watch(appConfigServiceProvider);
  return await service.loadConfig();
});

/// Synchronous provider exposing the active verified [AppConfig].
/// Immediately returns [AppConfig.defaultConfig()] as a baseline before asset loading completes,
/// and updates reactively once the cryptographically verified asset is loaded.
final appConfigProvider = Provider<AppConfig>((ref) {
  final resultAsync = ref.watch(appConfigResultProvider);
  return resultAsync.maybeWhen(
    data: (result) => result.config,
    orElse: () => AppConfig.defaultConfig(),
  );
});

/// Indicates whether the active configuration failed cryptographic HMAC verification
/// or has been tampered with by an external party.
final isConfigTamperedProvider = Provider<bool>((ref) {
  final resultAsync = ref.watch(appConfigResultProvider);
  return resultAsync.maybeWhen(
    data: (result) => result.isTampered,
    orElse: () => false,
  );
});
