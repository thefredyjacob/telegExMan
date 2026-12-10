import '../domain/ledger_record.dart';
import '../domain/money.dart';

/// Deterministic fixtures for unit tests and future demo/preview mode.
/// These are never written to a connected Telegram ledger automatically.
final class SampleLedger {
  SampleLedger._();

  static const now = 1765324800000;

  static final accounts = [
    AccountRecord(
      id: '00000000-0000-4000-8000-000000000001',
      name: 'Cash',
      currencyCode: 'AED',
      currencyScale: 2,
      openingBalanceMinor: 250000,
      createdAtMs: now,
      updatedAtMs: now,
    ),
    AccountRecord(
      id: '00000000-0000-4000-8000-000000000002',
      name: 'Bank account',
      currencyCode: 'AED',
      currencyScale: 2,
      openingBalanceMinor: 1250000,
      createdAtMs: now,
      updatedAtMs: now,
    ),
  ];

  static final categories = [
    CategoryRecord(
      id: '00000000-0000-4000-8000-000000000010',
      name: 'Groceries',
      kind: CategoryKind.expense,
      icon: 'shopping-basket',
      createdAtMs: now,
      updatedAtMs: now,
    ),
    CategoryRecord(
      id: '00000000-0000-4000-8000-000000000011',
      name: 'Transport',
      kind: CategoryKind.expense,
      icon: 'car',
      createdAtMs: now,
      updatedAtMs: now,
    ),
    CategoryRecord(
      id: '00000000-0000-4000-8000-000000000012',
      name: 'Salary',
      kind: CategoryKind.income,
      icon: 'wallet',
      createdAtMs: now,
      updatedAtMs: now,
    ),
  ];

  static final transactions = [
    ExpenseRecord(
      id: '00000000-0000-4000-8000-000000000020',
      createdAtMs: now,
      updatedAtMs: now,
      occurredAtMs: now,
      amount: Money.fromMinorUnits(
        minorUnits: 12550,
        currencyCode: 'AED',
        scale: 2,
      ),
      accountId: accounts[0].id,
      categoryId: categories[0].id,
      note: 'Weekly groceries',
    ),
    ExpenseRecord(
      id: '00000000-0000-4000-8000-000000000021',
      createdAtMs: now,
      updatedAtMs: now,
      occurredAtMs: now,
      amount: Money.fromMinorUnits(
        minorUnits: 8500,
        currencyCode: 'AED',
        scale: 2,
      ),
      accountId: accounts[1].id,
      categoryId: categories[1].id,
      note: 'Fuel',
    ),
    IncomeRecord(
      id: '00000000-0000-4000-8000-000000000022',
      createdAtMs: now,
      updatedAtMs: now,
      occurredAtMs: now,
      amount: Money.fromMinorUnits(
        minorUnits: 1200000,
        currencyCode: 'AED',
        scale: 2,
      ),
      accountId: accounts[1].id,
      categoryId: categories[2].id,
      note: 'Monthly salary',
    ),
    TransferRecord(
      id: '00000000-0000-4000-8000-000000000023',
      createdAtMs: now,
      updatedAtMs: now,
      occurredAtMs: now,
      amount: Money.fromMinorUnits(
        minorUnits: 50000,
        currencyCode: 'AED',
        scale: 2,
      ),
      fromAccountId: accounts[1].id,
      toAccountId: accounts[0].id,
      note: 'Cash withdrawal',
    ),
  ];
}
