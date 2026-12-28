import '../rng.dart';

class SortCard {
  const SortCard(this.text, this.right, this.why);
  final String text;

  /// Whether it belongs on the right pile.
  final bool right;
  final String why;
}

/// One level of "Bug or not?": two piles that are easy to mix up.
class SortLevel {
  const SortLevel(this.id, this.left, this.right, this.rule, this.cards);
  final String id;
  final String left, right;
  final String rule;
  final List<SortCard> cards;

  String get title => '$left or ${right.toLowerCase()}?';
}

const sortRounds = 10;

List<SortCard> sortGame(SortLevel level, int seed) =>
    Rng(seed).shuffled(level.cards).take(sortRounds).toList();

const sortLevels = [
  SortLevel(
    'sort-1',
    'Error',
    'Defect',
    'An error is a mistake a person makes. A defect is what is then wrong in the code or a document.',
    [
      SortCard(
        'A tired programmer mixes up two variables.',
        false,
        'A person makes a mistake. That is an error.',
      ),
      SortCard(
        'The code adds the damage to the health instead of taking it away.',
        true,
        'Something is wrong in the code. That is a defect.',
      ),
      SortCard(
        'An analyst misunderstands what the customer wants.',
        false,
        'Misunderstanding is something a person does, so it is an error.',
      ),
      SortCard(
        'Two requirements in the same document contradict each other.',
        true,
        'Documents can have defects too, not only code.',
      ),
      SortCard(
        'A tester reads the wrong line of the requirement.',
        false,
        'Testers make errors as well. The person did something wrong.',
      ),
      SortCard(
        'A line of code checks “level > 10” where it should check “level >= 10”.',
        true,
        'The wrong line is in the code. That is a defect.',
      ),
      SortCard(
        'Under time pressure, a developer forgets to handle an empty name.',
        false,
        'Forgetting is a human mistake: an error. It leads to a defect in the code.',
      ),
      SortCard(
        'A test script contains the wrong expected result.',
        true,
        'A test script is a work product, so it can contain defects.',
      ),
      SortCard(
        'A designer assumes that players always have a fast connection.',
        false,
        'A wrong assumption by a person is an error.',
      ),
      SortCard(
        'The build file names an old version of a library.',
        true,
        'Something is wrong in a file. That is a defect.',
      ),
      SortCard(
        'A new team member copies a formula wrongly.',
        false,
        'The act of copying it wrongly is an error. The wrong formula it leaves behind is the defect.',
      ),
      SortCard(
        'The user story leaves out what happens when time runs out.',
        true,
        'A gap in a work product is a defect.',
      ),
    ],
  ),
  SortLevel(
    'sort-2',
    'Defect',
    'Failure',
    'A defect sits in the code or a document. A failure is what you can see going wrong while the software runs.',
    [
      SortCard(
        'The game crashes when the player opens the map.',
        true,
        'You see it while the software runs. That is a failure.',
      ),
      SortCard(
        'A loop in the code runs one time too many.',
        false,
        'It sits in the code, whether or not anybody runs it. That is a defect.',
      ),
      SortCard(
        'A customer sees the wrong total on the invoice.',
        true,
        'The running system shows something wrong: a failure.',
      ),
      SortCard(
        'A requirement gives the wrong tax rate.',
        false,
        'It is wrong in a document. That is a defect.',
      ),
      SortCard(
        'The page takes 40 seconds to load. The requirement says 3 seconds.',
        true,
        'The running system does not do what it should. Being too slow is a failure too.',
      ),
      SortCard(
        'A variable is used before it gets a value.',
        false,
        'This is something wrong in the code itself: a defect.',
      ),
      SortCard(
        'Nothing happens when a user taps “Save”.',
        true,
        'Not doing what it should while running is a failure.',
      ),
      SortCard(
        'A part of the code can never be reached.',
        false,
        'It never runs, so it cannot cause a failure. It is a defect in the code.',
      ),
      SortCard(
        'Strong radiation makes a device show wrong values.',
        true,
        'It is a failure, even though no defect in the code caused it. Conditions around a system can cause failures too.',
      ),
      SortCard(
        'The design document names the wrong interface.',
        false,
        'It is wrong in a work product: a defect.',
      ),
      SortCard(
        'Two players get the same prize that only one should get.',
        true,
        'It happens while the system runs, and you can observe it: a failure.',
      ),
      SortCard(
        'A condition in the code uses “and” where it needs “or”.',
        false,
        'The wrong condition sits in the code: a defect. It may cause a failure when it runs.',
      ),
    ],
  ),
  SortLevel(
    'sort-3',
    'Testing',
    'Debugging',
    'Testing shows that something is wrong. Debugging finds the cause and removes it.',
    [
      SortCard(
        'Running the game to see whether the score is right.',
        false,
        'Checking behaviour to find failures is testing.',
      ),
      SortCard(
        'Going through the code step by step to find the cause of a crash.',
        true,
        'Looking for the cause of a failure is debugging.',
      ),
      SortCard(
        'Changing the wrong line of code.',
        true,
        'Fixing the cause is part of debugging.',
      ),
      SortCard(
        'Checking again that a fixed problem is really gone.',
        false,
        'This is confirmation testing.',
      ),
      SortCard(
        'Checking that a fix did not break anything else.',
        false,
        'This is regression testing.',
      ),
      SortCard(
        'Reproducing a reported failure in order to find its cause.',
        true,
        'Reproducing the failure is the first step of debugging.',
      ),
      SortCard(
        'Reviewing a user story to find gaps.',
        false,
        'A review is static testing.',
      ),
      SortCard(
        'Working out which defect made the total wrong.',
        true,
        'This is diagnosis, the second step of debugging.',
      ),
      SortCard(
        'Comparing the actual result with the expected result.',
        false,
        'This comparison is part of running tests.',
      ),
      SortCard(
        'Correcting a formula that a failed test pointed to.',
        true,
        'Fixing the defect is debugging. Testing itself fixes nothing.',
      ),
      SortCard(
        'Measuring how fast the login page answers.',
        false,
        'This is performance testing.',
      ),
      SortCard(
        'Adding log messages to see where a value goes wrong.',
        true,
        'This helps to find the cause, so it belongs to debugging.',
      ),
    ],
  ),
  SortLevel(
    'sort-4',
    'Static',
    'Dynamic',
    'Static testing examines work products without running the software. Dynamic testing runs it.',
    [
      SortCard(
        'The team reads the requirements together and looks for gaps.',
        false,
        'A review does not run the software. It is static testing.',
      ),
      SortCard(
        'A tester plays the first level and notes what goes wrong.',
        true,
        'The software is running, so it is dynamic testing.',
      ),
      SortCard(
        'A tool scans the source code for variables that are never used.',
        false,
        'This is static analysis. The code is examined, not run.',
      ),
      SortCard(
        'A script logs in 500 users at the same time.',
        true,
        'It measures the running system, so it is dynamic testing.',
      ),
      SortCard(
        'It finds defects directly, with no failure first.',
        false,
        'Static testing points at the defect itself. Dynamic testing shows failures.',
      ),
      SortCard(
        'It causes failures, and the defect must then be found.',
        true,
        'Only running software can fail. That is dynamic testing.',
      ),
      SortCard(
        'Checking how easy the code will be to maintain.',
        false,
        'Maintainability can be judged without running anything.',
      ),
      SortCard(
        'Measuring how quickly the search answers.',
        true,
        'Speed can only be measured while the software runs.',
      ),
      SortCard(
        'It can be used on a contract or a project plan.',
        false,
        'These cannot be run, so only static testing works.',
      ),
      SortCard(
        'Entering 17, 18, 65 and 66 in the age field.',
        true,
        'You run the software with test data: dynamic testing.',
      ),
      SortCard(
        'The best way to find code that can never be reached.',
        false,
        'Code that never runs cannot fail, so running tests will not reveal it.',
      ),
      SortCard(
        'Running unit tests after every change.',
        true,
        'Unit tests run the code, so they are dynamic, even when they are automated.',
      ),
    ],
  ),
];
