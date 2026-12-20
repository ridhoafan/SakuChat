import 'package:flutter_test/flutter_test.dart';
import 'package:sakuchat/nlp/amount_parser.dart';
import 'package:sakuchat/nlp/date_parser.dart';
import 'package:sakuchat/nlp/transaction_segmenter.dart';

void main() {
  group('AmountParser', () {
    test('parses Indonesian suffixes rb, ribu, k, jt, juta', () {
      expect(AmountParser.parse('es krim 4rb')?.amount, 4000);
      expect(AmountParser.parse('bakso 15 ribu')?.amount, 15000);
      expect(AmountParser.parse('gajian 100k')?.amount, 100000);
      expect(AmountParser.parse('kopi 10k lewat bca')?.amount, 10000);
      expect(AmountParser.parse('gajian 5jt')?.amount, 5000000);
      expect(AmountParser.parse('bonus 1,5jt')?.amount, 1500000);
      expect(AmountParser.parse('bonus 1.5 juta')?.amount, 1500000);
      expect(AmountParser.parse('parkir 2,5k')?.amount, 2500);
    });

    test('parses Rp prefix, thousands dots, plain integers, and slang', () {
      expect(AmountParser.parse('kopi Rp4.000')?.amount, 4000);
      expect(AmountParser.parse('bayar kos Rp 1.250.000')?.amount, 1250000);
      expect(AmountParser.parse('belanja Rp 10.000,00')?.amount, 10000);
      expect(AmountParser.parse('indomie 15000')?.amount, 15000);
      expect(AmountParser.parse('parkir goceng')?.amount, 5000);
      expect(AmountParser.parse('gorengan ceban')?.amount, 10000);
      expect(AmountParser.parse('bensin gocap')?.amount, 50000);
      expect(AmountParser.parse('sedekah cepek')?.amount, 100000);
    });

    test('prioritizes explicit money over item quantity', () {
      expect(AmountParser.parse('kopi 2 gelas 30rb')?.amount, 30000);
      expect(AmountParser.parse('nasi padang 3 bungkus 60k')?.amount, 60000);
    });

    test('returns null when no amount is present', () {
      expect(AmountParser.parse('saldo'), isNull);
      expect(AmountParser.parse('beli kopi enak'), isNull);
      expect(AmountParser.parse('beli 2 gelas kopi'), isNull);
    });

    test('parses word-based and combined Indonesian amounts (v2)', () {
      expect(AmountParser.parse('gajian sejuta')?.amount, 1000000);
      expect(AmountParser.parse('belanja setengah juta')?.amount, 500000);
      expect(AmountParser.parse('bonus seperempat juta')?.amount, 250000);
      expect(AmountParser.parse('gajian satu setengah juta')?.amount, 1500000);
      expect(AmountParser.parse('bonus 2 setengah juta')?.amount, 2500000);
      expect(AmountParser.parse('parkir seribu')?.amount, 1000);
      expect(AmountParser.parse('bensin lima puluh ribu')?.amount, 50000);
      expect(AmountParser.parse('belanja seratus ribu')?.amount, 100000);
      expect(AmountParser.parse('makan siang 25 ribu 500')?.amount, 25500);
    });
  });

  group('DateParser', () {
    final ref = DateTime(2026, 12, 17, 10, 30);

    test('parses Indonesian relative date expressions', () {
      final kemarin =
          DateParser.parse('kemarin beli kopi 15rb', referenceDate: ref);
      expect(kemarin.wasExplicit, isTrue);
      expect(kemarin.date.day, 16);
      expect(kemarin.textWithoutDate, 'beli kopi 15rb');

      final threeDays =
          DateParser.parse('3 hari lalu bayar listrik 100rb', referenceDate: ref);
      expect(threeDays.wasExplicit, isTrue);
      expect(threeDays.date.day, 14);
      expect(threeDays.textWithoutDate, 'bayar listrik 100rb');

      final lusa = DateParser.parse('lusa bayar kos 1jt', referenceDate: ref);
      expect(lusa.wasExplicit, isTrue);
      expect(lusa.date.day, 19);

      final today = DateParser.parse('tadi es krim 4rb', referenceDate: ref);
      expect(today.wasExplicit, isTrue);
      expect(today.date.day, 17);
    });

    test('parses minggu lalu, tgl D, and D bulan expressions (v2)', () {
      final weekAgo =
          DateParser.parse('minggu lalu beli sepatu 300rb', referenceDate: ref);
      expect(weekAgo.wasExplicit, isTrue);
      expect(weekAgo.date.day, 10);
      expect(weekAgo.date.month, 12);

      final tglPast =
          DateParser.parse('tgl 5 bayar kos 1.2jt', referenceDate: ref);
      expect(tglPast.wasExplicit, isTrue);
      expect(tglPast.date.day, 5);
      expect(tglPast.date.month, 12);

      final tglPrevMonth =
          DateParser.parse('tgl 25 gajian 5jt', referenceDate: ref);
      expect(tglPrevMonth.wasExplicit, isTrue);
      expect(tglPrevMonth.date.day, 25);
      expect(tglPrevMonth.date.month, 11);

      final dayMonth =
          DateParser.parse('12 des bayar wifi 350rb', referenceDate: ref);
      expect(dayMonth.wasExplicit, isTrue);
      expect(dayMonth.date.day, 12);
      expect(dayMonth.date.month, 12);
    });
  });

  group('TransactionSegmenter', () {
    final ref = DateTime(2026, 12, 17, 10, 0);

    test('splits valid multi-transaction messages cleanly', () {
      final segs = TransactionSegmenter.extractSegments(
        'kopi 15rb, parkir 2rb',
        referenceDate: ref,
      );
      expect(segs.length, 2);
      expect(segs[0].amount, 15000);
      expect(segs[0].note, 'Kopi');
      expect(segs[1].amount, 2000);
      expect(segs[1].note, 'Parkir');
    });

    test('inherits message-level date across multi-transaction items', () {
      final segs = TransactionSegmenter.extractSegments(
        'kemarin kopi 15rb dan parkir 2rb',
        referenceDate: ref,
      );
      expect(segs.length, 2);
      expect(segs[0].transactionDate.day, 16);
      expect(segs[1].transactionDate.day, 16);
    });

    test('does not split decimal amounts or descriptive conjunctions', () {
      final dec = TransactionSegmenter.extractSegments(
        'gajian 1,5jt',
        referenceDate: ref,
      );
      expect(dec.length, 1);
      expect(dec.first.amount, 1500000);

      final desc = TransactionSegmenter.extractSegments(
        'beli makan dan minum 25rb',
        referenceDate: ref,
      );
      expect(desc.length, 1);
      expect(desc.first.amount, 25000);
    });
  });
}
