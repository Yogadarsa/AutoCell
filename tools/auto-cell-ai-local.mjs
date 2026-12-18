import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import { Readable } from "node:stream";
import {
  createAiSearchHandler,
  verifySupabaseUser,
} from "../supabase/functions/ai-search/handler.mjs";

const config = JSON.parse(await readFile(new URL("../supabase.online.json", import.meta.url), "utf8"));
const publicKey = config.SUPABASE_PUBLISHABLE_KEY ?? config.SUPABASE_ANON_KEY;
const apiKey = process.env.OPENROUTER_API_KEY;
if (!apiKey) throw new Error("Set the local OpenRouter credential before starting AI search.");
const port = 3801;
const handler = createAiSearchHandler({
  apiKey,
  model: process.env.OPENROUTER_MODEL || undefined,
  authenticate: (request) => verifySupabaseUser(request, config.SUPABASE_URL, publicKey),
  allowedOrigins: ["http://localhost:3000", "http://127.0.0.1:3000"],
});

createServer(async (incoming, outgoing) => {
  if (incoming.url === "/health" && incoming.method === "GET") {
    outgoing.writeHead(200, { "Content-Type": "text/plain", "Cache-Control": "no-store" });
    outgoing.end("Auto Cell AI proxy is ready");
    return;
  }
  if (incoming.url !== "/ai-search") {
    outgoing.writeHead(404);
    outgoing.end();
    return;
  }
  try {
    const request = new Request(`http://127.0.0.1:${port}/ai-search`, {
      method: incoming.method,
      headers: incoming.headers,
      body: incoming.method === "POST" ? Readable.toWeb(incoming) : undefined,
      duplex: "half",
    });
    const result = await handler(request);
    outgoing.writeHead(result.status, Object.fromEntries(result.headers));
    outgoing.end(Buffer.from(await result.arrayBuffer()));
  } catch {
    outgoing.writeHead(500);
    outgoing.end();
  }
}).listen(port, "127.0.0.1", () => console.log(`Auto Cell AI proxy ready on 127.0.0.1:${port}`));
