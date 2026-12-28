import 'dates.dart';
import 'models.dart';

/// Leitner boxes: index is the box, value is days until the next review.
const srsIntervals = [0, 1, 3, 7, 14, 30];

int dueAfter(int box, DateTime now) =>
    startOfDay(now, srsIntervals[box]).millisecondsSinceEpoch;

/// Applies one answer to a question's stats and its place in the review queue.
QuestionStat applyAnswer(
  QuestionStat? previous,
  String questionId,
  bool right,
  DateTime now,
) {
  final s = previous ?? QuestionStat(questionId: questionId);
  var box = s.srsBox;
  var due = s.dueAt;
  if (!right) {
    box = 1;
    due = dueAfter(1, now);
  } else if (due != null) {
    if (box >= 5) {
      box = 0;
      due = null;
    } else {
      box += 1;
      due = dueAfter(box, now);
    }
  }
  return QuestionStat(
    questionId: questionId,
    attempts: s.attempts + 1,
    correct: s.correct + (right ? 1 : 0),
    lastAnsweredAt: now.millisecondsSinceEpoch,
    lastRight: right,
    srsBox: box,
    dueAt: due,
    bookmarked: s.bookmarked,
  );
}

bool isDue(QuestionStat s, DateTime now) =>
    s.dueAt != null && s.dueAt! <= now.millisecondsSinceEpoch;

/// How many of the [due] questions to review in one go. A long queue is split
/// into sets, without leaving a tiny one for the end.
int reviewSetSize(int due) => due <= 20 ? due : 15;

/// Flashcards use the same boxes. A card known on first sight skips box 1, so
/// unknown cards always come back sooner than known ones.
FlashcardState applyFlashcard(
  FlashcardState? previous,
  String termId,
  bool knew,
  DateTime now,
) {
  final box = knew ? ((previous?.box ?? 1) + 1).clamp(2, 5) : 1;
  return FlashcardState(termId, box, dueAfter(box, now));
}
