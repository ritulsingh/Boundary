import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'diagrams.dart';

/// Renders the Markdown subset the content uses: paragraphs, bullet and
/// numbered lines, tables, code blocks, headings, **bold**, `code`, and the
/// callouts !example, !trap and !tip, which run to the next empty line, and
/// the one-line pictures of [Diagram].
class MdText extends StatelessWidget {
  const MdText(this.source, {super.key, this.style});

  final String source;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final base = style ?? context.text.bodyMedium!;
    final blocks = <Widget>[];
    final lines = source.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.trim().isEmpty) continue;
      final callout = _calloutStart.firstMatch(line);
      if (callout != null) {
        final body = [callout[2]!];
        while (i + 1 < lines.length &&
            lines[i + 1].trim().isNotEmpty &&
            !_calloutStart.hasMatch(lines[i + 1])) {
          body.add(lines[++i]);
        }
        blocks.add(_Callout(callout[1]!, body.join('\n').trim()));
      } else if (_picture.firstMatch(line) case final m?
          when Diagram.kinds.contains(m[1])) {
        blocks.add(Diagram(m[1]!, m[2]!));
      } else if (line.startsWith('### ')) {
        blocks.add(
          Semantics(
            header: true,
            child: Text(line.substring(4), style: context.text.titleMedium),
          ),
        );
      } else if (line.startsWith('```')) {
        final code = <String>[];
        while (++i < lines.length && !lines[i].startsWith('```')) {
          code.add(lines[i]);
        }
        blocks.add(_Code(code.join('\n')));
      } else if (line.startsWith('|')) {
        final rows = <List<String>>[];
        for (; i < lines.length && lines[i].startsWith('|'); i++) {
          if (lines[i].startsWith('| ---')) continue;
          final row = lines[i].trim();
          rows.add([
            for (final c in row.substring(1, row.length - 1).split('|'))
              c.trim(),
          ]);
        }
        i--;
        blocks.add(_Table(rows));
      } else {
        final bullet = RegExp(r'^([-*]|\d+\.) (.*)$').firstMatch(line);
        blocks.add(
          bullet == null
              ? Text.rich(inline(line, base, context))
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 24),
                      child: Text(
                        bullet[1]!.length == 1 ? '•' : bullet[1]!,
                        style: base,
                      ),
                    ),
                    Expanded(
                      child: Text.rich(inline(bullet[2]!, base, context)),
                    ),
                  ],
                ),
        );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, b) in blocks.indexed)
          Padding(
            padding: EdgeInsets.only(
              top: i == 0
                  ? 0
                  : b is Row && blocks[i - 1] is Row
                  ? 6
                  : b is Semantics
                  ? 22
                  : blocks[i - 1] is Semantics
                  ? 6
                  : 12,
            ),
            child: b,
          ),
      ],
    );
  }

  static final _picture = RegExp(r'^!([a-z]+) (.+)$');
  static final _calloutStart = RegExp(r'^!(example|trap|tip)\b ?(.*)$');

  static TextSpan inline(String text, TextStyle base, BuildContext context) {
    final spans = <InlineSpan>[];
    var at = 0;
    for (final m in RegExp(r'\*\*(.+?)\*\*|`(.+?)`').allMatches(text)) {
      spans.add(TextSpan(text: text.substring(at, m.start)));
      spans.add(
        m[1] != null
            ? TextSpan(
                text: m[1],
                style: const TextStyle(fontWeight: FontWeight.w700),
              )
            : TextSpan(
                text: m[2],
                style: TextStyle(
                  fontFamily: monoFamily.first,
                  fontFamilyFallback: monoFamily,
                  backgroundColor: context.c.line.withValues(alpha: .55),
                ),
              ),
      );
      at = m.end;
    }
    spans.add(TextSpan(text: text.substring(at)));
    return TextSpan(style: base, children: spans);
  }
}

/// A worked example, an exam trap or a memory aid, set apart from the text.
class _Callout extends StatelessWidget {
  const _Callout(this.kind, this.body);
  final String kind;
  final String body;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (label, icon, color) = switch (kind) {
      'trap' => ('Watch out in the exam', Icons.warning_amber_rounded, c.flag),
      'tip' => ('Remember', Icons.lightbulb_outline, c.correct),
      _ => ('Example', Icons.edit_note, c.primary),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: c.tint(color),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: context.text.labelMedium!.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          MdText(body),
        ],
      ),
    );
  }
}

class _Code extends StatelessWidget {
  const _Code(this.code);
  final String code;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    decoration: BoxDecoration(
      color: context.c.bg,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: context.c.line),
    ),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(12),
      child: Text(
        code,
        style: TextStyle(
          fontFamily: monoFamily.first,
          fontFamilyFallback: monoFamily,
          fontSize: 15,
          height: 1.5,
          color: context.c.ink,
        ),
      ),
    ),
  );
}

class _Table extends StatelessWidget {
  const _Table(this.rows);
  final List<List<String>> rows;

  @override
  Widget build(BuildContext context) {
    final style = context.text.bodyMedium!.copyWith(
      fontSize: 15,
      height: 1.6, // whole pixels keep thin signs sharp
      fontFeatures: tabular,
    );
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: _FitWidth(
          width: box.maxWidth,
          child: Table(
            defaultColumnWidth: const _CappedColumnWidth(220),
            border: TableBorder.all(
              color: context.c.line,
              borderRadius: BorderRadius.circular(8),
            ),
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              for (final (i, row) in rows.indexed)
                TableRow(
                  decoration: i == 0
                      ? BoxDecoration(color: context.c.tint(context.c.primary))
                      : null,
                  children: [
                    for (final cell in row)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        child: Text.rich(
                          MdText.inline(
                            cell,
                            i == 0
                                ? style.copyWith(fontWeight: FontWeight.w600)
                                : style,
                            context,
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Gives the child [width], or more if its narrowest layout needs it.
class _FitWidth extends SingleChildRenderObjectWidget {
  const _FitWidth({required this.width, super.child});
  final double width;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFitWidth(width);

  @override
  void updateRenderObject(BuildContext context, _RenderFitWidth box) =>
      box.width = width;
}

class _RenderFitWidth extends RenderProxyBox {
  _RenderFitWidth(this._width);
  double _width;
  set width(double v) {
    if (v == _width) return;
    _width = v;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final child = this.child!;
    final w = math.max(_width, child.getMinIntrinsicWidth(double.infinity));
    child.layout(constraints.tighten(width: w), parentUsesSize: true);
    size = child.size;
  }
}

/// Fits the content up to a cap, and shares any spare width.
class _CappedColumnWidth extends IntrinsicColumnWidth {
  const _CappedColumnWidth(this.cap) : super(flex: 1);
  final double cap;

  /// Text columns do not get narrower than this. Short ones may.
  static const _narrowest = 92.0;

  @override
  double minIntrinsicWidth(Iterable<RenderBox> cells, double containerWidth) =>
      math.max(
        super.minIntrinsicWidth(cells, containerWidth),
        math.min(_narrowest, super.maxIntrinsicWidth(cells, containerWidth)),
      );

  /// The cap never goes below the longest word, which large text can widen.
  @override
  double maxIntrinsicWidth(Iterable<RenderBox> cells, double containerWidth) =>
      math.max(
        minIntrinsicWidth(cells, containerWidth),
        math.min(cap, super.maxIntrinsicWidth(cells, containerWidth)),
      );
}
