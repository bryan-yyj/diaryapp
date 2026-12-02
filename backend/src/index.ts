interface Env {
  ASSETS: Fetcher;
}

// At launch the Worker only serves the public support and privacy pages.
// The versioned /v1 sync API is added here once opt-in sync is built.
export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    return env.ASSETS.fetch(request);
  },
} satisfies ExportedHandler<Env>;
