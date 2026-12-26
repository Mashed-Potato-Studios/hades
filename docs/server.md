# A Hades server for your team

People on different computers need one server that all of them can reach. For now it holds accounts, teams and
invites. Working alone needs none of this.

> **Nobody outside the project has reviewed its security yet.** Until that has happened, let in only people you
> know. The list in `people.txt` does that.

## What you need

- A computer on the internet with Debian 13, a public address, and ports 80 and 443 open. The
  smallest that is offered will do: the server and Caddy together used under 100 MB of memory in our trials.
- A name for it, such as `team.example.com`, whose DNS entry points to that computer.
- GitHub or Google, or both, registered for that name.

## GitHub and Google

Do as in [accounts.md](accounts.md), with these addresses. GitHub allows one address for each app, so make a new
OAuth app instead of changing the one for `127.0.0.1`.

| Provider | Address it may send people back to |
| --- | --- |
| GitHub | `https://team.example.com/v1/answer/github` |
| Google | `https://team.example.com/v1/answer/google` |

While Google's consent screen is in testing, only the test users you add there can sign in.

## Install

On your own computer, from the Hades repository:

    scripts/build-server.sh x64 build       # arm64 for an ARM computer
    scp build/hades-server-x64.tar.gz YOU@team.example.com:

On the server:

    tar xzf hades-server-x64.tar.gz && cd hades-server-x64
    sudo ./install.sh team.example.com
    sudo nano /var/lib/hades/keys.env       # the keys from GitHub and Google
    sudo nano /var/lib/hades/people.txt     # one email address on each line
    sudo ./install.sh team.example.com      # starts it and says so

Then every member opens **Settings** in Hades, types `https://team.example.com` under **Account server**, saves,
and signs in. One makes the team and sends the others an invite link.

The server contains OpenSSL's libcrypto, under the Apache 2.0 licence, for SHA-256, comparing secrets in
constant time and checking OpenAI's RSA signatures. The Mac app uses Apple's CommonCrypto and Security for the same
work.

## Look after it

| To | Do this |
| --- | --- |
| Update | Copy the new package over and run `install.sh` again. If the new program does not start, the old one goes on |
| Let someone in | Add a line to `people.txt`. No restart is needed |
| See what it says | `sudo journalctl -u hades-server` |
| Make a backup now | `sudo systemctl start hades-backup` |
| Go back to a day | `sudo hades-restore 2026-12-25`. What was there before is kept beside it |

Every night the databases are copied to `/var/backups/hades`, and the last 14 days are kept. **They are on the
same disk.** Turn on the daily backups of the company you rent from, or copy that folder somewhere else. The keys
are not in the backups.

Taking someone off `people.txt` does not end their account. Remove them from the team in Hades.

## What it knows

Names, email addresses, picture addresses, teams, and what each computer is called. It keeps fingerprints of
sessions, never the sessions themselves. Whoever runs the server can read all of this. It keeps no list of
visitors' addresses: they are counted in memory for ten minutes, for the limits.
