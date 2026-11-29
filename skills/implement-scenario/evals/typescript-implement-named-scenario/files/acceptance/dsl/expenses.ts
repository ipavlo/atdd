import { expect } from 'vitest';
import type { ExpenseRejection, ExpenseResult } from '../drivers';
import { toCents, type DslContext } from './context';

export interface ExpenseOptions {
  /** Default 10.00. */
  amount?: number;
  /** Default: every member of the group. */
  splitBetween?: string[];
  /** Default "Expense". */
  description?: string;
}

export class Expenses {
  private lastAttempt?: { paidBy: string; result: ExpenseResult };

  constructor(private readonly ctx: DslContext) {}

  /** Strict: fails the test if the expense is rejected. */
  async addExpense(group: string, paidBy: string, options: ExpenseOptions = {}) {
    const result = await this.attemptAddExpense(group, paidBy, options);
    if (!result.ok) {
      throw new Error(`expected ${paidBy}'s expense in ${group} to be added, but it was rejected: ${result.reason}`);
    }
  }

  /** Records the outcome for confirmExpenseRejected. */
  async attemptAddExpense(
    group: string,
    paidBy: string,
    { amount = 10, splitBetween, description = 'Expense' }: ExpenseOptions = {},
  ): Promise<ExpenseResult> {
    const g = this.ctx.group(group);
    const participants = [];
    for (const member of splitBetween ?? g.members) participants.push(await this.ctx.ensureMember(member));
    const result = await this.ctx.driver.addExpense({
      groupId: g.id,
      paidBy: await this.ctx.ensureMember(paidBy),
      amountCents: toCents(amount),
      participants,
      description,
    });
    this.lastAttempt = { paidBy, result };
    return result;
  }

  /**
   * Given helper for "Bob owes Alice 30.00": the creditor pays an expense of that
   * amount with the debtor as the only participant.
   */
  async addDebt(group: string, { owedBy, owedTo, amount }: { owedBy: string; owedTo: string; amount: number }) {
    await this.addExpense(group, owedTo, { amount, splitBetween: [owedBy], description: `${owedBy} owes ${owedTo}` });
  }

  async confirmExpenseRejected(reason: ExpenseRejection) {
    expect(this.lastAttempt, 'no expense attempt was recorded in this test').toBeDefined();
    expect(this.lastAttempt!.result, `expense added by ${this.lastAttempt!.paidBy}`).toEqual({ ok: false, reason });
  }
}
