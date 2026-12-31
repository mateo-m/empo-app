interface Env {
  RUSTRAK_URL: string;
}

// The app's DSN names its project. Rustrak takes the project's number,
// and 2 is empo-app there.
const path = "/api/empo-app/envelope/";
const rustrakPath = "/api/2/envelope/";

// The other headers hold the IP address and the location of the device.
const requestHeaders = ["content-type", "content-encoding", "user-agent", "x-sentry-auth"];
// The SDK reads these to wait before it sends more. The body and the
// other headers can hold the address of the Rustrak server.
const responseHeaders = ["retry-after", "x-sentry-rate-limits"];

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    if (new URL(request.url).pathname !== path) return new Response(null, { status: 404 });
    if (request.method !== "POST") return new Response(null, { status: 405, headers: { allow: "POST" } });
    try {
      const answer = await fetch(new URL(rustrakPath, env.RUSTRAK_URL), {
        method: "POST",
        headers: pick(request.headers, requestHeaders),
        body: request.body,
        redirect: "manual",
      });
      await answer.body?.cancel();
      // Rustrak does not redirect. Cloudflare Access does, to its sign-in page.
      if (answer.status >= 300 && answer.status < 400) throw new Error(`Rustrak redirected: ${answer.status}`);
      return new Response(null, { status: answer.status, headers: pick(answer.headers, responseHeaders) });
    } catch (error) {
      console.error(error);
      return new Response(null, { status: 502 });
    }
  },
};

function pick(headers: Headers, names: string[]): Headers {
  return new Headers(names.flatMap((name) => {
    const value = headers.get(name);
    return value === null ? [] : [[name, value] as [string, string]];
  }));
}
