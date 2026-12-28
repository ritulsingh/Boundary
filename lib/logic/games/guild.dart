import 'game.dart';

/// The story around the games. Every briefing also teaches one true thing.
const guildName = 'The Testing Guild';

const guildStory =
    'Bugs are spreading through the software of the world. You are a new agent of the guild. Learn, train, and beat the boss of every world.';

/// What each boss is up to, and what beats it.
const bossStories = {
  1: (
    'It spreads false ideas: “Testing proves that there are no defects.”',
    'Testing can show that defects are there. It can never prove that there are none.',
  ),
  2: (
    'You fix one thing, and it breaks another that used to work.',
    'Regression testing after every change finds what the change broke.',
  ),
  3: (
    'It lives in unclear requirements, long before any code runs.',
    'Reviews find it early, when a fix is still cheap.',
  ),
  4: (
    'It hides at the edges, right where one range ends and the next begins.',
    'Boundary value analysis tests exactly there.',
  ),
  5: (
    'It stings where damage is likely and hurts the most.',
    'Risk-based testing starts with the biggest risks.',
  ),
  6: (
    'It promises that a tool will solve everything by itself.',
    'Tools support testers. They do not replace thinking.',
  ),
};

const examBoss = 'Exam Titan';

/// The words of a won fight. More stars, bigger words.
String victoryLine(int stars) => switch (stars) {
  3 => 'Flawless. Not a single mistake!',
  2 => 'A strong win, agent.',
  _ => 'Well fought, agent.',
};

String bossResult(int right) => '$right of $bossQuestions right';
