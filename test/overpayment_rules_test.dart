import 'package:flutter_test/flutter_test.dart';
import 'package:saleagent/models/sale_model.dart';
import 'package:saleagent/providers/sale_provider.dart';

SaleProvider _providerWithOneItem({String term = 'credit'}) {
  final p = SaleProvider();
  p.setPaymentTerm(term);
  p.addSaleItem(SaleItem(productId: 1, productName: 'Salt', unit: 'kg', quantity: 4, unitPrice: 370, totalPrice: 1480));
  return p;
}

void main() {
  group('extra amount (overpayment) is blocked on New Sale', () {
    test('a credit sale cannot take more than the invoice total', () {
      final p = _providerWithOneItem();
      p.setAmountReceived(2000);
      expect(p.amountReceivedProblem, 'over');
    });

    test('a credit sale may take a partial amount or exactly the total', () {
      final p = _providerWithOneItem();
      p.setAmountReceived(500);
      expect(p.amountReceivedProblem, isNull);
      p.setAmountReceived(1480);
      expect(p.amountReceivedProblem, isNull);
    });

    test('one paisa over the total is already too much', () {
      final p = _providerWithOneItem();
      p.setAmountReceived(1480.01);
      expect(p.amountReceivedProblem, 'over');
    });

    test('a cash sale must be paid in full or not at all', () {
      final p = _providerWithOneItem(term: 'cash');
      p.setAmountReceived(500);
      expect(p.amountReceivedProblem, 'cash_full');
      p.setAmountReceived(1480);
      expect(p.amountReceivedProblem, isNull);
      p.setAmountReceived(0);
      expect(p.amountReceivedProblem, isNull);
    });

    test('the limit follows the discount, tax and shipping', () {
      final p = _providerWithOneItem();
      p.setDiscount(480); // total becomes 1,000
      p.setAmountReceived(1200);
      expect(p.amountReceivedProblem, 'over');
      p.setShippingCost(200); // total becomes 1,200
      expect(p.amountReceivedProblem, isNull);
    });

    test('a discount larger than the goods is rejected', () {
      final p = _providerWithOneItem();
      p.setDiscount(2000);
      expect(p.discountProblem, 'amount');
      p.setDiscountType('percentage');
      p.setDiscount(101);
      expect(p.discountProblem, 'percentage');
      p.setDiscount(10);
      expect(p.discountProblem, isNull);
    });

    test('"full amount" never rounds up past the real total', () {
      final p = SaleProvider();
      p.addSaleItem(SaleItem(productId: 1, quantity: 1, unitPrice: 1234.5678));
      expect(p.fullAmount, 1234.56);
      p.setAmountReceived(p.fullAmount);
      expect(p.amountReceivedProblem, isNull);
    });
  });
}
