import { expect } from 'vitest';
import { formatMoney, toCents, type DslContext } from './context';

export class Balances {
  constructor(private readonly ctx: DslContext) {}

  /** Signed amounts: +60 means owed 60.00, −30 means owes 30.00. Members not listed are not checked; a member the system reports no balance for counts as 0.00. */
  async confirmBalances(group: string, expected: Record<string, number>) {
    const actual = await this.ctx.driver.balances(this.ctx.group(group).id);
    const byMember = new Map(actual.map((b) => [b.memberId, b.balanceCents]));
    const describe = (m: string, cents: number) => `${m}: ${formatMoney(cents, { signed: true })}`;
    const want = Object.entries(expected).map(([m, amount]) => describe(m, toCents(amount)));
    const got = Object.keys(expected).map((m) => describe(m, byMember.get(this.ctx.memberId(m)) ?? 0));
    expect(got, `balances in ${group}`).toEqual(want);
  }

  /** The complete list of suggested payments, in any order. */
  async confirmSuggestedPayments(group: string, expected: { from: string; to: string; amount: number }[]) {
    const actual = await this.ctx.driver.suggestedPayments(this.ctx.group(group).id);
    const line = (from: string, to: string, cents: number) => `${from} pays ${to} ${formatMoney(cents)}`;
    const got = actual.map((p) => line(this.ctx.memberAlias(p.from), this.ctx.memberAlias(p.to), p.amountCents)).sort();
    const want = expected.map((p) => line(p.from, p.to, toCents(p.amount))).sort();
    expect(got, `suggested payments in ${group}`).toEqual(want);
  }
}
