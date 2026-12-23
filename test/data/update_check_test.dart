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

  test('finds an update, and stays quiet when it cannot', () async {
    PackageInfo.setMockInitialValues(
      appName: 'Boundary',
      packageName: 'b',
      version: '0.1.4',
      buildNumber: '5',
      buildSignature: '',
    );
    Future<String?> reply(String body, [int status = 200]) =>
        findUpdate(MockClient((_) async => http.Response(body, status)));
    expect(await reply('0.1.5\n'), '0.1.5');
    expect(await reply('0.1.4'), isNull);
    expect(await reply('0.1.5', 404), isNull);
    expect(
      await findUpdate(
        MockClient((_) async => throw http.ClientException('offline')),
      ),
      isNull,
    );
  });
}
