# Services and models

An agent needs a model. A model comes from a **service**. You connect a service, add the few models you want from its
list (**My models**), and give each agent one of them. Both are in Settings.

The built-in harness uses these services and keys. The optional Codex CLI, OpenCode CLI and Pi CLI harnesses use their own login instead; see [harnesses.md](harnesses.md).

## Services, who pays and how to connect

| Service | Who pays | How to connect |
| --- | --- | --- |
| OpenRouter | Your OpenRouter credit | **Connect in browser**, or paste a key |
| ChatGPT plan | Your ChatGPT plan. The work counts toward its limits | **Continue with ChatGPT** and sign in in your browser |
| OpenCode, Go plan | Your Go plan | Paste your OpenCode key |
| OpenCode, pay as you go | Your OpenCode balance | Paste your OpenCode key |
| Claude | Claude API credit, paid to Anthropic | Paste an API key |
| Own server | Depends on the server | Give its address, and a key if it needs one |

An address starts with `https://`. Plain `http://` is only for a server on this computer. If your own server has no
list of models, you type the name of one it has.

The browser lists only models that can use tools, because an agent cannot work without them.

## Switching AI during a task

The AI chip at the left of the message box opens a picker for the open task. Choose **Built in**,
**Codex**, **OpenCode** or **Pi**, then **Per-teammate** or one model for every agent of that task, and an
effort that model takes. Built in lists My models and uses their saved service and key; the others list
what their own sign-in can use. Press **Use** to switch. Choices are kept with
the task in its log; Settings still sets the default harness and each teammate's model for new tasks.
A running task stops its current station and starts it again with the new AI; a paused task picks it up
when resumed or messaged. See [harnesses.md](harnesses.md) for the full behavior.

## Why a Claude plan does not work here

Anthropic does not let other apps offer a Claude.ai login or use a Claude Pro or Max plan. So Claude works in Hades
with an API key, or through OpenRouter or OpenCode.

## Where keys are kept

Keys and the ChatGPT sign-in are kept in this computer's key storage, under `hades`. They are never written to the
settings file or a log, and are never shown again. Choosing a model saves only its service, its identifier and its name.

## What Hades sends, and to whom

A service only receives its own key or sign-in.

| When | To | What is sent |
| --- | --- | --- |
| You connect OpenRouter in the browser | OpenRouter | A one-time code, traded for a key of your account |
| You paste a key | That service | The key, to see that it works |
| You sign in with ChatGPT | OpenAI | A sign-in in your browser, and a random name for this install of Hades |
| You open the list of models, or Settings | Each service whose models you chose, or whose list you open | Your key or sign-in, to ask for the list |
| You press **Check model** or **Continue** in setup | The model's service | One short request, which costs a few tokens |
| An agent works | The model's service | The task, the agent's instructions, what it read from your project and what its tools answered |

Requests name Hades as `hades/1.0`. OpenCode also gets a random ID for each task session.

## Signing out and disconnecting

In Settings, under **Services**:

- **Sign out** (ChatGPT) ends the session at OpenAI and then removes the sign-in from this computer. If OpenAI does not
  answer, Hades says so. Then also disconnect Hades in ChatGPT's settings.
- **Disconnect** removes the key from this computer. It does not delete the key at the service. To end it there too,
  delete it on the service's website.

Either way the service's models leave My models. If agents use them, Hades first asks and names those agents.
