import type { ExpenseSplittingDriver } from './driver';
import { PendingDriver } from './pending-driver';

export type * from './driver';
export { NotImplemented } from './pending-driver';

/** Picks the protocol driver from ACCEPTANCE_DRIVER (default: pending). */
export function createDriver(): ExpenseSplittingDriver {
  const kind = process.env.ACCEPTANCE_DRIVER ?? 'pending';
  switch (kind) {
    case 'pending':
      return new PendingDriver();
    // Later: case 'api': return new RestApiDriver(...); case 'web': return new WebUiDriver(...);
    default:
      throw new Error(`Unknown ACCEPTANCE_DRIVER: ${kind}`);
  }
}
