import { describe, test } from '../dsl';

describe('C2 Member sees who owes whom', () => {
  describe('R4 Debts are simplified to the fewest payments', () => {
    test('R4.E1 Chain of debts is simplified', async ({ groups, expenses, balances }) => {
      await groups.createGroup('trip', ['alice', 'bob', 'carol']);
      await expenses.addDebt('trip', { owedBy: 'bob', owedTo: 'alice', amount: 10 });
      await expenses.addDebt('trip', { owedBy: 'carol', owedTo: 'bob', amount: 10 });

      await balances.confirmSuggestedPayments('trip', [{ from: 'carol', to: 'alice', amount: 10 }]);
    });
  });
});
