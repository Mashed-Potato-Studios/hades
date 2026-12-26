# Charon

A login kit for apps written in [Blood](https://github.com/anomalyco/blood): the screens, the client behind
them, and an accounts server you run yourself. People sign in with Google or GitHub in their own browser. Your
app never sees a password. They can make teams, invite others with a link that works once, give them roles, and
see and end their own devices. An invite link keeps its secret after the `#`, which a browser never sends, so
it stays out of requests, logs and any program that holds the port.

> **Before you use it for real accounts, have someone outside the project review its security.** Charon has
> its own tests and reviews, and nobody else has looked at it yet. For a server on the internet, see
> `docs/server.md` of Hades. Without one, a team only holds people who sign in on the same machine, or
> made-up ones.

## Try it

    blood build charon.example.server.main -o server && ./server
    blood build charon.example.app.main -o app && ./app        # in a second window

The example has made-up people, so there is nothing to register. The app keeps its session in your Keychain
under "Fernway sign-in".

On Linux the app needs `libsecret` with a key service such as `gnome-keyring` or `KeePassXC`, `xdg-utils`
for opening addresses and showing folders, and `wl-clipboard` on Wayland or `xclip` on X11 for the clipboard.

## Use it in your project

There is no package registry for Blood yet, so take it from Git:

    blood pkg add github:OWNER/charon@v0.1.0 --path charon.ui
    blood pkg add github:OWNER/charon@v0.1.0 --path charon.client
    blood pkg add github:OWNER/charon@v0.1.0 --path charon.server     # for the accounts server
    blood pkg add github:OWNER/charon@v0.1.0 --path charon.curl       # for the accounts server
    blood pkg add github:OWNER/charon@v0.1.0 --path charon.testing    # for the made-up people

Charon has no repository of its own yet, so replace `OWNER` once it does. Until then, copy this folder.

Copy the grants from `workspace.blood` into yours, and start from `example/app.blood` and
`example/server.blood`. In short:

1. Keep a `charon.client.Auth` in your state, and call `take_news` on every tick.
2. Run `charon.client.run` on a thread of its own. Only that thread ever holds the session.
3. Draw `charon.ui.sign_in` while `auth.user()` is empty. Afterwards draw `account_button`, and last
   `account_menu` and then `pages`, both in a stack as large as the window. `MenuLines { team: false }`
   leaves teams out of an app that wants none.
4. Pass every message from those screens to `auth.update`.
5. If the server runs inside your app, make a `charon.core.new_secret()` at each start and give it to both
   `Settings` as `key`. Then nothing else on the machine can start a sign-in.

Write `127.0.0.1` and never `localhost`, also when you register with a provider. Charon refuses `localhost`,
because another program can answer to it.

## The parts

| Package | What it does |
| --- | --- |
| `charon.core` | People, teams, roles, secrets and time limits. Plain rules |
| `charon.crypto` | SHA-256, comparing secrets and checking an RSA signature, done by the operating system: CommonCrypto and Security on the Mac, OpenSSL's libcrypto on Linux |
| `charon.api` | The calls between app and server, for both sides |
| `charon.curl` | Sends requests with the system's `curl`. No secret is ever in an argument |
| `charon.client` | The browser, the way back from it, the Keychain, the clipboard, and who is signed in |
| `charon.server` | Providers, sessions, devices, teams, invites, storage and limits |
| `charon.ui` | The screens |
| `charon.testing` | A pretend provider and a pretend browser for your own tests |

## Change it

| To change | Do this |
| --- | --- |
| Colours, type, corners | `charon.ui.Look { radius: 18.0, ..charon.ui.light() }` |
| Sentences | `charon.ui.Words { app: "Fernway", title: "Welcome back" }` |
| Screens | Draw your own from `Auth` and send `charon.client.Msg` |
| Database | Provide another `sql.Db` |
| Who may sign in | `OpenGate`, `PeopleFromFile`, or your own `charon.server.Gate` |
| Where provider keys are | `KeysFromEnv`, `KeysFromFile`, or your own `charon.server.Keys` |
| Where the session is kept | Another `ui.desktop.CredentialHost` |
| How an invite link is copied | Call `charon.client.work` with your own `charon.client.Clipboard` |
| Providers | Another `charon.server.Provider` in the settings |

## Real providers

Register the server yourself, with these addresses:

| Provider | Kind | Address it may send people back to |
| --- | --- | --- |
| Google | OAuth client, "Web application" | `http://127.0.0.1:4400/v1/answer/google` |
| GitHub | OAuth app | `http://127.0.0.1:4400/v1/answer/github` |

Put what you get into a file that only you can read (`chmod 600 keys.env`):

    CHARON_GOOGLE_ID=...
    CHARON_GOOGLE_SECRET=...
    CHARON_GITHUB_ID=...
    CHARON_GITHUB_SECRET=...

Then provide `charon.server.KeysFromFile("keys.env")` instead of `KeysFixed`. A provider without keys is left out.

## A server that others can reach

Give `Settings.address` an `https://` address, such as `https://team.example.com`, and put a web server in
front that does HTTPS and sets `X-Forwarded-For` itself. `docs/server.md` of Hades shows one. The accounts
server then limits each address, and asks before a sign-in on a page that shows `Settings.app` and the name of
the device asking.

## Check it

`./check.sh` copies Charon out of its surroundings, runs every test and builds the example. Then two made-up
people use the real programs: they sign in, one joins the other's team and is removed again. It uses ports 4400 and 4401 and opens no window.
