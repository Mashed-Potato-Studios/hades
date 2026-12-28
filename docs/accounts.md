# Signing in to Hades

Hades signs in with GitHub. You do not need to register an OAuth app, create a keys file, or run an accounts
server. You can always choose **Work without an account**.

On the first start, Hades shows **Sign in with GitHub**. Choose it, copy the short code with **Copy code and
open GitHub**, and finish on GitHub. Hades waits for GitHub to confirm the sign-in. The same flow is available
later in **Settings → GitHub** whenever you want to connect GitHub for pull requests too.

Hades only asks GitHub who you are. It does not see or store a password. It uses the existing Hades GitHub App,
so your GitHub account's 2FA and organization policies still apply.

## What is kept where

| What | Where |
| --- | --- |
| Your GitHub access and refresh tokens | This computer's key storage, under Hades' GitHub account entry |
| Your name and avatar colour | This computer's Hades `settings.json` |
| Your projects, tasks and local keys | This computer's Hades data folder and database |
| Your GitHub password | Nowhere. Only GitHub sees it |

**Disconnect** in **Settings → GitHub** forgets the local GitHub tokens. You can also revoke Hades' access
from your GitHub account settings.

## Teams and other providers

The earlier Google/GitHub Charon account server, teams, invites and device list are not used by this version.
There is no Hades account server to deploy and no provider keys to put on your computer. If shared teams are
added later, they will need their own server or service; until then Hades works with GitHub locally and with
**Work without an account**.
