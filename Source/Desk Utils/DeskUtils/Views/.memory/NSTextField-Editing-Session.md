# NSTextField Editing Session

## Symptom

Folder Sync inputs (filter, left, right) showed a caret but rejected typing after profile switches, Refresh, or sync actions.

## Cause

An `NSViewRepresentable` text field updated from SwiftUI state while its field editor was active:

- `isEnabled = false` during editing (busy state) leaves the field editor detached; re-enabling does not restore input.
- Setting `stringValue` during editing aborts the session, but the detached field editor stays first responder.

## Rule

- Before disabling an editing field, end the session (`window.makeFirstResponder(nil)`, falling back to `abortEditing()`).
- While `currentEditor()` exists, update the editor's `string` instead of the control's `stringValue`.
- Applies to `FolderInputTextField` in `Views/FolderSyncView.swift` and any similar AppKit text field wrapper.
