# Making a release

Everything runs on the release Mac, from `~/Library/Application Support/Hades Release`. The program there is `release`. `release` alone prints every command.

## Once

1. `release install` builds and signs the program. Run it again after a change in `pkg/release`.
2. `settings.json` holds `signer` (the certificate's SHA-1), `notary_profile`, `vercel_team`, `vercel_project` and `github_repo` ("owner/name").
3. `release keys make` makes the key that signs new versions, in the login Keychain. Its public half goes into `pkg/update/keys.blood`.
4. The spare key, on a USB stick that is then put away:
   - `openssl genrsa -aes256 -out /Volumes/STICK/hades-spare.pem 3072`
   - `openssl rsa -in /Volumes/STICK/hades-spare.pem -pubout -out spare.pub.pem`
   - `release keys spare spare.pub.pem` prints what goes into `SPARE_KEY`. Then set `"spare_put_away": true` in `settings.json`.
   - Without both keys nobody who has Hades can be given a new version any more.

## A preview

1. Set `VERSION` in `pkg/app/version.blood` and write `site/new/VERSION.md`. The points at its top are what people see before they change over.
2. Push `main` to GitHub.
3. `release preview VERSION COMMIT`

It builds and tests on the Mac and, through `.github/workflows/linux.yml`, for Linux x64 and ARM. It sends the Mac app to Apple's check, signs `newest.json`, sends the site to Vercel and looks at what arrived. When any step fails, nothing goes online. Windows is not built by `release preview` yet: build its installer on a Windows 11 x64 computer with Git for Windows 2.98 or newer, Blood 0.0.28, clang and NSIS (`powershell -ExecutionPolicy Bypass -File scripts\build-windows.ps1 VERSION COMMIT DAY OUT`) and put `hades-VERSION-windows-x64-setup.exe` beside the Mac and Linux files before `release add`.

By hand, without GitHub: `release mac VERSION`, on Linux `scripts/linux-ready.sh` and `scripts/build-linux.sh`, on Windows `scripts\build-windows.ps1`, put all files into one folder, then `release add VERSION COMMIT FOLDER` and `release upload`. The Mac app includes `LICENSE` and `licences.md` in `Contents/Resources`. The Windows installer holds `hades.exe`, `hades-sandbox.exe`, `hades.ico`, `hades.png`, `LICENSE`, `licences.md` and `version`/`system`; it installs for the person who runs it under `%LOCALAPPDATA%\Programs\Hades` with Start Menu and desktop shortcuts and an uninstaller. The Linux tarball holds the program, installer, `LICENSE`, `licences.md` and `wgpu-licences.txt`. `release add` keeps the files, `newest.json` names the Windows installer for `windows-x64`, and the download page offers it. Windows updates are installed by hand from the download page because Hades does not change itself over on Windows yet. The Windows build embeds `pkg/app/icon/hades.ico` into `hades.exe` and sets the window icon at startup.

## Every night

`release nights on` makes a nightly at 03:00 from `main`, `release nights off` stops that. A nightly from an unchanged `main` is not made. While the screen is locked macOS hides the login for Apple's check, so the Mac has to be unlocked at that time, or nothing goes online. `release status` says what the last one did and what needs a person.

## Invites

`release invite "Name"` prints a link, once. `--nightly` adds nightly versions. `release uninvite "Name"` takes it away. Each sends the site again.

The latest preview is public on `/download/` and in the signed feed at `/updates/newest.json`. Existing invite links still serve older clients and can offer nightly builds. The invite request form and its Resend handler are kept in source for reuse and are excluded from the public site.
