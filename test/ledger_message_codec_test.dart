import 'package:flutter_test/flutter_test.dart';
import 'package:teleg_ex_man/features/ledger/data/ledger_message_codec.dart';
import 'package:teleg_ex_man/features/ledger/data/sample_ledger.dart';
import 'package:teleg_ex_man/features/ledger/domain/ledger_record.dart';

void main() {
  const codec = LedgerMessageCodec();

  group('LedgerMessageCodec', () {
    test('round-trips every record kind', () {
      final records = [
        ...SampleLedger.accounts,
        ...SampleLedger.categories,
        ...SampleLedger.transactions,
      ];
      for (final record in records) {
        final decoded = codec.decode(codec.encode(record));
        expect(decoded.runtimeType, record.runtimeType);
        expect(decoded.id, record.id);
        expect(decoded.createdAtMs, record.createdAtMs);
        expect(decoded.updatedAtMs, record.updatedAtMs);
        expect(codec.encode(decoded), codec.encode(record));
      }
    });

    test('preserves unknown metadata when an old client edits a record', () {
      final original = SampleLedger.accounts.first;
      final withFutureField = AccountRecord(
        id: original.id,
        name: original.name,
        currencyCode: original.currencyCode,
        currencyScale: original.currencyScale,
        openingBalanceMinor: original.openingBalanceMinor,
        createdAtMs: original.createdAtMs,
        updatedAtMs: original.updatedAtMs,
        extra: const {
          'futureFlag': true,
          'futurePayload': {'revision': 7, 'labels': ['a', 'b']},
        },
      );

      final firstEncoding = codec.encode(withFutureField);
      final decoded = codec.decode(firstEncoding);
      expect(decoded.extra['futureFlag'], isTrue);
      expect(
        (decoded.extra['futurePayload'] as Map)['revision'],
        7,
      );
      expect(codec.encode(decoded), firstEncoding);
    });

    test('rejects unsupported format versions', () {
      expect(
        () => codec.decode('TGEX/2\n{}'),
        throwsFormatException,
      );
    });

    test('rejects malformed JSON and unknown record kinds', () {
      expect(
        () => codec.decode('TGEX/1\nnot-json'),
        throwsFormatException,
      );
      expect(
        () => codec.decode('TGEX/1\n{"type":"future","id":"x","createdAtMs":1,"updatedAtMs":1}'),
        throwsFormatException,
      );
    });

    test('rejects a transfer to the same account', () {
      final record = SampleLedger.transactions.last;
      expect(record, isA<TransferRecord>());
      final transfer = record as TransferRecord;
      expect(
        () => TransferRecord(
          id: transfer.id,
          createdAtMs: transfer.createdAtMs,
          updatedAtMs: transfer.updatedAtMs,
          occurredAtMs: transfer.occurredAtMs,
          amount: transfer.amount,
          fromAccountId: transfer.fromAccountId,
          toAccountId: transfer.fromAccountId,
        ),
        throwsArgumentError,
      );
    });
  });
}
