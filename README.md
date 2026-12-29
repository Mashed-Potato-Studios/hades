# Hades

Hades is a desktop preview for working on Git projects with AI agents, with a person in charge of review and merge. Agents plan a task, make changes in their own copy of the project, run the tests, and review each other's work. You approve the spec, allow network access when asked, and see every changed line before you merge.

Hades runs on macOS (Apple chip, macOS 15 or newer), Linux (x64 or ARM64), and as a preview on Windows 11 x64. It is a preview, and nobody outside the team has checked its protection yet. Read [Safety](https://hades-mps.vercel.app/safety/) before using it on a project whose loss or leak you could not live with.

## Download Hades

The newest preview can be downloaded for Mac, Windows and Linux. No invite is required. On Windows, unzip it, keep `hades-sandbox.exe` beside `Hades.exe`, and install Git for Windows 2.98 or newer for all users. Windows does not yet show a running project's pages inside Hades or change over to a new version by itself; [Help](https://hades-mps.vercel.app/help/) lists the limits and the one-time administrator step for local-network tasks.

- **Download:** https://hades-mps.vercel.app/download/
- **Help, install steps, requirements and removing Hades:** https://hades-mps.vercel.app/help/ (source: [site/help.md](site/help.md))
- **What is new:** https://hades-mps.vercel.app/new/
- **Safety and limits:** https://hades-mps.vercel.app/safety/ (source: [site/safety.md](site/safety.md))
- **Privacy:** [site/privacy.md](site/privacy.md)
- **Models and services:** [docs/models.md](docs/models.md)

## Build from a checkout

You need Git, network access for fetching dependencies, and the Blood toolchain pinned in [workspace.blood](workspace.blood): **Blood 0.0.21**. Put `blood` on your `PATH` so that `blood --version` prints `0.0.21`. Blood's releases are at https://github.com/anomalyco/blood/releases.

### macOS (Apple chip, macOS 15 or newer)

Install Apple's command-line developer tools and Blood 0.0.21 first:

    xcode-select --install
    # Install Blood 0.0.21 from https://github.com/anomalyco/blood/releases/tag/v0.0.21
    blood --version

Then fetch the locked dependencies and build and open Hades from the checkout:

    git clone https://github.com/Mashed-Potato-Studios/hades.git
    cd hades
    blood pkg fetch
    sh scripts/run-app.sh

`scripts/run-app.sh` builds a local, unsigned app and opens it. It accepts an optional data folder. Without one, Hades uses `~/Library/Application Support/Hades`.

### Linux (Ubuntu 24.04, x64 or ARM64)

`scripts/linux-ready.sh` prepares Ubuntu 24.04. It uses `sudo` unless you are root. Before running it, note what it changes on your computer:

- installs build and runtime packages with `apt-get`, including `git`, `clang-19`, `lld-19`, `sqlite3`, `openssl`, `python3`, Wayland/X11/DBus/font/SSL development packages, `bubblewrap`, `passt` and `libsecret-tools`;
- downloads Blood 0.0.21 and wgpu-native v29.0.1.1, checks their SHA-256, and replaces Ubuntu's `passt` with a Debian 13 build;
- copies wgpu headers and `libwgpu_native.a` into `/usr/local/include` and `/usr/local/lib`;
- installs Blood under `~/.blood/toolchains/v0.0.21`, links `~/.blood/default` and `~/.blood/bin/blood`, and writes a `clang-19` wrapper (`cc`) and `env` file into the folder you pass.

Choose a folder for those files, then load the generated environment and run Hades:

    sh scripts/linux-ready.sh "$HOME/hades-build-tools"
    . "$HOME/hades-build-tools/env"
    blood pkg fetch
    sh scripts/run-app.sh

On other Linux distributions, use `scripts/linux-ready.sh` as the list of packages and steps and install Blood 0.0.21 yourself. `scripts/run-app.sh` builds a local, unsigned copy; it does not build an installable package.

Ubuntu 24.04 and newer block bubblewrap user namespaces with AppArmor, so agents cannot run commands there unless that restriction is disabled. The Linux workflow disables it on its runner for tests (`sudo sysctl -qw kernel.apparmor_restrict_unprivileged_userns=0`); do that only if you understand the tradeoff.

### Windows (Windows 11 x64)

Install Git for Windows 2.98 or newer for all users (the 2.98 release candidate works), Blood 0.0.21, and LLVM's `clang` on `PATH` (or set `BLOOD_CC` to its path). Then fetch the locked dependencies, build Hades and `hades-sandbox.exe`, and open Hades:

    git clone https://github.com/Mashed-Potato-Studios/hades.git
    cd hades
    blood pkg fetch
    powershell -ExecutionPolicy Bypass -File scripts\run-app-windows.ps1

To build and pack a release zip by hand, from a checkout at the exact commit:

    powershell -ExecutionPolicy Bypass -File scripts\build-windows.ps1 VERSION COMMIT DAY OUT

It writes `OUT\hades-VERSION-windows-x64.zip` with `hades.exe`, `hades-sandbox.exe` and the notices. Local-network tasks on Windows need one administrator step per account, from a PowerShell in the `hades` folder:

    .\hades-sandbox.exe --setup-local

Agents' commands run in a Windows AppContainer with Git Bash. Running the app and looking at its pages inside Hades, and automatic change-over to a new version, are not part of the Windows preview yet.

### Other build notes

- Local builds are not signed, notarized, or uploaded. Official Mac signing and notarization, Linux and Windows release packages, the website and the signed update feed come from the maintainers' release process. See [docs/releases.md](docs/releases.md) and [CONTRIBUTING.md](CONTRIBUTING.md).
- Blood is pre-alpha. Hades pins 0.0.21; other Blood versions are not tested.

## Sign-in, models, and Charon

Hades works without an account. GitHub sign-in is optional: **Settings → GitHub** uses GitHub's device flow with Hades' GitHub App for pull requests. See [docs/accounts.md](docs/accounts.md) and [docs/github.md](docs/github.md). Model access is separate and comes from the service you choose: OpenRouter, a ChatGPT plan, OpenCode, Claude with an API key, or your own server. You pay that service, and its key or sign-in is kept in your computer's key storage. See [docs/models.md](docs/models.md).

**Codex CLI, OpenCode CLI and Pi CLI (preview):** switch any task to Codex, OpenCode, Pi or a pinned model from the AI chip in its message box; **Settings → General → Agents run in** sets the default for new tasks. Hades keeps tasks, stations, rules, the log, approvals and commits, while the CLI runs each station with its own sign-in and tools. No external CLI is wrapped by Hades's built-in command sandbox, and station tools such as notebook, page looks and subagents are not bridged yet. Read [docs/harnesses.md](docs/harnesses.md) before using one on work you need isolated.

`charon/` is a login kit in this repository and a workspace member. Some of its packages are used by Hades, but current Hades sign-in does not use Charon's accounts server, teams, or invites; Hades needs no accounts server. `charon/` is covered by the same MIT license for Hades-owned code. See [charon/README.md](charon/README.md), [docs/accounts.md](docs/accounts.md) and [docs/server.md](docs/server.md).

## Contributing and getting help

- Read [CONTRIBUTING.md](CONTRIBUTING.md) for the source map, checks and pull-request workflow.
- Read [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) for the community expectations and how to report unacceptable behavior.
- Report security problems privately as described in [SECURITY.md](SECURITY.md). Do not open a public issue for a vulnerability.
- Maintainers preparing a public source release: see [docs/open-source-release.md](docs/open-source-release.md).
- More documentation: [docs/agents.md](docs/agents.md) (agent profiles and permissions), [docs/harnesses.md](docs/harnesses.md) (Codex, OpenCode and Pi CLI harnesses), [docs/notes.md](docs/notes.md) (Developer Notebook), [docs/skills.md](docs/skills.md) (project rules and skills).

## License

Hades-owned code and documentation, including Hades-owned code in `charon/`, are licensed under the [MIT License](LICENSE). Copyright (c) 2026 Mashed Potato Studios.

The MIT license does not relicense third-party components or assets. Existing notices stay in place:

- [site/licences.md](site/licences.md) lists the third-party work that ships with Hades and its typefaces, including Blood and what Blood contains.
- [pkg/release/linux/wgpu-licences.txt](pkg/release/linux/wgpu-licences.txt) covers wgpu-native for Linux.
- Typeface and icon licenses: [pkg/app/fonts/Barlow-OFL.txt](pkg/app/fonts/Barlow-OFL.txt), [pkg/app/fonts/Inter-OFL.txt](pkg/app/fonts/Inter-OFL.txt), [pkg/app/fonts/JetBrainsMono-OFL.txt](pkg/app/fonts/JetBrainsMono-OFL.txt), and [pkg/app/fonts/Lucide-LICENSE.txt](pkg/app/fonts/Lucide-LICENSE.txt).

Release packages include the MIT license as `LICENSE` and these third-party notices as `licences.md`. On macOS they are in `Hades.app/Contents/Resources/`; on Linux and Windows they sit beside the program, and the Linux package also includes `wgpu-licences.txt`.

Before public source publication, maintainers still need to confirm rights for bundled assets, media and marks. [docs/open-source-release.md](docs/open-source-release.md) lists the remaining gates and does not mean the repository has been cleared for publication.
