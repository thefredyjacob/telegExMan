import 'dart:convert';

import '../domain/ledger_record.dart';
import '../domain/money.dart';

/// Versioned Telegram text format. The prefix is intentionally visible so
/// messages can be identified without decoding their JSON body.
final class LedgerMessageCodec {
  const LedgerMessageCodec();

  static const currentVersion = 1;
  static const _prefix = 'TGEX/1\n';
  static const _knownKeys = {
    'type',
    'id',
    'createdAtMs',
    'updatedAtMs',
    'name',
    'currencyCode',
    'currencyScale',
    'openingBalanceMinor',
    'isArchived',
    'kind',
    'icon',
    'colorHex',
    'occurredAtMs',
    'note',
    'amount',
    'accountId',
    'categoryId',
    'fromAccountId',
    'toAccountId',
  };

  String encode(LedgerRecord record) {
    final data = <String, Object?>{
      'type': switch (record) {
        AccountRecord() => 'account',
        CategoryRecord() => 'category',
        ExpenseRecord() => 'expense',
        IncomeRecord() => 'income',
        TransferRecord() => 'transfer',
      },
      'id': record.id,
      'createdAtMs': record.createdAtMs,
      'updatedAtMs': record.updatedAtMs,
    };

    switch (record) {
      case AccountRecord value:
        data.addAll({
          'name': value.name,
          'currencyCode': value.currencyCode,
          'currencyScale': value.currencyScale,
          'openingBalanceMinor': value.openingBalanceMinor,
          'isArchived': value.isArchived,
        });
      case CategoryRecord value:
        data.addAll({
          'name': value.name,
          'kind': value.kind.name,
          'icon': value.icon,
          'colorHex': value.colorHex,
          'isArchived': value.isArchived,
        });
      case ExpenseRecord value:
        data.addAll({
          'occurredAtMs': value.occurredAtMs,
          'note': value.note,
          'amount': _moneyToJson(value.amount),
          'accountId': value.accountId,
          'categoryId': value.categoryId,
        });
      case IncomeRecord value:
        data.addAll({
          'occurredAtMs': value.occurredAtMs,
          'note': value.note,
          'amount': _moneyToJson(value.amount),
          'accountId': value.accountId,
          'categoryId': value.categoryId,
        });
      case TransferRecord value:
        data.addAll({
          'occurredAtMs': value.occurredAtMs,
          'note': value.note,
          'amount': _moneyToJson(value.amount),
          'fromAccountId': value.fromAccountId,
          'toAccountId': value.toAccountId,
        });
    }

    final extraKeys = record.extra.keys.toList()..sort();
    for (final key in extraKeys) {
      if (_knownKeys.contains(key) || key == 'extra') {
        throw ArgumentError(
          'Extra metadata cannot replace reserved field "$key".',
        );
      }
      data[key] = _sortJson(record.extra[key]);
    }
    return '$_prefix${jsonEncode(data)}';
  }

  LedgerRecord decode(String message) {
    if (!message.startsWith(_prefix)) {
      final version = RegExp(r'^TGEX/(\d+)\n').firstMatch(message);
      if (version != null) {
        throw FormatException(
          'Unsupported ledger message version ${version.group(1)}.',
        );
      }
      throw const FormatException('Not a telegExMan ledger message.');
    }

    final decoded = jsonDecode(message.substring(_prefix.length));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Ledger message body must be a JSON object.');
    }
    final data = decoded;
    final type = _string(data, 'type');
    final extra = <String, Object?>{};
    for (final entry in data.entries) {
      if (!_knownKeys.contains(entry.key)) extra[entry.key] = entry.value;
    }

    try {
      final common = {
        'id': _string(data, 'id'),
        'createdAtMs': _integer(data, 'createdAtMs'),
        'updatedAtMs': _integer(data, 'updatedAtMs'),
        'extra': extra,
      };
      switch (type) {
        case 'account':
          return AccountRecord(
            id: common['id']! as String,
            createdAtMs: common['createdAtMs']! as int,
            updatedAtMs: common['updatedAtMs']! as int,
            name: _string(data, 'name'),
            currencyCode: _string(data, 'currencyCode'),
            currencyScale: _integer(data, 'currencyScale'),
            openingBalanceMinor: _integer(data, 'openingBalanceMinor'),
            isArchived: _optionalBool(data, 'isArchived') ?? false,
            extra: extra,
          );
        case 'category':
          return CategoryRecord(
            id: common['id']! as String,
            createdAtMs: common['createdAtMs']! as int,
            updatedAtMs: common['updatedAtMs']! as int,
            name: _string(data, 'name'),
            kind: CategoryKind.values.byName(_string(data, 'kind')),
            icon: data['icon'] as String?,
            colorHex: data['colorHex'] as String?,
            isArchived: _optionalBool(data, 'isArchived') ?? false,
            extra: extra,
          );
        case 'expense':
        case 'income':
          final amount = _moneyFromJson(data['amount']);
          final values = {
            'id': common['id']! as String,
            'createdAtMs': common['createdAtMs']! as int,
            'updatedAtMs': common['updatedAtMs']! as int,
            'occurredAtMs': _integer(data, 'occurredAtMs'),
            'amount': amount,
            'accountId': _string(data, 'accountId'),
            'categoryId': data['categoryId'] as String?,
            'note': data['note'] as String?,
            'extra': extra,
          };
          if (type == 'expense') {
            return ExpenseRecord(
              id: values['id']! as String,
              createdAtMs: values['createdAtMs']! as int,
              updatedAtMs: values['updatedAtMs']! as int,
              occurredAtMs: values['occurredAtMs']! as int,
              amount: amount,
              accountId: values['accountId']! as String,
              categoryId: values['categoryId'] as String?,
              note: values['note'] as String?,
              extra: extra,
            );
          }
          return IncomeRecord(
            id: values['id']! as String,
            createdAtMs: values['createdAtMs']! as int,
            updatedAtMs: values['updatedAtMs']! as int,
            occurredAtMs: values['occurredAtMs']! as int,
            amount: amount,
            accountId: values['accountId']! as String,
            categoryId: values['categoryId'] as String?,
            note: values['note'] as String?,
            extra: extra,
          );
        case 'transfer':
          return TransferRecord(
            id: common['id']! as String,
            createdAtMs: common['createdAtMs']! as int,
            updatedAtMs: common['updatedAtMs']! as int,
            occurredAtMs: _integer(data, 'occurredAtMs'),
            amount: _moneyFromJson(data['amount']),
            fromAccountId: _string(data, 'fromAccountId'),
            toAccountId: _string(data, 'toAccountId'),
            note: data['note'] as String?,
            extra: extra,
          );
        default:
          throw FormatException('Unknown ledger record type: $type.');
      }
    } on ArgumentError catch (error) {
      throw FormatException('Invalid ledger record: $error');
    } on TypeError catch (error) {
      throw FormatException('Invalid ledger field type: $error');
    } on StateError catch (error) {
      throw FormatException('Invalid ledger enum value: $error');
    }
  }

  static Map<String, Object?> _moneyToJson(Money money) => {
    'minorUnits': money.minorUnits,
    'currencyCode': money.currencyCode,
    'scale': money.scale,
  };

  static Money _moneyFromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Money must be a JSON object.');
    }
    return Money.fromMinorUnits(
      minorUnits: _integer(value, 'minorUnits'),
      currencyCode: _string(value, 'currencyCode'),
      scale: _integer(value, 'scale'),
    );
  }

  static String _string(Map<String, dynamic> data, String key) {
    final value = data[key];
    if (value is! String) {
      throw FormatException('Field "$key" must be a string.');
    }
    return value;
  }

  static int _integer(Map<String, dynamic> data, String key) {
    final value = data[key];
    if (value is! int) {
      throw FormatException('Field "$key" must be an integer.');
    }
    return value;
  }

  static bool? _optionalBool(Map<String, dynamic> data, String key) {
    final value = data[key];
    if (value == null) return null;
    if (value is! bool) {
      throw FormatException('Field "$key" must be a boolean.');
    }
    return value;
  }

  static Object? _sortJson(Object? value) {
    if (value is Map) {
      final keys = value.keys.map((key) => key.toString()).toList()..sort();
      return {for (final key in keys) key: _sortJson(value[key])};
    }
    if (value is List) {
      return value.map(_sortJson).toList();
    }
    return value;
  }
}
