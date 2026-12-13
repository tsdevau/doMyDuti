#!/bin/bash

# Script to set default application handlers for file extensions and content
# types (UTIs). Writes Launch Services handlers (explicit UTIs, declared types
# for known extensions, and extension tags) then restarts lsd once — no
# per-entry duti / LSSetDefaultRoleHandler calls, so macOS 26.4+ confirmation
# dialogs never appear.

set -e  # Exit on error

# Default values
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_CONFIG_FILE="${SCRIPT_DIR}/doMyDuti.jsonc"
DEFAULT_BUNDLE_ID="com.todesktop.230313mzl4w4u92"  # Grok Build (formerly Cursor)

# Parse command-line arguments
CONFIG_FILE=""
USER_BUNDLE_ID=""
BUNDLE_ID=""

# Function to resolve config file path
resolve_config_file() {
    local user_specified="$1"

    # 1. Use config file passed with --config or -c flag
    if [[ -n "$user_specified" ]]; then
        echo "$user_specified"
        return
    fi

    # 2. Look for config file in $XDG_CONFIG_HOME/doMyDuti/doMyDuti.jsonc
    if [[ -n "$XDG_CONFIG_HOME" ]] && [[ -f "${XDG_CONFIG_HOME}/doMyDuti/doMyDuti.jsonc" ]]; then
        echo "${XDG_CONFIG_HOME}/doMyDuti/doMyDuti.jsonc"
        return
    fi

    # 3. Look for config file in ~/.doMyDuti.jsonc
    if [[ -f "${HOME}/.doMyDuti.jsonc" ]]; then
        echo "${HOME}/.doMyDuti.jsonc"
        return
    fi

    # 4. Use script default
    echo "${DEFAULT_CONFIG_FILE}"
}

usage() {
    cat << EOF
Usage: $(basename "$0") [OPTIONS]

Set default application handlers for file extensions and content types (UTIs)
on macOS.

OPTIONS:
    -c, --config FILE       Config file path
    -b, --bundleId ID       Application bundle ID
    -h, --help              Show this help message

BUNDLE ID RESOLUTION ORDER:
    1. CLI parameter (-b/--bundleId)
    2. Config file in \$XDG_CONFIG_HOME/doMyDuti/doMyDuti.jsonc
    3. Config file in ~/.doMyDuti.jsonc
    4. Script default: ${DEFAULT_BUNDLE_ID} (Grok Build)

CONFIG FILE RESOLUTION ORDER:
    1. File specified with -c/--config flag
    2. \$XDG_CONFIG_HOME/doMyDuti/doMyDuti.jsonc
    3. ~/.doMyDuti.jsonc
    4. Script directory default: ${DEFAULT_CONFIG_FILE}

EXAMPLES:
    # Use default resolution (checks XDG_CONFIG_HOME, ~/.doMyDuti.jsonc, then script default)
    $(basename "$0")

    # Use custom config file
    $(basename "$0") -c ~/my_config.jsonc

    # Use different application (e.g., VS Code)
    $(basename "$0") -b com.microsoft.VSCode

    # Combine both
    $(basename "$0") -c ~/my_config.jsonc -b com.microsoft.VSCode

CONFIG FILE FORMAT:
    JSONC format: Object with optional bundleId, extensions, and contentTypes
    Example:
    {
      "bundleId": "com.todesktop.230313mzl4w4u92",
      "extensions": [
        [".ts", "all"],
        [".js", "all"],
        [".py", "all"]
      ],
      "contentTypes": [
        ["public.plain-text", "all"],
        ["public.source-code", "all"]
      ]
    }

    Roles: all, viewer, editor, shell (use "all" unless you need otherwise).
    Lines starting with // are comments and will be ignored.
    The bundleId field is optional and will be used if not specified via CLI.
    contentTypes bind by UTI (type-based opens); extensions bind by file name.

EOF
    exit 0
}

# Parse arguments
USER_CONFIG_FILE=""
while [[ $# -gt 0 ]]; do
    case $1 in
        -c|--config)
            USER_CONFIG_FILE="$2"
            shift 2
            ;;
        -b|--bundleId)
            USER_BUNDLE_ID="$2"
            shift 2
            ;;
        -h|--help)
            usage
            ;;
        *)
            echo "Unknown option: $1"
            echo "Use -h or --help for usage information"
            exit 1
            ;;
    esac
done

# Resolve config file path
CONFIG_FILE=$(resolve_config_file "$USER_CONFIG_FILE")

# Function to extract bundle_id from JSONC config file
extract_bundle_id_from_config() {
    local config_file="$1"

    if [[ ! -f "$config_file" ]]; then
        return 1
    fi

    # Try using jq if available (preferred method)
    if command -v jq &> /dev/null; then
        # Strip comments and extract bundleId
        local bundle_id=$(sed 's|//.*||' "$config_file" | jq -r '.bundleId // empty' 2>/dev/null)
        if [[ -n "$bundle_id" ]] && [[ "$bundle_id" != "null" ]]; then
            echo "$bundle_id"
            return 0
        fi
    fi

    # Fallback: Simple parser for JSONC format
    while IFS= read -r line; do
        # Strip comments
        line=$(echo "$line" | sed 's|//.*||' | sed 's|#.*||')
        # Trim whitespace
        line=$(echo "$line" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')

        # Match: "bundleId": "value" or 'bundleId': 'value'
        local bundle_id_regex="^[\"']bundleId[\"'][[:space:]]*:[[:space:]]*[\"']([^\"']+)[\"']"
        if [[ "$line" =~ $bundle_id_regex ]]; then
            echo "${BASH_REMATCH[1]}"
            return 0
        fi
    done < "$config_file"

    return 1
}

# Function to resolve bundle ID in priority order
resolve_bundle_id() {
    # 1. CLI parameter (highest priority)
    if [[ -n "$USER_BUNDLE_ID" ]]; then
        echo "$USER_BUNDLE_ID"
        return
    fi

    # 2. Config file in XDG_CONFIG_HOME
    if [[ -n "$XDG_CONFIG_HOME" ]] && [[ -f "${XDG_CONFIG_HOME}/doMyDuti/doMyDuti.jsonc" ]]; then
        local bundle_id=$(extract_bundle_id_from_config "${XDG_CONFIG_HOME}/doMyDuti/doMyDuti.jsonc")
        if [[ -n "$bundle_id" ]]; then
            echo "$bundle_id"
            return
        fi
    fi

    # 3. Config file in user root
    if [[ -f "${HOME}/.doMyDuti.jsonc" ]]; then
        local bundle_id=$(extract_bundle_id_from_config "${HOME}/.doMyDuti.jsonc")
        if [[ -n "$bundle_id" ]]; then
            echo "$bundle_id"
            return
        fi
    fi

    # 4. Script default config file (if it exists and hasn't been checked yet)
    if [[ -f "$DEFAULT_CONFIG_FILE" ]] && \
       [[ "$DEFAULT_CONFIG_FILE" != "${XDG_CONFIG_HOME}/doMyDuti/doMyDuti.jsonc" ]] && \
       [[ "$DEFAULT_CONFIG_FILE" != "${HOME}/.doMyDuti.jsonc" ]]; then
        local bundle_id=$(extract_bundle_id_from_config "$DEFAULT_CONFIG_FILE")
        if [[ -n "$bundle_id" ]]; then
            echo "$bundle_id"
            return
        fi
    fi

    # 5. Script default bundle ID (lowest priority)
    echo "${DEFAULT_BUNDLE_ID}"
}

# Resolve bundle ID
BUNDLE_ID=$(resolve_bundle_id)

# Colours for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Colour

echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BLUE}  Default File Handler Configuration${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo -e "${CYAN}Bundle ID:${NC}    ${BUNDLE_ID}"
echo -e "${CYAN}Config File:${NC} ${CONFIG_FILE}"
echo ""

# Check if config file exists
if [[ ! -f "$CONFIG_FILE" ]]; then
    echo -e "${RED}✗ Error: Config file not found: $CONFIG_FILE${NC}"
    echo -e "${YELLOW}  Config file resolution tried:${NC}"
    if [[ -n "$USER_CONFIG_FILE" ]]; then
        echo -e "${YELLOW}    1. User-specified: $USER_CONFIG_FILE${NC}"
    fi
    if [[ -n "$XDG_CONFIG_HOME" ]]; then
        echo -e "${YELLOW}    2. XDG_CONFIG_HOME: ${XDG_CONFIG_HOME}/doMyDuti/doMyDuti.jsonc${NC}"
    else
        echo -e "${YELLOW}    2. XDG_CONFIG_HOME: (not set)${NC}"
    fi
    echo -e "${YELLOW}    3. Home directory: ~/.doMyDuti.jsonc${NC}"
    echo -e "${YELLOW}    4. Script default: ${DEFAULT_CONFIG_FILE}${NC}"
    echo -e "${YELLOW}  Please create a config file or specify one with -c option${NC}"
    exit 1
fi

# Emit handler lines as: KIND VALUE ROLE
# KIND is EXT (filename extension) or TYPE (UTI / content type).
parse_jsonc_config() {
    local config_file="$1"

    if command -v jq &> /dev/null; then
        local stripped
        stripped=$(sed 's|//.*||' "$config_file")
        local result
        result=$(echo "$stripped" | jq -r '
            (.extensions[]? | "EXT \(.[0]) \(.[1])"),
            (.contentTypes[]? | "TYPE \(.[0]) \(.[1])")
        ' 2>/dev/null)
        if [[ -n "$result" ]]; then
            echo "$result"
            return 0
        fi
        # Legacy root-array format: treat every pair as an extension
        echo "$stripped" | jq -r '.[] | "EXT \(.[0]) \(.[1])"' 2>/dev/null && return 0
    fi

    # Fallback: simple JSONC parser for object form with extensions / contentTypes
    local in_extensions=false
    local in_content_types=false
    local array_entry_regex="\[[\"']([^\"']+)[\"'][[:space:]]*,[[:space:]]*[\"']([^\"']+)[\"']\]"
    local line_entry_regex="^\[[\"']([^\"']+)[\"'][[:space:]]*,[[:space:]]*[\"']([^\"']+)[\"']\]\,?"

    while IFS= read -r line; do
        line=$(echo "$line" | sed 's|//.*||' | sed 's|#.*||')
        line=$(echo "$line" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
        [[ -z "$line" ]] && continue

        if [[ "$line" =~ ^[\"']extensions[\"'][[:space:]]*: ]]; then
            in_extensions=true
            in_content_types=false
            if [[ "$line" =~ $array_entry_regex ]]; then
                echo "EXT ${BASH_REMATCH[1]} ${BASH_REMATCH[2]}"
            fi
            continue
        fi

        if [[ "$line" =~ ^[\"']contentTypes[\"'][[:space:]]*: ]]; then
            in_content_types=true
            in_extensions=false
            if [[ "$line" =~ $array_entry_regex ]]; then
                echo "TYPE ${BASH_REMATCH[1]} ${BASH_REMATCH[2]}"
            fi
            continue
        fi

        if [[ "$line" =~ ^[\"']bundleId[\"'] ]]; then
            continue
        fi

        if [[ "$line" == "]" ]] || [[ "$line" == "]," ]]; then
            in_extensions=false
            in_content_types=false
            continue
        fi
        [[ "$line" == "[" ]] && continue
        [[ "$line" == "{" ]] && continue
        [[ "$line" == "}" ]] && { in_extensions=false; in_content_types=false; continue; }

        if [[ "$in_extensions" == true ]] && [[ "$line" =~ $line_entry_regex ]]; then
            echo "EXT ${BASH_REMATCH[1]} ${BASH_REMATCH[2]}"
        elif [[ "$in_content_types" == true ]] && [[ "$line" =~ $line_entry_regex ]]; then
            echo "TYPE ${BASH_REMATCH[1]} ${BASH_REMATCH[2]}"
        fi
    done < "$config_file"
}

# Try to get the application name from bundle ID
APP_NAME=$(osascript -e "try
    name of application id \"${BUNDLE_ID}\"
on error
    \"Unknown\"
end try" 2>/dev/null || echo "Unknown")

if [[ "$APP_NAME" == "Unknown" ]]; then
    echo -e "${YELLOW}⚠ Warning: Application with bundle ID '${BUNDLE_ID}' not found${NC}"
    echo -e "${YELLOW}  Continuing anyway...${NC}"
    echo ""
else
    echo -e "${GREEN}✓ Found application: ${APP_NAME}${NC}"
    echo ""
fi

# Apply handlers by writing LSHandlers (same store Finder "Change All" uses) then
# restarting lsd once. Extensions with a declared type (json, md, yaml, ...) need a
# content-type handler: an extension-tag handler alone is ignored for them.
# Explicit contentTypes cover abstract UTIs (public.plain-text, …) that extension
# mapping never reaches. macOS 26.4+ confirms every LSSetDefaultRoleHandler / duti
# call; this path never invokes those APIs, so no confirmation dialogs appear.
apply_handlers_via_plist() {
    local bundle_id="$1"
    local config_file="$2"
    local entries_file
    entries_file=$(mktemp)

    parse_jsonc_config "$config_file" > "$entries_file"

    swift - "$bundle_id" "$entries_file" << 'SWIFT'
import Foundation
import UniformTypeIdentifiers

let bundleId = CommandLine.arguments[1].lowercased()
let entriesPath = CommandLine.arguments[2]
let entriesURL = URL(fileURLWithPath: entriesPath)
let suiteName = "com.apple.LaunchServices/com.apple.launchservices.secure"
let tagClass = "public.filename-extension"

let roleKeys: [String: String] = [
    "all": "LSHandlerRoleAll",
    "viewer": "LSHandlerRoleViewer",
    "editor": "LSHandlerRoleEditor",
    "shell": "LSHandlerRoleShell",
]

guard let defaults = UserDefaults(suiteName: suiteName) else {
    fputs("ERROR\tCould not open Launch Services preferences\n", stderr)
    exit(1)
}

var handlers = defaults.array(forKey: "LSHandlers") as? [[String: Any]] ?? []
let modificationDate = Int(Date().timeIntervalSinceReferenceDate)

func isLegacyDomydutiHandler(_ entry: [String: Any], ext: String) -> Bool {
    entry["LSHandlerContentType"] as? String == "com.domduti.type.\(ext)"
}

guard let entriesData = try? String(contentsOf: entriesURL, encoding: .utf8) else {
    fputs("ERROR\tCould not read handler entries\n", stderr)
    exit(1)
}

struct PlannedExtension {
    let displayValue: String
    let extClean: String
    let roleKey: String
}

struct PlannedContentType {
    let identifier: String
    let roleKey: String
}

var plannedExtensions: [PlannedExtension] = []
var plannedContentTypes: [PlannedContentType] = []
var failCount = 0
var skipLines: [String] = []

for rawLine in entriesData.split(separator: "\n") {
    let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
    if line.isEmpty { continue }

    let parts = line.split(separator: " ", maxSplits: 2).map(String.init)
    guard parts.count == 3 else {
        skipLines.append(line)
        continue
    }

    let kind = parts[0].uppercased()
    let value = parts[1]
    let role = parts[2]
    guard let roleKey = roleKeys[role.lowercased()] else {
        print("FAIL\t\(value)\tunknown role: \(role)")
        failCount += 1
        continue
    }

    switch kind {
    case "EXT":
        let extClean = value.hasPrefix(".")
            ? String(value.dropFirst())
            : value
        if extClean.isEmpty {
            skipLines.append(line)
            continue
        }
        plannedExtensions.append(PlannedExtension(
            displayValue: value,
            extClean: extClean.lowercased(),
            roleKey: roleKey
        ))
    case "TYPE":
        let identifier = value.lowercased()
        if identifier.isEmpty {
            skipLines.append(line)
            continue
        }
        plannedContentTypes.append(PlannedContentType(
            identifier: identifier,
            roleKey: roleKey
        ))
    default:
        skipLines.append(line)
    }
}

let plannedExts = Set(plannedExtensions.map(\.extClean))

// Dynamic types (dyn.*) have no declared identifier; their tag handler covers them.
func declaredType(_ ext: String) -> String? {
    guard let type = UTType(filenameExtension: ext), !type.isDynamic else { return nil }
    return type.identifier.lowercased()
}

var plannedTypes = Set(plannedExtensions.compactMap { declaredType($0.extClean) })
for item in plannedContentTypes {
    plannedTypes.insert(item.identifier)
}

handlers.removeAll { entry in
    if let tag = entry["LSHandlerContentTag"] as? String,
       entry["LSHandlerContentTagClass"] as? String == tagClass,
       plannedExts.contains(tag.lowercased()) {
        return true
    }
    if let type = entry["LSHandlerContentType"] as? String,
       plannedTypes.contains(type.lowercased()) {
        return true
    }
    for ext in plannedExts where isLegacyDomydutiHandler(entry, ext: ext) {
        return true
    }
    return false
}

var writtenTypes: Set<String> = []

for item in plannedExtensions.reversed() {
    if let type = declaredType(item.extClean), writtenTypes.insert(type).inserted {
        handlers.insert([
            "LSHandlerContentType": type,
            "LSHandlerModificationDate": modificationDate,
            "LSHandlerPreferredVersions": [item.roleKey: "-"],
            item.roleKey: bundleId,
        ], at: 0)
    }
    handlers.insert([
        "LSHandlerContentTag": item.extClean,
        "LSHandlerContentTagClass": tagClass,
        "LSHandlerModificationDate": modificationDate,
        "LSHandlerPreferredVersions": [item.roleKey: "-"],
        item.roleKey: bundleId,
    ], at: 0)
    print("OK\t\(item.displayValue)")
}

for item in plannedContentTypes.reversed() {
    if writtenTypes.insert(item.identifier).inserted {
        handlers.insert([
            "LSHandlerContentType": item.identifier,
            "LSHandlerModificationDate": modificationDate,
            "LSHandlerPreferredVersions": [item.roleKey: "-"],
            item.roleKey: bundleId,
        ], at: 0)
        print("OK\t\(item.identifier)")
    } else {
        print("OK\t\(item.identifier)")
    }
}

for line in skipLines {
    print("SKIP\t\(line)")
}

defaults.set(handlers, forKey: "LSHandlers")
defaults.synchronize()
exit(failCount == 0 ? 0 : 1)
SWIFT

    local swift_status=$?
    rm -f "$entries_file"

    if [[ $swift_status -ne 0 ]]; then
        echo -e "${RED}✗ Error: Failed to update Launch Services preferences${NC}"
        exit 1
    fi

    # lsd only reloads handler preferences at startup; one restart applies the batch.
    if ! killall lsd 2>/dev/null; then
        echo -e "${YELLOW}⚠ Could not restart Launch Services (lsd); log out/in if handlers look stale${NC}" >&2
    fi
}

ENTRIES=$(parse_jsonc_config "$CONFIG_FILE")
EXT_COUNT=$(printf '%s\n' "$ENTRIES" | awk '$1 == "EXT" { c++ } END { print c+0 }')
TYPE_COUNT=$(printf '%s\n' "$ENTRIES" | awk '$1 == "TYPE" { c++ } END { print c+0 }')
echo -e "${BLUE}Found ${EXT_COUNT} file extension mapping(s) and ${TYPE_COUNT} content type(s) to configure${NC}"
echo -e "${CYAN}ℹ Writing Launch Services handlers in one batch (no confirmation dialogs)${NC}"
echo ""

# Process the config file
SUCCESS_COUNT=0
FAIL_COUNT=0
SKIP_COUNT=0

while IFS=$'\t' read -r status extension detail; do
    case "$status" in
        OK)
            echo -e "${GREEN}✓${NC} Set ${YELLOW}${extension}${NC} → ${APP_NAME}"
            SUCCESS_COUNT=$((SUCCESS_COUNT + 1))
            ;;
        FAIL)
            echo -e "${RED}✗${NC} Failed to set ${YELLOW}${extension}${NC} (${detail})"
            FAIL_COUNT=$((FAIL_COUNT + 1))
            ;;
        SKIP)
            echo -e "${YELLOW}⚠ Skipping malformed entry: ${extension}${NC}"
            SKIP_COUNT=$((SKIP_COUNT + 1))
            ;;
    esac
done < <(apply_handlers_via_plist "$BUNDLE_ID" "$CONFIG_FILE")

echo ""
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${GREEN}✓ Configuration Complete${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo -e "  ${GREEN}Successful:${NC} $SUCCESS_COUNT"
if [[ $FAIL_COUNT -gt 0 ]]; then
    echo -e "  ${RED}Failed:${NC}     $FAIL_COUNT"
fi
if [[ $SKIP_COUNT -gt 0 ]]; then
    echo -e "  ${YELLOW}Skipped:${NC}    $SKIP_COUNT"
fi
echo ""
echo -e "${YELLOW}Note:${NC} Changes take effect immediately (Launch Services restarted)."
echo -e "      Existing files may need to be re-opened."
echo ""
