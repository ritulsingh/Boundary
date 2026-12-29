import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../data/update_check.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/bottom_tabs.dart';
import '../widgets/common.dart';
import '../widgets/tour.dart';
import '../widgets/update_notice.dart';
import 'about.dart';
import 'bookmarks.dart';
import 'glossary.dart';
import 'home.dart';
import 'learn.dart';
import 'mock_results.dart';
import 'mock_start.dart';
import 'practice.dart';
import 'progress.dart';
import 'settings.dart';

/// Five tabs: a bottom bar on phones, a side rail from 900px.
class Shell extends StatefulWidget {
  const Shell({super.key});

  static const learnTab = 1, practiceTab = 2, mockTab = 3, progressTab = 4;

  static void goTo(BuildContext context, int tab) =>
      context.findAncestorStateOfType<_ShellState>()?.select(tab);

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;

  static const tabs = [
    ('Home', Icons.home_outlined, Icons.home),
    ('Learn', Icons.menu_book_outlined, Icons.menu_book),
    ('Practice', Icons.quiz_outlined, Icons.quiz),
    ('Mock', Icons.timer_outlined, Icons.timer),
    ('Progress', Icons.insights_outlined, Icons.insights),
  ];

  void select(int i) => setState(() => tab = i);

  // ---------------------------------------------------------------- tour

  /// Current step of the guided tour, or null when it is not running.
  int? tourStep;
  final _hero = GlobalKey(),
      _plan = GlobalKey(),
      _game = GlobalKey(),
      _menu = GlobalKey();
  final _tabKeys = [for (final _ in tabs) GlobalKey()];

  Rect? _rectOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Rect? _tabRect(int i) {
    final r = _rectOf(_tabKeys[i]);
    if (r == null || !context.wide) return r;
    // In the rail only the label has a key. Take in its icon as well.
    return Rect.fromLTRB(12, r.top - 12, 188, r.bottom + 12);
  }

  List<TourStep> _steps(BuildContext context) {
    final state = AppScope.read(context);
    final config = state.config;
    return [
      TourStep(
        () => _rectOf(_hero),
        'Start here',
        context.calm
            ? 'This is always the best thing to do next. Not sure where to begin? Tap the button.'
            : 'This is your next lesson. Every stop you finish moves the agent on, up to the boss bug at the end of the road.',
      ),
      TourStep(
        () {
          final r = _rectOf(_plan);
          // Without the space below the card.
          return r == null
              ? null
              : Rect.fromLTRB(r.left, r.top, r.right, r.bottom - 12);
        },
        'Your plan for today',
        'A few small tasks each day. They tick themselves off as you study.',
      ),
      TourStep(
        () {
          final r = _rectOf(_game);
          return r == null
              ? null
              : Rect.fromLTRB(r.left, r.top, r.right, r.bottom - 12);
        },
        'Learn by playing',
        'Bug Hunt has mini-games, points and a map of the syllabus with a boss bug in every chapter.',
      ),
      TourStep(
        () => _tabRect(Shell.learnTab),
        'First, learn',
        '${state.lessons.all.length} short lessons cover the whole syllabus. Each one comes in small parts, with a short test at the end.',
        tab: Shell.learnTab,
      ),
      TourStep(
        () => _tabRect(Shell.practiceTab),
        'Then, practise',
        'Answer questions, solve calculation drills and learn the terms. Questions you miss come back here for review.',
        tab: Shell.practiceTab,
      ),
      TourStep(
        () => _tabRect(Shell.mockTab),
        'Take mock exams',
        '${config.questionCount} questions against the clock, like the real exam. Best once you have read all the lessons.',
        tab: Shell.mockTab,
      ),
      TourStep(
        () => _tabRect(Shell.progressTab),
        'See where you stand',
        'Your results for every chapter and topic, so you know what to study again.',
        tab: Shell.progressTab,
      ),
      TourStep(
        () => _rectOf(_menu),
        'Everything else',
        'Bookmarks, the glossary and settings are in this menu. You can repeat this tour from here too.',
      ),
    ];
  }

  void _showStep(int i) {
    setState(() {
      tourStep = i;
      tab = _steps(context)[i].tab;
    });
    // The plan can be below the fold on a small screen.
    final target = i == 0
        ? _hero
        : i == 1
        ? _plan
        : i == 2
        ? _game
        : null;
    if (target == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final at = target.currentContext;
      if (at == null || !mounted) return;
      Scrollable.ensureVisible(at, alignment: .1);
      setState(() {}); // measure again after the jump
    });
  }

  Future<void> _lookForUpdate(Future<UpdateAnswer> Function() look) async {
    toast(context, 'Looking for a new version…');
    final answer = await look();
    final installed = (await PackageInfo.fromPlatform()).version;
    if (!mounted) return;
    // At once: hiding it slowly could swallow the answer.
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    switch (answer) {
      case UpdateAnswer.found:
        break; // The notice on top of the page takes over.
      case UpdateAnswer.latest:
        toast(context, 'You have the latest version, $installed');
      case UpdateAnswer.offline:
        toast(context, 'Could not check. Are you online?');
    }
  }

  void _endTour() {
    setState(() {
      tourStep = null;
      tab = 0;
    });
    final state = AppScope.read(context);
    state.updateSettings(state.settings.copyWith(tourDone: true));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = AppScope.read(context);
      final id = state.justTimedOut;
      if (id != null) {
        state.justTimedOut = null;
        push<void>(context, MockResults(mockId: id));
      } else if (!state.settings.tourDone && state.openMock == null) {
        _showStep(0);
      } else if (state.contentUpdated) {
        state.contentUpdated = false;
        toast(context, 'New study content added');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final due = state.dueQuestions.length;
    final wide = context.wide;
    Widget icon(int i, IconData data) => i == Shell.practiceTab && due > 0
        ? Badge(
            label: Text('$due', semanticsLabel: '$due due for review'),
            backgroundColor: context.c.primary,
            textColor: context.c.onPrimary,
            child: Icon(data),
          )
        : Icon(data);
    final page = switch (tab) {
      0 => HomeScreen(heroKey: _hero, planKey: _plan, gameKey: _game),
      Shell.learnTab => const LearnScreen(),
      Shell.practiceTab => const PracticeScreen(),
      Shell.mockTab => const MockStartScreen(),
      _ => const ProgressScreen(),
    };
    final body = Column(
      children: [
        if (!state.persistent)
          Padding(
            padding: const EdgeInsets.fromLTRB(gutter, 8, gutter, 0),
            child: Notice(
              'Storage is not available, so progress won’t be saved.',
              color: context.c.flag,
              icon: Icons.warning_amber,
              action: 'Export',
              onAction: () => exportProgress(context),
            ),
          ),
        // Not during the tour: it would push the parts it points at away.
        if (state.updater case final updater? when tourStep == null)
          UpdateNotice(updater),
        Expanded(child: page),
      ],
    );
    final onMap = tab == 0 && !context.calm;
    final scaffold = Scaffold(
      // The land goes on behind the round corners of the tabs.
      extendBody: onMap,
      backgroundColor: onMap ? MapColors.of(context.c.isDark).sky : null,
      appBar: AppBar(
        backgroundColor: onMap ? MapColors.of(context.c.isDark).sky : null,
        titleSpacing: gutter,
        title: onMap
            ? const StatusChips()
            : tab == 0
            ? const Logo(size: 22)
            : Semantics(
                header: true,
                child: Text(
                  tab == Shell.mockTab ? 'Mock exam' : tabs[tab].$1,
                  style: context.text.headlineSmall,
                ),
              ),
        actions: [
          IconButton(
            tooltip: context.c.isDark ? 'Light mode' : 'Dark mode',
            icon: Icon(
              context.c.isDark
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
            ),
            onPressed: () => state.updateSettings(
              state.settings.copyWith(
                theme: context.c.isDark ? 'light' : 'dark',
              ),
            ),
          ),
          PopupMenuButton<VoidCallback>(
            key: _menu,
            icon: const Icon(Icons.menu),
            tooltip: 'Menu',
            onSelected: (open) => open(),
            itemBuilder: (_) => [
              for (final (label, screen) in const [
                ('Bookmarks', BookmarksScreen()),
                ('Glossary', GlossaryScreen()),
                ('Settings', SettingsScreen()),
              ])
                PopupMenuItem(
                  value: () => push<void>(context, screen),
                  child: Text(label),
                ),
              if (state.updater?.look case final look?)
                PopupMenuItem(
                  value: () => _lookForUpdate(look),
                  child: const Text('Check for updates'),
                ),
              PopupMenuItem(
                value: () => _showStep(0),
                child: const Text('How to use the app'),
              ),
              PopupMenuItem(
                value: () => push<void>(context, const AboutScreen()),
                child: const Text('About this app'),
              ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: wide
          ? Row(
              children: [
                NavigationRail(
                  backgroundColor: context.c.surface,
                  extended: true,
                  minExtendedWidth: 200,
                  selectedIndex: tab,
                  onDestinationSelected: select,
                  destinations: [
                    for (final (i, t) in tabs.indexed)
                      NavigationRailDestination(
                        icon: icon(i, t.$2),
                        selectedIcon: icon(i, t.$3),
                        label: Text(t.$1, key: _tabKeys[i]),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ],
            )
          : body,
      bottomNavigationBar: wide
          ? null
          : BottomTabs(
              index: tab,
              onSelect: select,
              keys: _tabKeys,
              dotOn: due > 0
                  ? (Shell.practiceTab, '$due due for review')
                  : null,
              tabs: [
                for (final (i, t) in tabs.indexed)
                  (label: t.$1, icon: icon(i, t.$2), selected: icon(i, t.$3)),
              ],
            ),
    );
    final step = tourStep;
    return PopScope(
      canPop: step == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || step == null) return;
        step == 0 ? _endTour() : _showStep(step - 1);
      },
      child: Stack(
        children: [
          ExcludeFocus(excluding: step != null, child: scaffold),
          if (step != null)
            Positioned.fill(
              child: TourOverlay(
                steps: _steps(context),
                index: step,
                onStep: _showStep,
                onDone: _endTour,
              ),
            ),
        ],
      ),
    );
  }
}
