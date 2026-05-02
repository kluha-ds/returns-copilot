import 'package:flutter_test/flutter_test.dart';
import 'package:returns_copilot/main.dart';

void main() {
  test('gmail import creates orders and merges duplicates', () {
    final repository = ReturnsRepository();

    final result = repository.connectGmailAndImport();

    expect(result.message, 'Imported 3 orders from Gmail and merged 1 duplicate source(s).');
    expect(repository.gmailConnected, isTrue);
    expect(repository.orders.length, 4);
    expect(repository.orders.any((order) => order.merchant == 'Nordstrom'), isTrue);
    expect(repository.orders.any((order) => order.merchant == 'Target'), isTrue);
    expect(repository.orders.any((order) => order.merchant == 'Amazon'), isTrue);
    expect(repository.orders.any((order) => order.needsReview), isTrue);
  });

  test('manual upload parses active orders and delete clears imported data', () {
    final repository = ReturnsRepository();

    final result = repository.importManualReceipt(
      'Merchant: REI\nOrder Date: 2026-05-01\nTotal: 120.99\nItems: Rain jacket\nPolicy: 30 day returns',
    );

    expect(result.message, 'Manual upload parsed and added to Active orders.');
    expect(repository.orders.any((order) => order.merchant == 'REI'), isTrue);

    repository.deleteImportedData();

    expect(repository.orders, isEmpty);
    expect(repository.actionNeeded, isEmpty);
  });

  test('tracking workflow supports all required states and deadline correction', () {
    final repository = ReturnsRepository();
    final order = repository.importManualReceipt(
      'Merchant: REI\nOrder Date: 2026-05-01\nTotal: 120.99\nItems: Rain jacket\nPolicy: 30 day returns',
    ).orders.single;

    repository.updateTrackingState(order, TrackingState.returnPlanned);
    repository.updateTrackingState(order, TrackingState.droppedOff);
    repository.updateTrackingState(order, TrackingState.refundPending);
    repository.correctDeadline(order, DateTime(2026, 5, 31));

    expect(order.trackingState, TrackingState.refundPending);
    expect(order.deadline.userCorrected, isTrue);
    expect(order.deadline.label, 'User-confirmed deadline May 31');
    expect(order.reminders, contains('7 days before'));
  });

  test('needs-review upload can be confirmed into a tracked order', () {
    final repository = ReturnsRepository();
    final order = repository.importManualReceipt(
      'merchant maybe amazon\ndate 2026-04-30\namount 27.99\nitem phone mount screenshot text',
    ).orders.single;

    expect(order.needsReview, isTrue);
    expect(order.reminders, ['Held until review']);

    repository.confirmOrder(order, merchant: 'Amazon', total: 27.99);

    expect(order.needsReview, isFalse);
    expect(order.statusLabel, 'Partially tracked');
    expect(order.deadline.userCorrected, isTrue);
  });
}
