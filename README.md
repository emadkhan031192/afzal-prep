# Afzal Academy

Standalone Flutter prototype for the Afzal E Services test-preparation section.
It is developed and tested separately, then the `lib/features/prep/` code will be
merged into Afzal Opportunities after production access.

## Current scope

- Preparation / assessment mode switch (remembered on device)
- Subject, By Post, and Past Papers sections
- Read-all and cover-sheet content views
- Custom tests from a topic, a post paper, a past paper, or Prep home
- ETEA-style OMR, one-question, swipe-card, and full-paper test styles
- Practice hints that can be switched on or off
- Offline sample data in `assets/data/prep_sample_data.json`

The bundled questions and papers are clearly marked sample data for testing.
They will be replaced with the user's real subject and past-paper data.

## Build

GitHub Actions runs formatting, analysis, tests, and a release APK build on
every push to `main`. The APK is uploaded as the `afzal-prep-release-apk`
workflow artifact.
