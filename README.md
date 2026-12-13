# doMyDuti - Default File Handler Configuration

A portable, configurable script that sets your preferred text editor or IDE as the default handler for code and development file extensions **and content types (UTIs)** on macOS.

It writes extension-tag and content-type handlers straight into the Launch Services preferences (the same store Finder's "Change All…" uses) in one batch, then restarts `lsd` once.  Because it never calls `LSSetDefaultRoleHandler` per entry, macOS 26.4+ does not show a confirmation dialog for every file type.

Extension mappings alone are not enough for many files: macOS often opens by **UTI** (for example `public.plain-text`), which is why TextEdit can still win for plain text or extensionless files until those content types are rebound explicitly.

## Requirements

- macOS
- `swift` from the Xcode Command Line Tools (`xcode-select --install`)
- Optional: `jq` (`brew install jq`) for more robust config parsing; a built-in parser is used without it

## Quick Start

```bash
chmod +x doMyDuti.sh

# Default editor: Grok Build
./doMyDuti.sh

# Or another editor, e.g. VS Code
./doMyDuti.sh -b com.microsoft.VSCode
```

## One-Line Installation

```bash
curl -fsSL https://raw.githubusercontent.com/tsdevau/doMyDuti/main/install.sh | bash
```

This will:

- Check that `swift` is available
- Download the script to the first of `~/.local/bin`, `~/bin` or `/usr/local/bin` already in your `PATH` (creating `~/.local/bin` if none is)
- Download the config to `$XDG_CONFIG_HOME/doMyDuti/doMyDuti.jsonc` or `~/.doMyDuti.jsonc`, leaving any existing config untouched
- Offer to run the configuration straight away (interactive terminals only)

Set `INSTALL_DIR` to choose a different script location.

## Command-Line Options

| Option              | Description                   | Default                                               |
| ------------------- | ----------------------------- | ----------------------------------------------------- |
| `-c, --config FILE` | Path to config file           | See [Config File Resolution](#config-file-resolution) |
| `-b, --bundleId ID` | Application bundle identifier | See [Bundle ID Resolution](#bundle-id-resolution)     |
| `-h, --help`        | Show help message             | -                                                     |

## Configuration Resolution

### Config File Resolution

1. `-c/--config` flag
2. `$XDG_CONFIG_HOME/doMyDuti/doMyDuti.jsonc`
3. `~/.doMyDuti.jsonc`
4. `doMyDuti.jsonc` in the script's own directory

### Bundle ID Resolution

1. `-b/--bundleId` flag
2. `bundleId` in `$XDG_CONFIG_HOME/doMyDuti/doMyDuti.jsonc`
3. `bundleId` in `~/.doMyDuti.jsonc`
4. `bundleId` in the script directory's `doMyDuti.jsonc`
5. Script default: `com.todesktop.230313mzl4w4u92` (Grok Build, formerly Cursor)

## Configuration File Format

The config file is JSONC (JSON with `//` comments):

```jsonc
{
  // Used unless -b is given
  "bundleId": "com.todesktop.230313mzl4w4u92",
  "extensions": [
    // TypeScript
    [".ts", "all"],
    [".tsx", "all"],
    [".py", "all"]
  ],
  "contentTypes": [
    ["public.plain-text", "all"],
    ["public.source-code", "all"]
  ]
}
```

- **`bundleId`** (optional): the application to set as handler.
- **`extensions`**: an array of `[extension, role]` pairs.  Use single-part extensions: macOS only looks at the last part of a file name, so an entry such as `.env.local` or `.go.mod` has no effect.  Role is one of `all`, `viewer`, `editor` or `shell`; use `all` unless you have a reason not to.
- **`contentTypes`**: an array of `[UTI, role]` pairs for type-based defaults (Launch Services `LSHandlerContentType`).  Use these for abstract parents such as `public.plain-text` that never come from an extension alone.  Same roles as extensions.

To customise, add or comment out entries in your copy of the config.  You can keep several configs and choose one with `-c`, e.g. `./doMyDuti.sh -c ~/configs/webdev.jsonc`.

### Default Coverage

The bundled `doMyDuti.jsonc` maps 300+ extensions across web development, .NET, most mainstream languages, shell scripts, config and data formats, build and infrastructure files, and tool configs.  Xcode-specific files (`.plist`, `.xib`, `.storyboard`, `.xcodeproj`, `.xcworkspace`) are deliberately left out so they stay with Xcode.

It also binds high-value content types so text-like opens leave TextEdit: `public.plain-text`, `public.text`, UTF-8/UTF-16 plain text, `public.source-code`, `public.script`, `public.shell-script`, `public.unix-executable`, `public.data`, `public.rtf`, `com.apple.rtfd`, `public.html`, and `public.xml`.  **`public.data` is intentionally broad** (extensionless / generic blobs); remove it from your config if that steals handlers you still want elsewhere.

## Common Bundle IDs

| Application                  | Bundle ID                       |
| ---------------------------- | ------------------------------- |
| Grok Build (formerly Cursor) | `com.todesktop.230313mzl4w4u92` |
| VS Code                      | `com.microsoft.VSCode`          |
| Sublime Text                 | `com.sublimetext.4`             |
| Zed                          | `dev.zed.Zed`                   |
| BBEdit                       | `com.barebones.bbedit`          |
| TextMate                     | `com.macromates.TextMate`       |
| Nova                         | `com.panic.Nova`                |
| IntelliJ IDEA                | `com.jetbrains.intellij`        |
| WebStorm                     | `com.jetbrains.WebStorm`        |
| PyCharm                      | `com.jetbrains.pycharm`         |

To find the bundle ID of any installed application:

```bash
osascript -e 'id of application "Grok Build"'
mdls -name kMDItemCFBundleIdentifier -r "/Applications/Grok Build.app"
```

## Manual Installation

```bash
mkdir -p ~/.local/bin
cp doMyDuti.sh ~/.local/bin/
chmod +x ~/.local/bin/doMyDuti.sh
cp doMyDuti.jsonc ~/.doMyDuti.jsonc
```

If `~/.local/bin` is not already in your `PATH`, add `export PATH="$PATH:$HOME/.local/bin"` to `~/.zshrc`.  If you set `XDG_CONFIG_HOME`, you can put the config at `$XDG_CONFIG_HOME/doMyDuti/doMyDuti.jsonc` instead.

## Verification

Changes apply as soon as the script finishes.  Already-open files may need to be reopened.  To check a single extension or UTI, if you have `duti` installed (`brew install duti`):

```bash
duti -x ts
duti -x public.plain-text
```

`duti` is optional and used only for verification; doMyDuti does not call it at runtime.

Otherwise, use Finder's Get Info on a file of that type and check "Open with".  For a mystery file, inspect its UTI with:

```bash
mdls -name kMDItemContentType -name kMDItemContentTypeTree /path/to/file
```

## Troubleshooting

- **`swift: command not found`**: run `xcode-select --install`.
- **Application not found warning**: check the bundle ID with `osascript -e 'id of application "App Name"'` and pass it with `-b`.
- **Config file not found**: check the [resolution order](#config-file-resolution) or pass `-c /path/to/config.jsonc`.
- **Parsing problems**: check brackets and quotes, use only `//` comments, and install `jq` for stricter parsing.
- **Handlers look stale**: log out and back in.  As a last resort, rebuild the Launch Services database:

  ```bash
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -kill -r -domain local -domain system -domain user
  ```
