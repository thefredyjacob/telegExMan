# telegExMan — Project Context

> Living handoff document. Update this file whenever implementation, decisions, phase status, or validation results change. Read it before continuing work in a new chat.

**Repository:** https://github.com/thefredyjacob/telegExMan  
**Active development branch:** `dev`  
**Stable branch:** `main`  
**Last updated:** 2026-12-10

## Product

telegExMan is a personal expense manager. The Flutter app is the frontend; one private Telegram channel per ledger stores authoritative financial records. The device keeps a rebuildable Drift/SQLite index and durable offline outbox.

## Non-negotiable architecture

- Telegram is the source of truth; the local database is a rebuildable index.
- Authenticate as the user's Telegram account through TDLib, not a bot.
- Follow Telegrive's proven channel, message, indexing, snapshot, synchronization and offline-write mechanisms.
- Online writes are Telegram-first. Offline writes are persisted locally and clearly marked pending.
- Use stable UUIDs for domain identity and relationships.
- Store money as integer minor units with explicit currency and scale.
- Preserve unknown message metadata on edits.
- No Firebase, Supabase, hosted financial database or custom application backend.
- Telegram cloud channels are not end-to-end encrypted. Never claim otherwise.

Reference: https://github.com/daveragos/telegrive  
Architecture baseline: [TECHNICAL.md](./TECHNICAL.md)

## Stack

- Flutter / Dart
- Riverpod 3
- GoRouter
- TDLib through handy_tdlib
- Drift / SQLite
- UUID v4

Use versions compatible with the Telegrive reference where applicable. Do not add dependencies before the implementation needs them.

## Development plan

### Phase 0 — Repository and environment

- [x] Create `dev` branch from `main`.
- [x] Add Flutter package manifest and baseline lint configuration.
- [x] Add Flutter/Dart ignore rules.
- [ ] Generate native platform scaffolding with Flutter SDK (Android and iOS first).
- [ ] Resolve dependencies with the target Flutter/Dart SDK.
- [ ] Run `dart format`, `flutter analyze` and `flutter test` (formatter passed in CI; analyzer fixes committed, test pending).
- [ ] Confirm minimum supported OS versions and TDLib native binary availability.

**Exit criteria:** reproducible Flutter environment; dependency resolution, analysis and tests pass on a real Flutter SDK.

### Phase 1 — Application foundation

- [x] Add ProviderScope entry point.
- [x] Add GoRouter navigation for Home, Transactions and Accounts.
- [x] Add system-aware light/dark Material 3 theme using the documented neutral/blue palette.
- [x] Add minimal placeholder screens.
- [ ] Generate platform projects and launch on Android emulator/device.
- [ ] Verify iOS build on macOS.
- [x] Add first smoke test for app launch and primary navigation.

**Exit criteria:** app launches on supported target platforms, navigation works, and analysis/tests pass.

### Phase 2 — Telegram integration

- [ ] Inspect Telegrive's TDLib initialization, auth lifecycle, channel creation and discovery code.
- [ ] Implement TDLib authorization state flow.
- [ ] Verify account/session persistence.
- [ ] Create or discover one valid private ledger channel.
- [ ] Create and validate the pinned ledger identity message.

### Later phases

3. Financial domain and versioned message codec  
4. Drift index and migrations  
5. Transaction CRUD  
6. Live sync, reconciliation and durable offline outbox  
7. Snapshot and recovery  
8. Receipts and reporting  
9. Security, regression tests and release

## Current implementation

The first foundation commit adds:
- `pubspec.yaml` with Flutter, Riverpod, GoRouter and the Telegrive-compatible `handy_tdlib` version.
- `analysis_options.yaml` and `.gitignore`.
- `lib/main.dart` with ProviderScope.
- `lib/app.dart` with a minimal three-destination app shell and light/dark themes, using `material_ui` (Flutter 3.50+).
- `test/app_test.dart` covering navigation between all three destinations.
- `.github/workflows/flutter.yml` running dependency resolution, formatting, analysis and tests on pushes/PRs to `dev` and `main`.

No Telegram behavior, financial data model, database, or speculative feature scaffolding has been added yet.

## Environment and validation notes

CI confirmed `flutter pub get` succeeds. Initial format check exposed formatting changes in `lib/app.dart` and `test/app_test.dart`; canonical formatter output was captured from CI. Flutter 3.50.2 deprecates `package:flutter/material.dart` in favor of `package:material_ui/material_ui.dart`; app imports were updated and `material_ui` is declared directly. Analyzer also found one unused test import, removed. The formatter, analyzer and widget test must pass on the next CI run. Native platform generation and device builds remain pending.

## Working rules

- Ponytail Ultra: understand the existing flow first; smallest correct change; no speculative abstractions or dependencies.
- Caveman Ultra: concise status and explanations.
- Inspect Telegrive source before implementing corresponding Telegram behavior.
- Keep this file current after every meaningful development step.
- Keep commits small and buildable; work on `dev`, merge tested work into `main`.
