/**
 * Layer 3: protocol driver interface.
 *
 * System operations with concrete values. Channel-neutral: a web-UI driver and a
 * REST-API driver (both channels from the analysis) implement the same interface.
 * Amounts are integer cents. Drivers return plain data; the DSL decides pass/fail.
 */

export type MemberId = string;
export type GroupId = string;

export type ExpenseRejection = 'amountNotPositive' | 'notAMember';
export type SettlementRejection = 'exceedsDebt';

export type ExpenseResult = { ok: true } | { ok: false; reason: ExpenseRejection };
export type SettlementResult = { ok: true } | { ok: false; reason: SettlementRejection };

export interface NewExpense {
  groupId: GroupId;
  paidBy: MemberId;
  amountCents: number;
  participants: MemberId[];
  description: string;
}

export interface NewSettlement {
  groupId: GroupId;
  from: MemberId;
  to: MemberId;
  amountCents: number;
}

export interface MemberBalance {
  memberId: MemberId;
  /** Positive: the member is owed. Negative: the member owes. */
  balanceCents: number;
}

export interface Payment {
  from: MemberId;
  to: MemberId;
  amountCents: number;
}

export interface ExpenseSplittingDriver {
  /** Registers a user; `name` is already unique for this test run. */
  registerMember(name: string): Promise<MemberId>;
  createGroup(name: string, members: MemberId[]): Promise<GroupId>;
  addExpense(expense: NewExpense): Promise<ExpenseResult>;
  recordSettlement(settlement: NewSettlement): Promise<SettlementResult>;
  balances(groupId: GroupId): Promise<MemberBalance[]>;
  suggestedPayments(groupId: GroupId): Promise<Payment[]>;
}
