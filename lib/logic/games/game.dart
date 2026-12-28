import '../models.dart';

/// Best result of one game level or boss. Playing again can only raise it.
class GameBest {
  const GameBest(this.id, this.stars, this.right, this.total, this.at);

  factory GameBest.fromJson(Map<String, dynamic> j) => GameBest(
    j['id'] as String,
    j['stars'] as int,
    j['right'] as int,
    j['total'] as int,
    j['at'] as int,
  );

  /// Such as "boundary-1" or "boss-4".
  final String id;
  final int stars;
  final int right;
  final int total;
  final int at;

  bool beats(GameBest? other) =>
      other == null ||
      stars > other.stars ||
      stars == other.stars && right > other.right;

  Map<String, dynamic> toJson() => {
    'id': id,
    'stars': stars,
    'right': right,
    'total': total,
    'at': at,
  };
}

/// Three stars for no mistake, one for the share the real exam asks for.
int starsFor(int right, int total) => switch (right / total) {
  1 => 3,
  >= .8 => 2,
  >= .65 => 1,
  _ => 0,
};

// ----------------------------------------------------------------- bosses

const bossQuestions = 10;

/// Right answers that beat a boss.
final bossHealth = [
  for (var n = 1; n <= bossQuestions; n++)
    if (starsFor(n, bossQuestions) > 0) n,
].first;

const bossNames = {
  1: 'Myth Moth',
  2: 'Regression Roach',
  3: 'Vague Weevil',
  4: 'Edge Beetle',
  5: 'Risk Wasp',
  6: 'Robo Bug',
};

String bossId(int chapter) => 'boss-$chapter';

// ------------------------------------------------------- points and ranks

const pointsPerK = 10, pointsPerStar = 20, pointsPerBossStar = 50;

int _starPoints(GameBest g) =>
    g.stars * (g.id.startsWith('boss-') ? pointsPerBossStar : pointsPerStar);

/// Each question counts once, when it is first answered right, and each game
/// with its best result. So points show knowledge, not time spent tapping.
int pointsFor(
  QuestionBank bank,
  Map<String, QuestionStat> stats,
  Iterable<GameBest> games,
) {
  var points = 0;
  for (final q in bank.questions) {
    if ((stats[q.id]?.correct ?? 0) > 0) points += q.kLevel * pointsPerK;
  }
  return games.fold(points, (sum, g) => sum + _starPoints(g));
}

int maxPoints(QuestionBank bank, int gameLevels) =>
    bank.questions.fold(0, (sum, q) => sum + q.kLevel * pointsPerK) +
    bank.chapters.length * 3 * pointsPerBossStar +
    gameLevels * 3 * pointsPerStar;

/// The share of all points at which each rank starts.
const _ranks = [
  ('Bug Spotter', 0.0),
  ('Bug Hunter', .05),
  ('Test Designer', .15),
  ('Test Analyst', .35),
  ('Test Lead', .6),
  ('Test Master', .85),
];

class Rank {
  const Rank._(this.level, this.points, this._max);

  factory Rank.of(int points, int max) {
    var level = 0;
    for (var i = 1; i < _ranks.length; i++) {
      if (points >= _start(i, max)) level = i;
    }
    return Rank._(level, points, max);
  }

  static int _start(int level, int max) =>
      (_ranks[level].$2 * max / 50).round() * 50;

  final int level;
  final int points;
  final int _max;

  String get title => _ranks[level].$1;
  String? get nextTitle =>
      level + 1 < _ranks.length ? _ranks[level + 1].$1 : null;
  int get toNext => nextTitle == null ? 0 : _start(level + 1, _max) - points;

  /// How far this rank is done, 0 to 1.
  double get progress {
    if (nextTitle == null) return 1;
    final from = _start(level, _max);
    return (points - from) / (_start(level + 1, _max) - from);
  }
}
