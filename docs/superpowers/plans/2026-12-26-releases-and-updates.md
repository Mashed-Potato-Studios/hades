# Releases and updates Implementation Plan

> **For agentic workers:** you get one task from this plan. Read "Global Constraints", "What was tried" and your own task. The design is `docs/superpowers/specs/2026-12-26-releases-and-updates-design.md` and is binding. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** An invited person installs Hades from their link on a Mac or on Linux, and the next version arrives inside it.

**Architecture:** `pkg/update` holds what the app and the release program must agree on: the order of versions and the form of `newest.json`. `pkg/release` is a Blood program without a window that builds, signs, checks and uploads; every outside program it runs is a path given as a value, so tests put small scripts in their place. The app gets a version, an About section and later the updater.

**Tech Stack:** Blood 0.0.21 with its packages `semver`, `tar`, `http`; the Mac's `codesign`, `notarytool`, `stapler`, `hdiutil`; `gh`; `vercel`.

## Global Constraints

- "Global Constraints" and "Lessons about Blood" of `2026-12-25-ai-team-step-1.md` hold here too, except the report's place: `/tmp/hades-release/NAME.report.md`.
- Never open, read or change `~/Library/Application Support/Hades`. The release program's own folder is `~/Library/Application Support/Hades Release`; tests use a temporary one.
- Never read a key or a password, and never write one into a file, a log or a message. No name, address or key of a person in the repository.
- A coding agent never signs, never sends anything to Apple, GitHub or Vercel, and never runs `vercel`, `gh` or `notarytool`. Tests use stand-ins. The reviewer runs the real ones.
- Program names are full paths (`/usr/bin/codesign`), because a program started by `launchd` has almost no `PATH`.
- A person's app is never overwritten in place: write beside it, then rename.
- Every text a person sees is plain English, in sentence case, and says what to do next.

## What was tried by hand, 2026-12-26

- `blood build hades.app.main.main --release` takes 16 s on the Mac and gives one 14 MB file for Apple chips, macOS 15 or newer, that uses only libraries of the system.
- As `Hades.app` with an `Info.plist`, the icon, the hardened runtime and a time stamp, `codesign --verify --strict` accepts it, no entitlement is needed, and it opens. `spctl` says "Unnotarized Developer ID", which only Apple's check can change.
- The `.dmg` (`-fs HFS+ -format ULFO`) and the `.tar.gz` are 6.8 MB each. After unpacking, the signature still holds. Without `COPYFILE_DISABLE=1`, `tar` adds files that break it.
- The person's Mac has two certificates named the same. One ends on 2027-02-01, the other on 2031-06-11. A name is therefore not enough to choose; use the certificate's hash.
- A data folder with a broken `settings.json` opens the window "Hades cannot start" before any key is asked for. With an empty folder Hades asks the key storage for the last account, and macOS may ask the person once for each new signer.
- On Linux, when only `libwgpu_native.a` is in the library folder, the drawing library goes into the program: one 13 MB file, no `.so` beside it. **This replaces the loose `libwgpu_native.so` in section 4 of the design.**
- That program asks for `libcrypto.so.4` on Arch. Debian, Ubuntu and Fedora may have only `libcrypto.so.3`. Task 6 solves it.
- A program needs at least the C library it was built with. Built on Arch it needs glibc 2.44, which hardly any other system has.

- The whole way to a finished download, by hand on 2026-12-26: signed with the certificate that ends in 2031, accepted by Apple in under 90 seconds without one complaint, answer attached to the app, image made, signed, accepted, answer attached. `spctl` says "Notarized Developer ID" for the app and for the image, also for the app inside a downloaded image. Both files are 6.8 MB.
- `notarytool submit --wait --output-format json` prints one line on standard output: `{"id":"…","status":"Accepted","message":"Processing complete"}`, with the keys in any order. The progress goes to standard error.

## What became different, 2026-12-27

All tasks are built and tested. Open: the first run of the workflow on GitHub (it needs `main` there, and says what a run costs and whether the ARM build works), the spare key, and the first upload that holds a real invite.

- The public keys live in `pkg/update/keys.blood`, where the app and the release program both read them.
- `release nights on` and `nights off` start and end the nightly, not `install`: nothing uploads by itself until the person says so.
- The change-over is `hades --change-over OLD NEW DATA VERSION`. It waits for the lock of the data folder, not for a process number. On the Mac both apps change names in one step of the system.
- Blood takes the drawing library only from `/usr/local`, and its code needs clang 19. Without them the build succeeds and the window stays empty, so `build-linux.sh` refuses such a program.
- Ubuntu 24.04's `passt` cannot reach the host's `localhost`; `linux-ready.sh` takes Debian 13's, by SHA-256.
- Tried by hand with a throwaway key, on the Mac and on Omarchy: link, fetch, "Restart to update", the new version with the old data. On Omarchy also a version that does not start: the one before came back, said so, and did not offer it again. 0.1.4 refused news signed with the throwaway key.

## Files

| File | Holds |
|---|---|
| `pkg/app/version.blood` | The version, the commit and the date of this build |
| `pkg/app/about_view.blood` | About, in Settings |
| `pkg/app/icon/` | `hades.svg`, and `hades.icns` and `hades-512.png` made from it by `scripts/make-icon.swift` |
| `pkg/update/` | Order of versions, `newest.json`, which file fits this system. No access to anything |
| `pkg/release/release.blood` | The commands |
| `pkg/release/tools.blood` | `Tools`, running a step, its log |
| `pkg/release/mac_app.blood` | The `.app` |
| `pkg/release/mac_image.blood` | The `.dmg`, Apple's check |
| `pkg/release/linux_build.blood` | Starting and fetching the build on GitHub |
| `pkg/release/newest_file.blood` | Writing and signing `newest.json` |
| `pkg/release/invites.blood` | `invites.json` |
| `pkg/release/upload.blood` | Vercel, and looking at what arrived |
| `pkg/release/night.blood` | The order of a whole release |
| `.github/workflows/linux.yml`, `pkg/release/linux/install.sh`, `hades.desktop` | Linux |

---

## Step 1: a real Mac app

### Task 1: Version and About

**Files:** create `pkg/app/version.blood`, `pkg/app/about_view.blood`, `pkg/app/about_view_tests.blood`; change `pkg/app/main.blood`, `pkg/app/settings_view.blood`, `pkg/app/gallery.blood` if a scene is missing, `pkg/app/click_tests.blood`.

**Produces:**

```blood
/// The version of this build. The release program writes this file in its own checkout; here it stays `-dev`.
namespace hades.app

pub const VERSION: str = "0.1.0-dev"
/// The commit it was built from, or empty for a build by hand.
pub const COMMIT: str = ""
/// The day it was built, as 2026-12-27, or empty.
pub const BUILT: str = ""

/// One line for `--version`: "Hades 0.1.0-dev", or "Hades 0.1.0 (9d9ac87ac076, 2026-12-27)".
pub fn version_line(version: str, commit: str, built: str) -> str
```

- [x] Tests first for `version_line`: with nothing but a version; with all three, the commit cut to 12 characters; with a commit and no date `Hades 0.1.0 (9d9ac87ac076)`.
- [x] `hades --version`, as the only argument, prints that line and ends with 0. It opens no window, no data folder, no key storage. It is decided before anything else in `main`. Any other first argument stays the data folder, as today.
- [x] The last section of Settings, below "Account server", built like its neighbours with `section_head(mut v, "About", "Which Hades this is.")`:
  - `version`: "Version 0.1.0-dev";
  - `commit`: "Built from 9d9ac87ac076 on 2026-12-27." or, for a build by hand, "Built by hand from the source.";
  - The person can select and copy both lines, the way other selectable text in Hades is done. If nothing there is selectable yet, a plain button **Copy** beside them puts `version_line` on the clipboard through the service the app already uses.
- [x] A test draws Settings at 1080 x 700 and 1360 x 860, scrolls to the end with the wheel and finds the section whole, 620 points wide at most, above the lower edge.
- [x] Commit `feat: Hades knows its version and shows it in Settings`.

### Task 2: The Mac app

**Files:** create `pkg/release/package.blood`, `release.blood`, `tools.blood`, `mac_app.blood` and their tests.

**Uses:** `pkg/app/icon/hades.icns`; the three constants of `pkg/app/version.blood`, which it writes as text; `hades.engine.RunSpec` and `run_streaming` for running programs.

**Produces:**

```blood
/// Where each outside program is. Tests put scripts in their place.
pub struct Tools { pub blood: str, pub git: str, pub codesign: str, pub security: str, pub ditto: str }
pub fn real_tools(home: str) -> Tools        // blood is "$home/.blood/bin/blood"

/// What this Mac needs to know to release. `signer` is the SHA-1 of the certificate, 40 hexadecimal digits.
@derive(Eq, Show, std.Json)
pub struct ReleaseSettings { pub signer: str = "", pub notary_profile: str = "hades" }

pub struct Build { pub version: str, pub commit: str, pub built: str, pub number: str }
/// "0.1.0" for "0.1.0-nightly.20261227", since macOS takes only numbers there.
pub fn short_version(version: str) -> str
/// The number macOS compares: the day, and the count for more than one in a day. "20261227", "20261227.2".
pub fn build_number(built: str, count: u64) -> str
pub fn version_file(b: Build) -> str
pub fn info_plist(b: Build) -> str
pub fn sign_args(signer: str, app: str) -> Vec<str>
/// Builds `OUT/Hades.app` from the checkout at `root`, and signs it when `signer` is not empty.
pub fn make_mac_app(root: str, out: str, b: Build, signer: str, t: Tools) -> str fails { ReleaseError }
```

- [x] Tests first for the plain functions. `info_plist` is compared with a whole file written by hand in the test, holding exactly: `CFBundleIdentifier` `studio.mashedpotato.hades`, `CFBundleName` and `CFBundleDisplayName` and `CFBundleExecutable` and `CFBundleIconFile` `Hades`, `CFBundlePackageType` `APPL`, `CFBundleInfoDictionaryVersion` `6.0`, `CFBundleShortVersionString`, `CFBundleVersion`, `LSMinimumSystemVersion` `15.0`, `LSApplicationCategoryType` `public.app-category.developer-tools`, `NSHighResolutionCapable` true, and `HadesVersion` with the whole version. Text is escaped for XML. A version that `semver` does not take is refused before anything is built.
- [x] `sign_args` is `["--force", "--options", "runtime", "--timestamp", "--sign", SIGNER, APP]`. A signer that is not 40 hexadecimal digits is refused.
- [x] `make_mac_app` works in this order: refuse when `root` has changes that are not committed, or when its commit is not `b.commit`; write `pkg/app/version.blood`; build with `--release` into a new folder `OUT/.new-NUMBER`; write `version.blood` back with `git checkout -- pkg/app/version.blood`, also after a failure; run the built program with `--version` and compare the whole line; put the bundle together; sign; `codesign --verify --strict`; only then rename to `OUT/Hades.app`. An older `OUT/Hades.app` is renamed away first and removed at the end. After a failure the older one is still there.
- [x] A failed step says which one, the exit code and the program's last 20 lines, and every step's output goes to `LOG/STEP.log`. A step ends after 20 minutes.
- [x] The command `release mac-app OUT [--unsigned]`: takes the checkout it stands in, reads `settings.json` from the release folder, and builds with the version that stands in `pkg/app/version.blood`, today's date and the commit at `HEAD`. Without a signer and without `--unsigned` it lists the certificates that `security find-identity -v -p codesigning` names "Developer ID Application" with their hashes, and says how to write the setting. It prints the finished app's path as its last line.
- [x] Tests with stand-ins for `blood` and `codesign` in a small repository in a temporary folder: the order of calls; each step failing once; the older app stays; `version.blood` is as before; a repository with changes is refused; `--version` answering something else is refused.
- [x] Commit `feat: a program that builds and signs the Mac app`.

**Reviewer, by hand:** build the real app with the certificate that ends in 2031, open it with a broken settings file and with an empty folder, look at the icon in Finder, the Dock and the switcher, full screen, a notification, a folder picker, a page in the Browser tool, an agent's command in the sandbox.

---

### Task 2a: What the first real build showed

Found on 2026-12-26 while building and signing for real.

- [x] **Signing can wait for the person.** macOS asks for the Mac's password the first time a program wants the certificate's key, and `codesign` waits silently. Before the signing step the program prints "Signing. macOS may ask for your password in a window of its own." When the step ends by its time limit, the sentence says that this window was probably not answered.
- [x] **No dead sign-in.** The app's account server runs inside the app and needs keys from Google or GitHub that no invited person has, so the first screen would be a dead end. While no server is named in Settings and the data folder has no `accounts-keys.env`, setup begins with **Connect a model** (at first it was "What should we call you?"; that question went away on 2026-12-26), and neither the setup nor the menu offers **Sign in**. With a server named or the keys there, everything stays as it is.
- [x] Tests first for both. Commits `fix: the release program says that macOS may ask` and `fix: no sign-in where there is nothing to sign in to`.

---

## Step 2: a disk image that Apple has checked

### Task 3: Image, update archive and Apple's check

**Files:** create `pkg/release/mac_image.blood` and tests; change `tools.blood` (`xcrun`, `hdiutil`, `tar`, `spctl`), `release.blood`.

**Produces:**

```blood
pub struct Made { pub system: str, pub name: str, pub path: str, pub size: u64, pub sha256: str }
/// What Apple answered: `Accepted`, or why not, with the address-free lines of its log.
pub enum Verdict { Accepted, Refused { why: str }, NoAnswer { why: str } }
pub fn read_verdict(json: str) -> Verdict
/// Sends, waits, staples and packs. Gives `Hades-VERSION.dmg` and `Hades-VERSION-mac-arm64.tar.gz`.
pub fn make_mac_files(app: str, out: str, b: Build, s: ReleaseSettings, t: Tools) -> Vec<Made> fails { ReleaseError }
```

- [x] Order: zip the app with `ditto -c -k --keepParent`; `xcrun notarytool submit ZIP --keychain-profile PROFILE --wait --timeout 30m --output-format json`; on `Accepted` staple the **app**; make the `.tar.gz` from it with `COPYFILE_DISABLE=1`; make the image from the app and a link to `/Applications`; sign the image; send the image; staple it; `spctl -a -t open --context context:primary-signature -v` must accept it. Stapling the app itself matters because updates bring the app without the image.
- [x] When Apple refuses, the submission's log is fetched with `notarytool log ID` and its issues are named. Only `NoAnswer` is tried again: three times, after 1, 5 and 15 minutes.
- [x] SHA-256 comes from `charon.crypto.sha256` over the finished file, read in pieces.
- [x] `release mac 0.1.0` does Task 2 and this task and prints the files with size and SHA-256.
- [x] Tests with stand-ins: accepted, refused with two issues, no answer three times, no answer then accepted, a full disk (a stand-in for `hdiutil` that fails), and never an image after a refusal.
- [x] Commit `feat: the Mac app as a disk image that Apple has checked`.

**Before the reviewer's run, by the person:** `xcrun notarytool store-credentials hades`, typed in their own terminal with an app password made on Apple's site.

---

## Step 3: Linux

### Task 4: What the reviewer tries first, on GitHub and on Omarchy

Done by the reviewer, written into "What was tried" before Task 5 is given out.

- [x] In a container of Ubuntu 24.04, x64 and ARM: which packages Blood needs, whether the static `libwgpu_native.a` v29.0.1.1 (by SHA-256) links, whether the program built there starts on Omarchy. The oldest system it runs on follows from its C library: 2.39.
- [x] Whether `bubblewrap` works there without administrator rights (Ubuntu restricts it with AppArmor), and whether its `pasta` knows `--host-lo-to-ns-lo`. Where one is missing, the tests of the sandbox run on newer packages, and Hades says on such a computer what is missing and what to install.
- [ ] The time and price of one run. The limit is 5 dollars a month for one build a night.

### Task 5: The build on GitHub

**Files:** create `.github/workflows/linux.yml`, `pkg/release/linux_build.blood` and tests, `pkg/release/linux/install.sh`, `pkg/release/linux/hades.desktop`, `pkg/release/linux/install_tests.sh`.

- [x] The workflow has one trigger, `workflow_dispatch`, with a commit, a version and a date. It ends at once unless the commit is on `main`. `permissions: contents: read`, no secrets, every action by its full SHA, a time limit of 30 minutes, artifacts kept for 3 days. Two jobs, x64 and ARM: type check, tests of all packages, build with the version file written, `hades --version`, pack, print the SHA-256 of the file.
- [x] `fetch_linux(commit, version, …) -> Vec<Made>`: starts it with `gh workflow run`, finds the run by commit and time, waits at most 40 minutes, downloads, and compares each SHA-256 with the one in that job's own log.
- [x] `install.sh` as in section 4 of the design, for `sh`, without administrator: checks the system and processor; lists missing programs with one line for Arch, Debian or Fedora; copies to `~/.local/share/hades-app/VERSION`; points `~/.local/bin/hades` at it by renaming a new link over the old; writes the menu entry and the icon; says what to do when `~/.local/bin` is not in `PATH`. `install.sh remove` takes away only what it made and says where the data stays. Run twice, it changes nothing.
- [x] Tests of `install.sh` in a temporary home: new, again, a second version, remove, a home with a space in its name, a missing program.
- [x] `main` asks `charon.crypto.ready()` before it opens anything, and shows "Hades needs OpenSSL 3 or 4. Install it with your system's packages, then open Hades again." in the window for a failed start.
- [x] Commit `feat: Linux builds on GitHub and an installer`.

### Task 6: One program for OpenSSL 3 and 4

**Files:** `charon/crypto/linux/crypto.c`, `charon/crypto/package.blood`, tests there.

- [x] The three functions find `libcrypto.so.4`, then `libcrypto.so.3`, with `dlopen` when first used, by thread-safe `pthread_once`, and take the few functions they need with `dlsym`. `libs: ["crypto"]` goes, `ldd` shows no `libcrypto`. When neither is there, every function answers "failed", never "right", and Hades says at start: "Hades needs OpenSSL 3 or 4."
- [x] `scripts/check-crypto.sh` and the tests of `charon/crypto` pass on Omarchy with each of the two (it has both).
- [x] Commit `fix: Hades on Linux takes the OpenSSL that is there`.

This C file is small and guards secrets: the main session writes it, not the coding agent.

Done on 2026-12-26: right answers with version 4 and with version 3 alone, "failed" with neither, and all tests pass on Omarchy. `charon.crypto.ready()` tells whether a library is there. **Still open:** the sentence at the start, given to Task 5.

---

## Step 4: signed news, invites and upload

### Task 7: `pkg/update`

**Files:** create `pkg/update/package.blood` (no access to anything; uses `semver` and `charon.crypto`), `version.blood`, `newest.blood`, tests.

**Produces:**

```blood
@derive(Eq, Show, std.Json)
pub struct NewFile { pub system: str, pub path: str, pub size: u64, pub sha256: str }
/// `from` is the oldest version that can update to this one. `made` is a day and time in UTC.
@derive(Eq, Show, std.Json)
pub struct Newest { pub format: u64 = 1, pub channel: str, pub version: str, pub commit: str, pub made: str, pub from: str, pub news: Vec<str>, pub files: Vec<NewFile> }
pub enum Offer { Nothing, Update { file: NewFile, version: str, news: Vec<str> }, TooOld { version: str }, NoFile }
pub struct PublicKey { pub n: Vec<u8> }          // the exponent is always 65537
/// Checks the signature over the exact bytes with either key, and only then reads them.
pub fn open_newest(text: [u8], signature: [u8], keys: Vec<PublicKey>) -> Newest needs { charon.crypto.System } fails { NewestError }
pub fn offer(now: str, system: str, channel: str, n: Newest) -> Offer
pub fn system_name(os: std.os.Os, arm: bool) -> str    // "mac-arm64", "linux-x64", "linux-arm64"
```

- [x] Tests first: `0.1.0-dev` is older than `0.1.0-nightly.20261227`, which is older than `0.1.0-nightly.20261227.2`, than `0.1.0-nightly.20261228`, than `0.1.0`; the same and an older version give `Nothing`; an unknown format, a wrong channel, a size of 0 or over 200 MB, a SHA-256 that is no 64 digits, a path with `..` or a host in it, text over 64 KB, each refused; one changed byte refused; the spare key accepted; news cut to 20 lines of 200 characters and made safe.
- [x] Commit `feat: what a new version is, and whom to believe`.

Done on 2026-12-26: 20 tests. The person's words for each refusal are in `error_text`. Not tried yet: a key of 3072 bits (Task 8) and Linux.

### Task 8: The signing key

**Files:** `pkg/release/mac/signer.m` (by the main session), `newest_file.blood`, tests.

- [x] `release keys make` makes one RSA key of 3072 bits in the login Keychain with the label "Hades update key", not exportable, and prints only its public half as Blood source for `pkg/app/update_keys.blood`. It refuses when one is there.
- [x] `sign_newest(bytes) -> signature` through `SecKeyCreateSignature`. After signing, the program checks the signature with `rs256_ok` and the public key in `pkg/app/update_keys.blood`. When that fails nothing is uploaded.
- [x] macOS ties a key to the program that made it. The release program is therefore itself signed with the person's certificate by `release install`, so that a newly built one is not asked about at three in the morning.
- [ ] The spare: the person puts in a USB stick and types `openssl genrsa -aes256 -out /Volumes/STICK/hades-spare.pem 3072` and `openssl rsa -in … -pubout`. The program takes only the public half. `release status` reminds until `spare_put_away` is true in the settings. How to sign with it later stands in `docs/releases.md`.
- [x] `newest.json` names only the update archive (`.tar.gz`) of each system, never the disk image: `release mac` gives both with the system `mac-arm64`, and `open_newest` refuses two files for one system. The disk image is for the download page. Before signing, the program reads its own file back with the same checks.
- [x] Commit `feat: a key that signs what is new`.

### Task 9: Invites and upload

**Files:** create `invites.blood`, `upload.blood`, tests; change `release.blood`.

- [x] `invites.json` in the release folder, readable by the person only: `{ secret, name, made, channel }`. `release invite "Ada" [--nightly]` prints the link once, `uninvite "Ada"`, `invites` lists names and dates without secrets. The secret is 20 bytes from the system, written in base 32 without letters that look alike. Two of one name are refused.
- [x] `lay_out(input) -> Vec<(path, bytes or file)>`: the site's files from `hades.site` (until that exists, one plain page), `/i/SECRET/newest.json` and `.sig` for each invite, the large files once in `/f/RANDOM/`. The random part of each kept version is remembered in the release folder. Kept: 7 nightlies, previews of 90 days.
- [x] Upload with `vercel deploy --prod --yes`, the team and project from the settings, three tries. Then open the public address with `curl`: each `newest.json`, its signature and each large file are compared with what was sent, and an uninvited address must answer 404. When that fails the version before is put back with `vercel rollback`, and the person hears of it.
- [x] Tests with stand-ins: a secret is in no log, no error and no other person's files; taking away an invite removes its folder; a failed look puts the old one back.
- [x] Commit `feat: invites and upload`.

**Before the reviewer's run, by the person:** `vercel login`, and a yes to the first upload.

---

## Step 5: updating inside Hades

### Task 10: Looking and fetching

**Files:** create `pkg/app/updating.blood` (state and plain functions), `updating_work.blood` (the thread), tests; change `types.blood`, `main.blood`, `config.blood` (`channel: str = "preview"`, `look_for_updates: bool = true`), `about_view.blood`, the first-start screens.

- [x] First start asks for the link, with **Later**. The link is checked for its form, then by fetching; it is kept in the key storage under `hades`, account `update-link`, and is not in `settings.json`, a log or a message.
- [x] At start after 30 seconds, and every 24 hours: fetch `newest.json` and `.sig` with the system's `curl` (HTTPS only, no redirect to another host, 64 KB at most, 30 seconds; the address goes in through standard input as in `pkg/engine/curl.blood`, because the list of running programs shows arguments to everyone), `open_newest`, `offer`. A nightly user's folder holds both channels.
- [x] The file goes to `DATA/updates/VERSION.part`, at most the named size, can go on after a break, is compared by SHA-256 and unpacked with paths checked. On the Mac `codesign --verify --strict` with the requirement `anchor apple generic and certificate leaf[subject.OU] = "M5TS6LV89H" and identifier "studio.mashedpotato.hades"`, and `spctl -a`. Only then it is "ready". At most two versions lie there.
- [x] About: version, commit, channel to choose, "Last looked today at 14:02", **Look now**, a switch, and a warning when the newest news is older than 14 days. Failures stand there quietly; no window opens because of one.
- [x] Gallery scenes and a click test for: up to date, looking, fetching, ready, failed, no link, folder cannot be written.
- [x] Commit `feat: Hades finds and fetches its next version`.

### Task 11: Changing over and going back

**Files:** create `pkg/app/changeover.blood`, tests; change `main.blood`, `updating.blood`, the line that shows news.

- [x] One line, "Version 0.1.1 is ready", with **Restart to update** and **What is new**. While an agent works the button says "Updates when the agents are done", and pressing it waits: nothing new starts, begun work finishes, files not saved are asked about first.
- [x] The **new** version's own program is the helper: `hades --change-over PID OLD NEW DATA`. It waits at most 60 seconds until PID has ended, renames OLD to `OLD.before` and NEW to OLD, starts it, and waits 30 seconds for `DATA/updates/started` to hold the new version. Otherwise it ends the new one, renames back, starts the old one with `--came-back VERSION`, and that version is not offered again. On Linux the link in `~/.local/bin` is renamed instead.
- [x] "started" is written after the first picture is drawn and the store is open, by the version itself.
- [x] Before a version that changes the saved form, `hades.db` is copied with SQLite's own backup, and `settings.json` and `workspaces.json` beside it, to `DATA/before-VERSION`. Going back uses it. The two newest copies stay.
- [x] When the program's folder cannot be written, or macOS runs the app from a moved read-only place, no change is tried: "Version 0.1.1 is ready. Hades cannot change itself where it is" and **Open my download page**.
- [x] Tests with small programs in place of both versions: works; the new one does not start; starts and dies; hangs; the power goes between the two renames (the next start repairs it); no space; an agent at work.
- [x] Commit `feat: Hades changes over to its next version, and back when that fails`.

---

## Step 6: the night

### Task 12: Everything in order, every night

**Files:** create `night.blood`, tests; change `release.blood`; create `docs/releases.md`.

- [x] `release nightly` and `release preview VERSION COMMIT` do section 3 of the design in its order, Mac and Linux at the same time, in the checkout `~/Library/Application Support/Hades Release/checkout`. One at a time, held by a lock file. Fewer than 6 GB free: stop before any work.
- [x] Nothing is uploaded unless every step on both systems passed. A failure shows a notification with the step's name and keeps the log for 14 days. `release status` says what the last one did, how long the certificate is still valid (a warning from 60 days before), and whether the spare key is put away.
- [x] `release install` puts the signed program into the release folder and a `launchd` agent for 03:00; `release uninstall` takes both away.
- [x] Tests with stand-ins: each step failing once with nothing uploaded; the same commit twice; two at the same time; a second nightly in a day gets `.2`.
- [x] Commit `feat: a new version every night`.

**Reviewer and person:** merging into `main` needs the person's yes. Then a first night by hand, a second one by the clock, and an update from the first to the second on the Mac and on Omarchy.

## Who does what

| Task | Coding agent | Main session | Person |
|---|---|---|---|
| 1, 2, 3, 5, 7, 9, 10, 11, 12 | writes | reviews, tries by hand | |
| 4, 6, `signer.m`, icon | | writes and tries | |
| 3 | | | Apple login for the check |
| 8 | | | spare key on a stick |
| 9 | | | `vercel login`, yes to the first upload |
| 12 | | | yes to merging into `main` |

Tasks 1 and 2 can run at the same time. 3 needs 2. 7 can run at any time. 10 needs 7, 9 needs 3, 7 and 8, 12 needs all.
