import 'dart:io';

import 'package:boundary/data/app_updater.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  const channel = MethodChannel('boundary/update');
  late Directory dir;
  late List<Object?> installs;
  late List<String> urls;
  var metered = false, answer = 'cancelled', status = 200;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('boundary_update');
    installs = [];
    urls = [];
    (metered, answer, status) = (false, 'cancelled', 200);
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'isMetered') return metered;
      installs.add(call.arguments);
      return answer;
    });
  });
  tearDown(() => dir.deleteSync(recursive: true));

  AppUpdater make() => AppUpdater(
    dir: () async => dir,
    client: () => MockClient((r) async {
      urls.add(r.url.path);
      return http.Response.bytes(List.filled(1000, 7), status);
    }),
  );

  test('Wi-Fi: downloads by itself, once', () async {
    final u = make();
    await u.offer('0.1.5');
    expect(u.phase, UpdatePhase.ready);
    expect(File('${dir.path}/update/0.1.5.apk').lengthSync(), 1000);
    expect(urls.single, endsWith('/releases/download/v0.1.5/Boundary.apk'));
    await u.offer('0.1.5');
    // The next start finds the file. A later version replaces it.
    final next = make();
    await next.offer('0.1.5');
    expect((next.phase, urls.length), (UpdatePhase.ready, 1));
    await next.offer('0.1.6');
    expect(urls.length, 2);
    expect(Directory('${dir.path}/update').listSync().length, 1);
  });

  test('mobile data: waits for the user', () async {
    metered = true;
    final u = make();
    await u.offer('0.1.5');
    expect((u.phase, urls.length), (UpdatePhase.available, 0));
    await u.download();
    expect(u.phase, UpdatePhase.ready);
  });

  test('a failed download can be tried again', () async {
    status = 404;
    final u = make();
    await u.offer('0.1.5');
    expect(u.phase, UpdatePhase.failed);
    status = 200;
    await u.download();
    expect(u.phase, UpdatePhase.ready);
  });

  test('cancel keeps the download, a failure fetches it again', () async {
    final u = make();
    await u.install();
    expect(installs, isEmpty);
    await u.offer('0.1.5');
    await u.install();
    expect(installs, ['${dir.path}/update/0.1.5.apk']);
    expect(u.phase, UpdatePhase.ready);
    answer = 'failed';
    await u.install();
    expect(u.phase, UpdatePhase.failed);
    await u.download();
    expect((u.phase, urls.length), (UpdatePhase.ready, 2));
  });
}
