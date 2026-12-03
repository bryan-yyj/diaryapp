interface Env {
  ASSETS: Fetcher;
}

// The public pages load nothing but their own stylesheet: no scripts, forms or third parties.
const SECURITY_HEADERS: Record<string, string> = {
  "Content-Security-Policy":
    "default-src 'none'; style-src 'self'; img-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
  "Strict-Transport-Security": "max-age=31536000; includeSubDomains",
  "X-Content-Type-Options": "nosniff",
  "X-Frame-Options": "DENY",
  "Referrer-Policy": "no-referrer",
  "Permissions-Policy": "camera=(), microphone=(), geolocation=(), payment=()",
  "Cross-Origin-Opener-Policy": "same-origin",
};

function secured(response: Response): Response {
  const copy = new Response(response.body, response);
  for (const [name, value] of Object.entries(SECURITY_HEADERS)) copy.headers.set(name, value);
  return copy;
}

// At launch the Worker only serves the public support and privacy pages.
// The versioned /v1 sync API is added here once opt-in sync is built.
export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);
    if (url.protocol === "http:" && url.hostname !== "localhost" && url.hostname !== "127.0.0.1") {
      url.protocol = "https:";
      return secured(Response.redirect(url.toString(), 301));
    }
    if (request.method !== "GET" && request.method !== "HEAD") {
      return secured(new Response("Method not allowed", { status: 405, headers: { Allow: "GET, HEAD" } }));
    }
    return secured(await env.ASSETS.fetch(request));
  },
} satisfies ExportedHandler<Env>;
