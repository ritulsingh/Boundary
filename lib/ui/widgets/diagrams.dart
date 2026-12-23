import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Small pictures for the lessons, written as one line of text in the content.
/// See content/README.md for the format.
class Diagram extends StatelessWidget {
  const Diagram(this.kind, this.source, {super.key});
  final String kind;
  final String source;

  static const kinds = {'flow', 'line', 'edges', 'pyramid', 'grid', 'states'};

  /// Null if the text can be drawn, else what is wrong with it.
  static String? check(String kind, String source) {
    final n = _split(source).length;
    return switch (kind) {
      'flow' => source.split(' > ').length > 1 ? null : 'needs " > "',
      'line' || 'edges' =>
        n > 1 && _split(source).every((s) => '+-'.contains(s[0]))
            ? null
            : 'needs parts that start with + or -',
      'pyramid' => n > 1 ? null : 'needs " | "',
      'states' => n > 2 && n.isOdd ? null : 'needs state | events | state',
      'grid' => switch (source.split(' ; ')) {
        [final rows, final columns, final cells]
            when _split(rows).length == 2 &&
                _split(columns).length == 2 &&
                _split(cells).length == 4 =>
          null,
        _ => 'needs 2 rows ; 2 columns ; 4 cells',
      },
      _ => 'unknown picture',
    };
  }

  static List<String> _split(String s) => s.split(' | ');

  /// "Name: detail", where the detail is optional.
  static (String, String?) _named(String s) {
    final at = s.indexOf(': ');
    return at < 0 ? (s, null) : (s.substring(0, at), s.substring(at + 2));
  }

  @override
  Widget build(BuildContext context) => switch (kind) {
    'flow' => _flow(context),
    'line' => _line(context),
    'edges' => _edges(context),
    'pyramid' => _pyramid(context),
    'grid' => _grid(context),
    'states' => _states(context),
    _ => const SizedBox(),
  };

  Widget _box(
    BuildContext context,
    String text, {
    Color? color,
    bool center = false,
  }) {
    final c = context.c;
    final (name, detail) = _named(text);
    final tone = color ?? c.primary;
    final align = center ? TextAlign.center : TextAlign.start;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: c.tint(tone),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: center
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          Text(
            name,
            textAlign: align,
            style: context.text.titleSmall!.copyWith(color: tone),
          ),
          if (detail != null)
            Text(
              detail,
              textAlign: align,
              style: context.text.bodyMedium!.copyWith(fontSize: 15),
            ),
        ],
      ),
    );
  }

  Widget _flow(BuildContext context) {
    final steps = source.split(' > ');
    return Column(
      children: [
        for (final (i, s) in steps.indexed) ...[
          if (i > 0)
            Icon(
              Icons.arrow_downward_rounded,
              size: 22,
              color: context.c.inkMuted,
            ),
          _box(context, s),
        ],
      ],
    );
  }

  /// Partitions of a value, from low to high. "+" is valid, "-" is invalid.
  Widget _line(BuildContext context) {
    final c = context.c;
    return Column(
      children: [
        for (final (i, s) in _split(source).indexed) ...[
          if (i > 0) const SizedBox(height: 4),
          Row(
            children: [
              Icon(
                s[0] == '+' ? Icons.check_circle : Icons.block,
                size: 20,
                color: s[0] == '+' ? c.correct : c.wrong,
                semanticLabel: s[0] == '+' ? 'Valid' : 'Invalid',
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _box(
                  context,
                  s.substring(1),
                  color: s[0] == '+' ? c.correct : c.wrong,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// Values around the edges of partitions. "*" marks a boundary value.
  Widget _edges(BuildContext context) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final s in _split(source))
          () {
            final (name, values) = _named(s.substring(1));
            final tone = s[0] == '+' ? c.correct : c.wrong;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: context.text.labelMedium!.copyWith(
                      color: tone,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final v in (values ?? '').split(' '))
                        v == '...'
                            ? Text('…', style: context.text.bodyMedium)
                            : _value(context, v, tone),
                    ],
                  ),
                ],
              ),
            );
          }(),
        Text('Yellow = boundary value', style: context.text.bodySmall),
      ],
    );
  }

  Widget _value(BuildContext context, String v, Color tone) {
    final c = context.c;
    final edge = v.endsWith('*');
    return Container(
      constraints: const BoxConstraints(minWidth: 40),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: edge ? c.accent : c.tint(tone),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        edge ? v.substring(0, v.length - 1) : v,
        textAlign: TextAlign.center,
        semanticsLabel: edge
            ? '${v.substring(0, v.length - 1)}, boundary value'
            : null,
        style: context.text.titleSmall!.copyWith(
          color: edge ? c.onAccent : c.ink,
          fontFeatures: tabular,
        ),
      ),
    );
  }

  Widget _pyramid(BuildContext context) {
    final layers = _split(source);
    return LayoutBuilder(
      builder: (context, box) => Column(
        children: [
          for (final (i, s) in layers.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: SizedBox(
                width: box.maxWidth * (.5 + .5 * i / (layers.length - 1)),
                child: _box(context, s, center: true),
              ),
            ),
        ],
      ),
    );
  }

  Widget _grid(BuildContext context) {
    final [rows, columns, cells] = [
      for (final p in source.split(' ; ')) _split(p),
    ];
    Widget label(String s) => Text(
      s,
      textAlign: TextAlign.center,
      style: context.text.labelMedium!.copyWith(fontWeight: FontWeight.w700),
    );
    return Column(
      children: [
        for (final (r, row) in rows.indexed) ...[
          Padding(
            padding: EdgeInsets.only(top: r == 0 ? 0 : 12, bottom: 6),
            child: label(row),
          ),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < 2; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          columns[i],
                          textAlign: TextAlign.center,
                          style: context.text.bodySmall,
                        ),
                        const SizedBox(height: 4),
                        Expanded(
                          child: _box(
                            context,
                            cells[r * 2 + i],
                            color: context.c.chapter(r * 2 + i + 1),
                            center: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// States with the events that lead down and up between them.
  Widget _states(BuildContext context) {
    final c = context.c;
    Widget event(IconData icon, String name) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20, color: c.inkMuted),
        const SizedBox(width: 4),
        Flexible(child: Text(name, style: context.text.labelMedium)),
      ],
    );
    return Column(
      children: [
        for (final (i, s) in _split(source).indexed)
          if (i.isEven)
            _box(context, s, center: true)
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Wrap(
                spacing: 28,
                children: [
                  event(Icons.arrow_downward_rounded, s.split(' / ').first),
                  event(Icons.arrow_upward_rounded, s.split(' / ').last),
                ],
              ),
            ),
      ],
    );
  }
}
