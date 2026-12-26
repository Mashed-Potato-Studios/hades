# Previews on Linux

**Goal:** a task's app that runs on Linux can be opened from Hades in the person's own browser, and from nowhere but this computer.

**Now:** the app runs in the task's sandbox with a network of its own (`pasta`), so its printed address leads nowhere outside. The Browser tool has no web view on Linux and shows one button only, so nobody can press "Run this app" there.

**Not in this step:** a page inside Hades on Linux, "Point", and pictures of pages for agents.

Read "Global Constraints" and "Lessons about Blood" in `2026-12-25-ai-team-step-1.md` first. You are on a Mac and cannot run the Linux half: keep choices in plain functions that take the system or the text of a file as a value, test those here, and the reviewer runs the rest on Linux.

## What was tried on Linux, 2026-12-26

- `/proc/PID/task/PID/children`, with PID the `pasta` that Hades started, names one process: the outer `bwrap`, in the app's network.
- `/usr/bin/pasta -f --quiet -I hades1 --host-lo-to-ns-lo -t 127.0.0.1/HOST:APP -T none -u none -U none --userns /proc/KID/ns/user --netns /proc/KID/ns/net` lets this computer reach port APP of the app at 127.0.0.1:HOST. The home network cannot reach it. Without `:APP` both ports are the same.
- When HOST is taken, it ends at once with exit code 1 and says "Address already in use".
- An app that listens on `::1` only, as Vite often does, needs `-t ::1/HOST:APP` instead: through 127.0.0.1 the page stays empty.
- `/proc/KID/net/tcp` and `/proc/KID/net/tcp6` list what listens in the app's network: the second field is ADDRESS:PORT in hexadecimal, the fourth is `0A` for a listener. An app on `::1` is `00000000000000000000000001000000:PORT`, on every address `00000000000000000000000000000000:PORT`, on 127.0.0.1 `0100007F:PORT`.
- The forwarder ends by itself when the app has ended.
- `pasta` runs with `-T auto`, which opens inside every sandbox each port that somebody listens on outside; so a forwarder on an app's own port makes that app fail with "Address already in use" inside its own network.

## Task 1: The app can be reached

**Files:** new `pkg/app/preview_reach.blood` and its tests, `pkg/app/preview_runs.blood` and its tests.

- [ ] **Plain functions** in `preview_reach.blood`, tests first:
  - `address_port(address) -> Option<u64>`: the port of a printed address, 80 or 443 when it names none, nothing for 0 or more than 65535.
  - `listens(tcp: str, tcp6: str, port) -> Listening`, one of `Nobody`, `Four`, `SixOnly`. `Four` for a listener on 127.0.0.1, 0.0.0.0 or `::` (which takes both), `SixOnly` when there is one on `::1` alone. Lines that are cut or no numbers are skipped. Other states than `0A` do not count.
  - `forward_args(kid: u64, host_port: u64, app_port: u64, six: bool) -> Vec<str>`: the line above. The list in the test is written by hand from this plan.
  - `reached_address(address, host_port, six) -> str`: the printed address with the new port. `localhost` stays. `127.0.0.1` becomes `[::1]` when `six`, and `[::1]` becomes `127.0.0.1` when not. Scheme, path, query and fragment stay as they are. When nothing changes the text is the same to the letter.
- [ ] **In the preview thread, only on Linux.** After `printed_address` finds an address, the run stays `.Starting` until the app can be reached, and only then becomes `.Running` with `reached_address`. At every turn of `poll_active`, without ever waiting there:
  1. read KID from the `children` file, then the two `net` files, until something listens on the port. After 10 seconds go on as if it were `Four`, or `SixOnly` when the printed host is `[::1]`;
  2. start the forwarder with `first_port(task, app_port)` outside: a stable port in 49152..=65535, never the app's port (when the hash lands on it, the next in the range). If it ends within 300 ms, start it with a free port instead: 5 tries, from 49152 upwards at a random place, never the app's own port. A forwarder still alive after 300 ms counts;
  3. when all fail: `.Failed` with "The app runs, but Hades could not open a way to it: " and the first line the forwarder said. The app is then ended too.
- [ ] The forwarder belongs to `Active`. It ends with the app, on Stop, when the app fails, when a new run replaces it, and when Hades closes. If it ends while the app still runs, start it again once with the same port; the second time, `.Failed` as above.
- [ ] The Mac does not change: no forwarder, the same turns, the same address. A test fixes that.
- [ ] Which program and which files are asked for goes through the services already in `needs`, so that a test can stand in for them: a test drives the Linux path here with a stand-in for the forwarder (a small shell script) and `net` files in a temporary folder. Give the folder that stands for `/proc` and the program as values.
- [ ] A real test for Linux only, skipped on the Mac the way the other tests of the sandbox are: an app that is a small Python server prints its address and is read from outside through the address in the news; the same again on `::1`; two tasks with the same port get two addresses, and each shows its own page; after Stop nothing answers.

## Task 2: The Browser tool without a web view

**Files:** `pkg/app/browser_pane_view.blood`, `pkg/app/preview_view.blood` if needed, `pkg/app/gallery.blood`, and their tests.

- [ ] When `s.browser.works` is false, the tool shows, from the top: the address field over the whole width with Enter and Escape as today, but no Back, Forward, Reload or Stop loading; the preview bar with "Run this app" or "Stop"; then what fits:
  - `preview_body_shown`: the same question, waiting and failure bodies as on the Mac;
  - the app of this task runs: "Your app is running at ADDRESS." and the main button "Open in your browser";
  - an address and no running app: the address as a quiet line and the button "Open in your browser";
  - no address: "Type an address above, such as localhost:3000. Pages open in your own browser."
- [ ] No "Point" there. Nothing opens by itself: the person presses the button.
- [ ] The keys for the address field work, the ones for Reload do nothing.
- [ ] Gallery scenes for the four cases, and a click test that presses every button in them with a pointer, at both sizes the other scenes use.

## Task 3: A small fault

**Files:** `pkg/app/launch_view.blood`, `pkg/app/welcome_view.blood`, their tests.

- [ ] When the field for a typed folder shows, "Open this folder" is the only red button: "Choose folder" is `.Plain` then.

## Check

`blood check`; `BLOOD_NO_VERDICT_CACHE=1 blood test hades.app --all-reaching --timeout 60`; `scripts/check-crypto.sh`; lint of changed files adds nothing. Commit each task on its own, conventional commits, no attribution lines.
