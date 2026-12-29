# Contributing to Hades

Hades is a desktop app written in Blood. Issues and pull requests are welcome. Keep changes focused and small enough to review. Everyone participating in issues, pull requests and other project spaces is expected to follow the [Code of Conduct](CODE_OF_CONDUCT.md).

## Issues and larger changes

- Search existing issues before filing a new one.
- For a bug, include the Hades version (from About, or `hades --version`), your operating system and architecture, what you did, what happened, and what you expected. Add the shortest safe reproduction and any relevant logs or screenshots, with keys, tokens, invite links, personal paths and names, and project contents removed or redacted.
- For a larger change (a new subsystem, sandbox or permission behavior, signing or release changes, a new dependency, or license or asset changes), open an issue to agree on the approach before writing code.
- Security problems go through [SECURITY.md](SECURITY.md), not public issues. Do not put credentials, API keys, private keys, invite links, or other people's personal data in an issue or pull request.

## Source map

| Area | What lives there |
| --- | --- |
| [pkg/app](pkg/app) | Desktop window, screens and app state: setup, settings, task views, tools and panels, updates UI, icons, and Mac/Linux/Windows platform bridges. |
| [pkg/core](pkg/core) | Pure rules: event types, the fold from events to task state, goals, pulls, permissions, permits and network policy. |
| [pkg/engine](pkg/engine) | System-facing engine: agent loop, tools, prompts, model providers, sandbox, files, Git, commits, projects, Notebook and processes. |
| [pkg/panels](pkg/panels) | Pure panel layout rules. |
| [pkg/connect](pkg/connect) | Model-service discovery, sign-in and connection setup for providers, plus GitHub device sign-in. |
| [pkg/github](pkg/github) | GitHub project and pull-request queries and answers. |
| [charon](charon) | Reusable login kit and accounts server with its own workspace. Some packages are used by Hades; its accounts server is not used for current Hades sign-in. See [charon/README.md](charon/README.md). |
| [pkg/site](pkg/site) and [site](site) | Website generator in Blood, Markdown texts and static assets; `site/ask.mjs` is the contact-form handler. |
| [pkg/release](pkg/release) and [pkg/update](pkg/update) | Maintainer release program (Mac build/sign/notarize/upload, Linux packaging, site upload, invites) and shared update format and public keys. |
| [pkg/proofs](pkg/proofs), [scripts](scripts), [docs](docs) | Proof programs for risky assumptions, build and maintenance scripts, and documentation. |

## Development checks

Set up Blood 0.0.21 and fetch the locked packages first; [README.md](README.md) gives the macOS and Ubuntu 24.04 steps. At minimum, run:

    blood pkg fetch
    blood check

The existing Linux workflow [.github/workflows/linux.yml](.github/workflows/linux.yml) runs these checks on Ubuntu 24.04 x64 and ARM64:

    blood check
    blood test pkg charon --all-reaching --timeout 60
    sh pkg/release/linux/install_tests.sh

That workflow is manually dispatched (`workflow_dispatch`) for Linux builds. It is not pull-request CI, so do not assume these checks run automatically on a pull request. Its Linux bootstrap (`sh scripts/linux-ready.sh "$RUNNER_TEMP/tools"`) and AppArmor setting (`sudo sysctl -qw kernel.apparmor_restrict_unprivileged_userns=0`) are privileged GitHub runner setup, not routine local development. See [README.md](README.md) before running the Linux bootstrap on your own computer.

For local work, run the narrowest checks that cover your change, then the full set before opening a pull request:

- `blood check` for types and package declarations.
- `blood test pkg/core` for one affected package (for example `pkg/engine`, `pkg/app`, `pkg/connect`, `pkg/github`, `pkg/panels`, `pkg/site`, `pkg/release`, `pkg/update` or `pkg/proofs`), or `blood test charon/<package>` for a Charon package.
- `blood lint pkg/core` (name packages; a bare `blood lint` also checks downloaded packages and takes minutes).
- `blood test pkg charon --all-reaching --timeout 60` for the full set used by CI.
- `sh pkg/release/linux/install_tests.sh` on Linux for the installer tests.
- On Windows, `powershell -ExecutionPolicy Bypass -File scripts\run-app-windows.ps1` builds and opens a local app with `hades-sandbox.exe` beside it; `powershell -ExecutionPolicy Bypass -File scripts\build-windows.ps1 VERSION COMMIT DAY OUT` packs the release zip. Agent-command tests need Git for Windows 2.98 or newer and an interactive desktop session; set `HADES_SANDBOX_HELPER` to the built `hades-sandbox.exe` when running `blood test pkg/engine` from a terminal outside the app folder.
- `sh charon/check.sh` to check Charon standalone; it copies `charon/` elsewhere, builds the examples, and needs ports 4400 and 4401 free.
- `node --test site/ask_test.mjs` if you change `site/ask.mjs`.

## Pull requests

- Branch from `main` and keep each pull request to one focused change.
- Explain what changed and why, link the related issue, and note any limits or follow-up decisions.
- Add or update tests beside the code you change (`*_tests.blood`, or the Node test for `site/ask.mjs`). Update documentation and notices when behavior, supported systems, or third-party assets change.
- List the exact checks you ran and their results, and say which checks you could not run (for example Linux-only or macOS-only checks).
- Do not commit generated build folders (`.blood/`, `build/`), downloaded toolchains, credentials, or personal data.
- Changes to permissions, sandbox rules, signing or releases deserve extra care: explain the behavior change and include tests that show what is allowed and refused. On Windows the sandbox is a Windows AppContainer started by `hades-sandbox.exe`; keep its filesystem and network cases covered by `pkg/engine/sandbox_windows_tests.blood` and the real engine tests.

Official Mac signing, notarization, Linux packages, website uploads, update feeds and invites are maintainer-only steps described in [docs/releases.md](docs/releases.md). Contributors do not need Apple certificates, update signing keys, Vercel or Resend credentials, or the release Mac.

## Licensing of contributions

Hades-owned code and documentation in this repository is licensed under the [MIT License](LICENSE). By contributing, you agree that your Hades-owned contribution is provided under that license. Only submit work you have the right to license this way. Third-party components and assets keep their existing terms; preserve their notices and see [README.md](README.md#license) for the current list.
