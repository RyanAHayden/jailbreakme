# JailbreakMe

Static lock-screen site (`index.html`, `style.css`, `app.js`, `ios.js`) plus an iOS wrapper app (`ios/`) built on
Linux without Xcode. All iOS/exploit work lands on the `jailbreak` branch; `main` stays the clean static site.

- `ios/` — SwiftUI `WKWebView` shell around the root web assets, built on Linux like `~/repos/openwhispr-local/ios`
  and `~/repos/iFizBox/native`: `ios/build.sh [--unsigned|--compile|--probe]`.
- Build env: `SWIFT_TOOLCHAIN` (swift.org 6.4.x Linux toolchain), `IOS_SDK` (`iPhoneOS27.1.sdk`), `ld64.lld`,
  `rcodesign`. Never hardcode user-specific absolute paths in scripts; read env vars and fall back to `PATH`.
- Gate: `tools/check.sh` runs `node --test` and `ios/build.sh --compile` (skipped with a note if the iOS toolchain
  isn't set in the environment).
- Style: lean and factual (see `README.md`, `app.js`, `ios.js`); terse comments, no decorative emoji in build output.

## Hard rules
- Every merge that changes the app or bundled web assets publishes to the shared tailnet app source automatically via
  `tools/publish.sh` (`[hooks] merge` in `runner.toml`): never call `ipa-send` from inside `ios/build.sh` or by hand
  from a task.
- Never commit a duplicate copy of the root static files under `ios/JailbreakMe/Web/`; `ios/build.sh` copies them from
  the repo root at bundle time.
- One plain shell command at a time; delete only paths named in full; never `git reset --hard`, `git clean`,
  `git stash`, `git push --force`.

Tasks: this repo is worked by agent-runner. Queue work with `agent-runner plan add`, never edit `plan/TODO.md` by
hand, and never merge `task/*` or `wip/*` branches.
