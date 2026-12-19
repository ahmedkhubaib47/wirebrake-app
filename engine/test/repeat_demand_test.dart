import 'package:test/test.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

void main() {
  test('08 repeat fee + larger + new recipient + secrecy facts', () {
    final facts = compareRepeatDemand(
      const SavedFacts(amountsPaidMinor: [50000], recipients: ['A'], feeCount: 1, secrecyAsked: true),
      const NewDemand(amountMinor: 90000, recipient: 'B', isFeeToUnlock: true, secrecyAsked: true),
    );
    expect(facts.length, 4);
  });
  test('08 no facts for unrelated first demand', () {
    expect(compareRepeatDemand(const SavedFacts(), const NewDemand(amountMinor: 100)), isEmpty);
  });
}
