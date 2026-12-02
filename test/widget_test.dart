// Widget & unit tests for Smart Transit Passenger app.

import 'package:flutter_test/flutter_test.dart';
import 'package:smarttransit_flutter_passenger/core/models/models.dart';
import 'package:smarttransit_flutter_passenger/core/theme/theme_cubit.dart';
import 'package:smarttransit_flutter_passenger/main.dart';

void main() {
  testWidgets('App smoke test - MyApp accepts ThemeCubit', (WidgetTester tester) async {
    final themeCubit = ThemeCubit();
    expect(() => MyApp(themeCubit: themeCubit), returnsNormally);
  });

  group('Transaction displayTitle & status parsing', () {
    test('detects PayHere provider and PENDING/FAILED status', () {
      final pendingPh = Transaction.fromJson({
        '_id': 'tx-1',
        'type': 'WALLET_TOPUP',
        'paymentProvider': 'PAYHERE',
        'status': 'PENDING',
        'amount': 500,
        'orderId': 'STPH-123',
        'createdAt': '2026-12-01T21:20:00.000Z',
      });
      expect(pendingPh.displayTitle, 'Wallet Top Up (PayHere)');
      expect(pendingPh.isPending, isTrue);
      expect(pendingPh.isSucceeded, isFalse);

      final failedPh = Transaction.fromJson({
        'id': 'tx-2',
        'type': 'WALLET_TOPUP',
        'orderId': 'STPH-456',
        'status': 'FAILED',
        'amount': '1000.00',
        'createdAt': '2026-12-01T21:21:00.000Z',
      });
      expect(failedPh.displayTitle, 'Wallet Top Up (PayHere)');
      expect(failedPh.isFailed, isTrue);
      expect(failedPh.amount, 1000.0);
    });

    test('detects Stripe, Sandbox, and Journey Deduction titles', () {
      final stripeTx = Transaction.fromJson({
        '_id': 'tx-3',
        'type': 'WALLET_TOPUP',
        'paymentProvider': 'STRIPE',
        'status': 'SUCCEEDED',
        'amount': 1500,
        'stripePaymentIntentId': 'pi_test123',
        'createdAt': '2026-12-01T21:22:00.000Z',
      });
      expect(stripeTx.displayTitle, 'Wallet Top Up (Stripe)');
      expect(stripeTx.isSucceeded, isTrue);

      final sandboxTx = Transaction.fromJson({
        '_id': 'tx-4',
        'type': 'WALLET_TOPUP',
        'amount': 500,
        'stripePaymentIntentId': 'sandbox_170000000',
        'createdAt': '2026-12-01T21:23:00.000Z',
      });
      expect(sandboxTx.displayTitle, 'Wallet Top Up (Sandbox)');

      final rideTx = Transaction.fromJson({
        '_id': 'tx-5',
        'type': 'JOURNEY_DEDUCTION',
        'amount': 120,
        'createdAt': '2026-12-01T21:24:00.000Z',
      });
      expect(rideTx.displayTitle, 'Journey Deduction');
    });
  });
}
