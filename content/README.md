# Content

The app ships `assets/content/*.json`. Do not edit those by hand. Edit the text
files here, then run:

```bash
dart run tool/build_content.dart
```

The script checks every rule and writes nothing if one is broken. Every
`flutter build` runs the same check on the finished file.

## Question format

```
# 4.2 c4-bva-001 FL-4.2.2 K3 D2 calculation,scenario
The stem. It can hold several paragraphs, tables and code blocks.
= the right option
- a wrong option ~ one line on why it is wrong
- a wrong option ~ one line on why it is wrong
- a wrong option ~ one line on why it is wrong
> Why the right answer is right.
@ AB
```

The header is: topic, permanent ID, learning objective, K-level, difficulty
(1 easy, 2 exam-level, 3 hard) and optional tags.

`@` holds the initials of the person who reviewed the question. **No question has
been reviewed yet.** The person must have passed CTFL.

The K-level must match the official exam table (`blueprint` in
`assets/content/exam.config.json`).

## Lesson format

`lessons/ch1.txt` to `ch6.txt` hold one lesson per syllabus topic and one
section per learning objective. The build fails if an objective is missing.

```
# 4.2 | One sentence on what the lesson covers
## FL-4.2.2 K3 | Section title
Paragraphs, lists, tables, code, **bold**, `code` and "### " headings.
!example A worked example. Runs until the next empty line.
!trap A mistake the exam invites.
!tip A memory aid.
!flow Step: detail > Next step: detail
!line -Below 0: invalid | +0 to 12: valid
!edges -Too low: 8 9* | +Accepted: 10* 11 ... 20*
!states Open | close / open | Closed
!pyramid Top: few | Bottom: many
!grid Row 1 | Row 2 ; Column 1 | Column 2 ; four cells, row by row
+ Key point, listed at the end of the lesson (at least two)
```

The last six are pictures. Each is one line with an empty line around it. `+` is
valid, `-` is invalid and `*` marks a boundary value.

`lessons/guides.txt` holds the pages about the whole exam:
`# id | Title | Summary`, then the text in parts that start with "### ".

## Explainer format

`lessons/explainers.txt` holds the moving pictures. Every topic needs at least
one, and an objective can have one.

```
# 4.2.2 | Title
kind picture ~ One or two sentences, 20 to 150 characters.
```

| Kind | Picture |
| --- | --- |
| `chain`, `bug` | `Name: detail \| Name: detail`, steps that a ball or a growing bug walks along |
| `cards` | `+good \| -bad \| neutral` |
| `versus` | `Left: detail \| Right: detail` |
| `talk` | `Who: words \| Who: words` |
| `sum` | `line \| line \| result` |
| `bars` | `Name: 9 bugs \| Name: 3 bugs` |
| `line` | `-Too low=7..9 \| +Accepted=10..12 ; 9 10`, partitions, then test values |
| `table` | `Member: Y N \| Discount: 10% 0%`, the last row holds the results |
| `states` | `Open \| Closed ; close>2 \| lock>x`, `x` is a refused event |
| `code` | `yes,no ; Statements: 100 \| Branches: 100` |
| `pyramid`, `grid` | `Name: detail \| Name: detail` |
| `hunt` | the words on the sign |
| `ask` | `Question \| +right \| wrong \| wrong`, the sentence explains the answer. Every explainer needs one |

A test draws every scene and fails if a text does not fit.

**No lesson has been reviewed yet** by someone who passed CTFL.

## Rules

- IDs are permanent. Keep the ID when you reword a question. Use a new ID when
  its meaning changes.
- Change `version.txt` whenever content changes.
- All text is original. Never copy from sample exams, books or prep sites.
- The right option must not stand out by its length. A test fails when always
  picking the longest (or the shortest) option pays off.
- For a calculation question, add its numbers to `test/logic/content_test.dart`,
  which recomputes them with the drill code.

## Glossary format

`chapter | term | definition | see also; see also`
