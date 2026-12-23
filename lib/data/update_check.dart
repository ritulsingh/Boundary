import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

/// Where `.github/workflows/release.yml` publishes each version.
const _releases = String.fromEnvironment(
  'RELEASES_URL',
  defaultValue:
      'https://github.com/ritulsingh/Boundary/releases/latest/download',
);

final apkUrl = Uri.parse('$_releases/Boundary.apk');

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

/// The published version if it is later than the installed one. Null when
/// there is none, or no connection: the app must work offline.
Future<String?> findUpdate(http.Client client) async {
  try {
    final reply = await client
        .get(Uri.parse('$_releases/version.txt'))
        .timeout(const Duration(seconds: 15));
    if (reply.statusCode != 200) return null;
    final latest = reply.body.trim();
    final installed = (await PackageInfo.fromPlatform()).version;
    return isNewer(latest, installed) ? latest : null;
  } catch (_) {
    return null;
  }
}

/// Looks for an update now, and again when the app comes back after a while.
void watchForUpdates(void Function(String version) onUpdate) {
  const pause = Duration(hours: 6);
  DateTime? last;
  Future<void> check() async {
    final now = DateTime.now();
    if (last != null && now.difference(last!) < pause) return;
    last = now;
    final client = http.Client();
    final version = await findUpdate(client);
    client.close();
    if (version != null) onUpdate(version);
  }

  AppLifecycleListener(onResume: check);
  check();
}
