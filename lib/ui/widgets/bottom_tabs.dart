import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// The five tabs at the bottom of a phone: icons in the game look, plain
/// words in the calm one.
class BottomTabs extends StatelessWidget {
  const BottomTabs({
    super.key,
    required this.index,
    required this.onSelect,
    required this.tabs,
    required this.keys,
    this.dotOn,
  });
  final int index;
  final ValueChanged<int> onSelect;
  final List<({String label, Widget icon, Widget selected})> tabs;
  final List<GlobalKey> keys;

  /// A tab that has something waiting. The icons carry their own badge.
  final (int tab, String label)? dotOn;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    if (!context.calm) {
      return ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        child: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: onSelect,
          destinations: [
            for (final (i, t) in tabs.indexed)
              NavigationDestination(
                key: keys[i],
                icon: t.icon,
                selectedIcon: t.selected,
                label: t.label,
              ),
          ],
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.bg,
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: SafeArea(
        top: false,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Row(
            children: [
              for (final (i, t) in tabs.indexed)
                Expanded(
                  key: keys[i],
                  child: Semantics(
                    button: true,
                    selected: i == index,
                    label: dotOn?.$1 == i
                        ? '${t.label}, ${dotOn!.$2}'
                        : t.label,
                    onTap: () => onSelect(i),
                    excludeSemantics: true,
                    child: Material(
                      type: MaterialType.transparency,
                      child: InkResponse(
                        onTap: () => onSelect(i),
                        radius: 40,
                        child: SizedBox(
                          height: 64,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    t.label,
                                    style: context.text.labelMedium!.copyWith(
                                      fontSize: 15,
                                      color: i == index ? c.ink : c.inkMuted,
                                      fontWeight: i == index
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                              if (dotOn?.$1 == i)
                                Positioned(
                                  top: 14,
                                  child: Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: c.primary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
