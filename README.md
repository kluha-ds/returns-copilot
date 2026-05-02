# Returns Copilot

A Flutter MVP slice of a post-purchase returns assistant focused on real spec behaviors instead of a static mockup.

## What it includes
- Gmail import flow that ingests sample inbox messages into source-backed order cards
- Manual receipt/email upload dialog that parses pasted receipt text into active orders or needs-review drafts
- Confidence gating and visible evidence snippets for fully tracked, partially tracked, and needs-review orders
- Dedup logic that merges duplicate shipping/order inputs using merchant, purchase date, and total
- Conservative deadline estimation with source attribution, estimated vs delivery-based labeling, and user correction
- Reminder cadence logic with short-window compression, held reminders for low-confidence drafts, and dismiss/snooze behavior
- Full manual tracking workflow for considering return, return planned, dropped off / sent, refund pending, and completed
- Privacy controls for linked source visibility, Gmail disconnect, and imported data deletion

## Run locally
```bash
flutter pub get
flutter run
```

## Quality checks
```bash
flutter analyze
flutter test
```
