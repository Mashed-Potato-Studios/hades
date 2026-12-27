# Hades version 1

- **Date:** 2026-12-25
- **Status:** draft. Approved so far: Tailscale for reaching a team's host. The rest waits for the person

What has to be true before people other than us can install Hades and depend on it.

## 1. Decided with the person

| Question | Answer |
|---|---|
| Which systems? | Mac, Linux and Windows, all in version 1 |
| Where does a team's server run? | On a computer of someone in the team, started from inside Hades |
| A service run by us? | A business extra for later. Nothing in version 1 may need it |
| What else belongs to version 1? | Packages, a first run without developer tools, updates, problem reports, automatic tests, readme, licence, an outside security review, and shared team work |

This replaces one line of the live teammates design: the app no longer connects to a Hades service by itself. The
rest of that design stays, and its parts 2 to 4 are in version 1.

## 2. What stands in the way of other systems

Blood builds native windows for all three. These parts of Hades know only the Mac:

| Part | Mac today | Linux | Windows |
|---|---|---|---|
| Sandbox for agents' commands | `sandbox-exec` | `bubblewrap` | To be found by an experiment, see 3 |
| Where keys are kept | Keychain | Secret Service, through `secret-tool` | Credential Manager |
| Page in the Browser tool, and pictures of pages | WebKit | WebKitGTK, or an installed Chromium | WebView2 |
| Folder picker, opening links | Blood's library | Missing there: the desktop portal | Blood's library |
| Clipboard, computer's name, reduced motion | `pbcopy`, `scutil`, `defaults` | One small service for each | The same |
| Pictures of people | ImageIO | A decoder that runs on every system | The same |
| Title bar | AppKit | The system's own | The system's own |
| Paths of `git`, `curl` and the shell | Fixed | Fixed, other places | `git` and its shell come with Git for Windows |
| Data folder | `~/Library/Application Support/Hades` | `$XDG_DATA_HOME/hades` | `%LOCALAPPDATA%\Hades` |

**One rule for all:** a system's part lives behind a service, with one file for each system. Screens and the engine
never ask which system it is. No screen names a Mac.

**The sandbox has no fallback.** On a system where it cannot be applied, agents do not run commands, and Hades says
why. It never runs them unprotected without the person knowing.

## 3. Experiments first

| | Question | If not |
|---|---|---|
| a | Does Hades check, test and draw a window on Linux? | Report the fault to Blood, and Linux waits for it |
| b | Does `bubblewrap` give the same promises as the Mac's sandbox? The same list of escapes is tried on both | No agent commands on Linux until it does |
| c | Does Blood on Windows build Hades? Its makers call Windows experimental | Windows runs the engine inside WSL 2, with the window outside |
| d | Which Windows sandbox keeps those promises: an AppContainer, or WSL 2 with `bubblewrap`? | WSL 2 is needed on Windows, and Hades helps to turn it on |
| e | Do two computers in different homes reach a server inside Hades? | See section 4, the relay |

**Results so far, 2026-12-25,** in Debian 13 for ARM in Docker, with Blood 0.0.21:

- (a) **Mostly yes.** The whole workspace passes `blood check`. A window opens under X11, and Hades' own screens are
  drawn. The app itself stops only at the Mac's key storage. Not tried yet: Wayland, x64, a real screen, and the tests,
  which need more memory and disk than Docker had here.
- Blood compiles native files with `-fno-gnu-inline-asm`, but its own Linux window file needs inline assembly. A small
  wrapper named in `BLOOD_CC` that leaves that flag out gets past it. To be reported to Blood.
- The typeface of our headings comes with macOS. Linux fell back to a plain one, so Hades has to bring its own fonts.
- The folder field still shows `/Users/you/code/project` on every system.
- **On a real Linux desktop,** Omarchy on x64 with Wayland and an NVIDIA card: Hades' screens open and are drawn, seen with sample
  data. **The icons are empty boxes,** because the 15 or so we use are Apple's own symbols. Hades has to bring its own icons, as
  well as its own fonts. The room for the Mac's window buttons is empty there. The desktop placed the window in a column 626
  points wide, narrower than we test. Blood finds the drawing library `wgpu-native` only in a system folder, so the package
  has to bring it.
- **The tests on that computer, after the Linux parts were merged:** all 176 of the engine and all 69 of the accounts' client pass,
  and 608 of the window's 611. The 3 others are about the Mac. The app starts with an empty data folder and needs less than 1% of
  one core when nothing happens. Keys were stored and read back with a real key service.
- **Linux works from Spec to Merge,** 2026-12-26 on that computer: a real task on a ChatGPT plan, 17,213 tokens, in which the review
  sent back a leftover and the second round was merged. Hades now brings its own icons and typefaces, so both screens look
  alike. The desktop's own folder dialog, a typed folder without one, copy and paste, and the message without a password
  store were tried by hand. All 639 tests that reach the window pass there and on the Mac.
  - Letters on Linux (2026-12-26): Blood has one stand-in typeface for what ours lack. Hades gives it Noto Sans CJK where that
    is installed, so Chinese, Japanese and Korean show. Arabic, Hebrew, Hindi and emoji are boxes, never nothing. Left: one
    stand-in file of our own, made of the free Noto typefaces and the single-colour emoji, in the Linux package (10 to 15 MB).
  - `sway` without a screen gives Hades a hidden desktop with a clipboard of its own. The automatic tests can use it.
- (b) **Yes, with two additions.** `bubblewrap` kept a command away from the home folder, the system, the desktop's sockets
  and the network. The network choices need `pasta` from the package `passt`. It cannot forbid a new `.git` folder, and such a
  folder made Hades' own git start a program of the agent. So Hades stages files in a way that never looks inside one, on
  every system. The full list of escapes runs as a test, see the plan `2026-12-25-system-parts.md`.
- (c) **Partly**, on Windows 11 x64 with Blood 0.0.21, clang 22 and SDK 10.0.26100. The whole workspace passes `blood check`,
  and small programs run. Of the 670 tests that reach `hades.core`, 68 passed, 71 failed and 531 could not be built.
  - The 531 need window code, and nearly all stop at Blood's issue 214, open since 2026-12-22: clang's `intrin.h` holds
    assembly, which Blood refuses. A private clang with a smaller `intrin.h` gets past it, for trials only. Then Blood stops
    while it verifies `wayland_stubs.c`, with errno 11. That one is not understood yet.
  - A few use `ioctl` and `usleep`, which Windows does not have.
  - All 71 failures are file or program errors. The likely cause is the fixed paths, such as `/usr/bin/git`.
  - The Linux fault with inline assembly is Blood's issue 229, also open. A patch is in its comments.
- **ChatGPT plan,** 2026-12-25 on the Mac: a real sign-in, with OpenAI's signature checked by the system, and a real task from
  Spec to Merge with 12,149 tokens. Renewing the sign-in is still only tried with the stand-in.

## 4. A team's server on one's own computer

**What the person does:** Team, then **Host a team on this computer**. Hades starts the server that is already
inside it, and shows an invite link. The others paste the link. Nobody registers an app at Google or GitHub, edits a
file or opens a router.

**Signing in without a provider.** An invite link that works once makes the account on that server, with the name the
person has in Hades. The computer then holds a session as today. **Add another computer** makes such a link for one's
own account. Google and GitHub stay possible for a server that has keys.

**How the others reach it:**

| Way | For | How |
|---|---|---|
| Private network (Tailscale) | Teams in different places. **First choice** | `tailscale serve` gives the computer an `https://` address with a real certificate that only the team's network can open. The server still listens only on the computer itself |
| Same office or home | Everyone in one network | The invite link carries the fingerprint of the server's own certificate, and `curl` accepts only that one |
| A server with a public address | Larger teams | `docs/server.md`, as built |
| A relay run by us | Those who want nothing to set up | Later, and paid. This is where the business can be |

Hades uses Tailscale if it is there and says in plain words how to get it if not. It never opens a port to the internet.

**Honest limits, said on screen:** while the host's computer is off or asleep, the others work on alone and their
changes are sent later, as designed. The host can read what the team shares. The team can be moved: a copy of the
server's folder opened by another member's Hades goes on as the server.

## 5. What people get

| | Mac | Linux | Windows |
|---|---|---|---|
| Package | `.dmg`, signed and checked by Apple | `.tar.gz` and an AUR package first, then AppImage | Installer, signed |
| Needs | macOS 15, Apple chip | x64 or ARM, a Vulkan driver, `git`, `bubblewrap`, `passt`, `libsecret` | Windows 11, `git` |

- **First run** looks for what is missing, such as Git, and says how to get it. Nothing needs a developer tool.
- **Version and updates:** About shows the version. Once a day Hades asks GitHub for the newest one and offers it. A
  download is only opened if its signature is right. It can be turned off.
- **Problem reports:** after a crash Hades offers to make a report. The person reads all of it before it is sent, and
  it passes the same cleaning as shared tasks. Nothing is sent by itself.
- **Data:** each version opens the data of the versions before. It makes a copy before it changes the form of it.

## 6. Quality

- GitHub runs type checks, lint and all tests on the three systems for every change, and builds the packages.
- The clicks that were done by hand on 2026-12-25 become a script for each system.
- Readme, licence, privacy page, and a page about security with a way to report faults.
- **Outside security review** of the sandbox, the server, sign-in, key storage and updates. Before it, only people we know.

**Blood itself is a risk.** Its makers call it early pre-alpha, warn of gaps in its ownership checker, and say that its
cryptography and TLS are unaudited and not for production. Section 7 takes the cryptography away from Blood. The gaps
in the checker stay a risk: the server listens only on its own computer, tests also run with Blood's memory checks
(`--asan`) where they work, and the outside review looks at it. The version is pinned.

## 7. Cryptography comes from the system

**Today** Blood's own cryptography does three small jobs. Nothing is encrypted with it, and no connection uses its TLS.

| Job | Where | Today | Version 1 |
|---|---|---|---|
| Random secrets | Sessions, codes, invites | The system | The system |
| Connections | All HTTPS | The system's `curl`; Caddy or Tailscale in front of a server | The same |
| Keys kept on the computer | Provider keys, sessions | Keychain | The system's key store, see section 2 |
| SHA-256 | Fingerprints of secrets on the server, the sign-in challenge, names of pictures | Blood | The system |
| Comparing secrets in constant time | Sign-in | Blood | The system |
| Checking OpenAI's signature (RSA) | Sign-in with ChatGPT | Blood | The system |

**How:** one small package behind a service, with one C file for each system: CommonCrypto and Security on the Mac,
CNG on Windows, OpenSSL's libcrypto on Linux. The Linux server is one file without libraries, so libcrypto is linked
into it. If the system's function fails, the action fails; it never falls back to Blood's.

**Checks:** published test values on every system, a wrong signature and a changed token refused, and the system's
answers beside Blood's in tests only. A test fails if `std.crypto` or `tls` is used elsewhere. `SipKey`, which only
guards tables against flooding, may stay.

**Tried on 2026-12-25 on the Mac:** Blood called CommonCrypto through a C file of a few lines. Both gave the same SHA-256
for 5,000 inputs of 0 to 4,999 bytes, and Python agreed on the last one. Linux and Windows are not tried yet.

**Builds:** without a flag Blood already builds for release. Packages say `--release` all the same, because Blood warns
against real secrets in a `--dev` build.

**Not encrypted by Hades:** tasks and the server's database lie on the disk as they are, and the host can read what the
team shares. The computer's own disk encryption protects them if it is stolen. Encryption that even the host cannot
open is a later, larger design and is not in version 1.

## 8. Order

1. **Experiments a to d**, with a short report for each.
2. **System parts** behind services, cryptography first, with Linux behind them. *Works when* a task runs from Spec to Merge on Linux.
3. **Mac package**, icon, first run, version and updates.
4. **Automatic tests** on Mac and Linux. Then every later step is tested on both.
5. **Host a team** from inside Hades, with invites that make accounts. *Works when* two computers in different homes are in one team.
6. **Shared work**, parts 2 to 4 of the live teammates design.
7. **Windows**, as the experiments decide.
8. **Linux and Windows packages**, problem reports, readme, licence, privacy page.
9. **Outside review**, its faults fixed, then release.

Steps 3 and 4 can run beside 2. Step 7 can run beside 6.

## 9. The person decides or provides

- Free, paid or open source. The licence and the way updates are offered depend on it.
- The Apple login for Apple's check, typed in by the person. A certificate for Windows, which costs money each year.
- Their desktop for tests. It starts either Windows or Omarchy Linux, so only one of them can be tested at a time.
- Who does the outside review, and its price.
