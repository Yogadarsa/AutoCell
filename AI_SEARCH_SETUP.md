# Auto Cell AI search

Auto Cell can use OpenRouter to turn a vehicle request into filters. The app
applies those filters to the loaded inventory. Keyword search covers offline
demo mode, guests, and model errors. The search header identifies the mode
used for the most recent response.

## Run with the Windows development browser

In PowerShell in the project folder, start the AI server in one terminal:

```powershell
.\tools\Start-AutoCellAi.ps1
```

Open the existing **Auto Cell Online (Chrome)** launch configuration in VS
Code, or use another terminal:

```powershell
flutter run -d chrome --web-port=3000 --dart-define-from-file=supabase.online.json
```

Sign in and open **Ask Auto Cell AI**. Try “Find me an automatic BMW under
€40,000.” When the model responds, the header displays **OpenRouter AI**.
The local server listens on 127.0.0.1:3801 and accepts requests from the
development browser. It validates the user's Supabase session.

To save or rotate a local key, run the script with `-SetKey`. Windows encrypts
the key for the current Windows user in the ignored `.autocell-local` folder.
You can also supply `OPENROUTER_API_KEY` through the server process environment.

## Deploy for Android and hosted web builds

Use an authenticated Supabase CLI session with permission to deploy functions.
In the project's **Edge Functions → Secrets** page, save the OpenRouter key
as `OPENROUTER_API_KEY`. From the project folder, deploy:

```powershell
supabase functions deploy ai-search --project-ref ahpzrqxuqwnxythnjxas
```

The function verifies the user through Supabase Auth before calling OpenRouter.
The app invokes the function through its existing Supabase connection.
This deployment makes AI available to signed-in users on web and Android.

The default model is `liquid/lfm-3-1.7b:free`. To switch models, set
`OPENROUTER_MODEL` on the server to a supported free model. The handler accepts
only free model IDs. Model service limits can cause a search to use keyword
mode. Flutter builds use the Supabase public configuration. The OpenRouter
credential stays on the server. Write search terms without personal details.
The free Liquid endpoint may retain prompts and outputs for training.

## Checks

```powershell
node --test supabase/functions/ai-search/handler.test.mjs
flutter analyze --no-pub
flutter test --no-pub
```

See the [Supabase function secrets](https://supabase.com/docs/guides/functions/secrets)
and [function authentication](https://supabase.com/docs/guides/functions/auth)
guides and the [OpenRouter model details](https://openrouter.ai/liquid/lfm-3-1.7b%3Afree).
