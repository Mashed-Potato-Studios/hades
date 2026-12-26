# Releases and updates

- **Date:** 2026-12-26
- **Status:** approved by the person on 2026-12-26
- **Replaces** "Version and updates" and the package lines for Mac and Linux in section 5 of `2026-12-25-hades-version-1-design.md`.
- **Works when** an invited person installs Hades from their link on a Mac and on Linux, and the next version arrives in it without another visit to the site.

## 1. Decided with the person

| Question | Answer |
|---|---|
| Who may download | Only people the person invites, until the outside security check |
| Who builds | GitHub builds and tests Linux, later Windows. The person's Mac builds and tests the Mac version, signs everything and uploads it |
| Where files live | Finished pages and files on Vercel, on the person's team (Pro plan). No server of ours |
| Website | Built with Blood, see its own spec |
| Windows | Over the coming months. Nightlies for Mac and Linux do not wait for it |

## 2. Versions and channels

- One file, `pkg/app/version.blood`, holds the version. The release program writes the nightly part into it in its own checkout, never in `main`.
- **Nightly:** `0.1.0-nightly.20261227`. The newest work. Two in a day end in `.2`, `.3`.
- **Preview:** `0.1.0`, `0.1.1`. The person names a nightly that works well. The same commit is built, tested and signed again with the plain version.
- Order is that of semantic versions, with one rule more: Hades never takes a version older than its own. `0.1.0-nightly.…` is older than `0.1.0`, so after a preview the number in `main` goes up.
- Settings has **About**: version, commit, channel, when it last looked for a new one. People start on Preview and can choose Nightly there.

## 3. The night

A program in Blood, `pkg/release`, started by macOS (`launchd`) at 03:00, or when the Mac wakes. It works in a checkout of its own, never in one that someone edits.

1. Fetch `main`. If the last nightly was made from the same commit, stop: nothing to do.
2. Check that 6 GB are free. If not, stop and say so.
3. Start the Linux build on GitHub for this commit. It runs type check, all tests, and builds x64 and ARM.
4. Meanwhile do the same on the Mac: type check, all tests, build.
5. Sign the Mac app with the person's Developer ID and the hardened runtime, make the `.dmg`, send it to Apple's check, wait, and staple the answer.
6. Fetch the Linux files from GitHub and compare their SHA-256 with the ones in the build's own log.
7. Start each built app once with an empty data folder and see that it says its version: the Mac's here, Linux's in the build on GitHub.
8. Write and sign `newest.json`, build the site, upload everything in one deployment, then open the public address and compare what arrives with what was sent.

**All or nothing.** When a step fails on either system, nothing is uploaded and yesterday's version stays. The person gets a notification on the Mac with the step and the last lines, and the full log is kept for 14 days. The same step is not tried again by itself, except sending to Apple and to Vercel: three times.

**A preview** is made by the same program: `release preview 0.1.0 COMMIT`. Nothing else differs.

**Kept:** the last 7 nightlies and all previews of the last 90 days stay on the site, so that a slow updater still finds its file. GitHub keeps its build files for 3 days, which stays inside the free storage.

## 4. The files

| System | File | Holds |
|---|---|---|
| Mac, Apple chip, macOS 15 | `Hades-VERSION.dmg` | The app and a shortcut to Applications |
| Mac, for updates | `Hades-VERSION-mac-arm64.tar.gz` | The same signed and stapled app |
| Linux x64 and ARM | `hades-VERSION-linux-ARCH.tar.gz` | The program, the drawing library `libwgpu_native.so`, icon, `hades.desktop`, `install.sh`, licences |

- `install.sh` needs no administrator. It puts Hades in `~/.local/share/hades-app/VERSION`, points `~/.local/bin/hades` at it, and adds the menu entry. It lists missing programs (`git`, `bubblewrap`, `passt`, `libsecret`) with the install line for Arch, Debian and Fedora, and installs none itself. `install.sh remove` takes Hades away and leaves the person's data.
- The data folder stays where it is: `~/Library/Application Support/Hades` and `~/.local/share/hades`.
- `newest.json`, one for each channel, holds: the format's number, channel, version, commit, date, the oldest version that can update to it, what is new in a few lines, and for each file its system, name, size and SHA-256. Beside it lies `newest.json.sig`.

## 5. Invites

- Each person gets a link, `https://SITE/i/SECRET/`, with 160 bits from the system's random source. The page shows the downloads for both systems.
- `invites.json` on the person's Mac holds secret, name or note, date, and channel. It is not in the repository. `release invite "Ada"` adds one and `release uninvite "Ada"` takes one away; both upload the site again without a new build.
- Every secret has its own folder with a page, `newest.json` and its signature. The large files lie once, in a folder whose name is 160 random bits for each version.
- Pages under `/i/` say `noindex` and `Referrer-Policy: no-referrer`, and are not in the site map. Vercel's protection for older deployments is on, because an older one still holds a link that was taken away.
- **Honest limits:** whoever has a link can use it until it is taken away, and somebody without one keeps the version they have. Nobody is counted.
- At first start Hades asks for the link. "Later" goes on without updates, and About asks again. The link is kept in the system's key store, never in a log or a problem report.

## 6. Updating

1. Hades looks at start and once a day, with the system's `curl`, over HTTPS, for the folder of the link and the chosen channel. It sends nothing about the person or the computer. It can be turned off in Settings.
2. It checks the signature of `newest.json` before it reads one field of it, with `rs256_ok` in `charon.crypto`, the system's own check.
3. A newer version is downloaded in the background into the data folder, at most the size named, and its SHA-256 is compared. On the Mac the app inside must also have the person's Developer ID and Apple's staple (`codesign --verify --strict`, `spctl`).
4. One quiet line: "Version 0.1.1 is ready" with **Restart to update** and **What is new**. Nothing opens over the person's work.
5. While an agent works the button says "Updates when the agents are done", and pressing it waits for them. Begun work is never cut off. Hades never restarts by itself.
6. On restart, a small helper waits until Hades has closed, puts the new version in place by renaming, and starts it. The version before stays beside it.
7. The new version writes "started" after its window has been drawn and its data opened. If that is missing after 30 seconds, or it ended, the helper puts the old version back, starts it, and Hades says so. That version is not offered again.
8. Before a version changes the form of the saved data it copies the data folder's database and settings. Going back uses that copy.

**When the program's folder cannot be written,** Hades says that the new version is ready and opens the person's link instead.

**Not in this step:** updates that hold only the difference, a program that works while Hades is closed, automatic restarts.

## 7. The signature

- One RSA key made for this only, in the Keychain of the person's Mac. The release program asks macOS to sign; the key itself never leaves.
- The app holds two public keys: the one in use and a spare. The spare's private half is made once, written to a USB stick by the person, and not kept on the Mac. If the Mac is lost, the next version is signed with the spare and names a new pair.
- **Without both keys nobody can be updated any more.** They would have to install by hand once. The release program reminds the person until the spare has been put away.
- Somebody who breaks into Vercel or GitHub cannot make a file that Hades takes. GitHub's Linux files are the exception to watch: they are signed on the Mac after they were built elsewhere. So the build on GitHub uses fixed versions of its tools by SHA, has no secrets, and runs only for commits on `main`.
- An old, correctly signed `newest.json` cannot bring back an old version, because Hades does not go backwards. It could hide a new one: About says when the newest file was made, and warns after 14 days.

## 8. What the person does once

- Apple: store the login for the check with `xcrun notarytool store-credentials`, typed by the person in their own terminal.
- Vercel: `vercel login`, by the person. The site is a project of its own.
- Put the spare key away.
- Say yes to merging the work into `main`, because nightlies are built from it.

## 9. Tests

- Plain functions, on every system: order of versions, reading `newest.json`, a wrong signature, a changed file, a size too large, an older version, a wrong system, the choice of folder.
- The whole way against a pretend site on this computer: from an old version to a new one, a new one that does not start, one that starts and dies, no space, no network, the network lost halfway, agents at work, a folder that cannot be written.
- The release program against stand-ins for Apple, GitHub and Vercel: each step failing once, and nothing uploaded.
- By hand: a new Mac user account and Omarchy, from the link to the second version.

## 10. Order

1. Version, About, and the Mac app as a real `.app` with an icon.
2. The release program for the Mac up to a signed and checked `.dmg`.
3. Linux build on GitHub, `install.sh`.
4. Signed `newest.json`, invites, upload to Vercel with a plain page.
5. Updating inside Hades, with going back.
6. The nightly at 03:00.

The website's design runs beside 1 to 3 and replaces the plain page.
