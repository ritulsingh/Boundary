import 'package:boundary/logic/games/city.dart';
import 'package:boundary/logic/games/ticket_machine.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/harness.dart' show bank;

void main() {
  test('every place can be reached from every other one', () {
    for (final a in [cityStart, for (final p in Place.values) p.door]) {
      expect(isRoad(a), isTrue);
      for (final p in Place.values) {
        final path = cityPath(a, p.door);
        expect((path.first, path.last), (a, p.door));
        expect(path.every(isRoad), isTrue);
        for (var i = 1; i < path.length; i++) {
          final (x, y) = path[i - 1];
          final (u, v) = path[i];
          expect((x - u).abs() + (y - v).abs(), 1);
        }
      }
    }
    expect(isRoad(nearestRoad(-50, 90)), isTrue);
  });

  test('ticket machine: exactly one bug, always on an edge', () {
    var broken = 0;
    for (var seed = 0; seed < 200; seed++) {
      final m = TicketMachine.of(seed);
      List<int> wrong(bool fixed) => [
        for (var a = 0; a < 130; a++)
          if (m.sells(a, fixed: fixed) != m.shouldSell(a)) a,
      ];
      expect(wrong(false), [m.bug]);
      expect(m.edges, contains(m.bug));
      expect(wrong(true), [?m.broken]);
      expect(m.broken, isNot(m.bug));
      if (m.broken != null) broken++;
      for (final f in m.report(seed)) {
        expect(f.options.where((o) => o.whyWrong == null), hasLength(1));
        expect({for (final o in f.options) o.text}, hasLength(3));
      }
      final good = m.review(m.edges, opened: m.broken == null);
      expect((good.confirmed, good.regression), (true, true));
      expect(m.review(m.edges, opened: m.broken != null).regression, isFalse);
      final lazy = m.review({m.bug}, opened: m.broken == null);
      expect((lazy.confirmed, lazy.regression), (true, false));
      expect(ticketQuestions(bank, seed), hasLength(3));
    }
    expect(broken, inInclusiveRange(60, 140));
  });
}
