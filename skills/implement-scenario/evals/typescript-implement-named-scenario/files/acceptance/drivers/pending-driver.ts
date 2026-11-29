import type { ExpenseSplittingDriver } from './driver';

export class NotImplemented extends Error {
  constructor(operation: string) {
    super(`Protocol driver not implemented yet: ${operation}`);
    this.name = 'NotImplemented';
  }
}

/** Placeholder until a real channel (web UI or REST API) has a driver. */
export class PendingDriver implements ExpenseSplittingDriver {
  async registerMember(): Promise<never> { throw new NotImplemented('registerMember'); }
  async createGroup(): Promise<never> { throw new NotImplemented('createGroup'); }
  async addExpense(): Promise<never> { throw new NotImplemented('addExpense'); }
  async recordSettlement(): Promise<never> { throw new NotImplemented('recordSettlement'); }
  async balances(): Promise<never> { throw new NotImplemented('balances'); }
  async suggestedPayments(): Promise<never> { throw new NotImplemented('suggestedPayments'); }
}
