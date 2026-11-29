import { describe, test } from '../dsl';

describe('C3 Member settles up', () => {
  describe('R5 A settlement reduces the debt between two members', () => {
    test('R5.E1 Full settlement clears the balance', async ({ groups, expenses, settlements, balances }) => {
      await groups.createGroup('flat', ['alice', 'bob']);
      await expenses.addDebt('flat', { owedBy: 'bob', owedTo: 'alice', amount: 30 });

      await settlements.recordSettlement('flat', 'bob', 'alice', 30);

      await balances.confirmBalances('flat', { alice: 0, bob: 0 });
    });

    // ⚠ Assumption A1 (analysis): overpaying is rejected rather than creating a reverse debt.
    test('R5.E2 Overpaying is rejected', async ({ groups, expenses, settlements }) => {
      await groups.createGroup('flat', ['alice', 'bob']);
      await expenses.addDebt('flat', { owedBy: 'bob', owedTo: 'alice', amount: 30 });

      await settlements.attemptRecordSettlement('flat', 'bob', 'alice', 40);

      await settlements.confirmSettlementRejected('exceedsDebt');
    });
  });
});
