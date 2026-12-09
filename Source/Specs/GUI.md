# Shared GUI

## Color

- App accent: `#1E68CE`, sampled from the app icon's blue background
- Same accent color in light and dark appearances

## Font

- Use the 15-point system font across all app views, including text fields, buttons, and sheets.
- Use 15-point bold for emphasis and headings.
- Use smaller text for non-button content only when a specific layout constraint requires it and the text stays readable. Document the reason in the affected view specification.
- Numbers: monospaced digits
- Secondary info: secondary color

## Buttons

- Use the 15-point regular-weight system font for app button text and symbols in both styles.
- Icon-only buttons have a clickable area of at least 30 × 30 points.
- Use a pencil icon for Edit buttons, with a label that identifies what they edit for assistive technology.
- Primary actions use the app accent blue background, a 5-point corner radius, and white text and action icons.
- Secondary actions, navigation, row selection, and icon controls use a transparent background with app accent blue text and action icons.
- A utility may specify a red icon for a destructive action.
- App-provided artwork can retain its own colors.
- Pressed and disabled states reduce emphasis. Native macOS alerts, menus, window chrome, and file panels retain their system appearance.

## Selection

- Row/Card Subview when Selected
    + Background: Lightgray
    + No Text color, Tint color change
- Tap row to select
- Selection by stable identity; survives rescans

## Formatting

- Size: KB (no decimals), MB / GB (1 decimal), base 1024
- Folder summary: "{count} file(s) | {size}"
- Count label: "{n} item(s)", "{n} folder(s)"
- Version: "v{version}"

## Scenes and Windows

- Main scene
  - Main window
    - Min and default size: 1200 × 600
    - Title bar, unified toolbar with title
    - Dashboard window title: "{App Name} ({version})", using the bundle display name and short version
    - Utility window title: "{App Name} ({version}) | {Utility Name}"
    - Use the current window title in the Dock window menu
    - If the bundle has no short version, omit the version and parentheses
    - No "New Window" command
- Root routing
  - Dashboard by default
  - One util screen at a time
  - Back returns to Dashboard

## Views

- Dashboard View
    - Grid: 3 flexible columns
    - Util tile
        - Use the transparent button style
        - Icon and title side by side
        - Tinted util icon fills the tile height and preserves its aspect ratio
        - Title uses the regular-weight button font, with space for three lines and wrapping as needed
        - Tap → open util

    - Utils
        Manage Applications and Packages
        Manage Folders
        Folder Sync
        Folder Fill

- Side View
    - Back to Dashboard uses the transparent button style
    - Refresh uses the transparent button style
        - Replaced by progress indicator while scanning

- Split Layout
    - Three columns: First Panel, Second Panel, Detail
    - Resizable, min / max widths

- Shared Components
    - Card Container: title and content inside a rounded rectangle with a gray border
    - Detail Row: secondary label, selectable value
    - Reveal Button: arrow-circle icon, opens Finder at path
