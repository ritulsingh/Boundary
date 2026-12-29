import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../data/voice.dart';
import '../../logic/models.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/game.dart';
import '../widgets/question_view.dart';
import '../widgets/stage.dart';

/// Plays explainers one after the other: a moving picture and one or two
/// sentences for each scene, read aloud if wanted. A question stops the play
/// until it is answered.
class ExplainerScreen extends StatefulWidget {
  const ExplainerScreen({super.key, required this.explainers});
  final List<Explainer> explainers;

  @override
  State<ExplainerScreen> createState() => _ExplainerScreenState();
}

class _ExplainerScreenState extends State<ExplainerScreen>
    with SingleTickerProviderStateMixin {
  late final _scenes = [
    for (final e in widget.explainers)
      for (final s in e.scenes) (e.title, s),
  ];

  /// The options of the questions, each in a random order.
  late final _options = {
    for (final (i, (_, s)) in _scenes.indexed)
      if (s.isQuestion) i: s.options.toList()..shuffle(),
  };

  /// The options that were chosen, by scene.
  final _picked = <int, int>{};

  late final _play = AnimationController(vsync: this)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _goOn();
    });
  late final AppLifecycleListener _life;
  Voice? _voice;
  int _at = -1;

  /// Counts what was said, to ignore the end of an older text.
  int _said = 0;
  bool _talking = false, _paused = false;

  /// False with reduced motion or a screen reader: then the pictures stand
  /// still and only the buttons go on.
  bool _auto = true;

  /// A screen reader reads the text itself.
  bool _reader = false;

  Scene get _scene => _scenes[_at].$2;
  bool get _last => _at == _scenes.length - 1;
  bool get _asking => _scene.isQuestion && !_picked.containsKey(_at);
  bool get _running => !_paused && (_play.isAnimating || _talking);

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onHide: _pause);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _voice = AppScope.read(context).voice;
    _reader = MediaQuery.accessibleNavigationOf(context);
    _auto = !context.reduceMotion && !_reader;
    if (_at < 0) {
      _open(0);
    } else if (!_auto && !_asking) {
      _play.value = 1;
    }
  }

  @override
  void dispose() {
    _said++;
    unawaited(_voice?.stop());
    _life.dispose();
    _play.dispose();
    super.dispose();
  }

  void _open(int scene) {
    _at = scene;
    _paused = false;
    _start();
  }

  /// Plays the scene that is open from its start.
  void _start() {
    if (_asking) {
      _play.value = 0;
    } else {
      _play.duration = _scene.time;
      _auto ? _play.forward(from: 0) : _play.value = 1;
    }
    _speak();
    setState(() {});
  }

  Future<void> _speak() async {
    final voice = _voice;
    final turn = ++_said;
    if (voice == null ||
        _reader ||
        !AppScope.read(context).settings.narration) {
      _talking = false;
      return;
    }
    _talking = true;
    await voice.say(
      _asking
          ? 'Your turn. ${_scene.question}'
          : _scene.isQuestion
          ? '${_right ? 'Right!' : 'Not quite.'} ${_scene.caption}'
          : _scene.caption,
    );
    if (!mounted || turn != _said) return;
    _talking = false;
    _goOn();
  }

  void _hush() {
    _said++;
    _talking = false;
    unawaited(_voice?.stop());
  }

  /// Opens the next scene once this one was both shown and read.
  void _goOn() {
    if (_auto &&
        !_paused &&
        !_asking &&
        !_last &&
        _play.isCompleted &&
        !_talking) {
      _open(_at + 1);
    } else {
      setState(() {});
    }
  }

  bool get _right => _options[_at]![_picked[_at]!].right;

  void _pick(int option) {
    _picked[_at] = option;
    gameFeedback(context, right: _right);
    _paused = false;
    _start();
  }

  void _pause() {
    if (!_running) return;
    _play.stop();
    _hush();
    setState(() => _paused = true);
  }

  void _toggle() {
    if (_running) return _pause();
    if (!_paused) return _open(0); // at the end
    _paused = false;
    if (!_play.isCompleted && !_asking) _play.forward();
    _speak();
    setState(() {});
  }

  void _toggleVoice() {
    final state = AppScope.read(context);
    final on = !state.settings.narration;
    state.updateSettings(state.settings.copyWith(narration: on));
    if (_paused) return;
    if (on) {
      _speak();
    } else {
      _hush();
      _goOn();
    }
  }

  @override
  Widget build(BuildContext context) {
    final (title, scene) = _scenes[_at];
    final narration = AppScope.of(context).settings.narration;
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (_voice != null && !_reader)
            IconButton(
              onPressed: _toggleVoice,
              tooltip: narration ? 'Turn the voice off' : 'Turn the voice on',
              icon: Icon(
                narration ? Icons.volume_up_rounded : Icons.volume_off_rounded,
              ),
            ),
          if (_auto && !_asking)
            IconButton(
              onPressed: _toggle,
              tooltip: _running
                  ? 'Pause'
                  : _paused
                  ? 'Play'
                  : 'Watch again',
              icon: Icon(
                _running
                    ? Icons.pause_rounded
                    : _paused
                    ? Icons.play_arrow_rounded
                    : Icons.replay_rounded,
              ),
            ),
        ],
      ),
      body: SingleChildScrollView(
        key: ValueKey(_at), // every scene starts at the top
        padding: const EdgeInsets.fromLTRB(gutter, 8, gutter, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _progress(context),
                const SizedBox(height: 14),
                if (scene.isQuestion)
                  ..._question(context, scene)
                else
                  ..._picture(context, scene),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: ActionBar(
        children: [
          OutlinedButton(
            onPressed: _at == 0 ? null : () => _open(_at - 1),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: _last
                ? () => Navigator.pop(context)
                : () => _open(_at + 1),
            child: Text(
              _last
                  ? 'Done'
                  : _asking
                  ? 'Skip'
                  : 'Next',
            ),
          ),
        ],
      ),
    );
  }

  Widget _progress(BuildContext context) => Semantics(
    label: 'Scene ${_at + 1} of ${_scenes.length}',
    child: AnimatedBuilder(
      animation: _play,
      builder: (context, _) => Row(
        children: [
          for (var i = 0; i < _scenes.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1),
                child: LinearProgressIndicator(
                  value: i < _at
                      ? 1
                      : i > _at
                      ? 0
                      : _play.value,
                  minHeight: 5,
                  borderRadius: BorderRadius.circular(3),
                  color: context.c.primary,
                  backgroundColor: context.c.line,
                ),
              ),
            ),
        ],
      ),
    ),
  );

  List<Widget> _picture(BuildContext context, Scene scene) {
    final motion = scene.motion.inMilliseconds / scene.time.inMilliseconds;
    return [
      ExcludeSemantics(
        child: Panel(
          padding: const EdgeInsets.all(8),
          child: AspectRatio(
            aspectRatio: stageSize.aspectRatio,
            child: AnimatedBuilder(
              animation: _play,
              builder: (context, _) => CustomPaint(
                painter: StagePainter(
                  scene,
                  min(1, _play.value / motion),
                  context.c,
                  context.text.bodyMedium!,
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 6),
      Semantics(
        liveRegion: true,
        child: Text(
          scene.caption,
          style: context.text.bodyLarge!.copyWith(fontSize: 19),
        ),
      ),
    ];
  }

  List<Widget> _question(BuildContext context, Scene scene) {
    final options = _options[_at]!, picked = _picked[_at];
    return [
      Text(
        'Your turn',
        style: context.text.labelMedium!.copyWith(
          color: context.c.chapter(4),
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 4),
      Semantics(
        liveRegion: true,
        child: Text(
          scene.question,
          style: context.text.bodyLarge!.copyWith(
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      const SizedBox(height: 18),
      for (final (i, o) in options.indexed)
        OptionTile(
          letter: 'ABCD'[i],
          text: o.text,
          look: picked == null
              ? OptionLook.normal
              : o.right
              ? OptionLook.correct
              : i == picked
              ? OptionLook.wrongPick
              : OptionLook.dimmed,
          onTap: picked == null ? () => _pick(i) : null,
        ),
      if (picked != null) ...[
        const SizedBox(height: 6),
        Verdict(right: _right, lines: [scene.caption]),
      ],
    ];
  }
}
