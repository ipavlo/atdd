import { defineConfig } from 'vitest/config';

// Acceptance tests: run with `npm run test:acceptance`. Pick the protocol driver with ACCEPTANCE_DRIVER.
export default defineConfig({ test: { include: ['acceptance/specs/**/*.spec.ts'] } });
