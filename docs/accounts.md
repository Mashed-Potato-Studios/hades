# Signing in to Hades

Hades uses [Charon](../charon/README.md) for accounts. For now the accounts server runs inside Hades on your
own computer, so signing in works for you alone. You can always choose **Work without an account**.

Once you are signed in, the account button at the top right also opens **Devices**, where you sign out other
sessions, and your team, where you make teams, invite people with a link that works once, and give them roles.
A teammate on another computer cannot reach the server inside your Hades. For that your team needs [a server of its own](server.md).

Google and GitHub only let registered apps sign people in, and only you can register one. You need at least
one of the two. GitHub is the quicker one.

Copy the addresses below exactly. `localhost` instead of `127.0.0.1` does not work.

## GitHub

1. Open <https://github.com/settings/developers>, then **OAuth Apps**, then **New OAuth App**.
2. Fill in:
   - Application name: `Hades`
   - Homepage URL: `http://127.0.0.1:4400`
   - Authorization callback URL: `http://127.0.0.1:4400/v1/answer/github`
3. Press **Register application**. Copy the **Client ID**.
4. Press **Generate a new client secret** and copy it. GitHub shows it only once.

## Google

1. Open <https://console.cloud.google.com/auth/clients> and choose or create a project.
2. If Google asks for a consent screen first, choose **External** and add your own address as a test user.
3. Create a client of the type **Web application**. A "Desktop app" client does not work here.
4. Under **Authorized redirect URIs** add `http://127.0.0.1:4400/v1/answer/google`.
5. Copy the **Client ID** and the **Client secret**.

## Give the keys to Hades

Hades shows **Sign in** on the first start. Until the keys are there, it explains what is missing and offers
**Work without an account**.

Run this in Terminal. It makes a file that only you can read, and opens it.

On a Mac:

    f="$HOME/Library/Application Support/Hades/accounts-keys.env"
    (umask 077 && touch "$f") && chmod 600 "$f" && open -e "$f"

On Linux (in the data folder `$XDG_DATA_HOME/hades`, or `~/.local/share/hades` when that is not set):

    d="${XDG_DATA_HOME:-$HOME/.local/share}/hades"
    mkdir -p "$d"
    f="$d/accounts-keys.env"
    (umask 077 && touch "$f") && chmod 600 "$f" && xdg-open "$f"

Put in the lines you have, then save:

    CHARON_GITHUB_ID=
    CHARON_GITHUB_SECRET=
    CHARON_GOOGLE_ID=
    CHARON_GOOGLE_SECRET=

Hades notices the file within a second and shows the buttons. If it is already running and you change the keys
later, open it again. Never put this file into Git or send it to anyone.

## What is kept where

| What | Where |
| --- | --- |
| Your session | This Mac's Keychain, under "Hades sign-in" |
| Your name, address and connected accounts | `accounts.db` in the Hades data folder. It holds fingerprints of sessions, made with the system's own SHA-256 (CommonCrypto on the Mac, OpenSSL on Linux), never the sessions themselves |
| The keys from Google and GitHub | `accounts-keys.env` in the same folder |
| What your computer is called | In the list of devices on the server you sign in to. Only you see it there |
| Your password | Nowhere. Only Google or GitHub ever sees it |
