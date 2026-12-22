import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:hywill/models/models.dart';
import 'package:hywill/widgets/subscription/subscription_checkout_sheet.dart';
import 'package:hywill/widgets/subscription/subscription_plan_card.dart';

PlanPrice _price(int id, int months, int amount) =>
    PlanPrice(id: id, period: 'p$id', periodLabel: '$months months', months: months, amount: amount, amountDisplay: '₹${amount ~/ 100}');

final _plan = Plan(id: 1, code: 'GOLD', name: 'Gold', prices: [_price(1, 1, 19900), _price(2, 12, 169900)]);

void main() {
  testWidgets('the cheapest per month is pre-selected, and Continue says what it opens', (tester) async {
    int? bought;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: SubscriptionPlanCard(plan: _plan, onBuy: (id) => bought = id))),
    ));

    await tester.tap(find.text('Continue · ₹1699'));
    expect(bought, 2);

    await tester.tap(find.text('1 months'));
    await tester.pump();
    await tester.tap(find.text('Continue · ₹199'));
    expect(bought, 1);
  });

  testWidgets('the checkout stays open while paying, then closes itself', (tester) async {
    final state = ValueNotifier(CheckoutState.idle);
    final done = ValueNotifier(false);
    Future<void> pay(int extra) async {
      state.value = CheckoutState.paying;
      while (!done.value) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    }

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showSubscriptionCheckoutSheet(context,
                plan: _plan, price: _plan.prices.last, children: 1, forWhom: 'Anu · LSS', state: state, pay: pay),
            child: const Text('open'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.textContaining('for Anu · LSS'), findsOneWidget);

    await tester.ensureVisible(find.text('Pay ₹1,699 securely'));
    await tester.tap(find.text('Pay ₹1,699 securely'));
    await tester.pump();
    expect(find.text('Finish paying in the Razorpay window'), findsOneWidget);
    expect(find.text('Cancel'), findsNothing);

    done.value = true;
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Confirm your plan'), findsNothing);
  });
}
