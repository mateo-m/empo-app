import { afterEach, beforeEach, expect, spyOn, test } from "bun:test";
import worker from "../src/reports";

const env = { RUSTRAK_URL: "https://rustrak.example.com" };
let answer: () => Response;
let sent: Request[];
let fetchSpy: ReturnType<typeof spyOn>;
let errorSpy: ReturnType<typeof spyOn>;

beforeEach(() => {
  sent = [];
  answer = () => Response.json({ id: "1" });
  fetchSpy = spyOn(globalThis, "fetch").mockImplementation((async (url: URL, init: RequestInit) => {
    sent.push(new Request(url, init));
    return answer();
  }) as unknown as typeof fetch);
  errorSpy = spyOn(console, "error").mockImplementation(() => {});
});

afterEach(() => {
  fetchSpy.mockRestore();
  errorSpy.mockRestore();
});

function report(path = "/api/empo-app/envelope/", init: RequestInit = {}) {
  return worker.fetch(
    new Request(`https://reports.empo.mateo.sh${path}`, {
      method: "POST",
      headers: {
        "content-type": "application/x-sentry-envelope",
        "content-encoding": "gzip",
        "user-agent": "sentry.cocoa/9.32.0",
        "x-sentry-auth": "Sentry sentry_key=key",
        "cf-connecting-ip": "203.0.113.7",
        "x-forwarded-for": "203.0.113.7",
        "x-real-ip": "203.0.113.7",
        "cf-ipcity": "Paris",
      },
      body: new Uint8Array([31, 139, 0, 255]),
      ...init,
    }),
    env,
  );
}

test("a report goes to Rustrak unchanged, without the address of the device", async () => {
  expect((await report()).status).toBe(200);
  expect(sent).toHaveLength(1);
  // A followed redirect would end at a sign-in page with a 200, and the SDK would delete the report.
  expect(sent[0]!.redirect).toBe("manual");
  expect(sent[0]!.url).toBe("https://rustrak.example.com/api/2/envelope/");
  expect(new Uint8Array(await sent[0]!.arrayBuffer())).toEqual(new Uint8Array([31, 139, 0, 255]));
  expect(Object.fromEntries(sent[0]!.headers)).toEqual({
    "content-type": "application/x-sentry-envelope",
    "content-encoding": "gzip",
    "user-agent": "sentry.cocoa/9.32.0",
    "x-sentry-auth": "Sentry sentry_key=key",
  });
});

test("only reports of the app go to Rustrak", async () => {
  for (const path of ["/", "/api/2/envelope/", "/api/empo-api/envelope/", "/api/projects", "/api/empo-app/envelope/../../projects", "//other.example.com/api/empo-app/envelope/"]) {
    expect((await report(path)).status).toBe(404);
  }
  expect((await report(undefined, { method: "GET", body: undefined })).status).toBe(405);
  expect(sent).toHaveLength(0);
});

test("an answer keeps the rate limit, and nothing that names the Rustrak server", async () => {
  answer = () =>
    new Response("rustrak.example.com is busy", {
      status: 429,
      headers: { "retry-after": "60", "x-sentry-rate-limits": "60::organization", server: "rustrak.example.com" },
    });
  const response = await report();
  expect(response.status).toBe(429);
  expect(await response.text()).toBe("");
  expect(Object.fromEntries(response.headers)).toEqual({
    "retry-after": "60",
    "x-sentry-rate-limits": "60::organization",
  });
});

test("a redirect or a failed call is a 502 that does not name the Rustrak server", async () => {
  const failures = [
    ...[302, 308].map((status) => () => new Response(null, { status, headers: { location: "https://rustrak.example.com/sign-in" } })),
    () => {
      throw new Error("rustrak.example.com did not answer");
    },
  ];
  for (const failure of failures) {
    answer = failure;
    const response = await report();
    expect(response.status).toBe(502);
    expect(await response.text()).toBe("");
    expect([...response.headers]).toEqual([]);
  }
});
