import { defineConfig } from "vitest/config";

// Vitest: reglas puras (tests/*.test.ts). Las pruebas de componentes (tests/componentes, .tsx) corren con Jest + jest-expo.
export default defineConfig({
  test: { include: ["tests/*.test.ts"] },
});
