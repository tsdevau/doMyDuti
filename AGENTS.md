# AGENTS.md

doMyDuti sets a chosen editor as the default macOS handler for code and development file extensions.  User-facing documentation lives in `README.md`; this file is for agents working on the repository.

## Files

| File             | Purpose                                                                                             |
| ---------------- | --------------------------------------------------------------------------------------------------- |
| `doMyDuti.sh`    | Main script.  Resolves the config and bundle ID, parses the JSONC, and writes Launch Services handlers in one batch via an inline Swift script, then restarts `lsd`. |
| `doMyDuti.jsonc` | Default config: optional `bundleId` plus an `extensions` array of `[".ext", "role"]` pairs.        |
| `install.sh`     | `curl \| bash` installer: downloads the script and config into the user's `PATH` and config directory. |

## How it works

- Each extension gets an extension-tag entry (`LSHandlerContentTag` / `public.filename-extension`) and, when macOS declares a type for it, a content-type entry (`LSHandlerContentType`, e.g. `public.json`).  Both are needed: a tag entry alone is ignored for declared types.  They live in `com.apple.LaunchServices/com.apple.launchservices.secure`, the same store Finder's "Change All…" uses.  Do not reintroduce per-extension `duti` or `LSSetDefaultRoleHandler` calls: macOS 26.4+ shows a confirmation dialog for each one.
- `duti` is not a dependency.  Runtime requirements are `swift` (Xcode Command Line Tools) and `osascript`; `jq` is optional, with a pure-bash fallback parser.
- The Swift block also removes `com.domduti.type.<ext>` entries left behind by an earlier version that registered custom UTIs.
- Config resolution order: `-c`, `$XDG_CONFIG_HOME/doMyDuti/doMyDuti.jsonc`, `~/.doMyDuti.jsonc`, then the script directory.  Bundle ID resolution: `-b`, then the `bundleId` in those same configs, then the script default.
- The default bundle ID `com.todesktop.230313mzl4w4u92` is Grok Build (formerly Cursor; the bundle ID did not change).  The editor still reads its project rules from `.cursor/`.
- Xcode-specific types (`.plist`, `.xib`, `.storyboard`, `.xcodeproj`, `.xcworkspace`) are intentionally excluded from the default config.

## Conventions

- Bash scripts must pass `bash -n`.  They target macOS's `/bin/bash` and BSD userland, so avoid GNU-only flags.
- Australian English in prose and output (e.g. "colour").
- Commits and PRs follow `.cursor/rules/conventional-commits-and-prs.mdc` and `.cursor/rules/no-ai-attribution.mdc`.
- Keep `README.md`, the script's `-h` text and this file in sync when options, requirements or resolution order change.
