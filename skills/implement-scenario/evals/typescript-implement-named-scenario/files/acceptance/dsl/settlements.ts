import { expect } from 'vitest';
import type { SettlementRejection, SettlementResult } from '../drivers';
import { toCents, type DslContext } from './context';

export class Settlements {
  private lastAttempt?: { from: string; to: string; result: SettlementResult };

  constructor(private readonly ctx: DslContext) {}

  /** Strict: fails the test if the settlement is rejected. */
  async recordSettlement(group: string, from: string, to: string, amount: number) {
    const result = await this.attemptRecordSettlement(group, from, to, amount);
    if (!result.ok) {
      throw new Error(`expected settlement from ${from} to ${to} in ${group} to be recorded, but it was rejected: ${result.reason}`);
    }
  }

  async attemptRecordSettlement(group: string, from: string, to: string, amount: number): Promise<SettlementResult> {
    const result = await this.ctx.driver.recordSettlement({
      groupId: this.ctx.group(group).id,
      from: this.ctx.memberId(from),
      to: this.ctx.memberId(to),
      amountCents: toCents(amount),
    });
    this.lastAttempt = { from, to, result };
    return result;
  }

  async confirmSettlementRejected(reason: SettlementRejection) {
    expect(this.lastAttempt, 'no settlement attempt was recorded in this test').toBeDefined();
    const { from, to, result } = this.lastAttempt!;
    expect(result, `settlement from ${from} to ${to}`).toEqual({ ok: false, reason });
  }
}
