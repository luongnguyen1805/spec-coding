# Software Manager

[Shared GUI conventions](GUI.md)

## GUI

- Title: "Application Manager"
- First Panel View: Categories
    - One row per SoftwareSource: icon, label, count badge (if > 0)
    - Warnings section: scan errors, if any
- Second Panel View: Apps / Packages
    - Header: category name, item count
    - App Row: source icon (tint), name, version
- Detail View
    - Empty: "Select an Item"
    - Header: source icon tile, name, version, and a source badge for package entries
    - Details Card
        - "{App|Package} Name", Source, Version
        - Install Path + Reveal button
        - Description
    - Dependencies Card, if any: capsule tags, flow layout
    - Metadata Card, if any: sorted keys
- Reveal in Finder
    - Uses the transparent button style
    - Resolve path on demand; progress while locating
    - Disabled when no path
    - Missing path → alert "Cannot Locate Folder"

- Source presentation uses an icon, tint color, and gradient. Use “App” for Applications and “Package” for other sources.

### Flow

- Screen appear → full scan
- Refresh → full scan
- Scan
    - Clear items and errors; set scanning
    - Run AppManager and PackageManager concurrently
    - Merge items; sort by name, case-insensitive
    - Merge errors
    - Keep selection if still present; else select first filtered item
- Category change → select first filtered item

### SoftwareViewModel State

- items, scanErrors, isScanning
- selectedCategory: default Applications
- selectedItem
- filteredItems: items of selected category
- itemCount per source
- Install path resolution routed by source
    - Applications → AppManager
    - Packages → PackageManager

## Non-GUI

### Models

- SoftwareSource
    - Cases: Applications, homebrew, pip, npm
    - Raw value: display label
- SoftwareItem
    - Fields: name, version?, source, installPath?, description?, dependencies?, metadata (key → value)?
    - Identity: installPath, fallback "source:name"
    - Equality and hash: identity only
- ScanResult
    - items: SoftwareItem list
    - errors: message list

### AppManager / AppTracker

- Search dirs: /Applications, ~/Applications
- Top level only, ".app" bundles only, exclude /System
- Name: bundle name without extension
- Version: bundle short version, fallback bundle version
- Install path: bundle path
- Sort by name, case-insensitive
- No errors reported

### PackageManager / PackageTracker

- PackageTracker: thin coordinator over ecosystem trackers
- Scan Homebrew, npm, pip concurrently
- Per ecosystem: availability check → scan
    - Unavailable runtime → empty result, no error
    - Errors only when runtime exists but scan or parse fails
- Aggregate: concat items and errors
- Sort: name case-insensitive, then source
- Install path resolution delegated by source

### PackageTrackerProtocol

- source
- isAvailable
- scan → ScanResult
- resolveInstallPath(item) → path?
- Synchronous; one conformer per ecosystem
- New ecosystem
    - New conformer
    - Coordinator scan method and resolution case
    - Manager aggregation, SoftwareSource case, UI traits

### HomebrewPackageTracker

- Available: "brew" resolvable
- Scan: brew info, JSON v2, installed
- Formulae
    - name, first installed version, desc, dependencies (omit empty)
    - Path: prefix, fallback Cellar path (Homebrew prefix / Cellar / name / version)
    - Homebrew prefix: /opt/homebrew if present, else /usr/local
- Casks
    - token as name, installed version (string or first of list), desc
    - Path: appdir
- Resolve path: brew --prefix name, if exists; else stored path

### NpmPackageTracker

- Available: "npm" resolvable
- Global root: npm root -g
- Scan: npm list global, depth 0, JSON
    - Empty stdout → error
    - Non-zero exit with output → warning error, still parse
    - Parse from first "{" (skip preamble)
- Per dependency: name, version
    - Path: reported path, fallback global root / name
    - Metadata: resolved URL
- Resolve path: stored path

### PipPackageTracker

- Invocation discovery, first match
    - pip3, pip
    - python3 -m pip, python -m pip (only if "pip --version" succeeds)
- Scan: pip list JSON, fallback chain
    - verbose → plain → user verbose → user plain
    - First success wins; all fail → empty, no error
- Package path from location
    - location / name, if exists
    - Matching dist-info folder
    - location
- dist-info match: lowercase, "-" → "_", compare prefix before first "-"
- Resolve path: pip show name → "Location:" line → same path rules; try pip3, pip, python3 -m pip

### ShellHelper

- Synchronous process run, wait for exit
- Capture: stdout, stderr, exit code; never throws
- Run: stdout on success, else throws exit code and stderr
- Launch failure → exit code -1
- Augmented PATH
    - Prepend Homebrew (both arches) and system bin dirs, skip existing
    - Reason: GUI apps get minimal PATH
- which(name)
    - /usr/bin/which with augmented PATH
    - Fallback: probe known absolute locations
        - brew, npm: Homebrew bins
        - pip, pip3: Homebrew, system, pyenv, asdf, conda, user-local
        - Other: Homebrew, system
