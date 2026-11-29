import { test as base } from 'vitest';
import { createDriver } from '../drivers';
import { Balances } from './balances';
import { DslContext } from './context';
import { Expenses } from './expenses';
import { Groups } from './groups';
import { Settlements } from './settlements';

export function createDsl() {
  const ctx = new DslContext(createDriver());
  return {
    groups: new Groups(ctx),
    expenses: new Expenses(ctx),
    balances: new Balances(ctx),
    settlements: new Settlements(ctx),
  };
}

type Dsl = ReturnType<typeof createDsl>;

export const test = base.extend<{
  dsl: Dsl;
  groups: Dsl['groups'];
  expenses: Dsl['expenses'];
  balances: Dsl['balances'];
  settlements: Dsl['settlements'];
}>({
  dsl: async ({}, use) => { await use(createDsl()); },
  groups: async ({ dsl }, use) => { await use(dsl.groups); },
  expenses: async ({ dsl }, use) => { await use(dsl.expenses); },
  balances: async ({ dsl }, use) => { await use(dsl.balances); },
  settlements: async ({ dsl }, use) => { await use(dsl.settlements); },
});

export { describe } from 'vitest';
