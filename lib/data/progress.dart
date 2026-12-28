import '../logic/games/game.dart';
import '../logic/models.dart';

const currentSchemaVersion = 1;

/// Everything the app writes. Held in memory and written through to storage.
class ProgressData {
  ProgressData({
    this.settings = const Settings(),
    Map<String, QuestionStat>? stats,
    Map<String, AnswerEvent>? events,
    Map<String, MockAttempt>? mocks,
    Map<String, DrillResult>? drills,
    Map<String, FlashcardState>? flashcards,
    Map<String, DailyLog>? daily,
    Map<String, LessonRead>? lessons,
    Map<String, GameBest>? games,
  }) : stats = stats ?? {},
       events = events ?? {},
       mocks = mocks ?? {},
       drills = drills ?? {},
       flashcards = flashcards ?? {},
       daily = daily ?? {},
       lessons = lessons ?? {},
       games = games ?? {};

  factory ProgressData.fromJson(Map<String, dynamic> j) {
    Map<String, T> table<T>(
      String name,
      T Function(Map<String, dynamic>) parse,
      String Function(T) key,
    ) {
      final out = <String, T>{};
      // Older backups were made before these tables existed.
      const later = {'lessonReads', 'gameBests'};
      final rows = later.contains(name) ? j[name] ?? const [] : j[name];
      for (final row in rows as List) {
        final value = parse((row as Map).cast<String, dynamic>());
        out[key(value)] = value;
      }
      return out;
    }

    return ProgressData(
      settings: Settings.fromJson((j['settings'] as Map).cast()),
      stats: table('questionStats', QuestionStat.fromJson, (v) => v.questionId),
      events: table('answerEvents', AnswerEvent.fromJson, (v) => v.id),
      mocks: table('mockAttempts', MockAttempt.fromJson, (v) => v.id),
      drills: table('drillResults', DrillResult.fromJson, (v) => v.id),
      flashcards: table('flashcards', FlashcardState.fromJson, (v) => v.termId),
      daily: table('dailyLog', DailyLog.fromJson, (v) => v.date),
      lessons: table('lessonReads', LessonRead.fromJson, (v) => v.topic),
      games: table('gameBests', GameBest.fromJson, (v) => v.id),
    );
  }

  Settings settings;
  final Map<String, QuestionStat> stats;
  final Map<String, AnswerEvent> events;
  final Map<String, MockAttempt> mocks;
  final Map<String, DrillResult> drills;
  final Map<String, FlashcardState> flashcards;
  final Map<String, DailyLog> daily;
  final Map<String, LessonRead> lessons;
  final Map<String, GameBest> games;

  Map<String, dynamic> toJson() => {
    'settings': settings.toJson(),
    'questionStats': [for (final v in stats.values) v.toJson()],
    'answerEvents': [for (final v in events.values) v.toJson()],
    'mockAttempts': [for (final v in mocks.values) v.toJson()],
    'drillResults': [for (final v in drills.values) v.toJson()],
    'flashcards': [for (final v in flashcards.values) v.toJson()],
    'dailyLog': [for (final v in daily.values) v.toJson()],
    'lessonReads': [for (final v in lessons.values) v.toJson()],
    'gameBests': [for (final v in games.values) v.toJson()],
  };

  MockAttempt? get openMock {
    for (final m in mocks.values) {
      if (m.inProgress) return m;
    }
    return null;
  }

  /// Combines two devices' progress. Logs are joined by ID, so importing the
  /// same file twice changes nothing. This device's settings win.
  ProgressData mergedWith(ProgressData other) {
    Map<String, T> join<T>(
      Map<String, T> a,
      Map<String, T> b,
      T Function(T, T) pick,
    ) => {
      ...a,
      for (final e in b.entries)
        e.key: a[e.key] == null ? e.value : pick(a[e.key] as T, e.value),
    };
    final joinedMocks = join(
      mocks,
      other.mocks,
      (a, b) => a.inProgress ? b : a,
    );
    if (openMock != null) {
      joinedMocks.removeWhere((id, m) => m.inProgress && id != openMock!.id);
    }
    return ProgressData(
      settings: settings,
      stats: join(stats, other.stats, (a, b) {
        final latest = a.lastAnsweredAt >= b.lastAnsweredAt ? a : b;
        return latest.withBookmark(a.bookmarked || b.bookmarked);
      }),
      events: join(events, other.events, (a, _) => a),
      mocks: joinedMocks,
      drills: join(drills, other.drills, (a, _) => a),
      flashcards: join(
        flashcards,
        other.flashcards,
        (a, b) => a.dueAt >= b.dueAt ? a : b,
      ),
      daily: join(
        daily,
        other.daily,
        (a, b) => a.questionsAnswered >= b.questionsAnswered ? a : b,
      ),
      lessons: join(
        lessons,
        other.lessons,
        (a, b) => a.readAt <= b.readAt ? a : b,
      ),
      games: join(games, other.games, (a, b) => b.beats(a) ? b : a),
    );
  }
}

class ImportException implements Exception {
  const ImportException(this.message);
  final String message;
}

/// Oldest-first migration steps: index 0 turns schema 1 into 2, and so on.
const List<Map<String, dynamic> Function(Map<String, dynamic>)> migrations = [];

Map<String, dynamic> buildExport(
  ProgressData data,
  String contentVersion,
  DateTime now,
) {
  final offset = now.timeZoneOffset;
  final minutes = offset.inMinutes.abs();
  String two(int n) => n.toString().padLeft(2, '0');
  final local = DateTime.fromMillisecondsSinceEpoch(
    now.millisecondsSinceEpoch ~/ 1000 * 1000,
  ).toIso8601String().split('.').first;
  return {
    'app': 'boundary',
    'schemaVersion': currentSchemaVersion,
    'exportedAt':
        '$local${offset.isNegative ? '-' : '+'}${two(minutes ~/ 60)}:${two(minutes % 60)}',
    'contentVersion': contentVersion,
    'data': data.toJson(),
  };
}

/// Reads a backup completely before anything is applied, so a bad file can
/// never be half imported.
ProgressData parseExport(Object? json) {
  const notABackup = ImportException(
    'This file is not a Boundary backup. Nothing was changed.',
  );
  if (json is! Map || json['app'] != 'boundary') throw notABackup;
  final version = json['schemaVersion'];
  if (version is! int || version < 1) throw notABackup;
  if (version > currentSchemaVersion) {
    throw const ImportException(
      'Update Boundary first. This backup was made with a newer version.',
    );
  }
  try {
    var data = (json['data'] as Map).cast<String, dynamic>();
    for (final step in migrations.skip(version - 1)) {
      data = step(data);
    }
    return ProgressData.fromJson(data);
  } catch (_) {
    throw const ImportException('This backup is damaged. Nothing was changed.');
  }
}
