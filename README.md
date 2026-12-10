# telegExMan

**telegExMan** is a personal expense manager designed around Telegram as its data backend. The application is the frontend; a private Telegram channel stores the ledger's authoritative records, while the device maintains a rebuildable local index for fast access and offline work.

## Inspiration and attribution

This project is **inspired by [Telegrive](https://github.com/daveragos/telegrive)** by [daveragos](https://github.com/daveragos).

Telegrive's central idea — using Telegram as the backend and the application as the frontend — is the foundation for telegExMan. This project applies that approach to personal finance instead of file management.

The architecture and product design are informed by Telegrive's documentation:

- [Telegrive repository](https://github.com/daveragos/telegrive)
- [Telegrive technical architecture](https://github.com/daveragos/telegrive/blob/main/TECHNICAL.md)
- [Telegrive design principles](https://github.com/daveragos/telegrive/blob/main/DESIGN.md)

**Credit:** Telegrive is the architectural and design reference for this project. telegExMan is a separate project adapting the concept and engineering approach to expense tracking. It is not an official Telegrive product and is not presented as affiliated with its author.

## Core concept

> Your application is the frontend. Telegram is the backend.

A user's private Telegram channel acts as the ledger. Financial records are stored as Telegram messages and receipt attachments as Telegram media. The application reads and writes that channel through TDLib.

The phone stores a local index to make the experience responsive and to support offline browsing and queued changes. That index is rebuildable from Telegram and is not the source of truth.

## Architectural principles

- **Telegram is the source of truth.** The ledger's authoritative records live in a private Telegram channel.
- **No separate application backend.** No Firebase, Supabase, hosted financial database or custom API server is part of the intended architecture.
- **TDLib user-account integration.** The app connects as the user's Telegram account, not as a Telegram bot.
- **Rebuildable local index.** Drift/SQLite supports fast lists, search, reporting and offline state.
- **Telegram-first online writes.** Online changes are confirmed by Telegram before the local index is updated.
- **Durable offline outbox.** Offline changes are saved locally, displayed optimistically and synchronized when connectivity returns.
- **Snapshot-assisted recovery.** A compressed snapshot speeds up startup; a full channel scan remains the recovery path.
- **Stable record IDs.** UUIDs identify records and relationships; Telegram message IDs are transport references.
- **Versioned message formats.** Ledger records use explicit versioned message kinds and preserve unknown metadata when updated.

Telegram cloud channels are **not end-to-end encrypted**. The app must communicate this clearly. Protecting the local app does not make the Telegram cloud copy E2E encrypted.

## Planned technology

The implementation follows the technology choices used by Telegrive where applicable:

- Flutter and Dart
- TDLib through `handy_tdlib`
- Riverpod for state management
- Drift and SQLite for the local index
- GoRouter for navigation
- UUIDs for stable domain identifiers

Dependency versions must remain compatible with the selected TDLib bindings and the reference implementation.

## Documentation

- **[TECHNICAL.md](./TECHNICAL.md)** — architecture, Telegram message model, local index, snapshots, synchronization, offline writes, receipts, security, design system and testing strategy.

## Project status

This repository currently documents the intended architecture and implementation constraints. The technical specification is the baseline for implementation; it does not imply that all described features have already been built.

## Design and implementation rule

When implementing a behavior already handled by Telegrive, inspect the reference implementation and reproduce its proven mechanism where appropriate. Adapt the financial domain model, but avoid changing the underlying Telegram storage, indexing, snapshot, synchronization and offline architecture without documenting and justifying the deviation.