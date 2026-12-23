/// Seeded mulberry32 generator. Gives the same sequence on native and web, so
/// a stored seed always reproduces the same mock exam or drill.
class Rng {
  Rng(int seed) : _state = seed & _mask;

  static const _mask = 0xFFFFFFFF;
  int _state;

  /// 32-bit multiply that never exceeds 2^53, so it is exact in JavaScript too.
  static int _imul(int a, int b) {
    final low = (a & 0xFFFF) * b;
    final high = (((a >>> 16) * (b & 0xFFFF)) & 0xFFFF) * 0x10000;
    return (low + high) % 0x100000000;
  }

  double nextDouble() {
    _state = (_state + 0x6D2B79F5) & _mask;
    var t = _state;
    t = _imul(t ^ (t >>> 15), t | 1);
    t = (t ^ ((t + _imul(t ^ (t >>> 7), t | 61)) & _mask)) & _mask;
    return ((t ^ (t >>> 14)) & _mask) / 4294967296.0;
  }

  /// Uniform integer in [0, max).
  int nextInt(int max) => (nextDouble() * max).floor();

  /// Uniform integer in [min, max], both inclusive.
  int range(int min, int max) => min + nextInt(max - min + 1);

  bool chance(double p) => nextDouble() < p;

  T pick<T>(List<T> items) => items[nextInt(items.length)];

  List<T> shuffled<T>(Iterable<T> items) {
    final out = List<T>.of(items);
    for (var i = out.length - 1; i > 0; i--) {
      final j = nextInt(i + 1);
      final tmp = out[i];
      out[i] = out[j];
      out[j] = tmp;
    }
    return out;
  }
}
