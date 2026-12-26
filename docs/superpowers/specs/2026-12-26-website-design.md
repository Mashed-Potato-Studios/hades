# The website

- **Date:** 2026-12-26
- **Status:** look approved by the person on 2026-12-26; this text waits for their review
- **Belongs to** `2026-12-26-releases-and-updates-design.md`, which says how files, invites and updates work.
- **Works when** a stranger understands in one minute what Hades does and can ask for an invite, and an invited person gets from their link to a running Hades without help.

The approved drawings are in `2026-12-26-website/`: `front.html` and `invite.html` (the source, with sample words), `front-wide.png`, `invite-wide.png` and `phone.png`. Where this text and the drawings differ, this text counts.

## 1. The idea

The page is the line. A task runs down the front page through the same six stations as in the app, with the same faces and the same words. The headline, "Nothing merges without you", ends in a red full stop, and the line starts there. Tests fail once, and a red loop leads back to Build, because that is what happens in real work.

## 2. Look

- **Colours:** black `#000`, writing `#f2f2f2`, quiet `#9a9a9a`, lines `#2b2b2b`, raised `#242424`, red `#dc2626`, bright red `#ff4a43`. Red only where a person decides or something failed, and on the one main button.
- **Typefaces:** those of the app, from `pkg/app/fonts`: Barlow Condensed for headings, Inter for text, JetBrains Mono for code. About 200 KB together, served by the site itself.
- **Mark:** a grey line that ends in a red ring. The same drawing becomes the app's icon and the small picture in the browser's tab.
- **Movement:** only the line fills as one scrolls, and not when the person's system asks for less movement.
- **Small windows:** below 680 points the line moves to the left edge and everything stands in one column.
- One dark look. No second, light one.

## 3. Pages

| Address | Holds | Who finds it |
|---|---|---|
| `/` | Front page | Everyone |
| `/new/` | What is new, all previews, newest first | Everyone |
| `/help/` | Install, first start, models, what to do when something fails, how to remove Hades | Everyone |
| `/safety/` | What an agent can and cannot do on each system, what has not been checked, how to report a hole | Everyone |
| `/privacy/` | What Hades sends and to whom, what the site and Vercel see | Everyone |
| `/licences/` | Licences of everything that ships with Hades and of the typefaces | Everyone |
| `/i/SECRET/` | The invite: name, downloads, install, the link to paste, what is new | Only who has the link |
| `/404.html` | "This page does not exist", with a way to the front page | Everyone |

The front page is public and names no download. Without an invite there is only **Ask for an invite**, which leads to `/ask/`: an email address, an optional line about what the person wants to build, and a button. A small program at Vercel (`site/ask.mjs`, the only part of the site that is not a finished page) passes the request to the public address through Resend, and a reply goes to the person. The page also names the public address for people who prefer to write. Decided on 2026-12-26.

**An invite that was taken away** leads to the same page as any wrong address. Below it stands one line for everyone: "Did you follow an invite? It may have ended. Ask for a new one."

**The invite page** marks the button that fits the visitor's system as the main one with a few lines of script. Without script, all three look the same and work. It shows version, date and real file sizes. `noindex`, no referrer, and not in the site map.

## 4. Words

- Plain English, short, for people who may not be programmers. No Mac words on lines that hold for every system.
- **Every claim must be true in the version it stands beside.** Checked in the code on 2026-12-26: an agent cannot approve its own work, network access is allowed for one shown command at a time, five services can be connected. Before each preview the person and I go through the front page and `/safety/` line by line.
- Where the systems differ, `/safety/` says so. Until the outside check is done, the front page says that nobody outside has checked the protection.
- The line about models becomes: "Connect OpenRouter, a ChatGPT plan, OpenCode, Claude with an API key, or a server of your own. You pay them, not us." A Claude plan does not work in other apps, and the site must not suggest it.
- "For Mac and Linux. Windows is being built." stays until it is not true any more.
- Nothing about the price of Hades, or about open source, until the person has decided.
- The sample task on the front page is the one from the app's own pictures. The window picture is drawn by `hades.app.gallery` for each preview, so it always shows the real app.

## 5. How it is made

- **`pkg/site`**, a Blood program without a window. One function takes what is known (version, dates, file names and sizes, invites, the contact address, the texts) and gives back a list of files. It reads no clock and no network, so the same input gives the same bytes. `pkg/release` calls it. `blood run hades.site.main -- FOLDER` writes the site with made-up invites, to look at it on this computer.
- Pages are built with Blood's `http.HtmlBuf`, which escapes everything that is put in. A name such as `<Ada>` shows as written.
- One file each for the shared top and foot, the front page, the invite page, and the text pages. One style sheet and one small script, both served by the site.
- Long texts are Markdown files in `site/`: `help.md`, `safety.md`, `privacy.md`, and `new/VERSION.md` for each preview. `docs/models.md` stays the source for the part about services. The licences come from the files in the repository.
- `new/VERSION.md` is also what Hades shows under **What is new** and what `newest.json` holds. It is written once.
- A nightly's "what is new" is the list of commit titles of type `feat` and `fix` since the last one, only on invite pages with the Nightly channel.
- **Contact address:** in `site/settings.json`. The program refuses to build for upload while it is empty. The person gives it; it is never their private one.

## 6. Safe and private

- No cookies, no counting, no outside scripts, typefaces or pictures. Vercel's own analytics stay off.
- `vercel.json`, written by the same program, sets: `Content-Security-Policy: default-src 'none'; style-src 'self'; script-src 'self'; font-src 'self'; img-src 'self'; base-uri 'none'; form-action 'self'; frame-ancestors 'none'`, `X-Content-Type-Options: nosniff`, `Referrer-Policy: no-referrer`, `X-Robots-Tag: noindex` for `/i/` and the folder with the files, and no caching for `/i/`.
- `/privacy/` says honestly that Vercel, as the host, sees internet addresses and the pages asked for, as every host does, and links to its rules.
- No page, header or file holds the person's name, private address or computer name. A test looks for them in the finished files; the words to look for come from the Mac's own settings and are not in the repository.
- The secret of an invite stands only in its own page and folder. It is not in a log, a public page or another person's page.

## 7. For everyone

Real headings in order, one `main`, pictures described or marked as decoration, everything reachable with the keyboard and with a visible ring, writing with at least 4.5 to 1 contrast, buttons at least 44 points high on a phone, and readable at 200 % size. The front page stays under 1 MB, and its writing shows before the pictures arrive.

## 8. Tests

- **In Blood:** the same input gives the same files; every link inside the site leads to a file that exists; every name and text is escaped; a secret stands only in its own folder; no address outside the site except the ones on a short list; an empty contact address stops the build; `vercel.json` holds each header.
- **In a browser,** on the finished folder served on this computer: front, invite and one text page at 390, 768 and 1440 points; no sideways scrolling; no message in the console; keyboard from top to bottom; without script; with less movement; Chrome and Safari, and Firefox on Omarchy.
- **After upload:** the release program opens the public address and compares what arrives, including the headers.

## 9. Order

1. `pkg/site` with top, foot, style sheet, front page, the page for wrong addresses, and its tests.
2. Invite page and the text pages.
3. The mark as app icon and tab picture. The Mac app of the release plan needs it first, so this can go ahead of 1.
4. `vercel.json`, checks in browsers, first upload with one invite for the person. It is uploaded only after the person has said yes.

**Not in this step:** an address of its own (the site starts on `vercel.app`), a newsletter, other languages, a blog, a try-out in the browser.

## 10. What the person gives

- A public email address for **Ask for an invite**.
- `vercel login`, typed by the person.
- A yes before the first upload, because the front page is then public.
