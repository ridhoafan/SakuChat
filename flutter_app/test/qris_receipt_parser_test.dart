import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakuchat/core/constants.dart';
import 'package:sakuchat/data/database_helper.dart';
import 'package:sakuchat/data/sakuchat_repository.dart';
import 'package:sakuchat/nlp/qris_receipt_parser.dart';
import 'package:sakuchat/nlp/sakuchat_engine.dart';
import 'package:sakuchat/nlp/tfidf_classifier.dart';
import 'package:sakuchat/providers/chat_provider.dart';
import 'package:sakuchat/services/app_updater_service.dart';

void main() {
  group('QrisReceiptParser (Indonesian Bank & E-Wallet Receipts)', () {
    test('parses BCA Mobile QRIS receipt cleanly', () {
      const ocr = '''
m-BCA
QRIS Berhasil
26 Des 2026 14:30:12
Merchant
KOPI KENANGAN GI
Nominal
Rp 28.000,00
Biaya Admin
Rp 0,00
Total Bayar
Rp 28.000,00
No. Ref 001928374655
''';
      final res = QrisReceiptParser.parse(ocr);
      expect(res, isNotNull);
      expect(res!.amount, 28000);
      expect(res.sourceApp, 'BCA');
      expect(res.merchant, 'Kopi Kenangan GI');
      expect(res.isIncome, isFalse);
      expect(res.displayNote, 'Kopi Kenangan GI (BCA)');
    });

    test('parses Livin by Mandiri QR Bayar receipt', () {
      const ocr = '''
Livin' by Mandiri
Pembayaran Berhasil!
26 Des 2026 • 12:15 WIB
Penerima
WARUNG BAKSO MAS BUDI
Nominal Transaksi
Rp 22.000
Biaya Admin Rp 0
Total Transaksi
Rp 22.000
''';
      final res = QrisReceiptParser.parse(ocr);
      expect(res, isNotNull);
      expect(res!.amount, 22000);
      expect(res.sourceApp, 'Mandiri');
      expect(res.merchant, 'Warung Bakso Mas Budi');
      expect(res.isIncome, isFalse);
    });

    test('parses GoPay QRIS receipt with cashback/saldo noise ignored', () {
      const ocr = '''
GoPay
Pembayaran Berhasil
INDOMARET SUDIRMAN
Total Pembayaran
Rp45.500
Cashback GoPay Coins Rp1.500
Sisa Saldo Rp320.000
''';
      final res = QrisReceiptParser.parse(ocr);
      expect(res, isNotNull);
      expect(res!.amount, 45500);
      expect(res.sourceApp, 'GoPay');
      expect(res.merchant, 'Indomaret Sudirman');
    });

    test('parses DANA QRIS receipt with comma thousands', () {
      const ocr = '''
DANA
Transaksi Berhasil
Bayar ke: MIXUE ICE CREAM
Total Bayar Rp 16,000
''';
      final res = QrisReceiptParser.parse(ocr);
      expect(res, isNotNull);
      expect(res!.amount, 16000);
      expect(res.sourceApp, 'DANA');
      expect(res.merchant, 'Mixue Ice Cream');
    });

    test('parses ShopeePay QRIS receipt', () {
      const ocr = '''
ShopeePay
Pembayaran QRIS Berhasil
Merchant: AYAM GEPREK BENSU
Jumlah Rp 32.000
Biaya Layanan Rp 0
Total Rp 32.000
''';
      final res = QrisReceiptParser.parse(ocr);
      expect(res, isNotNull);
      expect(res!.amount, 32000);
      expect(res.sourceApp, 'ShopeePay');
      expect(res.merchant, 'Ayam Geprek Bensu');
    });

    test('parses SeaBank incoming transfer as Pemasukan', () {
      const ocr = '''
SeaBank
Uang Masuk Berhasil Diterima
Diterima dari
PT MAJU JAYA
Nominal Rp 1.500.000
''';
      final res = QrisReceiptParser.parse(ocr);
      expect(res, isNotNull);
      expect(res!.amount, 1500000);
      expect(res.sourceApp, 'SeaBank');
      expect(res.isIncome, isTrue);
    });
  });

  group('ChatProvider.handleSharedReceipt integration', () {
    late TfidfClassifier classifier;

    setUpAll(() {
      classifier = TfidfClassifier.fromJsonString(
        File('assets/nlp_model.json').readAsStringSync(),
      );
    });

    test('auto-records shared QRIS receipt and classifies category offline', () async {
      final dbHelper = DatabaseHelper.inMemory();
      final repo = SakuChatRepository(dbHelper);
      final engine = SakuChatEngine(classifier: classifier, repository: repo);
      final chat = ChatProvider(
        repository: repo,
        engine: engine,
        onDataMutated: () async {},
      );

      final outcome = await chat.handleSharedReceipt(
        {
          'kind': 'ocr',
          'text': '''
m-BCA
QRIS Berhasil
Merchant: KOPI KENANGAN
Total Bayar Rp 25.000,00
''',
        },
        now: DateTime(2026, 12, 26, 14, 0),
      );

      expect(outcome.createdTransactionIds.length, 1);
      final txs = await repo.getTransactions();
      expect(txs.length, 1);
      expect(txs.first.type, TransactionTypes.expense);
      expect(txs.first.category, AppCategories.food);
      expect(txs.first.amount, 25000);
      expect(txs.first.note, 'Kopi Kenangan (BCA)');
      expect(txs.first.predictionSource, PredictionSources.qrisShare);

      chat.dispose();
      await dbHelper.close();
    });
  });

  group('AppUpdaterService', () {
    test('compares semantic versions accurately', () {
      expect(AppUpdaterService.compareVersions('1.1.0', '1.0.0'), greaterThan(0));
      expect(AppUpdaterService.compareVersions('v1.2.3', '1.2.2'), greaterThan(0));
      expect(AppUpdaterService.compareVersions('1.0.0', '1.0.0'), 0);
      expect(AppUpdaterService.compareVersions('1.0.0', '1.1.0'), lessThan(0));
      expect(AppUpdaterService.compareVersions('2.0.0', '1.9.9'), greaterThan(0));
    });

    test('selects arm64-v8a APK when supported, otherwise universal APK', () {
      final mockRelease = {
        'tag_name': 'v1.1.0',
        'body': 'Tambah Share QRIS & In-App Update',
        'html_url': 'https://github.com/ridhoafan/SakuChat/releases/tag/v1.1.0',
        'assets': [
          {
            'name': 'SakuChat-v1.1.0-arm64-v8a.apk',
            'browser_download_url': 'https://example.com/arm64.apk',
            'size': 8000000,
          },
          {
            'name': 'SakuChat-v1.1.0-universal.apk',
            'browser_download_url': 'https://example.com/universal.apk',
            'size': 18000000,
          },
        ],
      };

      final arm64 = AppUpdaterService.parseLatestReleaseJson(
        mockRelease,
        preferArm64: true,
      );
      expect(arm64?.apkName, 'SakuChat-v1.1.0-arm64-v8a.apk');
      expect(arm64?.version, '1.1.0');

      final uni = AppUpdaterService.parseLatestReleaseJson(
        mockRelease,
        preferArm64: false,
      );
      expect(uni?.apkName, 'SakuChat-v1.1.0-universal.apk');
    });
  });
}
