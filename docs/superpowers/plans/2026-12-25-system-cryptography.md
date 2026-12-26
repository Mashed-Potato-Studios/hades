# Cryptography from the system: Implementation Plan

> **For the agentic worker:** the design is `docs/superpowers/specs/2026-12-25-hades-version-1-design.md`, section 7. It is binding. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Nothing that guards a secret uses Blood's own cryptography. SHA-256, comparing secrets and checking OpenAI's signature are done by the operating system: on the Mac by CommonCrypto and Security, on Linux by OpenSSL's libcrypto. Windows comes later.

**Architecture:** One package, `charon/crypto`, with one Blood file and one C file for each system behind the same names. It is a service, `charon.crypto.System`. Blood lets only `main` and tests provide a service that calls C, so every function on the way says `needs { charon.crypto.System }`, and each program provides it once.

## Global Constraints

- Everything under "Global Constraints" and "Lessons about Blood" in `docs/superpowers/plans/2026-12-25-ai-team-step-1.md` applies, except its list of files and the folder of its reports. The report goes to `/tmp/hades-crypto/crypto.report.md`.
- Nothing in `charon/` may use a `hades` package. Never run `blood cache prune`. Do not start Docker.
- What a person sees does not change. No fallback to Blood's functions anywhere. If the system fails, the `assert` in the package stops the action.
- Do not change the meaning of the code in `charon/crypto`. It is already in your folder, not committed, and was tried on 2026-12-25: its five tests pass, a Mac program and a static Linux program were built with it, and the Mac program gave the right answers.
- `blood test charon.crypto` without `-k` once ran for minutes at full load while the rest of the workspace did not check. Start it when the workspace checks. Put a limit on every command: `perl -e 'alarm 600; exec @ARGV' blood test …`. Stop only what you started.
- Run the tests of at most three packages at the same time, and builds one after the other.

## Steps

- [ ] **1. The package is known.** Add `"crypto"` to the members in `charon/workspace.blood`, and `crypto` to the lint and test lists in `charon/check.sh` (its comment counts the test suites). The workspace above takes `charon/*` already. Run `blood pkg lock`.
- [ ] **2. `charon.core`.** In `charon/core/package.blood` add the dependency. In `charon/core/secrets.blood`, `fingerprint` and `challenge` use `charon.crypto.sha256` and `same` uses `charon.crypto.same`, each with `needs { charon.crypto.System }`.
- [ ] **3. The need goes up.** Follow `blood check --all-errors`. Where a function has a bundle, such as `Serving`, `Working`, `Machine`, `System`, `Desking`, add it to the bundle and not to each function. Provide `charon.crypto.System` beside `std.sys.Random.Live` in the programs: `pkg/app/main.blood`, `pkg/app/gallery.blood`, `pkg/server/server.blood`, `pkg/accounts`, `pkg/proofs`, `charon/example`, as far as they need it. Tests get it in their rig bundles where they have one. Add `allow_ffi: true` to a dependency only where Blood asks for it.
- [ ] **4. OpenAI's identity token,** `pkg/connect/identity.blood`: `signed_by` goes away, and the closure in `verified` calls `charon.crypto.rs256_ok(key.n, key.e, input, signature)`. The check of the key is inside it, so `tls.rsa_key_ok` goes away too. Remove the `tls` dependency from `pkg/connect/package.blood`. `jwt` stays, for taking the token apart and for its rules about time, issuer and audience. Write first, in `chatgpt_tests.blood` or a new `identity_tests.blood`: a token whose text was changed after signing, a token signed with a key of 1,024 bits, and a published key with the exponent 3 are all `NotTrusted`. The spoilt tokens there already must still be refused.
- [ ] **5. Names of pictures,** `pkg/engine/proof.blood`: `store_picture` uses `charon.crypto.sha256`.
- [ ] **6. The Linux server,** `scripts/build-server.sh`: fetch these too, from the same folder and checked the same way. Of the first keep only `usr/include/openssl`, of the second only `usr/lib/libcrypto.a`. The folder of the C library is now `$arch-2`, so an old one is not taken for complete. Correct the sizes in the comment at the top.

  ```
  x86_64
  cef8bd414bbf8921f193984493affaf18d2b5ae588382acf5c704bcd9f207494 openssl-dev-3.5.10-r0.apk
  8425a84dd3782a28947556cb0f912c3a64d18d30fe7f7bb123490386d33dab10 openssl-libs-static-3.5.10-r0.apk
  aarch64
  5deb44f9839386730f68a6aa3f9002eaca819cf7b490b2ce014c15dface8d0ba openssl-dev-3.5.10-r0.apk
  40282186938383d7f2860ee793d1f43c002076528d2b6f2d450f78fa338d651e openssl-libs-static-3.5.10-r0.apk
  ```

  Build both, x64 and arm64, into `/tmp/hades-crypto`. `file` must call both statically linked.
- [ ] **7. A guard,** `scripts/check-crypto.sh`: fails and names the line when a `.blood` file that is no `_tests.blood` file uses `std.crypto.` other than `std.crypto.SipKey`, or `tls.` in code. The word in a comment or in a `package.blood` does not count. Try it once with a forbidden line, then take the line out.
- [ ] **8. Release builds.** `--release` in `scripts/run-app.sh` and `scripts/build-server.sh`.
- [ ] **9. Words.** Correct what `charon/README.md`, `docs/accounts.md` and `docs/server.md` say about where the cryptography comes from, if they say anything. Name OpenSSL and its licence, Apache 2.0, in `docs/server.md`, because the server now contains it.
- [ ] **10. Check everything:** `blood check`, lint of the packages you changed (old advice in lines you did not touch may stay), all tests of every package under `charon/` and `pkg/` with `BLOOD_NO_VERDICT_CACHE=1` (`--all-reaching` where Blood asks for it), `charon/check.sh`, `scripts/check-crypto.sh`, and a build of `hades.app.main.main` into `/tmp/hades-crypto`. Do not start that app.
- [ ] **11. Commit** on your branch: `feat: SHA-256, secrets and signatures are checked by the operating system`. No attribution line. Write the report.
