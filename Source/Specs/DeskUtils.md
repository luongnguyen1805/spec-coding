# Desk Utils

- DeskUtils: macOS desktop utilities app
- User-facing app name: "Desktop Utilities"
    - Bundle display name: "Desktop Utilities" (Dock, Finder, and window title)
    - Bundle name: short name "Desktop Utils" (menu bar), within the 15-character limit
    - Internal identifiers, storage folders, and build scripts keep "DeskUtils"
- Swift, SwiftUI, Swift Concurrency

## Utilities

Each utility has its own GUI and non-GUI specification.

- [Software Manager](<Software Manager.md>)
- [Folder Manager](<Folder Manager.md>)
- [Folder Sync](<Folder Sync.md>)
- [Folder Fill](<Folder Fill.md>)

[Shared GUI conventions](GUI.md)

## Architecture

- Layers, top to bottom
    - Views: SwiftUI screens and shared components
    - ViewModels: main-actor observable UI state
    - Console managers (actors): orchestration and isolation boundary
    - Console trackers: synchronous system queries
    - Console models: domain values shared by all layers
- Put non-GUI units in `Console/`, including managers, trackers, filesystem and process helpers, and domain models.
- Console units must work independently of SwiftUI, AppKit, and UI state. Keep views, view models, presentation-only values, and UI extensions with the GUI code.
- Dependency direction: downward only
- One ViewModel per util, owned by the root view, survives screen switches
- Each Manager actor wraps its Tracker(s)
- Trackers have no shared mutable per-scan state, unless specified by the utility

## Identity Rules

- Selection identity must be a stable real-world key
- Never random IDs or fields mutated by rescans or live updates
- Mutable fields may drive display refresh only, never selection or tree identity

## Concurrency

- ViewModels: main actor
- Managers: actors
- Trackers: synchronous, blocking
- Async callers do not make tracker work non-blocking
- Unchecked Sendable trackers: no race-safety guarantee; review before adding mutable state
