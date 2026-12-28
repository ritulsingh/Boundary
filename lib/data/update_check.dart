import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

/// Where `.github/workflows/release.yml` publishes each version.
const _releases = String.fromEnvironment(
  'RELEASES_URL',
  defaultValue: 'https://github.com/ritulsingh/Boundary/releases',
);

Uri apkUrl(String version) =>
    Uri.parse('$_releases/download/v$version/Boundary.apk');

/// True if [a] is a later version than [b]. Anything unreadable is not.
bool isNewer(String a, String b) {
  List<int>? parse(String v) => RegExp(r'^\d+\.\d+\.\d+$').hasMatch(v)
      ? [for (final n in v.split('.')) int.parse(n)]
      : null;
  final x = parse(a), y = parse(b);
  if (x == null || y == null) return false;
  for (var i = 0; i < 3; i++) {
    if (x[i] != y[i]) return x[i] > y[i];
  }
  return false;
}

/// The published version if it is later than the installed one, else null.
/// Throws when there is no connection.
Future<String?> findUpdate(http.Client client) async {
  final reply = await client
      .get(Uri.parse('$_releases/latest/download/version.txt'))
      .timeout(const Duration(seconds: 15));
  if (reply.statusCode != 200) return null;
  final latest = reply.body.trim();
  final installed = (await PackageInfo.fromPlatform()).version;
  return isNewer(latest, installed) ? latest : null;
}

enum UpdateAnswer { found, latest, offline }

/// Looks for an update now, and again when the app comes back after a while.
/// Without a connection it stays quiet and keeps trying: the app must work
/// offline, but an update should show soon after the phone is online.
class UpdateWatcher {
  UpdateWatcher(this.onUpdate, {http.Client Function()? client})
    : _client = client ?? http.Client.new {
    _lifecycle = AppLifecycleListener(onResume: check);
    check();
  }

  static const pause = Duration(minutes: 10), retry = Duration(seconds: 30);

  final void Function(String version) onUpdate;
  final http.Client Function() _client;
  late final AppLifecycleListener _lifecycle;
  DateTime? _reached;
  Timer? _again;
  bool _busy = false;

  Future<void> check() async {
    final reached = _reached;
    if (_busy ||
        reached != null && DateTime.now().difference(reached) < pause) {
      return;
    }
    await checkNow();
  }

  /// Looks without waiting for the pause to end.
  Future<UpdateAnswer> checkNow() async {
    _busy = true;
    _again?.cancel();
    final client = _client();
    try {
      final version = await findUpdate(client);
      _reached = DateTime.now();
      if (version == null) return UpdateAnswer.latest;
      onUpdate(version);
      return UpdateAnswer.found;
    } catch (_) {
      _again?.cancel();
      _again = Timer(retry, check);
      return UpdateAnswer.offline;
    } finally {
      client.close();
      _busy = false;
    }
  }

  void dispose() {
    _again?.cancel();
    _lifecycle.dispose();
  }
}
