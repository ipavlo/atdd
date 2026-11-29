import { configDefaults, defineConfig } from 'vitest/config';

// Unit tests: acceptance specs are excluded and run via `npm run test:acceptance`.
export default defineConfig({ test: { exclude: [...configDefaults.exclude, 'acceptance/**'] } });
