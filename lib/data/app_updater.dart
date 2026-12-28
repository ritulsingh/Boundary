import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'update_check.dart';

enum UpdatePhase { available, downloading, ready, failed }

/// Downloads a new version inside the app and hands it to Android.
///
/// On Wi-Fi the download starts by itself. On mobile data the user decides.
class AppUpdater extends ChangeNotifier {
  AppUpdater({
    http.Client Function()? client,
    Future<Directory> Function()? dir,
  }) : _client = client ?? http.Client.new,
       _dir = dir ?? getTemporaryDirectory;

  static const _android = MethodChannel('boundary/update');
  final http.Client Function() _client;
  final Future<Directory> Function() _dir;

  /// Asks for a new version right now. Null where the app does not update
  /// itself.
  Future<UpdateAnswer> Function()? look;

  String? version;
  UpdatePhase phase = UpdatePhase.available;

  /// From 0 to 1.
  double progress = 0;
  File? _file;

  Future<void> offer(String found) async {
    if (found == version && phase != UpdatePhase.failed) return;
    if (phase == UpdatePhase.downloading) return;
    version = found;
    _set(UpdatePhase.available);
    bool metered;
    try {
      metered = await _android.invokeMethod<bool>('isMetered') ?? true;
    } catch (_) {
      metered = true;
    }
    if (!metered) await download();
  }

  Future<void> download() async {
    final version = this.version;
    if (version == null || phase == UpdatePhase.downloading) return;
    progress = 0;
    _set(UpdatePhase.downloading);
    final client = _client();
    try {
      final folder = Directory(p.join((await _dir()).path, 'update'));
      final file = File(p.join(folder.path, '$version.apk'));
      if (!file.existsSync()) {
        // Also clears versions that are installed by now.
        if (folder.existsSync()) folder.deleteSync(recursive: true);
        folder.createSync(recursive: true);
        await _fetch(client, version, File('${file.path}.part'), file.path);
      }
      _file = file;
      _set(UpdatePhase.ready);
    } catch (_) {
      _set(UpdatePhase.failed);
    } finally {
      client.close();
    }
  }

  Future<void> _fetch(
    http.Client client,
    String version,
    File part,
    String target,
  ) async {
    const patience = Duration(seconds: 30);
    final reply = await client
        .send(http.Request('GET', apkUrl(version)))
        .timeout(patience);
    final total = reply.contentLength ?? 0;
    if (reply.statusCode != 200 || total == 0) {
      throw const HttpException('no download');
    }
    final out = part.openWrite();
    var got = 0;
    try {
      await for (final bytes in reply.stream.timeout(patience)) {
        out.add(bytes);
        got += bytes.length;
        final now = got / total;
        if (now - progress >= .1) {
          progress = now;
          notifyListeners();
        }
      }
    } finally {
      await out.close();
    }
    if (got != total) throw const HttpException('incomplete');
    part.renameSync(target);
  }

  /// Installs the download. Android closes the app when it is done.
  Future<void> install() async {
    final file = _file;
    if (file == null || phase != UpdatePhase.ready) return;
    String? answer;
    try {
      answer = await _android.invokeMethod<String>('install', file.path);
    } on PlatformException {
      answer = 'failed';
    }
    if (answer == 'failed') {
      // The file may be damaged: fetch it again next time.
      if (file.existsSync()) file.deleteSync();
      _file = null;
      _set(UpdatePhase.failed);
    }
  }

  void _set(UpdatePhase value) {
    phase = value;
    notifyListeners();
  }
}
