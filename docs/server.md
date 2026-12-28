# Hades and accounts

Hades signs people in directly with GitHub in the app, using GitHub's device flow. There is **no accounts
server to deploy** for the current GitHub-only sign-in.

- Sign-in setup is in [accounts.md](accounts.md).
- No OAuth callback URL, provider key file, `people.txt` gate, database backup or HTTPS server is needed for
  sign-in.
- The older Charon/Hades account server, teams and invites are not part of the current Hades flow.

If a future version needs shared accounts or teams, it will get a separate deployment guide then.
