import { createAiSearchHandler, verifySupabaseUser } from "./handler.mjs";

const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
const publishableKeys = JSON.parse(Deno.env.get("SUPABASE_PUBLISHABLE_KEYS") ?? "{}");
const publicKey = publishableKeys.default ?? Deno.env.get("SUPABASE_ANON_KEY") ?? "";

Deno.serve(createAiSearchHandler({
  apiKey: Deno.env.get("OPENROUTER_API_KEY"),
  model: Deno.env.get("OPENROUTER_MODEL"),
  authenticate: (request: Request) => verifySupabaseUser(request, supabaseUrl, publicKey),
}));
