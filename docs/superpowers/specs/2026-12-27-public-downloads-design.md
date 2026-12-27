# Public downloads: design and what is left

**Done on 2026-12-27: Hades 0.1.9 is online, built from `aa97ba8`, and everything is in `main`.** Steps 1 to 13 below are done. Still to check by hand: step 14 (a fresh install without a link on a Mac and on Linux) and step 15 (an installed 0.1.8 is offered 0.1.9).

What the release showed:

- Vercel says a site is online a moment before the public address shows it. The release program now allows 30 seconds for that.
- On Linux two tests of `pkg/release` fail, `release mac builds the given version` and `a nightly builds on both systems`. They need macOS and failed there before this work too.
- Two drawing tests with a time limit fail on Linux while the computer is busy, and pass when it is not.
- Do not run two `blood test` commands at once in one checkout on Linux. One of them can be refused.

The rest is the plan as it was written.

## Decided

- Anybody can download the newest preview for Mac and Linux from the website. Nobody has to be invited.
- Updates to previews arrive without a link.
- The invite code stays in the repository, because links may be used for something else later. What for is not decided.
- Hades will probably become open source at some point. That is not part of this work.

This replaces the "invite only" rule in `2026-12-26-releases-and-updates-design.md` and `2026-12-26-website-design.md`.

## How it works now

**Website** (`pkg/site`, `site/`)

- `/download/` lists the Mac image and the Linux archives, with the install steps. Every "Ask for an invite" button now leads there.
- `/ask/` redirects to `/download/`. The form (`pkg/site/ask.blood`) and its mail program (`site/ask.mjs`) are kept and tested, but are not put on the site.
- `/updates/` is never cached. `/downloads/` is cached for good, because a kept version never changes.
- Help, privacy and safety no longer say that an invite is needed.

**Release program** (`pkg/release`)

- `release upload` puts the newest preview in `/downloads/VERSION/`, and a signed list in `/updates/newest.json` with `newest.json.sig`.
- Invite pages in `/i/SECRET/` and their files in `/f/RANDOM/` are still made when there are invites. Versions up to 0.1.8 get their updates there.
- Nightly versions are never public.

**App** (`pkg/app/upgrade*.blood`)

- Previews are looked for at `https://hades-mps.vercel.app/updates/`, once a day and with **Look now**. The address is `HADES_SITE` in `upgrade_work.blood`. A test compares it with `site/settings.json`.
- Setup no longer asks for a link.
- Settings, About, asks for an invite link only when **Every night** is chosen. The link is tried against the nightly list before it is kept.
- `skip_link` stays in the settings so that saved settings still read. Nothing uses it.

## Tested on the Mac

- `pkg/app`: a full run had 1220 of 1221 pass. The one failure was a test window too short to reach the link field. After that fix the test passed by itself.
- `pkg/site` (49), `pkg/release` (78) and `pkg/update` (20) pass. `site/ask_test.mjs` passes (14).

Not done: a last full run of `pkg/app` after that fix, looking at the new screens and the download page, and any run on Linux.

## What is left

### On Linux

1. Check out the branch. Blood is 0.0.21. `scripts/linux-ready.sh` lists everything a build needs, but it installs through `apt` for Ubuntu 24.04. On Omarchy use the setup that is already in `~/hades-work`.
2. Run the tests: `blood test pkg/app`, `blood test pkg/site`, `blood test pkg/release`, `blood test pkg/update` and `node --test site/ask_test.mjs`. Write down any `pkg/release` test that fails only because it needs macOS.
3. Draw the two About screens and look at them: `scripts/shots.sh FOLDER upgrade-about upgrade-link`. The first has no link field. The second has it below the channels.
4. Write the site with sample files, `blood run hades.release.main -- site FOLDER --samples`, and look at `/`, `/download/`, `/help/` and an unknown address, wide and at phone width.
5. Read the whole change once more: `git diff main...blood-orca-coding-agent`.
6. Make it version 0.1.9: `VERSION` in `pkg/app/version.blood`, a new `site/new/0.1.9.md`, and the test in `pkg/site/read_tests.blood` that names 0.1.8.
7. Merge into `main` and push, when the owner says so.
8. Build Linux x64 and ARM with `scripts/build-linux.sh VERSION COMMIT DAY OUT` in Ubuntu 24.04, from the same commit the Mac will use. The desktop is x64. ARM is built on the same desktop in an emulated container (`podman run --arch arm64 docker.io/arm64v8/ubuntu:24.04`), which took about 20 minutes for 0.1.8.

### Only on the Mac

The key that signs updates, the Apple certificate and the kept versions are on the release Mac. The Linux desktop cannot publish.

9. Free disk space first. A release build and its tests need several GB, and the Mac had 3 GB left.
10. `release install`, because `pkg/release` changed.
11. `release mac 0.1.9`. Put the Mac and Linux files into one folder, then `release add 0.1.9 COMMIT FOLDER`. A kept version cannot get files later.
12. `release upload`, after the owner's yes.

### After the upload

13. Open `/download/` in a private window. Fetch each file and compare its SHA-256 with `/updates/newest.json`.
14. Install on a Mac and on Linux without any link. Setup must not ask for one, and **Look now** must say that this is the newest version.
15. Check that an installed 0.1.8 with an invite link is offered 0.1.9.

## Rules to keep

- **Do not upload this site before 0.1.9 is kept.** The newest kept preview becomes the public download. Version 0.1.8 still asks for an invite link in setup and never reads the public list, so people who download it would get no updates.
- Do not take the existing invites away until those people have 0.1.9. Their older versions know no other way to updates.
- Every upload needs a yes from the owner.
- The page lists only the files that were kept. Version 0.1.8 has Linux ARM as well as x64, so 0.1.9 needs both, or the ARM download and its updates disappear.

## Done when

- A stranger can download, install and later update Hades on a Mac and on Linux without a link.
- An installed 0.1.8 with a link reaches 0.1.9.
- No public page asks for an invite or names a nightly file.

## Open questions

- What the invite links should be used for next.
- Whether nightly versions should be public too.
- When Hades becomes open source, and whether downloads then move to GitHub.
