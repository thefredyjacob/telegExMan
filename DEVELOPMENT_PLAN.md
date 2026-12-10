# telegExMan — Development Plan

> Living execution plan. Update after every meaningful implementation or validation step. Status must reflect verified repository evidence, not intended work.

**Repository:** https://github.com/thefredyjacob/telegExMan  
**Branch:** `dev`  
**Last reconciled:** 2026-12-10  
**Current verified baseline:** Flutter checks and Android debug build passed in latest run [48481798913](https://github.com/thefredyjacob/telegExMan/actions/runs/48481798913), on commit [1f677a7](https://github.com/thefredyjacob/telegExMan/commit/1f677a7558fe72b305fd2e586eada81eb9cff1a3).

## Status legend

- [x] Implemented and verified by code review or automated check.
- [~] Implemented but not yet verified in the target environment.
- [ ] Not implemented / not verified.
- Do not mark a feature complete because it is merely described in documentation.

## Phase 0 — Repository and environment

- [x] Create and use the `dev` branch.
- [x] Add Flutter package manifest and baseline lint configuration.
- [x] Add Flutter/Dart ignore rules.
- [x] Confirm selected `handy_tdlib` package supports Android; iOS support is not declared.
- [x] Add GitHub Actions checks for dependency resolution, formatting, analysis and tests.
- [x] Add Android CI job that generates Android scaffolding and builds a debug APK.
- [x] Add Windows bootstrap script for Android scaffolding and dependency resolution.
- [ ] Generate and commit the native `android/` project.
- [ ] Generate and commit `pubspec.lock` using the target Flutter SDK.
- [ ] Verify Android minimum SDK and ABI packaging against resolved plugin metadata/build output.

**Phase exit:** reproducible Android environment with native project and lockfile committed; CI passes against the committed project.

## Phase 1 — Application foundation

- [x] Add Flutter entry point and Riverpod `ProviderScope`.
- [x] Add GoRouter navigation for Home, Transactions and Accounts.
- [x] Add system-aware light/dark Material 3 theme.
- [x] Add minimal placeholder screens.
- [x] Add app launch and primary-navigation widget test.
- [x] Pass Dart formatting, Flutter analysis and widget tests in GitHub Actions.
- [x] Build Android debug APK in GitHub Actions.
- [x] Publish debug APK as workflow artifact `telegExMan-debug-apk` (14-day retention).
- [ ] Install and launch the APK on an Android emulator or physical device.
- [ ] Verify primary navigation on a physical Android device.

**Phase exit:** app launch and navigation verified on Android device/emulator; analysis, tests and Android build pass.

## Phase 2 — Telegram integration

- [x] Inspect Telegrive's TDLib initialization, authorization lifecycle and secure database-key handling.
- [~] Implement TDLib initialization, background receive loop, parameter setup and phone/code/password authorization UI.
- [~] Store the TDLib database encryption key in Android secure storage; verify persistence with a real-device sign-in and restart.
- [ ] Create or discover exactly one valid private ledger channel per ledger.
- [ ] Implement and validate the pinned ledger identity message.
- [ ] Test channel rename, archive and identity-message discovery/recovery.

### Telegram authentication implementation status

- TDLib initialization and background receive loop follow the inspected Telegrive pattern.
- TDLib database key is generated once and stored in Android secure storage; encrypted database/files are stored under app support.
- Phone number, verification code and two-step password screens are implemented.
- API credentials are build-time defines passed from Actions secrets when configured; never commit them.
- Not yet verified against a live Telegram account. Registration, email and QR alternatives remain outstanding.

## Phase 3 — Financial domain and message protocol

- [ ] Define typed domain models for accounts, categories, expenses, income and transfers.
- [ ] Implement integer minor-unit money handling with explicit currency and scale.
- [ ] Implement versioned Telegram message encoding/decoding.
- [ ] Preserve unknown metadata fields during edits.
- [ ] Add deterministic unit tests for financial rules and codec behavior.

## Phase 4 — Local index

- [ ] Implement Drift database and schema/migrations.
- [ ] Add repositories/DAOs for the rebuildable local index.
- [ ] Keep Telegram transport types outside domain and presentation layers.
- [ ] Verify the index can be rebuilt from Telegram history.

## Phase 5 — Transaction workflows

- [ ] Implement transaction list and detail views.
- [ ] Implement create, edit and delete for expenses.
- [ ] Add income and account-transfer workflows.
- [ ] Validate all writes and financial calculations.

## Phase 6 — Synchronization and offline outbox

- [ ] Implement Telegram-first online writes.
- [ ] Persist offline operations in a durable local outbox.
- [ ] Add ordered replay, retry/backoff and idempotent reconciliation.
- [ ] Handle field-level patches and multi-device conflicts without silent data loss.
- [ ] Reconcile Telegram history changes into the local index.

## Phase 7 — Snapshot and recovery

- [ ] Implement compressed index snapshots and a stable snapshot pointer.
- [ ] Treat snapshots as acceleration only; full channel history remains authoritative.
- [ ] Test first-device recovery, deleted local database, stale snapshot and interrupted writes.

## Phase 8 — Receipts and reporting

- [ ] Attach receipt media to transactions using stable transaction UUIDs.
- [ ] Implement persisted upload/download queue and retry.
- [ ] Add useful expense summaries and reports.
- [ ] Never silently convert forwarded media into a transaction.

## Phase 9 — Security, regression and release

- [ ] Review secure storage, logs, local app lock and privacy disclosures.
- [ ] Explain that Telegram cloud channels are not end-to-end encrypted.
- [ ] Complete recovery, sync, conflict and regression test scenarios.
- [ ] Validate release build and installation/update behavior.
- [ ] Prepare versioned release notes and GitHub Release.

## Current actual state

The repository has a Flutter foundation plus an initial Telegram authentication implementation. It includes Home/Transactions/Accounts navigation, a Connect Telegram screen, TDLib initialization and receive isolate, encrypted TDLib database setup, and phone/code/two-step-password sign-in. Ledger channels, financial domain, Drift index, CRUD, sync and offline outbox remain unimplemented.

### Verified validation

- Latest GitHub Actions run [48481798913](https://github.com/thefredyjacob/telegExMan/actions/runs/48481798913) completed successfully; both jobs passed.
- The run passed dependency resolution, Dart formatting, Flutter analysis and widget tests.
- The Android CI job generated Android scaffolding in its CI workspace and built a debug APK.
- The generated APK is available from the run's Artifacts section as `telegExMan-debug-apk` (about 104 MiB), expiring 2026-12-24.
- This does **not** prove that the APK has been installed or tested on a physical device.
- The CI-generated `android/` directory is not yet committed, and `pubspec.lock` is not yet committed. The current successful build still generates Android scaffolding inside CI.

### Immediate next actions

1. Add `TELEGRAM_API_ID` and `TELEGRAM_API_HASH` as repository Actions secrets from my.telegram.org/apps.
2. Run CI and fix any compile, lint or test failures.
3. Install the debug APK on Android and verify native TDLib startup, phone/code/2FA login and session restoration.
4. Add registration/email/QR auth states as needed, then implement private ledger-channel discovery and creation.
5. Keep Android scaffolding and APK generation in GitHub Actions; no local Windows environment is assumed.

## Update protocol

After every meaningful change:
1. Inspect the changed code and relevant tests.
2. Run the narrowest relevant checks, then full CI/build when practical.
3. Update checkboxes and validation notes here using only observed results.
4. Update `context.md` if architecture, decisions, repository state, implementation status or next steps changed.
5. Commit code and its corresponding documentation together whenever practical.

Never invent a passing test, build, device check, feature or commit. Keep `context.md` as the handoff summary and this file as the detailed execution checklist.
