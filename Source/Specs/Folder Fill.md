# Folder Fill

[Shared GUI conventions](GUI.md)

## Overview

Update a saved destination folder from a versioned archive.

## GUI

- Use a resizable sidebar with Back to Dashboard at the top, saved folders, and Add Folder at the bottom.
- Each saved folder row shows the full path on hover and has a red trash button on the right.
- The trash button asks for confirmation and shows the destination path. Confirming removes the saved entry. If it was selected, clear selection.
- The Add form takes a destination folder, a version source, and an archive source.
- Clicking a folder selects it and opens its detail card. Show its name, path, version source, and archive source in that order.
- Each source row shows a selectable value and a pencil-icon Edit button. Save validates the source and updates that field in the selected record. Cancel discards the draft. If saving fails, show the error and keep the editor open.
- Align the primary Fill button to the right below the source rows. Use the primary style for Add and Save in forms.
- When destination changes are pending or monitoring is interrupted, show a warning to the left of Fill asking the user to sync the folder first, and disable Fill.
- Place a transparent Synced… button with the warning. The user syncs the changes separately and confirms completion in Folder Fill.
- Show progress and the update result or error in the detail panel. Center the empty state in that panel.

## Non-GUI

### Saved Destinations and Archive Updates

- Each destination record has a version source and an archive source. Both accept local files or public, directly downloadable Google Drive or Dropbox links.
- Store destination records in an array in Application Support → DeskUtils → `fills.json`. Saving a source immediately updates only that field in the existing record.
- Identify each destination by its normalized absolute folder path. Accept distinct folders with the same name. Reject duplicate paths and aliases of a saved destination.
- Removing an entry updates the saved list and stops monitoring that destination. Keep the destination and its contents on disk.
- Selecting a folder or saving a source does not fetch files or update the destination.
- Fill fetches the source version and compares it with the destination's `VERSION`. If the source version is newer, fetch and extract the archive, replace the destination contents, and update `VERSION`.

### Destination Change Monitoring

- After an archive is successfully applied and `VERSION` is installed, clear the destination's previous watch record and start a fresh recursive macOS FSEventStream with file-level events for the newly installed destination. An up-to-date result or failed update keeps the existing watch record.
- Keep a separate watch record per successfully filled destination for the running app session, including while another utility is open.
- Treat changes anywhere in the destination tree as significant. This includes renames, moves into or out of the tree, copies, new files and folders, deletions, and content edits as small as one bit. Use filesystem notifications without filtering by size, extension, or version.
- Require sync when the destination has changed, monitoring cannot start, or event history is interrupted. Check pending events before checking the version and again before replacing the destination.
- Confirmation clears the watch record without applying an archive. If monitoring was interrupted, reestablish a working stream before clearing the warning. Later events require a new confirmation.
