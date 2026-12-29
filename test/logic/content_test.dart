import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Canvas, PictureRecorder;

import 'package:boundary/logic/content_validator.dart';
import 'package:boundary/logic/drills/coverage_drills.dart';
import 'package:boundary/logic/drills/estimation_drills.dart';
import 'package:boundary/logic/drills/partition_drills.dart';
import 'package:boundary/logic/mock_generator.dart';
import 'package:boundary/logic/models.dart';
import 'package:boundary/ui/widgets/diagrams.dart';
import 'package:boundary/ui/theme.dart';
import 'package:boundary/ui/widgets/stage.dart';
import 'package:flutter/painting.dart' show TextStyle;
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> read(String name) =>
    jsonDecode(File('assets/content/$name').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  final config = ExamConfig.fromJson(read('exam.config.json'));
  final bank = QuestionBank.fromJson(read('questions.json'));
  String answer(String id) =>
      bank.byId[id]!.option(bank.byId[id]!.correct).text;

  test('exam config matches the CTFL v4.0 paper', () {
    expect((config.questionCount, config.passMark), (40, 26));
    expect((config.durationMinutes, config.extendedDurationMinutes), (60, 75));
    expect(config.chapterWeights, {1: 8, 2: 6, 3: 4, 4: 11, 5: 9, 6: 2});
    expect(config.chapterWeights.values.reduce((a, b) => a + b), 40);
  });

  test('shipped content is valid', () {
    expect(
      validateQuestions(
        read('questions.json'),
        config.chapterMinimums,
        objectives: config.objectives,
      ),
      isEmpty,
    );
    expect(validateGlossary(read('glossary.json')), isEmpty);
  });

  test('lessons cover every objective of the exam table', () {
    expect(config.objectives.length, 64);
    expect(validateLessons(read('lessons.json'), config.objectives), isEmpty);
    // Every topic also has enough questions to test yourself.
    for (final l in Lessons.fromJson(read('lessons.json')).all) {
      expect(
        bank.questions.where((q) => q.topic == l.topic).length,
        greaterThanOrEqualTo(5),
        reason: l.topic,
      );
    }
  });

  test('the length of an option does not give the answer away', () {
    // How often a guess is right when it always takes the longest (or the
    // shortest) option. Pure chance is 25%.
    double guess(Iterable<Question> all, bool longest) {
      var hits = 0.0;
      for (final q in all) {
        final sizes = [for (final o in q.options) o.text.length]..sort();
        final pick = longest ? sizes.last : sizes.first;
        if (q.option(q.correct).text.length == pick) {
          hits += 1 / sizes.where((s) => s == pick).length;
        }
      }
      return hits / all.length;
    }

    for (final longest in [true, false]) {
      expect(guess(bank.questions, longest), lessThan(.3));
      for (final c in config.chapterWeights.keys) {
        expect(
          guess(bank.questions.where((q) => q.chapter == c), longest),
          lessThan(.35),
          reason: 'chapter $c, longest: $longest',
        );
      }
    }
  });

  test('every explainer scene can be drawn and read', () async {
    // The test font is far wider than a real one.
    TestWidgetsFlutterBinding.ensureInitialized();
    final fonts = Directory(
      '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts',
    );
    final loader = FontLoader('Roboto');
    for (final f in ['Roboto-Medium.ttf', 'Roboto-Bold.ttf']) {
      loader.addFont(
        File('${fonts.path}/$f').readAsBytes().then(ByteData.sublistView),
      );
    }
    await loader.load();
    final small = <String>[];
    for (final l in Lessons.fromJson(read('lessons.json')).all) {
      for (final e in l.explainers) {
        for (final s in e.scenes.where((s) => !s.isQuestion)) {
          for (final t in [0.0, .13, .37, .5, .81, 1.0]) {
            final canvas = Canvas(PictureRecorder());
            StagePainter(
              s,
              t,
              BColors.light,
              const TextStyle(fontFamily: 'Roboto'),
              tooSmall: small,
            ).paint(canvas, stageSize);
          }
        }
      }
    }
    expect(small.toSet(), isEmpty);
  });

  test('exam questions per topic', () {
    expect(config.questionsOn('4.2'), (4, 4));
    expect(config.questionsOn('4.5'), (2, 2));
    expect(config.questionsOn('1.4'), (3, 3));
    expect(config.questionsOn('1.1'), (0, 2));
  });

  test('every lesson picture can be drawn', () {
    final lessons = Lessons.fromJson(read('lessons.json'));
    var pictures = 0;
    for (final body in [
      for (final l in lessons.all)
        for (final s in l.sections) s.body,
      for (final g in lessons.guides) g.body,
    ]) {
      for (final m in RegExp(
        r'^!([a-z]+) ?(.*)$',
        multiLine: true,
      ).allMatches(body)) {
        if (const {'example', 'trap', 'tip'}.contains(m[1])) continue;
        expect(Diagram.check(m[1]!, m[2]!), isNull, reason: m[0]);
        pictures++;
      }
    }
    expect(pictures, greaterThanOrEqualTo(12));
  });

  test('old "system" theme setting opens in light', () {
    for (final (saved, theme) in [
      (null, 'light'),
      ('system', 'light'),
      ('dark', 'dark'),
      ('auto', 'auto'),
    ]) {
      expect(Settings.fromJson({'theme': saved}).theme, theme);
    }
  });

  test('lesson check finds gaps', () {
    final json = read('lessons.json');
    final lesson = (json['lessons'] as List).first as Map;
    (lesson['sections'] as List).removeLast();
    expect(
      validateLessons(json, config.objectives),
      contains('1.1.2: no lesson teaches it'),
    );
  });

  test('exam table: 8 K1, 24 K2, 8 K3 and the chapter split', () {
    final byK = <int, int>{}, byChapter = <int, int>{};
    for (final s in config.blueprint) {
      byK[s.kLevel] = (byK[s.kLevel] ?? 0) + s.count;
      byChapter[s.chapter] = (byChapter[s.chapter] ?? 0) + s.count;
    }
    expect(byK, {1: 8, 2: 24, 3: 8});
    expect(byChapter, config.chapterWeights);
  });

  test('real bank gives six full mocks without a repeat', () {
    for (var run = 0; run < 20; run++) {
      final history = <List<String>>[];
      for (var i = 0; i < 6; i++) {
        final d = generateMock(
          bank: bank,
          config: config,
          seed: run * 100 + i,
          previousMocks: history,
        );
        final ids = [for (final q in d.questions) q.id];
        expect(ids.toSet().length, 40);
        expect(d.warnings, isEmpty);
        expect(
          ids.toSet().intersection({for (final h in history) ...h}),
          isEmpty,
        );
        for (final s in config.blueprint) {
          expect(
            d.questions.where((q) => s.objectives.contains(q.lo)).length,
            s.count,
          );
        }
        history.add(ids);
      }
    }
  });

  group('validator rejects', () {
    void rejects(
      String name,
      String expected,
      void Function(Map<String, dynamic> json) damage,
    ) {
      test(name, () {
        final json = read('questions.json');
        damage(json);
        expect(
          validateQuestions(json, config.chapterMinimums).join('\n'),
          contains(expected),
        );
      });
    }

    Map q(Map j) => (j['questions'] as List).first as Map;
    rejects(
      'duplicate IDs',
      'duplicate ID',
      (j) => (j['questions'] as List).add(q(j)),
    );
    rejects(
      'missing explanation',
      'missing explanation',
      (j) => q(j)['explanation'] = ' ',
    );
    rejects('missing whyWrong', 'no whyWrong', (j) {
      for (final o in q(j)['options'] as List) {
        (o as Map).remove('whyWrong');
      }
    });
    rejects(
      'bad correct value',
      'is not an option',
      (j) => q(j)['correct'] = 'e',
    );
    rejects('unknown topic', 'unknown topic', (j) => q(j)['topic'] = '9.9');
    rejects(
      'short chapter',
      'minimum is 48',
      (j) => (j['questions'] as List).removeRange(0, 10),
    );
    rejects('wrong types', 'schema', (j) => q(j)['kLevel'] = 'K1');
  });

  // The numbers in calculation questions, recomputed with the drill code.
  group('calculation questions agree with the drill code', () {
    String list(Set<int> s) => (s.toList()..sort()).join(', ');
    String percent(int a, int b) => '${(a * 100 / b).round()}%';

    test('equivalence partitions', () {
      const museum = PartitionRule(
        '',
        '',
        [(0, 5), (6, 17), (18, 64), (65, 120)],
        ['', '', '', ''],
      );
      expect(answer('c4-ep-001'), '${museum.partitionCount - 2}');
      const parcel = PartitionRule('', '', [(1, 10), (11, 30)], ['', '']);
      for (final o in bank.byId['c4-ep-002']!.options) {
        final hit = {
          for (final v in o.text.split(', ')) parcel.partitionOf(int.parse(v)),
        };
        expect(
          hit.length == parcel.partitionCount,
          o.id == bank.byId['c4-ep-002']!.correct,
        );
      }
      const thermostat = PartitionRule(
        '',
        '',
        [(5, 17), (18, 24), (25, 34)],
        ['', '', ''],
      );
      final hit = {
        for (final v in [8, 15, 20, 40]) thermostat.partitionOf(v),
      };
      expect(
        answer('c4-ep-004'),
        percent(hit.length, thermostat.partitionCount),
      );
    });

    test('boundary values', () {
      expect(
        answer('c4-bva-001'),
        list(boundaryValues([(1, 99)], threeValue: false)),
      );
      expect(
        answer('c4-bva-005'),
        list(boundaryValues([(8, 20)], threeValue: true)),
      );
      final gym = boundaryValues([(16, 80)], threeValue: true);
      expect(
        answer('c4-bva-006'),
        percent({15, 16, 17, 79, 80, 81}.intersection(gym).length, gym.length),
      );
      final items = boundaryValues([(1, 5), (6, 20)], threeValue: false);
      expect(
        answer('c4-bva-003'),
        percent({1, 5, 6, 20}.intersection(items).length, items.length),
      );
    });

    test('decision table coverage', () {
      expect(answer('c4-dt-006'), percent(6, 2 * 2 * 3 - 2));
    });

    test('document states', () {
      final q = bank.byId['c4-st-006']!;
      final next = <String, Map<String, String>>{};
      final rows = q.stem.split('\n').where((l) => l.startsWith('| ')).toList();
      List<String> cells(String r) => [
        for (final c in r.split('|').skip(1).take(5)) c.trim(),
      ];
      final events = cells(rows.first).skip(1).toList();
      for (final r in rows.skip(2)) {
        final c = cells(r);
        next[c.first] = {
          for (final (i, to) in c.skip(1).indexed)
            if (to != '–') events[i]: to,
        };
      }
      (Set<String>, Set<String>, int) walk(String path) {
        var s = 'Draft', invalid = 0;
        final states = {s}, hit = <String>{};
        for (final e in path.split(', ')) {
          final to = next[s]![e];
          if (to == null) {
            invalid++;
            continue;
          }
          hit.add('$s/$e');
          states.add(s = to);
        }
        return (states, hit, invalid);
      }

      final (states, hit, _) = walk('submit, approve, archive');
      final valid = next.values.fold(0, (a, m) => a + m.length);
      expect(
        q.option(q.correct).text,
        'All states ${percent(states.length, next.length)}, '
        'valid transitions ${percent(hit.length, valid)}',
      );
      final one = bank.byId['c4-st-005']!;
      for (final o in one.options) {
        expect(walk(o.text).$3 == 1, o.id == one.correct, reason: o.text);
      }
    });

    test('state transitions', () {
      const next = {
        'Trial': {'pay': 'Active', 'cancel': 'Ended'},
        'Active': {'pause': 'Paused', 'cancel': 'Ended'},
        'Paused': {'resume': 'Active', 'cancel': 'Ended'},
        'Ended': <String, String>{},
      };
      Set<String>? walk(String events) {
        var s = 'Trial';
        final hit = <String>{};
        for (final e in events.split(', ')) {
          final to = next[s]![e];
          if (to == null) return null;
          hit.add('$s/$e');
          s = to;
        }
        return hit;
      }

      final q = bank.byId['c4-st-001']!;
      for (final o in q.options) {
        expect(walk(o.text) == null, o.id == q.correct);
      }
      final covered = {
        ...walk('pay, pause, resume, cancel')!,
        ...walk('pay, cancel')!,
      };
      expect(
        answer('c4-st-003'),
        percent(covered.length, next.values.fold(0, (a, m) => a + m.length)),
      );
    });

    test('statement and branch coverage', () {
      const s = Stmt(9, '');
      expect(
        answer('c4-sta-001'),
        '${solveCoverage([
          const If(1, 'total', true, 100, [s]),
        ]).statementTests.length}',
      );
      expect(
        answer('c4-bra-001'),
        '${solveCoverage([
          const If(1, 'age', true, 64, [s]),
          const If(2, 'member', true, 0, [Stmt(8, '')]),
        ]).branchTests.length}',
      );
    });

    test('estimation and prioritisation', () {
      expect(
        answer('c5-est-001'),
        startsWith(
          '${(6 + 4 * 9 + 18) ~/ 6} days, with a standard deviation of ${(18 - 6) ~/ 6} days',
        ),
      );
      expect(answer('c5-est-002'), startsWith('${450 ~/ 3 * 2} '));
      expect(answer('c5-est-003'), startsWith('${(28 + 30 + 32) ~/ 3} '));
      expect(
        answer('c5-pri-001'),
        executionOrder(const [
          PrioritisedCase('TC1', 2, []),
          PrioritisedCase('TC2', 1, ['TC4']),
          PrioritisedCase('TC3', 3, []),
          PrioritisedCase('TC4', 4, []),
        ]).join(', '),
      );
      expect(answer('c5-est-004'), startsWith('${500 ~/ 5 * 3} '));
      const e = (5 + 4 * 8 + 17) ~/ 6, sd = (17 - 5) ~/ 6;
      expect(answer('c5-est-005'), '${e - sd} and ${e + sd} days');
      expect(
        answer('c5-pri-005'),
        executionOrder(const [
          PrioritisedCase('TC1', 3, []),
          PrioritisedCase('TC2', 1, ['TC4']),
          PrioritisedCase('TC3', 2, []),
          PrioritisedCase('TC4', 4, ['TC5']),
          PrioritisedCase('TC5', 5, []),
        ]).join(', '),
      );
      final risk = {
        'TC1': 40 * 10,
        'TC2': 10 * 60,
        'TC3': 70 * 5,
        'TC4': 50 * 16,
      };
      expect(
        answer('c5-pri-003'),
        (risk.keys.toList()..sort((a, b) => risk[b]!.compareTo(risk[a]!))).join(
          ', ',
        ),
      );
      final covers = {
        'T1': {1, 2, 3, 4},
        'T2': {1, 2, 5},
        'T3': {5, 6},
        'T4': {7},
      };
      final done = <int>{}, order = <String>[];
      while (covers.isNotEmpty) {
        final best = covers.keys.reduce(
          (a, b) =>
              covers[b]!.difference(done).length >
                  covers[a]!.difference(done).length
              ? b
              : a,
        );
        order.add(best);
        done.addAll(covers.remove(best)!);
      }
      expect(answer('c5-pri-004'), order.join(', '));
    });
  });
}
