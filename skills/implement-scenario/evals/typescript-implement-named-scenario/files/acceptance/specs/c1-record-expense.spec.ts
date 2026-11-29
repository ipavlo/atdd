import { describe, test } from '../dsl';

describe('C1 Member records a shared expense', () => {
  describe('R1 An expense is split equally between its participants by default', () => {
    test('R1.E1 Equal split between three', async ({ groups, expenses, balances }) => {
      await groups.createGroup('trip', ['alice', 'bob', 'carol']);

      await expenses.addExpense('trip', 'alice', { amount: 90, description: 'Dinner' });

      await balances.confirmBalances('trip', { alice: +60, bob: -30, carol: -30 });
    });

    test('R1.E2 Split with a subset of the group', async ({ groups, expenses, balances }) => {
      await groups.createGroup('trip', ['alice', 'bob', 'carol']);

      await expenses.addExpense('trip', 'bob', { amount: 20, description: 'Taxi', splitBetween: ['bob', 'carol'] });

      await balances.confirmBalances('trip', { bob: +10, carol: -10, alice: 0 });
    });
  });

  describe("R2 Cents that cannot be split evenly go to the payer's share", () => {
    test('R2.E1 Uneven cents', async ({ groups, expenses, balances }) => {
      await groups.createGroup('trip', ['alice', 'bob', 'carol']);

      await expenses.addExpense('trip', 'alice', { amount: 10 });

      await balances.confirmBalances('trip', { bob: -3.33, carol: -3.33, alice: +6.66 });
    });
  });

  describe('R3 An expense must have a positive amount and at least one participant', () => {
    test('R3.E1 Zero amount is rejected', async ({ groups, expenses }) => {
      await groups.createGroup('flat', ['alice', 'bob']);

      await expenses.attemptAddExpense('flat', 'alice', { amount: 0 });

      await expenses.confirmExpenseRejected('amountNotPositive');
    });

    test('R3.E2 Participant from outside the group is rejected', async ({ groups, expenses }) => {
      await groups.createGroup('flat', ['alice', 'bob']);
      await groups.registerMember('dave');

      await expenses.attemptAddExpense('flat', 'alice', { splitBetween: ['alice', 'dave'] });

      await expenses.confirmExpenseRejected('notAMember');
    });
  });
});
