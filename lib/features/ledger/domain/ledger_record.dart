import 'money.dart';

enum CategoryKind { expense, income }

sealed class LedgerRecord {
  const LedgerRecord({
    required this.id,
    required this.createdAtMs,
    required this.updatedAtMs,
    this.extra = const {},
  });

  final String id;
  final int createdAtMs;
  final int updatedAtMs;

  /// Unknown wire fields retained when a newer client edits an older record.
  final Map<String, Object?> extra;
}

final class AccountRecord extends LedgerRecord {
  AccountRecord({
    required super.id,
    required super.createdAtMs,
    required super.updatedAtMs,
    required this.name,
    required this.currencyCode,
    required this.currencyScale,
    required this.openingBalanceMinor,
    this.isArchived = false,
    super.extra,
  }) {
    _validateCommon(id, createdAtMs, updatedAtMs, name);
    Money.fromMinorUnits(
      minorUnits: openingBalanceMinor,
      currencyCode: currencyCode,
      scale: currencyScale,
    );
  }

  final String name;
  final String currencyCode;
  final int currencyScale;
  final int openingBalanceMinor;
  final bool isArchived;
}

final class CategoryRecord extends LedgerRecord {
  CategoryRecord({
    required super.id,
    required super.createdAtMs,
    required super.updatedAtMs,
    required this.name,
    required this.kind,
    this.icon,
    this.colorHex,
    this.isArchived = false,
    super.extra,
  }) {
    _validateCommon(id, createdAtMs, updatedAtMs, name);
    if (colorHex != null && !RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(colorHex!)) {
      throw ArgumentError.value(colorHex, 'colorHex');
    }
  }

  final String name;
  final CategoryKind kind;
  final String? icon;
  final String? colorHex;
  final bool isArchived;
}

sealed class TransactionRecord extends LedgerRecord {
  TransactionRecord({
    required super.id,
    required super.createdAtMs,
    required super.updatedAtMs,
    required this.occurredAtMs,
    this.note,
    super.extra,
  }) {
    _validateCommon(id, createdAtMs, updatedAtMs, 'transaction');
  }

  final int occurredAtMs;
  final String? note;
}

final class ExpenseRecord extends TransactionRecord {
  ExpenseRecord({
    required super.id,
    required super.createdAtMs,
    required super.updatedAtMs,
    required super.occurredAtMs,
    required this.amount,
    required this.accountId,
    this.categoryId,
    super.note,
    super.extra,
  }) {
    _validatePositiveAmount(amount);
    _validateReference(accountId, 'accountId');
    if (categoryId != null) _validateReference(categoryId!, 'categoryId');
  }

  final Money amount;
  final String accountId;
  final String? categoryId;
}

final class IncomeRecord extends TransactionRecord {
  IncomeRecord({
    required super.id,
    required super.createdAtMs,
    required super.updatedAtMs,
    required super.occurredAtMs,
    required this.amount,
    required this.accountId,
    this.categoryId,
    super.note,
    super.extra,
  }) {
    _validatePositiveAmount(amount);
    _validateReference(accountId, 'accountId');
    if (categoryId != null) _validateReference(categoryId!, 'categoryId');
  }

  final Money amount;
  final String accountId;
  final String? categoryId;
}

final class TransferRecord extends TransactionRecord {
  TransferRecord({
    required super.id,
    required super.createdAtMs,
    required super.updatedAtMs,
    required super.occurredAtMs,
    required this.amount,
    required this.fromAccountId,
    required this.toAccountId,
    super.note,
    super.extra,
  }) {
    _validatePositiveAmount(amount);
    _validateReference(fromAccountId, 'fromAccountId');
    _validateReference(toAccountId, 'toAccountId');
    if (fromAccountId == toAccountId) {
      throw ArgumentError('A transfer must use two different accounts.');
    }
  }

  final Money amount;
  final String fromAccountId;
  final String toAccountId;
}

void _validateCommon(String id, int createdAtMs, int updatedAtMs, String name) {
  _validateReference(id, 'id');
  if (name.trim().isEmpty) throw ArgumentError('Name must not be empty.');
  if (createdAtMs < 0 || updatedAtMs < createdAtMs) {
    throw ArgumentError('Invalid created/updated timestamps.');
  }
}

void _validateReference(String value, String field) {
  if (value.trim().isEmpty) throw ArgumentError.value(value, field);
}

void _validatePositiveAmount(Money amount) {
  if (amount.minorUnits <= 0) {
    throw ArgumentError('Transaction amount must be greater than zero.');
  }
}
