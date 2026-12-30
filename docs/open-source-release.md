# Open-source release checklist

This checklist prepares Hades for a first public source release. It is for maintainers. Preview downloads at `/download/` are already public; this checklist covers source publication, not download access.

The repository-side preparation is done: license and notice files are in every package, repository hygiene files are present, and the source, history and artifact checks are recorded below. The remaining owner decisions and repository visibility are recorded in section 4; the repository becomes public when its owner switches its visibility.

## What is already in the repository

- [LICENSE](../LICENSE): the MIT License for Hades-owned code and documentation, including Hades-owned code in `charon/`. Third-party terms are unchanged.
- [README.md](../README.md): public description, download links, local build steps, sign-in and model notes, and license scope.
- [CONTRIBUTING.md](../CONTRIBUTING.md): issue and pull-request workflow, source map, checks, and licensing of contributions.
- [CODE_OF_CONDUCT.md](../CODE_OF_CONDUCT.md): Contributor Covenant 2.1 with the project contact.
- [SECURITY.md](../SECURITY.md): private vulnerability reporting to the contact in `site/settings.json`.
- [Issue forms](https://github.com/Mashed-Potato-Studios/hades/tree/main/.github/ISSUE_TEMPLATE) and a [pull-request template](../.github/PULL_REQUEST_TEMPLATE.md): they ask for the version, system, safe reproduction steps, checks, and reminders not to post credentials or vulnerability details publicly.
- [.gitignore](../.gitignore): local build and tool state plus common credential, invite and keychain file names.

## Publication gates

### 1. Secrets and private material in the current tree and Git history

- [x] Search the current tree for secrets, private keys, tokens, personal email addresses, local paths or computer names, and user or project data. The scan found only deliberately public values: the public update keys in `pkg/update/keys.blood`, the GitHub App client ID in `pkg/connect/github_sign_in.blood`, the contact in `site/settings.json`, and public third-party license notices. No private project paths, personal computer names, private project emails, tokens or private keys remain. The avatar test URL uses a generic non-numeric name instead of a personal GitHub handle.
- [x] Review the full reachable Git history, not only `HEAD`: every branch, remote branch, tag, merge commit, deleted file and older version of current files. The history scan covered all branches and merge commits, there are no tags, and `git fsck --full --unreachable --no-reflogs` reported nothing. The only historical credential-shaped path was `deploy/keys.env`, added empty in `e0ebd779` and deleted in `a1b56ad5`; no values were ever committed. Commit author metadata uses the public GitHub noreply address.
- [x] Inspect release artifacts and workflow artifacts: GitHub has no Releases, tags or Actions artifacts. The public 0.1.19 and 0.1.20 Windows zips, Linux tarballs and Mac bundles contain no credentials, invite secrets, database copies or project data. The signed update file contains only public download paths, sizes and hashes. After the 0.1.20 upload, the old 0.1.19 download paths return 404.
- [x] Confirm that no real or suspected secret was found, so no credential rotation or history rewrite was needed. No history rewrite was performed.
- [x] Confirm that no release signing private key or spare key, Apple signing identity or notary credential, Vercel or Resend credential, GitHub App private key or client secret, invite secret (`invites.json`), database copy or user project data is in the repository, history or published artifacts. The update private key stays in the release Mac's login Keychain outside the repository; only its public half is in `pkg/update/keys.blood`. The spare key is not made yet (see section 4).

### 2. Contributor and asset rights, attribution and notices

- [x] Confirm who owns each contribution and that the repository's contents, including `charon/`, app icons, marks and logo, face pictures, website design images and portraits under `docs/superpowers/specs/2026-12-26-website/`, and other bundled media, may be distributed under MIT and the existing third-party terms. On 2026-12-29 the owner confirmed that the twelve AI-generated faces in `pkg/app/face_pictures.blood`, the icon, design images and other bundled media belong to Mashed Potato Studios, and that the Hades and Mashed Potato Studios names, icons and marks belong to Mashed Potato Studios. They may be distributed with the repository under MIT and the existing third-party terms.
- [x] On 2026-12-29 the owner confirmed that the repository contents, including Hades-owned Charon code, belong to Mashed Potato Studios and may be published under MIT. Contribution licensing terms apply to outside contributions accepted later.
- [x] The Hades and Mashed Potato Studios names, icons and marks are owned by Mashed Potato Studios for public source distribution.
- [x] Preserve existing third-party notices and verify that they cover everything that ships. The notices are:
  - `site/licences.md`, generated by `scripts/make-licences.sh` from the repository's notice files and `~/.blood/default/LICENSE` plus `THIRD-PARTY-NOTICES.md`;
  - `pkg/app/fonts/Barlow-OFL.txt`, `pkg/app/fonts/Inter-OFL.txt`, `pkg/app/fonts/JetBrainsMono-OFL.txt` and `pkg/app/fonts/Lucide-LICENSE.txt`;
  - `pkg/release/linux/wgpu-licences.txt`;
  - Blood and its package notices.
  - Packaging copies the MIT `LICENSE` and `site/licences.md` into the macOS app bundle under `Contents/Resources/`, and puts `LICENSE` and `licences.md` beside the program in Linux and Windows packages. The Linux package also includes `wgpu-licences.txt`. The Mac and Linux/Windows build scripts refuse missing or empty notices.
- [x] Regenerate or check `site/licences.md` against the exact pinned Blood and shipped packages before publication. On the release Mac with the pinned Blood 0.0.21, the generated content matched the committed `site/licences.md` byte for byte; license texts are complete and unchanged, and the MIT `LICENSE` covers only Hades-owned work.
- [x] Verify notice coverage in every platform package and artifact by inspecting the built files. The published 0.1.20 artifacts were inspected:
  - `Hades-0.1.20.dmg`, `Hades.app` and `Hades-0.1.20-mac-arm64.tar.gz` contain `LICENSE` and `licences.md` under `Contents/Resources/`; both match the repository files, `codesign --verify --strict` passed, and `spctl` accepted the app and disk image as notarized Developer ID.
  - `hades-0.1.20-linux-x64.tar.gz` and `hades-0.1.20-linux-arm64.tar.gz` contain `hades/LICENSE`, `hades/licences.md` and `hades/wgpu-licences.txt`; all match the repository files and the binaries have the expected x86-64 and aarch64 architectures.
  - `hades-0.1.20-windows-x64.zip` contains `hades\LICENSE` and `hades\licences.md`, both matching the repository files, alongside `hades.exe` and `hades-sandbox.exe`.

### 3. Clean-checkout build and smoke test

- [x] From a clean clone with no local build state, follow [README.md](../README.md) with the pinned Blood 0.0.21 setup, then run:

      blood pkg fetch
      blood check
      blood test pkg charon --all-reaching --timeout 60
      sh pkg/release/linux/install_tests.sh   # Linux
      sh scripts/run-app.sh /tmp/hades-smoke   # use a disposable data folder

  A clean clone of `main` at `ac95a26` passed `blood pkg fetch` (25 verified dependencies), `blood check`, `blood test pkg charon --all-reaching --timeout 60` (2,135 passed, 0 failed; one timing-sensitive hub test failed once while Linux builds were running, then passed alone and in a full rerun) and `node --test site/ask_test.mjs` (14 passed). `sh pkg/release/linux/install_tests.sh` passed 32 checks in Ubuntu 24.04 x64 under WSL. The Windows and Linux release scripts built the 0.1.20 artifacts from the same commit.
- [x] Launch the app and check first start without saved state. The owner has used the 0.1.21 and 0.1.22 preview builds on this computer through setup, sign-in, project and task screens; the packaged Windows 0.1.20 app also created its `hades.db`, `settings.json`, `fonts`, `preview`, `requests`, `updates` and `lock` files in a disposable folder. Local builds are unsigned and separate from signed release artifacts.
- [ ] Optionally run `sh charon/check.sh` for the standalone Charon check; it needs ports 4400 and 4401 free and leaves its work folder under `${TMPDIR:-/tmp}/charon-check` unless `CHARON_CHECK` is set. Not run; the release build and package tests cover Charon's used packages.

### 4. Repository, workflow and release settings

- [ ] Review repository visibility, default branch (`main`), branch protection or rulesets for `main`, required reviews and required status checks before switching to public. The repository is currently private; branch protection and rulesets become available when it is public. The owner will switch visibility. Reviewed on 2026-12-29: the default branch is `main`; the merged remote branches `windows`, `blood-orca-coding-agent` and `github-sign-in` are gone; `backup/panels-window` remains unmerged as an older draft (`fdd3fa2`, 2026-12-27) and should be deleted or kept as a backup before publication.
- [x] Review fork and pull-request workflow permissions: least-privilege `GITHUB_TOKEN` permissions (`contents: read` by default), whether workflows run on forks, approval for first-time contributors, secret isolation for fork pull requests, and whether any `pull_request_target` or privileged workflow exists. The only workflow is `.github/workflows/linux.yml`: it is manually dispatched (`workflow_dispatch`), has `permissions: contents: read`, uses no secrets, pins its actions by commit SHA, and has no `pull_request_target` or privileged fork trigger. It is not pull-request CI. Keep release secrets out of workflows triggered by pull requests.
- [x] Review GitHub Actions settings: allowed actions, pinned actions by commit SHA, and artifact retention. `allowed_actions` is now `selected` with only GitHub-owned actions allowed, SHA pinning is required, the default workflow permission is read-only, and pull-request approval is not granted to workflows. Artifact retention is three days.
- [x] GitHub Actions billing: the owner confirmed the account is not paid for Actions and workflow minutes stay limited; GitHub Actions is not relied on for releases. Pull-request CI is not required before publication.
- [x] Review GitHub App and sign-in settings: the public client ID and short name in `pkg/connect/github_sign_in.blood`; no client secret or private key; the public GitHub App metadata matches `docs/github.md` (no webhook events, no client secret; permissions: actions/checks/statuses read, contents/pull_requests/repository_creation/workflows write, metadata read). On 2026-12-29 the owner confirmed the GitHub App belongs to Mashed Potato Studios. See [docs/github.md](github.md).
- [x] Review signing and release settings outside the repository: `pkg/update/keys.blood` holds only public keys; the update private key is kept in the release Mac Keychain. On 2026-12-29 the spare key was made, its private half stored apart from the release Mac on the owner's other MacBook (encrypted, with its passphrase in that Mac's login Keychain), its public half added to `SPARE_KEY` in `pkg/update/keys.blood`, and `spare_put_away` set to `true` in the release Mac's `settings.json`. Apple signing and notarization credentials, Vercel project, domain, firewall and environment variables (including the contact-form secret), Resend, invite storage (`invites.json`), the nightly schedule, and release settings are as described in [docs/releases.md](releases.md).
- [x] After any history rewrite, credential rotation or artifact cleanup, repeat the checks in sections 1 and 2 before publication. No history rewrite, credential rotation or artifact cleanup was performed for this preparation; the checks above are current.

## Verification boundary

Updated 2026-12-29 for 0.1.21 and 0.1.22:

- Current tree scan found no private keys, tokens, personal paths, computer names or credentials. The six commits from `ac95a26` to `a856be9` were reviewed; the only token-shaped strings are code identifiers and test fixtures, not secrets.
- The reachable history has no tags, releases or Actions artifacts. Remote branches are `main` and the older draft `backup/panels-window`; no secrets are in that branch. Local-only unreachable objects from T3 checkpoints were not published.
- Published 0.1.22 artifacts and notices were verified: Mac tar.gz contains `LICENSE` and `licences.md` matching the repository; Linux x64 and arm64 tarballs contain `LICENSE`, `licences.md` and `wgpu-licences.txt` matching the repository; the Windows installer installs `hades.exe`, `hades-sandbox.exe`, `hades.ico`, `hades.png`, `LICENSE`, `licences.md`, `version` and `system`, and `hades.exe --version` reports `Hades 0.1.22 (a856be990e9e, 2026-12-29)`. All five public downloads matched their published sizes and SHA-256 hashes.
- Targeted tests on the release checkout passed: `pkg/release` 79/79, `pkg/site` 50/50 (after the docs, roadmap and hero page were added), `pkg/update` 20/20, `pkg/app/upgrade_work_tests.blood` 4/4 and `charon/client/browser_tests.blood` 4/4. The clean-build checks from 2026-12-28 remain recorded below.

Verified on 2026-12-28:

- `blood check` passed.
- `blood test pkg/release` passed 79/79, including the new check that the Mac app bundle includes `LICENSE` and `licences.md`.
- `blood test pkg/site pkg/update` passed 69/69.
- `blood test pkg/app -k "photo request"` passed 1/1.
- `sh -n scripts/build-linux.sh` passed.
- Clean clone at `ac95a26`: `blood pkg fetch`, `blood check`, `blood test pkg charon --all-reaching --timeout 60` (2,135/2,135) and `node --test site/ask_test.mjs` (14/14) passed.
- Ubuntu 24.04 x64 under WSL: `pkg/release/linux/install_tests.sh` passed 32 checks and `scripts/build-linux.sh` produced the x64 tarball. Ubuntu 24.04 arm64 under Docker produced the arm64 tarball. Windows 11 built the Windows zip.
- The 0.1.20 Mac app, DMG and tarball contain matching notices and pass `codesign`, `spctl` and notarization checks; the Windows zip and both Linux tarballs contain matching notices.
- `site/licences.md` matched the output generated from pinned Blood 0.0.21 on the release Mac.
- The current tree and full reachable Git history were scanned; no secrets were found.
- The 0.1.20 release was uploaded; `/updates/newest.json`, `/download/` and `/new/` show 0.1.20, all four listed archive hashes match downloads, and old 0.1.19 download paths return 404.

Not run: a manual click-through of the first-start **Work without an account** and Settings flow on a running window, and the optional standalone `sh charon/check.sh`. Legal ownership, trademark, account, branch-protection and spare-key decisions remain with the owner; the unchecked items above are not cleared by these tests.
