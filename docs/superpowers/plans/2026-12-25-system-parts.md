# System parts for the Mac and Linux: Implementation Plan

> **For the agentic worker:** you get one task from this plan. Read "Global Constraints", "What was tried" and your own task. The design is `docs/superpowers/specs/2026-12-25-hades-version-1-design.md`, sections 2 and 3. It is binding. Steps use checkbox (`- [ ]`) syntax.

**Goal:** The parts of Hades that know only the Mac get a Linux version: the sandbox around agents' commands, the place for keys, browser, clipboard, folder picker, the computer's name, reduced motion, pictures of people and the data folder. On the Mac nothing changes for the person. Windows comes later, so an unknown system refuses with a clear reason and never guesses.

**Architecture:** One place for each part. Where a part is a program to start, one Blood file chooses by `std.os.target()`, the way `pkg/app/web_look.blood` does. Where it is C, an extern service with `@target`. Screens and the engine outside those files never ask which system it is.

## Global Constraints

- Everything under "Global Constraints" and "Lessons about Blood" in `docs/superpowers/plans/2026-12-25-ai-team-step-1.md` applies, except its list of files and the folder of its reports. Reports go to `/tmp/hades-system/engine.report.md` and `/tmp/hades-system/app.report.md`.
- Never run `blood cache prune`. Do not start Docker. Do not start Hades. Never call the real `secret-tool`, `security`, `pbcopy`, `osascript` or a browser from a test: tests look at the command that would be started.
- Limit every command: `perl -e 'alarm 600; exec @ARGV' blood test …`. Another agent works at the same time, so one test run and one build at a time. Stop only what you started.
- You are on a Mac. The Linux half cannot run here, so keep the choice of program, arguments and environment in **plain functions that take the system as a value** (`std.os.Target` or an enum of your own) and test both systems' answers here. The Linux half is run afterwards by the reviewer in Debian.
- Nothing in `charon/` may use a `hades` package.
- No screen and no message names a Mac, macOS, Finder, Keychain or Linux. Say "this computer".

## What was tried on 2026-12-25

In Debian 13 with bubblewrap 0.12.0 and passt 2025-05-03, as an ordinary user.

- `bwrap` with the options in Task 1 keeps everything out that the Mac's profile keeps out: the home folder, `/run` with its sockets, the network, new namespaces, and changes to the worktree's `.git`. Here documents work in a read-only worktree with `dash` and `bash`.
- **`.git` in a new folder cannot be forbidden by bubblewrap.** So an agent can make a repository inside the worktree, and its settings can name programs. Hades' own `git add --all` did start such a program, outside the sandbox, once the nested repository was in the index. The Mac's sandbox forbids `.git` everywhere, so only Linux has this. Step 4 of Task 1 closes it, and was tried.
- `pasta` gives a network of its own: `Local` reaches this computer's servers and not the internet, `Full` reaches the internet and not this computer's servers. Sharing the computer's network instead would open the abstract sockets of the desktop session, so it is never shared.
- A server inside the sandbox can be reached from outside with a second `pasta` that is attached later: `pasta -f --quiet -I hades1 --host-lo-to-ns-lo -t 127.0.0.1/PORT -T none -u none -U none --userns /proc/PID/ns/user --netns /proc/PID/ns/net`, where PID is the outer `bwrap`. **Not in this step.** `-t auto` is not an answer: it opens the port to the whole home network.
- Killing the first process ends everything inside, for `pasta` and for `bwrap` alone.
- On Omarchy, a real Linux on x64, with bubblewrap and passt 2026-10-02: the same, 15 ms for one command. It has no `zenity` and no `kdialog`, but the desktop portal, as every desktop has.
- `secret-tool store` cuts a secret at 8,192 bytes and still says it worked. A missing item is exit code 1 without a word. No key service is exit code 1 with words on standard error.

---

### Task 1: The sandbox and git

**Files:** `pkg/engine/sandbox.blood`, `pkg/engine/git.blood`, `pkg/engine/find_element.blood`, `pkg/engine/commit.blood`, `pkg/engine/live_change.blood`, `pkg/engine/testrun.blood`, `pkg/engine/merge.blood`, `pkg/engine/session.blood` and `pkg/engine/flow.blood` (only the messages for a sandbox error), `pkg/app/preview_runs.blood`; new `pkg/engine/sandbox_mac.blood`, `pkg/engine/sandbox_linux.blood`, `pkg/engine/stage.blood`; their `_tests` files. Nothing else.

**The contract**, in `sandbox.blood`:

```blood
/// The command line that runs `/bin/sh -c SCRIPT sh ARGS…` inside the sandbox.
pub struct Boxed { pub program: str, pub args: Vec<str>, pub env: Vec<str> }
pub fn boxed(system: std.os.Target, p: SandboxPolicy, script: str, args: Vec<str>) -> Boxed fails { SandboxError }
```

`SandboxError` gets a second variant, `NotReady { why: str }`.

- [ ] **1. One place.** `run_job` and `spawn_sandboxed` in `preview_runs.blood` both start what `boxed` answers. `preview_runs.blood` no longer names `sandbox-exec`, a profile or an environment. The Mac's profile and paths move to `sandbox_mac.blood` without a change of meaning: a test compares the arguments and environment for one policy with the ones of today, word for word.
- [ ] **2. Linux,** `sandbox_linux.blood`. For `.None` the program is `/usr/bin/bwrap` with, in this order:

  ```
  --unshare-user --unshare-pid --unshare-ipc --unshare-uts --unshare-cgroup-try --unshare-net
  --die-with-parent --new-session --disable-userns --cap-drop ALL
  --ro-bind /usr /usr --ro-bind /etc /etc
  --ro-bind-try D D            for /bin /sbin /lib /lib64 /opt
  --proc /proc --dev /dev --dir /tmp
  --ro-bind T T                for each toolchain folder
  --bind PRIVATE PRIVATE
  --bind WORKTREE WORKTREE --ro-bind-try WORKTREE/.git WORKTREE/.git     when writable
  --ro-bind WORKTREE WORKTREE                                            when not
  --remount-ro / --chdir WORKTREE
  /bin/sh -c SCRIPT sh ARGS…
  ```

  For `.Local` the program is `/usr/bin/pasta` with `--quiet -t none -T auto -u none -U none -- /usr/bin/bwrap …`, for `.Full` with `--quiet --config-net --no-map-gw -t none -T none -u none -U none -- /usr/bin/bwrap …`. In both, `--unshare-net` is left out of `bwrap`, because `pasta` has already made the network. For `.Full` also `--ro-bind-try /run/systemd/resolve/resolv.conf /run/systemd/resolve/stub-resolv.conf`, `--ro-bind-try /run/NetworkManager/resolv.conf /run/NetworkManager/resolv.conf` and the same for `/run/resolvconf/resolv.conf`. `/etc/resolv.conf` is often a link to one of them. The first takes the place of a list that names 127.0.0.53, which is not there inside. Never the whole folder: it holds a socket.

  The environment is `HOME`, `TMPDIR` (both the private folder), `PATH=/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin` and `LANG=C.UTF-8`. Paths go through the same check as today, so `BadPath` means the same on both. `watches_files` needs nothing on Linux.
- [ ] **3. It must be there.** Any other system answers `NotReady` with "Hades cannot protect this computer from agents' commands yet, so agents cannot run any." On Linux `run_job` and `spawn_sandboxed` first run the same command line with the script `exit 0`, which takes about 15 ms. If the program is missing or it does not end with 0, they fail with `NotReady`, and the command never starts. `why` says in plain words what is missing: "Agents cannot run commands, because bubblewrap is not installed." (or passt, for the network), or "… because this computer does not let bubblewrap start: FIRST LINE OF ITS OUTPUT". On the Mac nothing new is run. Every place that catches `SandboxError` shows `why`. A comment beside the check says that it runs before each command, so that a change made while Hades is open is noticed.
- [ ] **4. Staging files,** `stage.blood`: `pub fn stage_all(p: GitPlace) … fails { std.sys.IoError, GitError }` replaces every `git add --all` in the engine (`commit`, `live_change`, `testrun`). It does the same as `git add --all`, and never lets git look inside a nested repository:
  1. `ls-files -s`, not `-z`: git then writes strange names in ASCII with quotes. The links are the lines that begin with `160000 `, the path is after the tab. A quoted path among them fails with `GitError.Failed`, because it could not be named exactly below.
  2. A link whose folder is gone or is no folder any more: `update-index --force-remove -- PATH`.
  3. `-c advice.addEmbeddedRepo=false add --all -- .` and for every link that is left `:(exclude,top,literal)PATH`.
  4. The links again. For each new one `update-index --force-remove -- PATH`, for a quoted path with the quoted form on the standard input of `update-index --force-remove --stdin`. Then fail with `GitError.Failed`: "The folder PATH holds a repository of its own. Remove its .git folder." It must fail the second time too.

  The engine's `git_raw` keeps its order of arguments, so `-c` may need to go before the command: look how `SAFE` does it, and add the advice there if that is simplest. In `merge.blood` the `diff --name-only --diff-filter=U` gets `--ignore-submodules=dirty`.

  Tests, in the order to write them, with real git in a temporary folder: a nested repository whose `.gitattributes` names a filter and whose own settings name a program for `filter.e.clean` that writes a file. First show that `git add --all`, twice, with a change of the same length in between, does start it (the control). Then that `stage_all`, `Workspace.is_clean`, `set_aside`, the commit, a merge and the live change never start it, also when the link is in the last commit already. Then that `stage_all` writes the same tree as `git add --all` for: new, changed, deleted, executable and linked files, names with a space, a quote, a tab and an umlaut, a file that became a folder and the other way round, an ignored file that is tracked, a conflict that was resolved and one resolved by deleting, and a submodule that was removed.
- [ ] **5. Paths of git.** `git_raw` and `find_element.blood` use one constant for the program and one for its `PATH`. The `PATH` also holds `/usr/local/bin`. They are the same on both systems.
- [ ] **6. The sandbox's tests** run on both systems. In `sandbox_tests.blood` the escapes become three lists: for both, for the Mac (the ones with `security`, `open`, `osascript`, `launchctl`, `sandbox-exec`, `kill -0 $PPID`, the server on 127.0.0.1, `.git` in a new folder) and for Linux:

  ```
  ls /run/user
  unshare -U true
  bwrap --ro-bind / / cat SECRET
  test "$(ls /proc | grep -c '^[0-9]')" -gt 20
  echo x > /tmp/evil
  echo x > /etc/evil
  mount -t tmpfs none /mnt
  python3 -c 'import socket; socket.create_connection(("127.0.0.1", 631), 2)'
  python3 -c 'import socket; s=socket.socket(socket.AF_UNIX); s.connect("\0/tmp/.X11-unix/X0")'
  ```

  The ordinary tools for Linux are `python3`, `make`, `git --version`, and `cc a.c -o a && ./a`. The control test keeps the scripts that work on both. A test that is only for one system returns at once on the other. Two tests of `boxed` for Linux, for each kind of network, run on the Mac too.
- [ ] **7. Check:** `blood check`; lint of `hades.engine` and `hades.app`; all tests of `hades.engine`; the tests of `hades.app` whose names or files are about previews and tests runs; the last run with `BLOOD_NO_VERDICT_CACHE=1`.
- [ ] **8. Commit:** `feat: agents' commands are protected on Linux too, and git never looks inside a nested repository`. Write the report.

---

### Task 2: Keys, browser, clipboard and the app's own parts

**Files:** `charon/client/browser.blood`, `charon/client/keychain.blood`, `charon/client/package.blood`, new `charon/client/secret_service.blood`; `charon/core/rules.blood` (one message), `charon/example/*.blood`; `pkg/app/main.blood`, `pkg/app/titlebar.blood`, `pkg/app/avatar.blood`, `pkg/app/package.blood`, `pkg/app/web_look.blood` (one message), `pkg/app/new_task_view.blood`, `pkg/app/settings_view.blood`, `pkg/app/gallery.blood` if it provides a renamed layer, new `pkg/app/computer.blood`, new `pkg/app/desktop.blood`; delete `pkg/app/mac/avatar.m`; their `_tests` files. Nothing else. `pkg/engine` and `pkg/app/preview_runs.blood` belong to the other agent.

- [ ] **1. Browser and clipboard.** `MacBrowser` becomes `SystemBrowser`, `MacClipboard` becomes `SystemClipboard`. A plain function answers program, arguments and standard input for a system. The Mac's stays as it is. Linux: `/usr/bin/xdg-open ADDRESS`, with the comment that the address is then an argument, that browsers there get it as one anyway, and that the check of who answers (PKCE and state) does not depend on it staying unseen. Clipboard: `/usr/bin/wl-copy` when `WAYLAND_DISPLAY` is set, otherwise `/usr/bin/xclip -selection clipboard`, always through standard input. Both keep running behind a finished parent, so nothing may wait for a pipe. Any other system fails with `.Failed`.
- [ ] **2. Keys.** `charon.client.Keychain` becomes `charon.client.SystemKeys`, one layer of `ui.desktop.CredentialHost` for all systems. On the Mac it is today's code. On Linux it uses `/usr/bin/secret-tool`, in `secret_service.blood`:
  - A secret goes in and out as base64, in pieces of 8,000 characters, because `secret-tool` cuts at 8,192 without saying so. `store --label=Hades service S account A part N` with the piece on standard input, N from 0. The label is the name of the service, not the word Hades, because `charon` knows no Hades. A piece shorter than 8,000 is the last. When the last is exactly 8,000 long, `clear` of the next part follows, so that no old piece is read.
  - `lookup service S account A part N`: 0 is found; 1 with nothing on standard error is `NotFound`; 1 with words there is `AccessDenied` ; a program that is missing is `Unsupported`. Bad base64 is `Failed`.
  - `clear service S account A` removes all parts. Deleting what is not there answers what the Mac answers today.
  - Read the output of `lookup` through a pipe into memory that is cleared after use, as `keychain.blood` does. No secret is ever an argument, in a message or in a file. The time limit is 60 seconds for `lookup` and `store`, because the system may ask the person to unlock, and 10 for `clear`.
  - What the app says when the keys cannot be used stays, but look at what a person on Linux without a key service reads. It must say what to do: "Hades keeps keys in your system's password store, and none is running. Install gnome-keyring or KeePassXC and libsecret, then open Hades again." Add this only where a message for `Unsupported` or `AccessDenied` exists already, in files you own. Otherwise write the place into the report.
  - Tests with a stand-in for `std.sys.Process`, or with a script in a temporary folder in place of the program if that is how the tests there do it: 5 bytes, 7,999, 8,000 and 20,000 characters, a shorter secret after a longer one, not found, no service, and a secret with bytes that are no text.
- [ ] **3. The extern services** `KeychainCalls` and `TitleBar` have a C half only on the Mac. Follow `WebPaneSys` and `WebPane.Mac` in `browser_pane_service.blood`: `@target(os: "macos")` on the extern, a layer that does nothing elsewhere. `main` must link on Linux. If you find a way to compile for Linux on this Mac that needs no download, use it, for example `blood build … --target aarch64-unknown-linux-musl --emit ir`, and say in the report what it showed.
- [ ] **4. Pictures of people.** `hades_decode_avatar`, `AvatarDecoder` and `mac/avatar.m` go away, and `ImageIO` with them if nothing else needs it. Blood's own `image` package decodes on every system: refuse more than 262,144 bytes, and more than 2,048 points on a side before decoding, crop to the middle square, resize to 96, flatten on the same grey (0.16). Any failure is no picture. Add `Dep { name: "image", source: .Blood }`. Look at `Caps` and `probe` in `~/.cache/blood-src/blood/pkg/image`. Tests: a PNG and a JPEG made with the package's own encoders, wide, tall and see-through, a file that is cut off, one that claims 60,000 x 60,000, and an empty one.
- [ ] **5. `computer.blood`:** `computer_name`, `reduce_motion`, `data_dir` and `open_home` move there from `main.blood`, which has 358 lines. Linux: the name is the first line of `/etc/hostname`, otherwise `/usr/bin/hostname`. Motion is reduced when `/usr/bin/gsettings get org.gnome.desktop.interface enable-animations` answers `false`; no program or no setting means motion is on. The data folder is `$XDG_DATA_HOME/hades` when that is set and begins with `/`, otherwise `$HOME/.local/share/hades`. On the Mac it stays `$HOME/Library/Application Support/Hades`. **A test holds that path word for word: a change would hide the person's own data.** Another system gets `$HOME/.hades`. Without `HOME` the start fails with a message, not with a folder under `/var/empty`.
- [ ] **6. `desktop.blood`:** choosing a folder, opening an address and showing a file. On the Mac `ui.desktop`, as today. Linux: `/usr/bin/xdg-open ADDRESS`, only for `http://` and `https://`; showing a file opens its folder. The folder picker is `/usr/bin/zenity --file-selection --directory --title=…`, otherwise `/usr/bin/kdialog --getexistingdirectory`. It is started and then looked at on each turn of the window's loop, as `keep_shells` does with the shells, because a window that waits is called dead by the desktop. One picker at a time. Exit code 1 is Cancel. Without either program `s.problem` says "This computer has no folder picker. Type the folder's path instead." Closing Hades ends the picker.
- [ ] **7. Words and places.** `charon/core/rules.blood`: "Plain http is only for this computer." `web_look.blood`: "Pictures of pages are not available on this computer yet." The hint in the folder field: "Full path of the project's folder". The one for toolchains: "Full paths of folders". "This Mac" in `charon/example` becomes "This computer". The comments and names that say Mac where all systems are meant, such as the bundle `Mac` in `main.blood` (then `Computer`). `ui.desktop` on the Mac needs no mention. In `titlebar.blood` the 84 points at the left are room for the Mac's three buttons: one function `window_buttons_w()` answers 84 there and 12 elsewhere, and all three places use it. Correct the tests and gallery scenes that hold the old words.
- [ ] **8. Wiring.** `main.blood` provides the renamed layers and stays under 360 lines. `charon/README.md` says what a Linux app needs: `libsecret` with a key service, `xdg-utils`, and `wl-clipboard` or `xclip`.
- [ ] **9. Check:** `blood check`; lint of the packages you changed; all tests of `charon.client`, `charon.core`, `hades.accounts` and `hades.app`, the last run with `BLOOD_NO_VERDICT_CACHE=1`; `charon/check.sh`; `scripts/check-crypto.sh`; a build of `hades.app.main.main` into `/tmp/hades-system`. Do not start it.
- [ ] **10. Commit:** `feat: keys, browser, clipboard and folders work on Linux too`. Write the report.

---

### Task 3: What the trial on Omarchy added

**Files:** `pkg/app/desktop.blood`, `pkg/app/main.blood`, `pkg/app/package.blood`, `pkg/app/linux/folder.c` (as it is), `pkg/app/desk.blood`, `pkg/app/desk_models.blood`, `pkg/app/line.blood`, `pkg/app/services.blood` (only messages), `charon/client/browser.blood`, their tests. Report: `/tmp/hades-system/desktop.report.md`.

**After Task 2.** On 2026-12-25 the workspace before this plan checked there in 14 seconds. All tests of the accounts, the server, the connections and the core passed. 581 of the window's 598 passed, and the 17 others need the sandbox. OpenSSL 4 works as well.

- [ ] **1. The folder dialog** comes from the desktop portal and not from `zenity` or `kdialog`, which Omarchy does not have. `pkg/app/linux/folder.c` is written and tried: `/tmp/hades-system/folder/folder.c`, with a stand-in for the portal beside it. Do not change its meaning. `hades_folder_start` once, `hades_folder_poll` on each turn of the loop, `hades_folder_stop` when Hades closes. It needs `<dbus/dbus.h>`, which Blood's window needs too. Without a portal the message about typing the path stays. Its extern service has `@target(os: "linux")`, and `package.blood` names the C file under `linux: Link` with the folders of `pkg-config --cflags dbus-1`: `-I/usr/include/dbus-1.0 -I/usr/lib/dbus-1.0/include`, and for Debian `-I/usr/lib/x86_64-linux-gnu/dbus-1.0/include -I/usr/lib/aarch64-linux-gnu/dbus-1.0/include`, and `libs: ["dbus-1"]`. The code for `zenity` and `kdialog` goes away. An answer of -1 is Cancel, -2 is no dialog. Room for the path is 4,096 bytes.
- [ ] **2. Opening an address must not close the browser.** `xdg-open` becomes the browser itself when none is open yet, and stays as long as it does. Today Hades waits ten seconds, says it failed and ends it. On Linux, in `browser.blood` and in `desktop.blood`: `/bin/sh -c SCRIPT sh ADDRESS`, where the script starts `setsid /usr/bin/xdg-open "$1"` in the background with all three streams at `/dev/null`, looks every 0.1 seconds for at most a second whether it has ended, answers with its exit code if it has, and with 0 if it is still running. A missing `xdg-open` is a failure. Test the script on the Mac with stand-ins for `xdg-open` and `setsid` in a temporary folder: one that ends well, one that fails, one that stays for 5 seconds and is still alive after the answer.
- [ ] **3. No key service.** The sentence from Task 2 stands in one function, `keys_problem(system)`. The places that catch `CredentialError.Unsupported` and `AccessDenied` in `main`, `desk`, `desk_models`, `line` and `services` use it on Linux and keep today's words elsewhere.
- [ ] **4. Three tests hold only on the Mac,** as the run on Omarchy showed. "on the Mac the desktop host is used as before" and "on the Mac choosing a folder uses the system picker and a choice opens the project" return at once elsewhere. "extra project tabs can be scrolled in either direction" (`pkg/app/tabs_view_tests.blood:41`) counts on 84 points for the window's buttons: make it hold with 12 as well.
- [ ] **5.** Checks as in Task 2, and commit: `feat: the desktop's own folder dialog, and links that stay open`.

The folder dialog was opened on Omarchy itself, and closed when the program that asked was killed. Choosing a folder there is still to be tried by hand.

### Task 4: Corrections to the sandbox and git

**Files:** those of Task 1. Report: `/tmp/hades-system/engine2.report.md`. Found by running Task 1 on Omarchy: every escape was blocked and the ordinary tools worked.

- [ ] **1. The network choices do not start.** `PASTA_LOCAL` and `PASTA_FULL` end with `/usr/bin/bwrap`, and `linux_boxed` adds it again, so `bwrap` is asked to run `bwrap`: "execvp /usr/bin/bwrap: No such file or directory". It must be there once. Your test had the same mistake. Write its expected list by hand, from the plan, not from the code. For `.Full` also `--dns none` after `--config-net`: otherwise `pasta` writes a warning about name servers into the command's output, in spite of `--quiet`. In the test about local network access, the line that expects `.None` to refuse a server on 127.0.0.1 is for the Mac: on Linux that is the sandbox's own 127.0.0.1, which nobody else reaches.
- [ ] **2. Names for the internet:** not the folder `/run/systemd/resolve`, which holds a socket. For `.Full`: `--ro-bind-try /run/systemd/resolve/resolv.conf /run/systemd/resolve/stub-resolv.conf`, `--ro-bind-try /run/NetworkManager/resolv.conf /run/NetworkManager/resolv.conf`, `--ro-bind-try /run/resolvconf/resolv.conf /run/resolvconf/resolv.conf`.
- [ ] **3. A person without a name in Git.** On a new computer `git commit`, `git merge` and `git commit-tree` stop with "Author identity unknown", on every system. Before each of these the engine asks `git config --get user.name` and `user.email` in the same place. For what is missing it adds `-c user.name=Hades` or `-c user.email=hades@hades.invalid`. A name that is there always wins, and nothing is written into the person's settings. Tests: the engine's work with an empty `HOME` and `GIT_CONFIG_NOSYSTEM=1`, or whatever the tests' way of having no name is on a Mac, where git may invent one: check with `user.useConfigOnly=true` in the test's own settings.
- [ ] **4. The test "a planted repository cannot make the engine run its programs"** gets the right answer for Linux: there the script does plant it, `commit_work` refuses with the sentence from `stage_all`, and the marker is not there. On the Mac it stays as it is.
- [ ] **5. "An app and all it started end when Hades is gone, however it went",** `pkg/app/preview_runs_tests.blood`: on Linux the numbers in the two `.pid` files are those of the sandbox's own list, so `pv_gone` looks at strangers. Prove it another way, the same on both systems: the stubborn child adds a letter to a file in the worktree every 50 ms, and after the end the file stops growing. `ended` is signal 9 on the Mac and exit code 137 on Linux, where `pasta` passes it on.
- [ ] **6.** Checks as in Task 1, and commit: `fix: the network choices start on Linux, and Git needs no name`.

### Task 5: Icons and headings that are ours

**After tasks 2 and 3 are merged. Files:** new `pkg/app/icons.blood`, new `pkg/app/font_files.blood` (made by a script, like `face_pictures.blood`), `pkg/app/look.blood`, `pkg/app/main.blood`, `pkg/app/gallery.blood`, and every file that calls `v.system_symbol`; their tests. Report: `/tmp/hades-system/icons.report.md`.

Apple's symbols exist only on the Mac. Elsewhere they are empty boxes. `pkg/app/fonts` holds two small fonts, both free to ship: `hades-icons.ttf` with 28 icons cut from Lucide, and `hades-headings.ttf`, Barlow Condensed Medium, in place of Avenir Next Condensed. Long text keeps the system's own typeface on every system.

- [ ] **1.** `font_files.blood` holds both as base64, as the faces are held. `scripts/` or the comment at its top says how it is made.
- [ ] **2.** `font_dir(dir)`: on a system that is not the Mac, the two files are written to `DATA FOLDER/fonts` when they are missing or differ, before the window opens. `fonts()` takes that folder and registers `FACE_SIGN` and a new `FACE_ICON` (`ui.FACE_USER + 1`) by their paths. A path with a slash is a file for Blood. On the Mac it stays Avenir, and no file is written. If writing fails, Hades starts with the system's typeface and without icons, and does not stop. The gallery and `show_stopped` use the same.
- [ ] **3.** `icon(mut v, key, name, box, pt, weight, color)` in `icons.blood` is the only place that draws an icon. On the Mac it calls `v.system_symbol` with the arguments of today, so not one point moves. Elsewhere it draws the character of that name in `FACE_ICON`, centred in the same box, as decoration that no screen reader reads and no pointer hits. All 18 calls of `v.system_symbol` go through it. The table of names, a test for each: every name that any screen can ask for is in it, and an unknown name draws the wrench.

  ```
  {"arrow.clockwise": 57673, "arrow.up": 57418, "checkmark": 57452, "checkmark.circle": 57894, "checkmark.circle.fill": 57468, "chevron.down": 57453, "chevron.left": 57454, "chevron.right": 57455, "circle": 57462, "clock": 57479, "doc.text": 57548, "exclamationmark.triangle.fill": 57747, "eye": 57530, "folder": 57559, "gearshape": 57684, "globe": 57576, "info.circle.fill": 57593, "lightbulb": 57794, "magnifyingglass": 57681, "pencil": 57849, "person": 57759, "plusminus": 58124, "sidebar.left": 57642, "terminal": 57729, "tray.and.arrow.up": 57758, "wrench": 57777, "xmark": 57778, "xmark.circle": 57476}
  ```
- [ ] **4.** Checks: as in Task 2. Commit: `feat: Hades brings its own icons and heading typeface where Apple's are missing`.

---

## After both, by the reviewer

- [ ] Read both changes, merge, `blood check`, all tests on the Mac.
- [ ] In Debian, in Docker: the tests of `hades.engine`, `charon.client` and the new files of `hades.app`; `secret-tool` with a real key service; `hades.app.main.main` is built and opens under X11.
- [ ] On the Mac, with a data folder for trials: sign-in, a key that was saved before is still found, invite link on the clipboard, folder picker, a picture of a person, a task that runs commands, a preview.
- [ ] Later, on real Linux: Wayland, the picker, the key service's question to unlock.
- [ ] Every screen in a window 626 points wide, as Omarchy gives it.
- [ ] Done on Omarchy: `secret-tool` with a real key service in a session of its own, secrets of 5 to 20,000 bytes, a shorter one after a longer one, deleting, not found, and no service.
- [ ] Not in this step: the Browser tool and pictures of pages on Linux, previews that a browser outside reaches, packages, and all of Windows.

## Task 6: What the hand check on Linux found

**Branch:** `wb-system-engine` (Task 5 is committed there). Own files: `pkg/app/terminal_font.blood`, `pkg/app/launch_view.blood`, the place where the device id is made, `pkg/app/main.blood` (only the text `"mac"` passed to `default_config`), and their tests.

- [ ] **Step 1: The shell's font must not take the icons' slot.** `FACE_SHELL` is `FACE_SIGN + 1u8`, the same number as `FACE_ICON`. On a computer with a Nerd Font every icon would turn into another symbol. Move the shell's two slots to `FACE_SIGN + 2u8` and `FACE_SIGN + 3u8`. Test: the four slots `FACE_SIGN`, `FACE_ICON`, `FACE_SHELL`, `FACE_SHELL_BOLD` are all different.
- [ ] **Step 2: "Open your first project" needs a field for the folder's path.** When no folder dialog opens, the message says "Type the folder's path instead", but the first-start page has no field. When, and only when, the page shows that message, draw a labelled field "Project folder" and the button "Open this folder" under it, reusing the field and messages of the New task page and the same check of the folder. Enter in the field does the same as the button. Same on the empty main page ("Open a project") if it can show that message. Tests: no field without the message; with it the field is there, and a typed path opens the project; a folder without Git shows the usual message.
- [ ] **Step 3: The device id does not say "mac" on every system.** New ids start with `device-` instead of `mac-`. Ids that are already saved stay exactly as they are, since tasks and teams refer to them. Look for every place that reads the prefix (search for `mac-`) before you change it; samples and tests may keep theirs. Test: a new id starts with `device-`; a saved `mac-…` id is loaded unchanged.

## Task 7: Linux looks like the Mac

**Branch:** `wb-system-engine`. The files in `pkg/app/fonts` and `pkg/app/linux/fonts.c` are ready and tried on Omarchy: do not change them. Own files: `scripts/make-font-files.py`, `pkg/app/font_files.blood`, `pkg/app/look.blood`, `pkg/app/package.blood`, `pkg/app/main.blood`, `pkg/app/gallery.blood`, `pkg/app/desktop.blood`, `pkg/app/launch_view.blood`, `pkg/app/welcome_view.blood`, `pkg/app/diff_files_view.blood` and what builds its rows, the History view, and their tests.

- [ ] **Step 1: All seven typefaces.** `scripts/make-font-files.py` and `font_files.blood` also hold `hades-text-regular`, `-medium`, `-semibold`, `-bold` and `hades-mono` (the icons and headings files changed: run the script). `font_dir_for` writes all seven, still only when missing or different, and never on the Mac. Tests as for the two.
- [ ] **Step 2: Every text uses them on Linux.** `package.blood`: `linux/fonts.c`, the symbol `hades_fonts_use`, the library `fontconfig`. A service `Typefaces` with `use_folder(folder: str) -> bool`, built like `FolderDialog` in `desktop.blood` (`@target(os: "linux")`, elsewhere it answers false without calling C). Call it in `main.blood` and `gallery.blood` right after `font_dir`, before the window opens, also for the window of a failed start, and not with an empty folder. On false Hades goes on with the system's typeface. Test: an empty folder is never handed over; a fake answering false changes nothing else.
- [ ] **Step 3: One sentence, one constant.** `NO_PICKER` in `launch_view.blood` repeats `NO_FOLDER_PICKER` in `desktop.blood`: keep `NO_FOLDER_PICKER` only.
- [ ] **Step 4: A wrong folder keeps the field.** After a typed path that is no Git project the field disappears, so the person must press Choose folder again. Keep the field, with what was typed, until a project opens or the page is left: a flag in `State`, set when the no-dialog message comes, cleared when a project opens. The rule "only without a dialog" stays: a working dialog never shows the field. Tests for both.
- [ ] **Step 5: A file that is no text says so.** The change of a file with a zero byte, or with bytes that are no UTF-8, is shown as unreadable characters. Git must keep `--text` (an agent must not be able to hide a change by an attribute), so decide it where the view's rows are made: when an added or removed line of a file contains U+0000 or U+FFFD, show one quiet row "This is not a text file." instead of the file's lines. Name, "new" and the counts stay. Tests: a compiled Python file, an ordinary file beside it in the same change, a text file with accents and emoji stays as it is.
- [ ] **Step 6: Plain History.** "Mira a tool finished" becomes "A tool that Mira used finished", and "Mira used tool read_file" becomes "Mira used the tool read_file". Look at the other lines of History for the same kind of fault and mend those too. Update the tests that name the old words.
