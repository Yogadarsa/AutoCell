import { strict as assert } from "node:assert";
import { test } from "node:test";
import { createAiSearchHandler, verifySupabaseUser } from "./handler.mjs";

const request = (body, headers = {}) => new Request("http://localhost/ai-search", {
  method: "POST",
  headers: { "Content-Type": "application/json", ...headers },
  body: JSON.stringify(body),
});

test("unauthenticated searches never call OpenRouter", async () => {
  const search = createAiSearchHandler({
    apiKey: "test-secret",
    authenticate: async () => null,
    fetcher: async () => assert.fail("Provider was called"),
  });
  assert.equal((await search(request({ query: "BMW" }))).status, 401);
});

test("the proxy uses the server credential and returns validated filters", async () => {
  const search = createAiSearchHandler({
    apiKey: "test-secret",
    authenticate: async () => "signed-in-user",
    fetcher: async (url, options) => {
      assert.equal(url, "https://openrouter.ai/api/v1/chat/completions");
      assert.equal(options.headers.Authorization, "Bearer test-secret");
      assert.match(JSON.parse(options.body).model, /:free$/);
      return Response.json({
        choices: [{ message: { content: JSON.stringify({
          intent: "search",
          reply: "I'll look for a BMW.",
          filters: { brand: "bmw", maxPrice: 40_000, fuelType: "invented" },
        }) } }],
      });
    },
  });
  const response = await search(request({ query: "BMW under 40000", catalog: { brand: ["BMW"] } }));
  assert.equal(response.status, 200);
  const answer = await response.json();
  assert.deepEqual(answer.filters, { brand: "BMW", maxPrice: 40_000 });
  assert.equal(JSON.stringify(answer).includes("test-secret"), false);
});

test("the local proxy rejects requests from outside the development app", async () => {
  const search = createAiSearchHandler({
    apiKey: "test-secret",
    authenticate: async () => assert.fail("Request should have been rejected"),
    allowedOrigins: ["http://localhost:3000"],
  });
  const response = await search(request({ query: "BMW" }, { Origin: "https://other.example" }));
  assert.equal(response.status, 403);
});

test("Supabase authentication rejects anonymous users", async () => {
  const result = await verifySupabaseUser(
    request({}, { Authorization: "Bearer mock-jwt" }),
    "https://example.supabase.co",
    "publishable-mock",
    async (url, options) => {
      assert.equal(url, "https://example.supabase.co/auth/v1/user");
      assert.equal(options.headers.authorization, "Bearer mock-jwt");
      return Response.json({ id: "guest-id", is_anonymous: true });
    },
  );
  assert.equal(result, null);
});
