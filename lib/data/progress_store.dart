import 'dart:convert';

import 'package:sembast/sembast_memory.dart';

import '../logic/games/game.dart';
import '../logic/models.dart';
import 'progress.dart';

/// Write-through storage. Every table is a sembast store: a file on mobile,
/// IndexedDB on the web.
class ProgressStore {
  ProgressStore._(this._db, {required this.persistent});

  /// Falls back to memory when storage cannot be opened.
  static Future<ProgressStore> open(Future<Database> Function() opener) async {
    try {
      return ProgressStore._(await opener(), persistent: true);
    } catch (_) {
      return ProgressStore._(
        await newDatabaseFactoryMemory().openDatabase('fallback'),
        persistent: false,
      );
    }
  }

  final Database _db;

  /// False once progress can no longer be saved.
  bool persistent;
  void Function()? onStorageFailure;
  Future<void> _queue = Future.value();

  static final _tables = {
    for (final n in [
      'questionStats',
      'answerEvents',
      'mockAttempts',
      'drillResults',
      'flashcards',
      'dailyLog',
      'lessonReads',
      'gameBests',
    ])
      n: stringMapStoreFactory.store(n),
  };
  static final _settings = stringMapStoreFactory.store('settings');
  static final _meta = StoreRef<String, Object?>('meta');

  Future<ProgressData> load() async {
    final settings = await _settings.record('settings').get(_db);
    return ProgressData.fromJson({
      'settings': settings ?? const <String, dynamic>{},
      for (final e in _tables.entries)
        e.key: [for (final r in await e.value.find(_db)) r.value],
    });
  }

  Future<Object?> meta(String key) => _meta.record(key).get(_db);

  /// Writes run one after another, each in a single transaction.
  Future<void> write(void Function(Batch batch) build) {
    final batch = Batch._();
    build(batch);
    return _queue = _queue.then((_) async {
      try {
        await _db.transaction((txn) async {
          for (final op in batch._ops) {
            await op(txn);
          }
        });
      } catch (_) {
        if (persistent) {
          persistent = false;
          onStorageFailure?.call();
        }
      }
    });
  }

  Future<void> replaceAll(ProgressData data) => write((b) {
    b.clear();
    b.settings(data.settings);
    data.stats.values.forEach(b.stat);
    data.events.values.forEach(b.event);
    data.mocks.values.forEach(b.mock);
    data.drills.values.forEach(b.drill);
    data.flashcards.values.forEach(b.flashcard);
    data.daily.values.forEach(b.daily);
    data.lessons.values.forEach(b.lesson);
    data.games.values.forEach(b.game);
  });

  Future<void> close() async {
    await _queue;
    await _db.close();
  }
}

class Batch {
  Batch._();
  final List<Future<void> Function(Transaction)> _ops = [];

  void _put(String table, String key, Map<String, dynamic> value) {
    // A JSON round trip gives plain maps and a snapshot of the current value.
    final copy = (jsonDecode(jsonEncode(value)) as Map).cast<String, Object?>();
    _ops.add((t) => ProgressStore._tables[table]!.record(key).put(t, copy));
  }

  void settings(Settings s) => _ops.add(
    (t) => ProgressStore._settings.record('settings').put(t, s.toJson()),
  );
  void stat(QuestionStat s) => _put('questionStats', s.questionId, s.toJson());
  void event(AnswerEvent e) => _put('answerEvents', e.id, e.toJson());
  void mock(MockAttempt m) => _put('mockAttempts', m.id, m.toJson());
  void drill(DrillResult d) => _put('drillResults', d.id, d.toJson());
  void flashcard(FlashcardState f) => _put('flashcards', f.termId, f.toJson());
  void daily(DailyLog d) => _put('dailyLog', d.date, d.toJson());
  void lesson(LessonRead l) => _put('lessonReads', l.topic, l.toJson());
  void game(GameBest g) => _put('gameBests', g.id, g.toJson());
  void meta(String key, Object? value) =>
      _ops.add((t) => ProgressStore._meta.record(key).put(t, value));
  void deleteStat(String id) => _ops.add(
    (t) => ProgressStore._tables['questionStats']!.record(id).delete(t),
  );

  void clear() => _ops.add((t) async {
    for (final s in ProgressStore._tables.values) {
      await s.delete(t);
    }
    await ProgressStore._settings.delete(t);
  });
}
