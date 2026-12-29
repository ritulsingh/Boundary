# Boundary

A free study app for the **ISTQB® Certified Tester Foundation Level (CTFL) v4.0** exam.

I made it for a friend who is preparing for the exam. The goal is one app to learn the syllabus, practise it and find out when you are ready.

It works offline, needs no account, and keeps your progress on your own device.

<p>
  <img src="docs/screenshots/home.png" width="200" alt="Home in the Game map style: a road with a stop for every lesson and a boss at the end">
  <img src="docs/screenshots/question.png" width="200" alt="A practice question in the Game map style">
  <img src="docs/screenshots/calm.png" width="200" alt="Home in the Calm focus style: days to the exam and the next task">
  <img src="docs/screenshots/lesson.png" width="200" alt="A lesson in the Calm focus style, dark">
</p>

## What is inside

- **22 lessons** that cover all 64 learning objectives, with worked examples and exam traps
- **Animated explainers** in every lesson: short moving pictures with a voice and small questions, also after a wrong answer ("Show me why")
- **260 practice questions** that explain why each option is right or wrong
- **Mock exams** with 40 questions and a clock, drawn to match the official exam structure
- **Bug Hunt**: a map of the syllabus with a boss bug in every chapter, points and ranks, five mini-games, and Bug City, a small 2.5D world where you test a ticket machine, report the bug and test the fix
- **Calculation drills** with fresh problems: boundary values, decision tables, state transitions, estimation and more
- **149 glossary terms** with flashcards
- **Reviews**: questions you miss come back after 1, 3, 7, 14 and 30 days
- **A daily plan** that fits the lessons in before your exam date
- **Exam guides**: how the exam works, a cheat sheet and terms that are easy to confuse
- **Two styles**: Game map or Calm focus, each in light and dark. Change it in Settings any time
- **A short welcome and a guided tour** the first time you open the app

## How to study with it

1. Set your exam date.
2. Follow the plan on the Home screen: read a lesson, then tap "Test yourself".
3. Do your reviews when they are due.
4. Take mock exams once you have read all the lessons. The pass mark is 26 of 40. Aim for 30 or more in three mocks.

## Please note

The lessons and questions are original and were written with the help of AI from the public syllabus. **They have not been reviewed by a certified tester yet**, so there may be mistakes. Use the official syllabus and the free sample exams from [istqb.org](https://www.istqb.org) as well.

Found a mistake? Please open an issue with the question or lesson number.

## Run it

You need [Flutter](https://docs.flutter.dev/get-started/install) with Dart 3.14.2 or newer.

```bash
git clone https://github.com/ritulsingh/Boundary.git
cd Boundary
flutter pub get
flutter run
```

Other commands:

```bash
flutter test
flutter build web --no-web-resources-cdn   # bundles the engine; the default loads it from Google
dart run tool/build_content.dart           # rebuilds the lessons and questions
```

The app is built for iOS and Android first. It also builds for the web. So far it has been tried on the iOS simulator and an Android emulator, not on a real phone.

## Get the Android app

Open [this link](https://github.com/ritulsingh/Boundary/releases/latest/download/Boundary.apk) on your phone and open the downloaded file. Android asks once if your browser may install apps.

After that the app updates itself. On Wi-Fi it downloads a new version in the background, on mobile data it asks first. Tap "Install" at the top of the app. To look for a new version yourself, open the menu and tap "Check for updates". The first time, Android asks if Boundary may install apps. Your progress stays.

## Releases

Every push to `main` runs the tests, builds the Android app and publishes it ([release.yml](.github/workflows/release.yml)). If a test fails, nothing is published. The last part of the version number is the number of the run.

The build signs the app with the key in the repository secret `ANDROID_KEYSTORE_BASE64`. It has to stay the same key: with another one, nobody can update without deleting the app and their progress first.

## Project layout

| Path | What it holds |
| --- | --- |
| `content/` | Lessons, questions and glossary as text. See [its README](content/README.md) |
| `assets/content/exam.config.json` | Exam rules, official exam table, support email, links |
| `lib/logic/` | Pure Dart: mock draw, scoring, mastery, reviews, study plan, drills |
| `lib/data/` | Storage, export and import |
| `lib/state/app_state.dart` | The one place that changes progress |
| `lib/ui/` | Theme, widgets and screens |
| `bin/boundary.dart` | Content check that runs in every build |

## Disclaimer

Boundary is an independent study aid. It is not affiliated with or endorsed by ISTQB®. ISTQB® is a registered trademark of the International Software Testing Qualifications Board.
