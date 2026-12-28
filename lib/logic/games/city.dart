import 'dart:math';

typedef Cell = (int, int);

/// A place in Bug City. It covers [size] by [size] cells from [at].
enum Place {
  ticket('Ticket machine', (2, 2), (3, 4), 96),
  bank('Bank door', (8, 2), (8, 4), 88),
  lift('Lift', (2, 8), (4, 8), 128),
  office('Planning office', (8, 8), (7, 6), 56),
  control('Control room', (5, 0), (5, 2), 150);

  const Place(this.title, this.at, this.door, this.height);
  final String title;
  final Cell at;

  /// Where the agent stands to use it.
  final Cell door;
  final double height;

  static const size = 2;

  bool covers(Cell c) =>
      c.$1 >= at.$1 &&
      c.$1 < at.$1 + size &&
      c.$2 >= at.$2 &&
      c.$2 < at.$2 + size;
}

const citySize = 11;
const cityStart = (5, 6);

bool isRoad(Cell c) =>
    c.$1 >= 0 &&
    c.$1 < citySize &&
    c.$2 >= 0 &&
    c.$2 < citySize &&
    (c.$1 >= 4 && c.$1 <= 6 || c.$2 >= 4 && c.$2 <= 6) &&
    !Place.values.any((p) => p.covers(c));

/// The road cell closest to a tap.
Cell nearestRoad(double x, double y) {
  double distance(Cell c) =>
      pow(c.$1 + .5 - x, 2) + pow(c.$2 + .5 - y, 2).toDouble();
  return [
    for (var i = 0; i < citySize; i++)
      for (var j = 0; j < citySize; j++)
        if (isRoad((i, j))) (i, j),
  ].reduce((a, b) => distance(b) < distance(a) ? b : a);
}

/// The shortest way over the roads, with both ends.
List<Cell> cityPath(Cell from, Cell to) {
  final before = <Cell, Cell>{from: from};
  final open = [from];
  for (var i = 0; i < open.length && !before.containsKey(to); i++) {
    final (x, y) = open[i];
    for (final next in [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]) {
      if (isRoad(next) && !before.containsKey(next)) {
        before[next] = (x, y);
        open.add(next);
      }
    }
  }
  if (!before.containsKey(to)) return [from];
  final path = [to];
  while (path.last != from) {
    path.add(before[path.last]!);
  }
  return path.reversed.toList();
}
