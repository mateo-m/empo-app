import { bindings, defineConfig, defineWorker, exports } from "cf/config";

const api = defineWorker({
  name: "empo-api",
  entrypoint: "./dist/worker.js",
  compatibilityDate: "2026-10-01",
  // @sentry/cloudflare needs AsyncLocalStorage.
  compatibilityFlags: ["nodejs_compat"],
  domains: ["api.empo.mateo.sh"],
  workersDev: false,
  // The callback URL carries the Patreon sign-in code.
  observability: { enabled: true, redactQueryString: true, logs: { enabled: true } },
  env: {
    PATREON_CLIENT_ID: bindings.text("jHgBCgNa35QBdjlUQvWheyZHsl87QdFdkutGjEMTwizv4VeCIDE0NaFIpOmC7Tsw"),
    PATREON_CAMPAIGN_ID: bindings.text("17081057"),
    PATREON_OWNER_USER_ID: bindings.text("23419145"),
    PATREON_CLIENT_SECRET: bindings.secret(),
    // Ed25519 private key, PKCS8, base64.
    PASS_SIGNING_KEY: bindings.secret(),
    SENTRY_DSN: bindings.secret(),
    SESSIONS: bindings.durableObject({ worker: "empo-api", exportName: "PatreonSession" }),
    MEMBERS: bindings.durableObject({ worker: "empo-api", exportName: "PatreonMember" }),
  },
  exports: {
    PatreonSession: exports.durableObject({ storage: "sqlite" }),
    PatreonMember: exports.durableObject({ storage: "sqlite" }),
  },
});

const reports = defineWorker({
  name: "empo-reports",
  entrypoint: "./src/reports.ts",
  compatibilityDate: "2026-10-01",
  domains: ["reports.empo.mateo.sh"],
  workersDev: false,
  // An invocation log keeps the headers of the request, and they hold
  // the IP address of the device.
  observability: { enabled: true, logs: { enabled: true, invocationLogs: false } },
  env: {
    // The origin of the Rustrak server. It is not public.
    RUSTRAK_URL: bindings.secret(),
  },
});

export default defineConfig(({ mode }) => ({ worker: mode === "reports" ? reports : api }));
