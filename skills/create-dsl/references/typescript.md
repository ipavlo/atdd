# TypeScript / JavaScript

Default runner: **Vitest**. If the project already uses Jest or `@playwright/test`, use that. Playwright Test has the same `test.extend` fixture API as below. With Jest, build the DSL in `beforeEach`.

## Layout

```
acceptance/
  specs/                 # layer 1: one file per capability
    login.spec.ts
    search.spec.ts
  dsl/                   # layer 2
    aliases.ts
    shop.ts
    catalog.ts
    index.ts             # createDsl() + Vitest fixtures
  drivers/               # layer 3: interface + pending impl + factory
    driver.ts
    pending-driver.ts
    index.ts
vitest.acceptance.config.ts
```

`package.json` script: `"test:acceptance": "vitest run --config vitest.acceptance.config.ts"`. Exclude `acceptance/**` from the unit-test config if it would otherwise pick these files up.

```ts
// vitest.acceptance.config.ts
import { defineConfig } from 'vitest/config';
export default defineConfig({ test: { include: ['acceptance/specs/**/*.spec.ts'] } });
```

Imports below are extensionless, which works with `"moduleResolution": "bundler"`. If the project uses `node16`/`nodenext`, write `./driver.js` and so on, matching the rest of the codebase.

## Aliases

```ts
// acceptance/dsl/aliases.ts
export class Aliases {
  private readonly suffix = Math.random().toString(36).slice(2, 7);
  private readonly toReal = new Map<string, string>();

  /** "alice" -> "alice-k3f9x" (stable within one test). */
  real(alias: string): string {
    let value = this.toReal.get(alias);
    if (!value) {
      value = `${alias}-${this.suffix}`;
      this.toReal.set(alias, value);
    }
    return value;
  }

  /** "alice-k3f9x" -> "alice"; undefined if it belongs to another test. */
  aliasOf(real: string): string | undefined {
    for (const [alias, value] of this.toReal) if (value === real) return alias;
    return undefined;
  }
}
```

The suffix keeps the alias as a prefix, so text search still matches: `"Dune-k3f9x"` contains "Dune". Checks over lists (search results) use `aliasOf` to **ignore items other tests created** on the shared system.

## Driver interface and pending driver

```ts
// acceptance/drivers/driver.ts
export type LoginResult = { ok: true } | { ok: false; reason: 'badCredentials' | 'locked' };

export interface ShopDriver {
  registerUser(username: string, password: string): Promise<void>;
  login(username: string, password: string): Promise<LoginResult>;
  addProduct(title: string, priceCents: number): Promise<void>;
  search(query: string): Promise<string[]>; // titles found
}
```

```ts
// acceptance/drivers/pending-driver.ts
import type { LoginResult, ShopDriver } from './driver';

export class NotImplemented extends Error {
  constructor(operation: string) {
    super(`Protocol driver not implemented yet: ${operation}`);
    this.name = 'NotImplemented';
  }
}

/** Real drivers extend this and override only what they implement so far. */
export class PendingDriver implements ShopDriver {
  async registerUser(_username: string, _password: string): Promise<void> { throw new NotImplemented('registerUser'); }
  async login(_username: string, _password: string): Promise<LoginResult> { throw new NotImplemented('login'); }
  async addProduct(_title: string, _priceCents: number): Promise<void> { throw new NotImplemented('addProduct'); }
  async search(_query: string): Promise<string[]> { throw new NotImplemented('search'); }
}
```

```ts
// acceptance/drivers/index.ts
import type { ShopDriver } from './driver';
import { PendingDriver } from './pending-driver';

export function createDriver(): ShopDriver {
  // Real drivers read ACCEPTANCE_TARGET_URL: set, they talk to that deployed system (CONTRACT §9).
  const kind = process.env.ACCEPTANCE_DRIVER ?? 'pending';
  switch (kind) {
    case 'pending': return new PendingDriver();
    default: throw new Error(`Unknown ACCEPTANCE_DRIVER: ${kind}`);
  }
}
```

## DSL

```ts
// acceptance/dsl/shop.ts
import { AssertionError } from 'node:assert';
import { expect } from 'vitest';
import type { LoginResult, ShopDriver } from '../drivers/driver';
import type { Aliases } from './aliases';

const DEFAULT_PASSWORD = 'Secret-123!';

export class Shop {
  private readonly passwords = new Map<string, string>();
  private lastLogin?: { user: string; result: LoginResult };

  constructor(private readonly driver: ShopDriver, private readonly aliases: Aliases) {}

  async registerUser(user: string, { password = DEFAULT_PASSWORD }: { password?: string } = {}) {
    this.passwords.set(user, password);
    await this.driver.registerUser(this.aliases.real(user), password);
  }

  /** Strict: fails the test if login is rejected. */
  async login(user: string, opts: { password?: string } = {}) {
    const result = await this.attemptLogin(user, opts);
    if (!result.ok) throw new AssertionError({ message: `expected ${user} to log in, but was rejected: ${result.reason}` });
  }

  async attemptLogin(user: string, { password }: { password?: string } = {}) {
    const pw = password ?? this.passwords.get(user) ?? DEFAULT_PASSWORD;
    const result = await this.driver.login(this.aliases.real(user), pw);
    this.lastLogin = { user, result };
    return result;
  }

  async confirmLoginRejected(user: string, reason: 'badCredentials' | 'locked' = 'badCredentials') {
    expect(this.lastLogin?.user, 'no login attempt recorded for this user').toBe(user);
    expect(this.lastLogin?.result, `login of ${user}`).toEqual({ ok: false, reason });
  }
}
```

```ts
// acceptance/dsl/catalog.ts
import { expect } from 'vitest';
import type { ShopDriver } from '../drivers/driver';
import type { Aliases } from './aliases';

export class Catalog {
  private lastResults: string[] = [];
  constructor(private readonly driver: ShopDriver, private readonly aliases: Aliases) {}

  async addProduct(title: string, { price = 9.99 }: { price?: number } = {}) {
    await this.driver.addProduct(this.aliases.real(title), Math.round(price * 100));
  }

  async search(query: string) {
    this.lastResults = await this.driver.search(query);
  }

  /** Compares only products created by this test. */
  async confirmResults(expectedTitles: string[]) {
    const mine = this.lastResults.map((t) => this.aliases.aliasOf(t)).filter((t): t is string => !!t);
    expect(mine.sort(), 'search results').toEqual([...expectedTitles].sort());
  }
}
```

```ts
// acceptance/dsl/index.ts
import { test as base } from 'vitest';
import { createDriver } from '../drivers';
import { Aliases } from './aliases';
import { Catalog } from './catalog';
import { Shop } from './shop';

export function createDsl() {
  const driver = createDriver();
  const aliases = new Aliases();
  return { shop: new Shop(driver, aliases), catalog: new Catalog(driver, aliases) };
}

type Dsl = ReturnType<typeof createDsl>;

export const test = base.extend<{ dsl: Dsl; shop: Dsl['shop']; catalog: Dsl['catalog'] }>({
  dsl: async ({}, use) => { await use(createDsl()); },
  shop: async ({ dsl }, use) => { await use(dsl.shop); },
  catalog: async ({ dsl }, use) => { await use(dsl.catalog); },
});
export { describe } from 'vitest';
```

## Tests

```ts
// acceptance/specs/search.spec.ts
import { describe, test } from '../dsl';

describe('C2 Search the catalog', () => {
  test('R3.E1 search matches titles case-insensitively', async ({ catalog }) => {
    await catalog.addProduct('Dune');
    await catalog.addProduct('Dune Messiah');
    await catalog.addProduct('Emma');

    await catalog.search('dune');

    await catalog.confirmResults(['Dune', 'Dune Messiah']);
  });
});
```

```ts
// acceptance/specs/login.spec.ts
import { describe, test } from '../dsl';

describe('C1 Log in', () => {
  test('R1.E2 wrong password is rejected', async ({ shop }) => {
    await shop.registerUser('alice');

    await shop.attemptLogin('alice', { password: 'wrong' });

    await shop.confirmLoginRejected('alice', 'badCredentials');
  });
});
```

Expected first run: every test fails with `NotImplemented: Protocol driver not implemented yet: ...`.
