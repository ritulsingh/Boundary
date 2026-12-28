import 'package:boundary/data/update_check.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  test('compares versions by number', () {
    expect(isNewer('0.1.10', '0.1.9'), isTrue);
    expect(isNewer('0.2.1', '0.1.30'), isTrue);
    expect(isNewer('0.1.9', '0.1.9'), isFalse);
    expect(isNewer('0.1.8', '0.1.9'), isFalse);
    expect(isNewer('<html>', '0.1.9'), isFalse);
  });

  Future<String?> reply(String body, [int status = 200]) =>
      findUpdate(MockClient((_) async => http.Response(body, status)));

  setUp(
    () => PackageInfo.setMockInitialValues(
      appName: 'Boundary',
      packageName: 'b',
      version: '0.1.4',
      buildNumber: '5',
      buildSignature: '',
    ),
  );

  test('finds a later version only', () async {
    expect(await reply('0.1.5\n'), '0.1.5');
    expect(await reply('0.1.4'), isNull);
    expect(await reply('0.1.5', 404), isNull);
  });

  testWidgets('offline at first: tries again, then rests', (tester) async {
    var online = false, calls = 0;
    final found = <String>[];
    final watcher = UpdateWatcher(
      found.add,
      client: () => MockClient((_) async {
        calls++;
        if (!online) throw http.ClientException('offline');
        return http.Response('0.1.5', 200);
      }),
    );
    await tester.pump();
    expect(calls, 1);
    expect(found, isEmpty);
    online = true;
    await tester.pump(UpdateWatcher.retry);
    await tester.pump();
    expect(calls, 2);
    expect(found, ['0.1.5']);
    await watcher.check();
    expect(calls, 2);
    watcher.dispose();
  });

  testWidgets('a check by hand does not wait, and says what it found', (
    tester,
  ) async {
    var latest = '0.1.4', online = true;
    final found = <String>[];
    final watcher = UpdateWatcher(
      found.add,
      client: () => MockClient((_) async {
        if (!online) throw http.ClientException('offline');
        return http.Response(latest, 200);
      }),
    );
    await tester.pump();
    expect(await watcher.checkNow(), UpdateAnswer.latest);
    // Published while the app is open.
    latest = '0.1.5';
    await watcher.check();
    expect(found, isEmpty);
    expect(await watcher.checkNow(), UpdateAnswer.found);
    expect(found, ['0.1.5']);
    online = false;
    expect(await watcher.checkNow(), UpdateAnswer.offline);
    watcher.dispose();
  });
}
