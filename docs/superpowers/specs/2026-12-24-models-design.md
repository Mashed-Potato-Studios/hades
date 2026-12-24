# Connecting and choosing models

**Date:** 2026-12-24. **Status:** design. The person approved the picture of the screens. The parts are being built.

## 1. What a person gets

1. They connect one or more **services**: OpenRouter, their ChatGPT plan, OpenCode, Claude, or a server of their own.
2. They browse each service's own list and add the few models they want. Those are **My models**. Nobody types a model's name, unless their own server has no list.
3. Each agent (Planner, Builder, Reviewer) picks from My models only.

Nothing in Hades shows all of OpenRouter's 489 models outside the browser that is made for them.

## 2. Services

| Service | How it is connected | Who pays | List | Requests |
|---|---|---|---|---|
| OpenRouter | **Connect in browser**, or paste a key | OpenRouter credit | `GET https://openrouter.ai/api/v1/models` | `/chat/completions` |
| ChatGPT plan | **Continue with ChatGPT** | The person's ChatGPT plan | `GET https://api.openai.com/v1/models` with the person's token | `https://api.openai.com/v1/responses` |
| OpenCode Go | Paste a key | The Go plan | `GET https://opencode.ai/inference/go/v1/models` | `https://opencode.ai/inference/go/openai/v1/chat/completions` |
| OpenCode pay as you go | Paste a key | OpenCode balance | `GET https://opencode.ai/inference/v1/models` | `https://opencode.ai/inference/openai/v1/chat/completions` |
| Claude | Paste a key | Claude API credit | `GET https://api.anthropic.com/v1/models?limit=1000` | `/v1/messages` |
| Own server | Address, and a key if it needs one | Depends | `GET {address}/models`, otherwise the name is typed | `/chat/completions` |

A server's key goes only to that server. The existing checks on addresses and key prefixes stay.

### OpenRouter
The browser way needs no registration. Hades opens `https://openrouter.ai/auth` with a PKCE challenge and gets a key that belongs to the person's account. The callback is `http://localhost:PORT/`, the only form OpenRouter documents for local apps, and the listener itself is on 127.0.0.1. A pasted key is checked with `GET https://openrouter.ai/api/v1/key`, because the list answers without any key.

### ChatGPT plan
OpenAI offers this for open-source and locally run apps, and calls it a preview. No client has to be registered by hand: the first sign-in uses `client_id=dynamic_agent_client` and brings back an ID for this person and workspace.

- One random `urn:uuid:` host ID per install, kept for good.
- Address `https://auth.openai.com/api/accounts/authorize`, callback `http://127.0.0.1:PORT/auth/callback`, scopes `openid profile email offline_access resource.invoke chatgpt.tokens.use.direct`, `resource=https://api.openai.com/v1`, fresh `state`, `nonce` and PKCE secret each time.
- The identity token's RS256 signature is checked against OpenAI's published keys, and so are issuer, audience, end and nonce. Without the scope `chatgpt.tokens.use.direct` the plan is not used, and Hades says so.
- An access token lasts one hour. It is renewed five minutes before its end. The renewal token changes every time, so the new pair is stored before it is used, and only one thread renews.
- A person who signs in again with the same account keeps its client ID. One ChatGPT account at a time.
- **Sign out** ends the session at OpenAI, then forgets the tokens. If OpenAI cannot be told, Hades says so.
- Shown in the app, as OpenAI asks: once, "You're using your ChatGPT plan", then "Using ChatGPT plan" beside such a model, with **Manage usage** (`https://chatgpt.com/settings/usage`). At a limit the task is paused with those words. Hades never moves on to a paid service by itself.

If Hades is ever sold or hosted, OpenAI wants to be asked first through its interest form.

### OpenCode
Requests carry Hades' own name (`User-Agent: hades/1.0`) and `x-opencode-session`, one random ID per task session, as OpenCode asks of other agents. Free models work only in OpenCode itself, so they are not listed.

### Claude
Anthropic does not let other apps offer a Claude.ai login or send requests on someone's Claude plan. So in Hades' own agents Claude works with an API key, or through OpenRouter or OpenCode.

What Anthropic does allow is that a person signs in to the **unmodified Claude Code program** themselves, also when another product runs it. Section 7 describes that as a later step.

## 3. The model browser

- Only models that can use tools and write text. Without tools an agent cannot work.
- Left out: batch, TEE and free variants with a `:`, names that begin with `~`, and models that end within 30 days. For OpenRouter this leaves about 280 of 489.
- One row per model: name, maker, memory ("1M"), price in and out per million tokens, and **Add** or **Added**. A plan's models show "In your plan" instead of a price.
- Search by name or maker, and buttons for the makers. Newest first. At most 60 rows are drawn, with "Search to see more".
- The list is fetched when the browser opens, and kept in memory while Hades runs. Prices are never saved: they change.
- States: loading, no answer (Try again), nothing found, not connected.

## 4. What is saved

`Config` gets `models: Vec<PickedModel> = []`, with `PickedModel { provider, id, name }`. Older settings load: every model an agent uses is added to My models once.
Removing a model that an agent uses asks for another one first. Removing a service removes its models, and says which agents have none now.
Keys and tokens stay in the system's key storage, never in the settings file. The ChatGPT record is one entry named `chatgpt`. The Windows storage takes 2,560 bytes per entry, so the record must be split there when Hades is ported.

## 5. Screens

**Setup, "Connect a model".** Service buttons, then only what that service needs. After connecting, the browser opens in the same place. The first model added goes to all three agents. **Continue** tests it with one short request.

**Settings, "Models".** Three parts in this order:
1. *My models*: a row each, with service, and **Remove**. **Add models** opens the browser.
2. *Agents*: Planner, Builder and Reviewer, each with a button that shows its model and opens a menu of My models, and the extra instructions as now.
3. *Services*: a card per service with its state (Connected, Signed in as …, No key), and the fields as now. The internal name of a service is no longer shown or typed.

Black, greys and white. Red only for the one main button and for problems. No Mac words.

## 6. Parts

| Part | Package | Does |
|---|---|---|
| Responses API | `hades.engine` | `Api.Responses`: writes requests and reads streams. Tools travel in one namespace, `hades`, because the plan's route accepts no loose ones. `store: false`, whole history each time, every output item sent back unchanged |
| Catalog | `hades.connect` (new) | Fetches and reads the five kinds of list into one `Listed` |
| Sign-ins | `hades.connect` | The browser door, OpenRouter, ChatGPT: signing in, renewing, signing out, checking the identity token |
| Screens | `hades.app` | Settings, setup, browser, menus, and its threads |

`hades.connect` uses `charon.curl`, `charon.core` and `charon.client`'s `Browser`. The engine does not know it.

**Threads.** Waiting for the browser would hold up the desk, so a sign-in has its own thread with Cancel and a limit of ten minutes. Renewing happens in the line thread just before each request, through the service `Pass`, so there is one renewer.

**Errors.** `subscription_sharing_usage_limit_exceeded` is not tried again. `invalid_grant` or a used renewal token means "Sign in to ChatGPT again". Network trouble never deletes a token. Every message goes through the filter that removes keys, and tokens are added to it.

## 7. Later: other agents at a station

A station could be worked by a program the person has installed and signed in to: **Claude Code** first, then Codex and OpenCode. Hades would start it unmodified in the task's worktree and read its events. This is the only allowed way to a Claude plan. It is another kind of agent, with its own tools and its own safety rules, so it gets its own design.
Before it can ship, whoever publishes Hades must accept Anthropic's Commercial Terms. Hades may say that it runs Claude Code, but not use Anthropic's name or logo as its own.

The person wants this step (2026-12-24). Whether Hades becomes open source is not decided. It matters here and for the ChatGPT plan, which OpenAI offers to open-source and locally run apps.

## 8. Not now

Reasoning effort per model, spending totals, fallback models, several ChatGPT accounts, image input.

## 9. Tests

- Lists: a small saved piece of each real answer, broken JSON, missing fields, an empty list, prices of zero.
- Responses: text, tools, reasoning sent back, cut off, refused, failed, limit reached, an early end.
- Sign-ins against a pretend OpenAI and OpenRouter on this computer: success, refused, wrong state, wrong nonce, wrong signature, plan not allowed, a client ID that changed, renewal, used renewal token, sign-out without an answer.
- Screens: every state in section 3, keyboard, and screen reader names. Pictures of all of them.
- No test calls a real service. The first real connection is made by the person.

## 10. Sources

- https://openrouter.ai/docs/guides/overview/auth/oauth and https://openrouter.ai/api/v1/models
- https://developers.openai.com/siwc/token-sharing-open-source (with its pages on sign-in, inference, sessions, errors and limits)
- https://code.claude.com/docs/en/legal-and-compliance and https://support.claude.com/en/articles/15036540-use-the-claude-agent-sdk-with-your-claude-plan
- https://opencode.ai/docs/console/go and https://opencode.ai/docs/console/api/inference
