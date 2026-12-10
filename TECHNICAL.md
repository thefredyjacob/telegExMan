# Expense Manager — Technical Architecture

> **Architecture baseline:** This application follows the architecture and engineering philosophy of [Telegrive](https://github.com/daveragos/telegrive), adapted from file management to personal expense management.
>
> **Core principle:** The application is the frontend. Telegram is the backend and source of truth. The phone maintains a rebuildable local index for performance and offline operation. There is no separate application server or hosted financial database.

## 1. Architecture principles

The implementation must preserve the following Telegrive principles:

1. **Telegram is the source of truth.** Authoritative ledger records are stored as messages and media in a private Telegram channel.
2. **The application is a client.** Flutter presents, edits, searches and reports on the ledger.
3. **The local database is an index.** Drift/SQLite provides fast access, caching and offline state. It must be possible to rebuild it from Telegram.
4. **Online writes are Telegram-first.** A successful Telegram response is applied to the local index.
5. **Offline writes are durable.** The UI may optimistically show a change, but the change must first be persisted in a local outbox and later synchronized.
6. **The channel is self-describing.** Its messages contain the data and identifiers needed to reconstruct the ledger.
7. **Snapshots accelerate recovery.** A snapshot is a cache and never the only copy of authoritative data.
8. **Identifiers are stable.** Relationships use UUIDs, never display names or Telegram message IDs.
9. **Formats are versioned.** Message kinds include a format version. Unknown metadata must be preserved when records are edited.
10. **No custom backend.** Do not introduce Firebase, Supabase, a hosted SQL database, or a custom API server.

Telegram cloud chats and channels are not end-to-end encrypted. The application must explain this limitation and must not describe the ledger as E2E encrypted.

## 2. High-level architecture

```text
Telegram (source of truth)                       This device
┌─────────────────────────────────────────┐      ┌─────────────────────────────────┐
│ Private channel for the ledger          │ sync │ Flutter application             │
│                                         │◀────▶│                                 │
│  • ledger identity message              │      │  UI / presentation               │
│  • category records                     │      │  Riverpod state                  │
│  • account records                      │      │  Domain logic                    │
│  • expense records                      │      │  Drift / SQLite local index      │
│  • income records                       │      │  Persistent offline outbox        │
│  • transfer records                     │      │  Attachment transfer queue       │
│  • budget records                       │      │  Local-only preferences/cache    │
│  • recurrence records                   │      │                                 │
│  • receipt media                        │      │                                 │
│  • compressed index snapshot            │      │                                 │
└─────────────────────────────────────────┘      └─────────────────────────────────┘
                 ▲                                              │
                 └──────────────── TDLib ───────────────────────┘
```

### 2.1 Technology stack

Use the same baseline stack as Telegrive, subject to compatibility with the reference repository:

- Flutter and Dart
- TDLib through `handy_tdlib`
- Riverpod 3 for state management
- Drift and SQLite for the local index
- `drift_flutter` for Flutter integration
- GoRouter for navigation and authorization routing
- UUID v4 for stable record identifiers
- Flutter Secure Storage for secrets that must be stored securely
- Local Authentication for optional app locking
- Connectivity Plus for connectivity awareness
- Flutter Local Notifications for user-visible sync and reminder notifications
- File Picker and Share Plus for import/export and sharing workflows

Do not casually upgrade TDLib independently of the `handy_tdlib` bindings. Any TDLib/binding upgrade must be validated against the generated API and supported platform binaries.

## 3. Telegram ledger

### 3.1 One private channel per ledger

Each ledger is represented by one private Telegram channel, created and owned by the user's Telegram account.

The channel contains the ledger's identity, financial records, reference data, receipts and index snapshot. The application must not split a single ledger across multiple channels.

Multiple ledgers may be supported by creating separate channels. This is a product-level feature and must not complicate the initial single-ledger implementation.

### 3.2 Channel creation

When the user creates their first ledger:

1. Create a private channel using TDLib as the authenticated user.
2. Set a neutral, user-editable title (for example, `Expense Ledger`).
3. Set a plain description explaining that the channel stores the user's expense-manager data.
4. Archive the channel if that matches the Telegrive behavior and Telegram client experience.
5. Send the ledger identity message.
6. Pin the identity message silently.
7. Store the channel and identity message references locally as discovery hints.

Do not assume the local saved chat ID is permanently valid. Verify the channel and identity message when opening the ledger.

### 3.3 Channel discovery

Follow Telegrive's discovery philosophy:

1. Check the channel most recently used by this app for the current Telegram account.
2. Verify that the account still owns/created the channel and that the ledger identity message is valid.
3. If unavailable, search the account's chats for channels with the expected title.
4. Inspect archived channels when necessary, so a user-renamed ledger can still be found.
5. A candidate is valid only if it contains a valid ledger identity message for the expected format.
6. If no valid ledger exists, offer to create one.

The title is not authoritative. The identity message is authoritative.

Avoid creating duplicate ledgers because a channel was renamed, unpinned, or temporarily unavailable. If the identity message is confirmed deleted, follow a deliberate recovery/create-new flow and explain the consequences.

## 4. Telegram message model

Each authoritative object is represented by a Telegram message. The full channel history, including related records, is sufficient to reconstruct the ledger.

A single expense record does not need to duplicate all category or account definitions. It references those entities by stable UUID. The complete channel provides the relational context.

### 4.1 Proposed message kinds

The following names are proposed for the first format version. They must be treated as a versioned application protocol.

| Kind | Telegram message | Purpose |
|---|---|---|
| `tgledger1` | Text, pinned | Ledger identity and snapshot pointer |
| `tgcategory1` | Text | Expense/income category |
| `tgaccount1` | Text | Cash, bank or other account |
| `tgexpense1` | Text | Expense transaction |
| `tgincome1` | Text | Income transaction |
| `tgtransfer1` | Text | Transfer between accounts |
| `tgbudget1` | Text | Budget definition |
| `tgrecurrence1` | Text | Recurring transaction definition |
| `tgreceipt1` | Photo/document | Receipt or supporting attachment |
| `tgindex1` | Document | Compressed local-index snapshot |

The format version is part of the kind. An incompatible future format must use a new kind rather than silently changing the meaning of an existing kind.

### 4.2 Human-readable message content

Messages should remain understandable when viewed directly in Telegram.

Use a human-facing section for the transaction summary and a machine-facing metadata line in an expandable quote/spoiler or equivalent supported presentation.

Example expense:

```text
Coffee and breakfast
AED 28.50
Category: Food & Drink
Account: Bank card
Date: 2026-12-10

tgexpense1;id=UUID;amount=2850;currency=AED;scale=2;category=UUID;account=UUID;date=2026-12-10;added=UNIX
```

The exact visual formatting must be validated against Telegram's supported formatting and TDLib APIs. The metadata line is authoritative; human-readable text is for convenient inspection.

### 4.3 Metadata encoding

Use a deterministic key/value format:

```text
<kind>;<key>=<value>;<key>=<value>
```

Parsing rules:

- Split fields on semicolons.
- Split each field on its first equals sign.
- The last occurrence wins if a key is duplicated.
- Unknown fields must be retained when a message is edited.
- Escape percent signs, semicolons, hashtags, mentions, cashtags, newlines, control characters and characters that Telegram may strip or normalize.
- Encode escaped values as `%` followed by UTF-8 hexadecimal bytes.
- Never truncate the machine metadata line.

Keep the Telegram caption within the platform's conservative caption limit (1024 characters) so messages remain editable under ordinary account conditions. If necessary, shorten optional notes or display text; never corrupt or truncate the metadata.

### 4.4 Stable identifiers and relationships

- Generate UUID v4 identifiers on the device.
- Keep UUIDs stable for the lifetime of a record.
- Use UUIDs for category, account, receipt and other relationships.
- Do not use Telegram message IDs as domain identifiers.
- Do not use names as relationship keys; names can be renamed or duplicated.
- Keep Telegram message references as transport/index metadata only.

TDLib message IDs are not the same as Telegram message numbers. If an implementation needs Telegram message numbers for history/snapshot logic, use the same conversion discipline as Telegrive and isolate it in the Telegram infrastructure layer.

## 5. Financial data rules

### 5.1 Amounts and currencies

Store money as integer minor units, not floating-point values.

Examples:

- AED 28.50 → `amount=2850`, `scale=2`
- JPY 1200 → `amount=1200`, `scale=0`

Every monetary record must identify its currency and scale. Do not add amounts of different currencies directly.

If the application later supports consolidated reporting, store the exchange rate, conversion timestamp, source currency, target currency and converted amount explicitly. Never silently apply a current exchange rate to historical transactions.

### 5.2 Dates and timestamps

- Store the transaction's local calendar date in an unambiguous ISO format (`YYYY-MM-DD`).
- Store creation/update timestamps as UTC Unix timestamps.
- Preserve the user's intended transaction date separately from the message creation time.
- Define timezone behavior for recurring transactions and reminders.

### 5.3 Core records

The first domain model should cover:

- Expense
- Income
- Account
- Category
- Transfer
- Receipt/attachment

Budgets and recurring transactions can be added after the transaction and synchronization foundation is stable.

A transfer is not an expense or income. It moves value between accounts and must not inflate income/expense totals.

### 5.4 Corrections and deletion

Follow Telegrive's edit-in-place model for normal record changes: edit the corresponding Telegram message and then update the local index from the returned message.

Do not make every edit a new append-only message by default. If an audit/history feature is later required, design it explicitly without undermining the primary record model.

Deletion behavior must be deliberate. The product should distinguish, where useful, between deleting a record, voiding a transaction and moving a record to a recoverable trash state. Any retention/cleanup policy must be documented before implementation. A deleted Telegram message cannot be reconstructed from the channel.

## 6. Local index: Drift / SQLite

The local database is a rebuildable index, not the financial source of truth.

It exists to provide:

- Fast transaction lists and search
- Filtering by date, account, category and transaction type
- Sorting and pagination
- Dashboard and report calculations
- Offline browsing
- Optimistic UI state
- Persistent outbox and transfer queue
- Local-only preferences and cache metadata

The local schema should include indexed domain tables for ledger records and operational tables for synchronization state.

Suggested operational data:

- Telegram account identity (non-sensitive identifiers only where needed)
- Ledger/channel discovery hints
- Ledger identity message reference
- Last completed synchronization point
- Last full-history reconciliation
- Snapshot metadata
- Pending outbox operations
- Attachment transfer queue
- Local-only UI preferences

Do not store TDLib's internal database as the application's financial database. TDLib storage and the Drift database are separate systems with separate responsibilities.

Deleting or corrupting Drift data must not delete Telegram records. The app must be able to rebuild the index from Telegram.

## 7. Snapshot and recovery

### 7.1 Ledger identity message

The pinned `tgledger1` message identifies the ledger and points to its current snapshot.

Proposed fields:

- `id`: stable ledger UUID
- `index`: Telegram message number of the current `tgindex1` snapshot
- `added`: creation timestamp
- `format`: optional explicit schema marker if needed

The identity message is the discovery anchor. It is not the transaction database.

### 7.2 Snapshot document

The `tgindex1` document contains a compressed JSON snapshot of the indexed ledger.

It should contain:

- Snapshot format version
- Ledger UUID
- Highest Telegram message number covered (`through`)
- Compact representations of indexed domain records
- Stable UUID relationships
- Any forward-compatible unknown fields needed to avoid data loss

It must not contain device-specific or TDLib-specific values such as local file paths, local previews or TDLib file IDs.

The snapshot is a startup optimization only. If missing, unreadable, incompatible or associated with another ledger, perform a full channel read.

### 7.3 Snapshot update

Use Telegrive's strategy:

- Update after a successful full read when the index has changed.
- Avoid unnecessary snapshot writes; use a fingerprint to detect changes.
- Use a conservative update interval (the Telegrive reference uses a multi-day interval).
- Be mindful of metered mobile data and snapshot size.
- Replace the document in the same Telegram message where possible so the identity pointer remains stable.

A snapshot must never be treated as proof that no newer Telegram records exist.

### 7.4 First open on a new device

1. Authenticate with TDLib.
2. Discover and validate the ledger channel.
3. Read the pinned identity message.
4. Download and validate the snapshot if available.
5. Load the snapshot into Drift and display the initial interface.
6. Read the complete channel history in the background.
7. Reconcile all messages newer/older than the snapshot as required.
8. Persist the rebuilt index.
9. Update the snapshot only when the update policy allows it.

If the snapshot is unavailable, perform a full read and build the index from channel messages.

## 8. Synchronization

### 8.1 Live updates

While the application is active, subscribe to TDLib updates and apply relevant new, edited and deleted channel messages to the local index.

All TDLib-specific types and calls must remain inside infrastructure/data boundaries. Domain and presentation layers must not depend directly on TDLib types.

### 8.2 Incremental catch-up

On app open, resume and pull-to-refresh:

- Request changes since the last known synchronization point where supported.
- Apply updates in a deterministic order.
- Reconcile edits and deletions.
- Trigger a full read when the update history may be incomplete.

Telegram may not replay an unlimited number of missed channel changes. The implementation must not assume that incremental updates are always complete.

### 8.3 Full reconciliation

Use full channel-history reconciliation:

- On first setup
- After a local index version/schema change that requires it
- On explicit user request (`Rebuild index`)
- Periodically
- After a sufficiently long period without contact
- When Telegram update delivery indicates that the local history may have gaps
- When snapshot validation fails

Follow Telegrive's bounded-history/replay awareness. A full read is the correctness mechanism; live and incremental updates are performance mechanisms.

### 8.4 Batching and consistency

- Process history in bounded batches.
- Apply each batch in a Drift transaction.
- Keep the UI responsive and publish progress/status.
- Compare expected history coverage with received messages where the TDLib API permits.
- Detect and fetch missing history ranges rather than assuming a paged history response is complete.
- Remove local records whose authoritative Telegram messages are confirmed deleted.
- Never interpret a temporary network error as a deletion.

## 9. Write model and offline outbox

### 9.1 Online write

For a create or edit while connected:

1. Validate the command in the domain layer.
2. Build the versioned Telegram message content.
3. Send or edit the Telegram message through TDLib.
4. Wait for Telegram's successful response.
5. Parse the returned message.
6. Apply the returned authoritative state to Drift.
7. Update the UI from the index/state stream.

Do not mark a Telegram write as successful merely because the user tapped Save.

### 9.2 Offline write

When Telegram is unavailable:

1. Validate the operation locally.
2. Persist the operation in the Drift outbox.
3. Apply an optimistic local representation.
4. Mark the record/operation as waiting to sync.
5. When connectivity and TDLib authorization return, process queued operations in order.
6. Apply the Telegram-confirmed result to the local index.
7. Remove the outbox operation only after successful reconciliation.

Outbox entries must survive process termination, app restart and device reboot.

### 9.3 Per-field patches and conflicts

Represent queued edits as field-level patches where practical, rather than replacing an entire stale record.

When sending a pending change:

- Fetch or reconcile the current Telegram message.
- Apply the user's intended field patch to the current state.
- Preserve unrelated changes made by another device.
- If the same field changed remotely, apply a defined conflict policy and notify the user when a choice or review is needed.
- Never silently discard unknown metadata fields.

The initial conflict policy should favor preserving data over silently overwriting it.

### 9.4 Retry behavior

- Retry transient network and Telegram errors with bounded backoff.
- Do not retry permanent validation/authorization errors indefinitely.
- Keep failed operations visible and recoverable.
- Make create operations idempotent where possible to avoid duplicate transactions after uncertain responses.
- Store enough operation identity/state to reconcile a request whose response was lost.

## 10. Receipt and attachment handling

Receipts are Telegram media messages linked to an expense UUID.

- Store receipt metadata in a versioned `tgreceipt1` record/caption.
- Link receipts to expenses using stable UUIDs.
- Keep Telegram file IDs and local paths out of portable ledger metadata.
- Use a persisted transfer queue for uploads and downloads.
- Support retry and progress reporting.
- A receipt must not become an expense automatically merely because a photo or document was forwarded into the channel.
- If receipt adoption from forwarded media is supported, require explicit user confirmation and expense association.

## 11. Application structure and boundaries

Follow a feature-oriented Flutter structure with clear domain/data/presentation separation.

Illustrative structure:

```text
lib/
  app/
    app.dart
    router/
    theme/
  core/
    errors/
    result/
    formatting/
    money/
    sync/
  infrastructure/
    telegram/
      tdlib_client.dart
      telegram_auth_repository.dart
      telegram_message_codec.dart
      telegram_history_reader.dart
      telegram_ledger_discovery.dart
    database/
      app_database.dart
      tables/
      daos/
    storage/
  features/
    ledger/
      domain/
      data/
      presentation/
    transactions/
      domain/
      data/
      presentation/
    accounts/
      domain/
      data/
      presentation/
    categories/
      domain/
      data/
      presentation/
    receipts/
      domain/
      data/
      presentation/
    reports/
      domain/
      data/
      presentation/
    settings/
      presentation/
```

This is an organizational guide, not a reason to create empty abstractions. Keep the architecture understandable and consistent with the reference app.

### Dependency direction

- Presentation depends on domain-facing providers/use cases.
- Domain contains financial rules and does not import Flutter, Drift or TDLib.
- Data implements repositories and maps between domain records, Drift and Telegram message formats.
- TDLib types remain inside Telegram infrastructure/data code.
- Drift generated types remain inside database/data boundaries.
- Financial calculations must be deterministic and testable without Telegram.

## 12. Security and privacy

- Authenticate as the user's ordinary Telegram account through TDLib.
- Do not use a Telegram bot as the storage identity.
- Store TDLib encryption credentials and other secrets using platform-secure storage where appropriate.
- Support optional local app lock using device authentication.
- Do not log transaction descriptions, amounts, account details, receipt contents or authentication secrets.
- Explain that Telegram cloud channels are not end-to-end encrypted.
- Warn users that deleting the ledger channel or its messages can permanently delete the corresponding source data.
- Warn users about Telegram auto-delete settings and ensure the app detects or explains retention risks where possible.
- Do not claim that a local app lock protects data already accessible through the user's Telegram account.

## 13. Design system

Follow the visual and interaction principles of Telegrive's `DESIGN.md`.

### 13.1 Product principles

1. Content is the interface.
2. Calm by default.
3. Honest numbers: tabular figures and explicit currency units.
4. One obvious action per screen.
5. Plain sentences and restrained visual language.
6. Prefer rows and clear lists over decorative cards.
7. Avoid dashboard clutter, unnecessary gradients, shadows and stat blocks.

### 13.2 Colour tokens

| Token | Light | Dark |
|---|---|---|
| Background | `#F6F7F9` | `#111317` |
| Surface | `#FFFFFF` | `#181B20` |
| Surface 2 | `#EEF0F3` | `#20242A` |
| Line | `#E1E4E9` | `#2B3038` |
| Text | `#15171B` | `#ECEEF2` |
| Text 2 | `#5A6170` | `#A3AAB6` |
| Text 3 | `#868D9A` | `#737B88` |
| Accent | `#2356E0` | `#8FA9FF` |
| Success | `#1D8551` | `#5CC48E` |
| Danger | `#C23636` | `#FF8A80` |

Use one blue accent. Status colours should be restrained and meaningful.

### 13.3 Typography and spacing

- Typeface: IBM Plex Sans, weights 400, 500, 600 and 700.
- Use tabular figures for money, dates and numeric summaries.
- Reference sizes: title 24, section 17, row/body 15, secondary 14, metadata/labels 13.
- Use a 4-point spacing grid: 4, 8, 12, 16, 20, 24, 32 and 40.
- Main horizontal gutter: 20.
- Corner radii: 6 for thumbnails, 10 for controls, 14 for cards, 16 for sheet/dialog tops.
- No card shadows.
- Motion should be restrained, generally 150–200 ms ease-out.

### 13.4 Navigation

Keep the initial navigation small and task-oriented. Suggested primary destinations:

- Home
- Transactions
- Accounts

Categories, reports and settings can be reached from appropriate contextual screens or the Home/settings area. Do not add a primary navigation destination merely because a data entity exists.

## 14. Testing strategy

### 14.1 Unit tests

Test:

- Money parsing and formatting
- Currency scale handling
- Income/expense/transfer calculations
- Category and account relationship resolution
- Message metadata encoding/decoding
- Unknown-field preservation
- Snapshot serialization/deserialization
- Conflict merge behavior
- Outbox ordering and retry policy

### 14.2 Integration tests

Test:

- TDLib authorization lifecycle
- Channel creation and discovery
- Identity message validation
- Telegram message create/edit/delete
- Snapshot upload/download and pointer stability
- Full history scan and reconciliation
- Incremental update handling
- Offline outbox replay
- Multi-device field conflict scenarios
- Receipt upload/download

### 14.3 Recovery and reliability tests

The following are release-blocking scenarios:

1. Install on a new device and recover an existing ledger.
2. Delete the local Drift database and rebuild from Telegram.
3. Open with no snapshot and rebuild from channel history.
4. Open with an old snapshot and reconcile newer messages.
5. Lose network after sending a write but before receiving its response.
6. Restart the app with pending outbox operations.
7. Edit the same record on two devices.
8. Delete a Telegram record and verify the local index reconciles it.
9. Rename or unpin the ledger channel and verify discovery.
10. Verify that an invalid or unrelated channel is never adopted as a ledger.

## 15. Implementation constraints

- Do not introduce a custom backend or remote database.
- Do not use Telegram Bot API for ledger storage.
- Do not make Drift the authority.
- Do not make snapshots the only recovery source.
- Do not use floating-point values for stored money.
- Do not use names or Telegram message IDs as domain relationships.
- Do not overwrite an entire stale record for a single-field offline edit.
- Do not silently discard unknown metadata fields.
- Do not silently import forwarded content as financial transactions.
- Do not claim Telegram cloud storage is end-to-end encrypted.
- Do not change Telegrive's core sync philosophy without documenting the reason and impact.

## 16. Reference implementation

The architecture and design source of truth for this adaptation is the Telegrive project:

- Repository: https://github.com/daveragos/telegrive
- Technical architecture: https://github.com/daveragos/telegrive/blob/main/TECHNICAL.md
- Design system: https://github.com/daveragos/telegrive/blob/main/DESIGN.md

Before implementing a behavior, inspect the corresponding Telegrive implementation and documentation. Prefer reproducing its proven mechanism over inventing a new one. Where expense management requires a different domain model, adapt only that domain-specific part and preserve the underlying Telegram, index, snapshot, sync and offline architecture.

---

**Architecture status:** Adopted as the baseline for the Expense Manager. Any proposed deviation must be documented, justified and approved before implementation.