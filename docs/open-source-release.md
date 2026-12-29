# Open-source release checklist

This checklist prepares Hades for a first public source release. It is for maintainers. Preview downloads at `/download/` are already public; this checklist covers source publication, not download access.

The repository-side preparation is done: license and notice files are in every 0.1.20 package, repository hygiene files are present, and the source, history and artifact checks are recorded below. The unchecked items need the owner of the repository, Apple, GitHub or the release Mac.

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

- [ ] Confirm who owns each contribution and that the repository's contents, including `charon/`, app icons, marks and logo, face pictures, website design images and portraits under `docs/superpowers/specs/2026-12-26-website/`, and other bundled media, may be distributed under MIT and the existing third-party terms. Resolve any asset whose rights are not established before publication; the MIT license does not grant rights to third-party assets or marks.
  - The twelve faces in `pkg/app/face_pictures.blood` were made with an image model and have no real person; the five `site-*.jpg` files under the website design folder are byte-identical copies. The owner still needs to confirm the model's terms and ownership for these images and the icon/design assets.
- [ ] Confirm contributor, employment or contractor agreements allow publishing the code under MIT, including Hades-owned Charon code. If outside contributions are accepted later, confirm contribution licensing terms.
- [ ] Verify that the Hades and Mashed Potato Studios names, icons and marks are owned or licensed for public source distribution, and decide whether any brand or trademark note or asset removal is needed.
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
- [ ] Launch the app and check first start without saved state: open the window, choose **Work without an account**, open Settings, and confirm the expected screens appear and no local-only file is missing. Do not use real provider keys or personal projects for the smoke test. Remove the disposable data folder afterwards; local builds are unsigned and separate from signed release artifacts.
  - The packaged Windows 0.1.20 app was launched in an interactive desktop session with a disposable data folder and created its `hades.db`, `settings.json`, `fonts`, `preview`, `requests`, `updates` and `lock` files. A manual click-through of **Work without an account** and Settings remains.
- [ ] Optionally run `sh charon/check.sh` for the standalone Charon check; it needs ports 4400 and 4401 free and leaves its work folder under `${TMPDIR:-/tmp}/charon-check` unless `CHARON_CHECK` is set.

### 4. Repository, workflow and release settings

- [ ] Review repository visibility, default branch (`main`), branch protection or rulesets for `main`, required reviews and required status checks before switching to public. The repository is currently private; branch protection and rulesets become available when it is public. The owner will switch visibility. The merged remote branches `windows`, `blood-orca-coding-agent` and `github-sign-in` were deleted; `backup/panels-window` remains unmerged and should be reviewed before publication.
- [x] Review fork and pull-request workflow permissions: least-privilege `GITHUB_TOKEN` permissions (`contents: read` by default), whether workflows run on forks, approval for first-time contributors, secret isolation for fork pull requests, and whether any `pull_request_target` or privileged workflow exists. The only workflow is `.github/workflows/linux.yml`: it is manually dispatched (`workflow_dispatch`), has `permissions: contents: read`, uses no secrets, pins its actions by commit SHA, and has no `pull_request_target` or privileged fork trigger. It is not pull-request CI. Keep release secrets out of workflows triggered by pull requests.
- [x] Review GitHub Actions settings: allowed actions, pinned actions by commit SHA, and artifact retention. `allowed_actions` is now `selected` with only GitHub-owned actions allowed, SHA pinning is required, the default workflow permission is read-only, and pull-request approval is not granted to workflows. Artifact retention is three days.
- [ ] Fix or verify GitHub Actions billing/spending limit before relying on workflows, and decide whether to add pull-request CI before or after publication. Existing Linux workflow dispatches did not start because of an account billing/spending-limit message.
- [ ] Review GitHub App and sign-in settings: the public client ID and short name in `pkg/connect/github_sign_in.blood`; no client secret or private key; app ownership, device flow, callback settings, permissions and installation policy. The public GitHub App metadata matches `docs/github.md` (no webhook events, no client secret; permissions: actions/checks/statuses read, contents/pull_requests/repository_creation/workflows write, metadata read). The owner should still confirm app ownership and installation policy in GitHub. See [docs/github.md](github.md).
- [ ] Review signing and release settings outside the repository: `pkg/update/keys.blood` holds only public keys; the update private key is kept in the release Mac Keychain and the spare key on an offline USB stick, not in the repository, history or artifacts; Apple signing and notarization credentials; Vercel project, domain, firewall and environment variables (including the contact-form secret); Resend; invite storage (`invites.json`); nightly schedule; and the release settings described in [docs/releases.md](releases.md). The spare key is not made yet: `SPARE_KEY` in `pkg/update/keys.blood` is empty and `release status` still reports that the spare key is not put away. Make the offline spare key, add its public half, and set `spare_put_away` in the release Mac's `settings.json` before publication.
- [x] After any history rewrite, credential rotation or artifact cleanup, repeat the checks in sections 1 and 2 before publication. No history rewrite, credential rotation or artifact cleanup was performed for this preparation; the checks above are current.

## Verification boundary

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
