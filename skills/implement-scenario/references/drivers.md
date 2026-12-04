# Protocol driver patterns

## Contents
- Growing a real driver one scenario at a time
- In-process driver
- HTTP API driver
- UI driver
- Test-environment seams (clock, external services)
- Channel fidelity and storage
- Deployed target
- Waiting
- Selecting the driver

Examples use the shop domain and TypeScript from the `create-dsl` references. The shape is the same in every language.

## Growing a real driver one scenario at a time

Make the real driver **extend the pending driver** and override only the operations implemented so far. Unimplemented operations keep throwing the same not-implemented error, with no extra code, so every scenario not built yet still fails for the right reason.

```ts
// acceptance/drivers/api-driver.ts
export class ApiDriver extends PendingDriver implements ShopDriver {
  constructor(private readonly baseUrl: string) { super(); }

  override async registerUser(username: string, password: string) { /* real */ }
  override async login(username: string, password: string): Promise<LoginResult> { /* real */ }
  // addProduct, search: inherited, still throw NotImplemented
}
```

| Language | How to inherit the pending behavior |
|---|---|
| TypeScript, Java, Kotlin, C#, Python | subclass `PendingDriver` (make its methods `open` in Kotlin and `virtual` in C#) |
| Go | embed `drivers.Pending` in the struct and define only the implemented methods |
| Common Lisp | `(defclass api-driver (pending-driver) ...)` plus methods specialized on `api-driver` |

When every operation is implemented, drop the inheritance so the compiler checks the interface is complete.

## In-process driver

This driver calls the application layer directly, with no network. It's the fastest real driver, and the right first choice for a walking skeleton or when the system's main interface is a library or service layer.

```ts
export class InProcessDriver extends PendingDriver implements ShopDriver {
  private readonly app = createApp({ clock: this.clock, store: new InMemoryStore() });
  constructor(private readonly clock: FakeClock = new FakeClock()) { super(); }

  override async registerUser(username: string, password: string) {
    await this.app.users.register({ username, password });
  }

  override async login(username: string, password: string): Promise<LoginResult> {
    const outcome = await this.app.auth.login({ username, password });
    return outcome.ok ? { ok: true } : { ok: false, reason: outcome.error };
  }
}
```

- Build the app through the **same composition function** production uses (`createApp`), and pass fakes only through its official seams.
- Each test gets a fresh driver, and therefore a fresh app, from the fixture. Aliasing still matters, because the same tests will later run against a shared deployed system through the API driver.

## HTTP API driver

This driver talks to a running system over its public API. It runs the same tests against local, CI and staging environments.

```ts
override async login(username: string, password: string): Promise<LoginResult> {
  const res = await fetch(`${this.baseUrl}/sessions`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ username, password }),
  });
  if (res.status === 201) return { ok: true };
  if (res.status === 401) return { ok: false, reason: 'badCredentials' };
  if (res.status === 423) return { ok: false, reason: 'locked' };
  throw new Error(`login: unexpected ${res.status} ${await res.text()}`);
}
```

- The mapping between status codes and domain results lives **here**, and only here. Tests and DSL never see HTTP.
- An unexpected response is an error, not a rejection, so it surfaces as a broken system instead of a passing "rejected" check.
- Read the base URL from configuration (`ACCEPTANCE_TARGET_URL`). Start the system in the test command or a global setup if it isn't running already.

## UI driver

This driver uses a browser automation tool (Playwright, Selenium, Cypress-as-library). It's slowest, so keep the scenarios it runs to the ones where the UI itself matters, or run the whole suite on it less often.

- Encapsulate pages or components in small page objects inside the driver layer, and locate elements by role, label or test id, not by CSS structure.
- Wait for observable conditions, never for fixed durations.
- Results come back as the same plain data as from other drivers (`string[]` of titles, `LoginResult`), parsed from the page.

## Test-environment seams

Scenarios with clock control, notifications or external systems need **seams in production code**:

| Need | Production seam | In-process driver | Deployed system |
|---|---|---|---|
| Control "now" | inject a `Clock` interface (no direct `Date.now()` in domain code) | pass a `FakeClock` | a test-only clock endpoint enabled by config in test environments |
| Observe notifications | a `Notifier` port | pass a recording fake | a fake notifier service, or a test inbox the driver can query |
| External service (payments, maps) | a client interface | pass a stub | point config at a stub server |

Build the seam because a test needs it, the same as any other code. Never add `if (process.env.TEST)` branches to production logic. Configuration that chooses an implementation at the composition root is fine.

## Channel fidelity and storage

Rules are in CONTRACT §9. For drivers:

- A driver performs When and Then through the channel the actor uses (browser driver for a browser user, API driver for an API client). Seeding in Given may use a faster channel only if it yields the same precondition.
- No direct storage access in drivers or the DSL: no SQL, no reading files or tables to check a result. If a check needs data, read it through the real channel. Durability and storage probes are integration tests below acceptance.
- No internal fault injection from a driver.

## Deployed target

Every real driver reads `ACCEPTANCE_TARGET_URL` (fall back to `ACCEPTANCE_BASE_URL` for older setups). When set, the driver talks to that deployed system. Then it can't use in-process seams, so the clock and fakes go through test-only configuration of the deployed system. Use aliased unique data so tests don't collide on a shared system.

## Waiting

Wait for an event or an observable condition (a response, an element, a message in the inbox) with a bounded timeout. Never `sleep` for a fixed time.

## Selecting the driver

```ts
export function createDriver(): ShopDriver {
  switch (process.env.ACCEPTANCE_DRIVER ?? 'inprocess') {
    case 'pending': return new PendingDriver();
    case 'inprocess': return new InProcessDriver();
    case 'api': return new ApiDriver(process.env.ACCEPTANCE_TARGET_URL ?? 'http://localhost:3000');
    default: throw new Error(`Unknown ACCEPTANCE_DRIVER: ${process.env.ACCEPTANCE_DRIVER}`);
  }
}
```

Once a real driver exists, make it the default for the acceptance command, so `npm run test:acceptance` (or the equivalent) runs against real behavior, and add a variant per channel (`test:acceptance:api`).
