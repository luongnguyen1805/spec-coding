# Folder Manager

[Shared GUI conventions](GUI.md)

## GUI

- Title: "Folder Manager"
- First Panel View: Root
    - First row: Mac, with a drive icon and size, representing the active startup drive and selected by default on launch
    - Custom root rows: folder icon, name, size, a trailing transparent button with a red trash icon, and full path on hover
    - Root row identity is the absolute normalized folder path and stays stable during live size updates
    - Bottom + button uses the transparent style and opens a folder-only picker
    - Selecting a root reuses its completed results or starts or resumes its scan when needed
- Second Panel View: Big Folders
    - Header: root name, folder count
    - Folder row: folder icon, name, size, and Reveal in Finder button
    - Selecting a big folder displays the details already available in the root snapshot
    - Empty: "Select a Root", "No Folders"
- Detail View
    - Empty: "Select a Folder"
    - Card: big folder name, path, summary
    - Folders Card
        - Toggle: only folders ≥ 100 MB, applied recursively
        - Folder tree: sub folders, 3 nested levels
            - Expand / collapse via chevron or row tap
            - Chevron uses the transparent button style
            - Indent per depth; leaf rows aligned with expandable rows
            - Expansion state kept by path, separate from scan data
- Live update while scanning

- Detail tree folder row: folder icon, name, file count, size, and Reveal in Finder button

### Flow

- Screen appear
    - On app launch, select Mac (`/`), the active startup drive and first root
    - Load the selected root's persisted state
    - Missing or in-progress → start or resume its scan
    - Else show its persisted snapshot
- Add a custom root through a folder-only picker, select it, and start its scan
    - Store custom folders in addition order across launches
    - Use the absolute normalized folder path as the root ID for selection, snapshots, and persistence
    - Keep roots with the same folder name and distinct paths as separate entries
    - Reuse the existing entry when its path is added again
- Root selection → show its completed snapshot, resume an unfinished scan, or start its first scan
- Remove a custom root after a confirmation that shows its full path
    - Remove the entry from the saved list and keep the folder on disk and its scan checkpoint
    - If the removed root was selected, select Mac and follow the usual root selection flow
- Selecting a big folder shows its details from the current root snapshot
- Refresh → rescan a completed root or resume an unfinished scan
- Changing roots cancels the previous scan and preserves its resumable state
- Screen disappear → stop scan (real cancellation)
- Updates: periodic reports, then final completion

### ManageFoldersViewModel State

- Scan snapshots by root path
- isScanning
- Three-level selection
    - topFolders (Mac, then custom folders) → selectedTopFolder
    - bigFolders: childs of selected root → selectedBigFolder
    - subFolders: childs of selected big folder, cloned to depth 3
- Big folders: shallow clones, sorted by size descending
- On each report
    - Update the selected root's snapshot
    - Rebuild lists
    - Reselect by identity, else none
- Root change → clear big folder selection
- No big folder selected → select first

## Non-GUI

### Models

- FolderItem
    - Immutable snapshot of one folder node
    - Fields: name, path, sizeBytes, fileCount, childs (name → FolderItem)
    - Identity: path; equality and hash: path only
    - sortedChilds: by size, descending
    - Clone to max depth: deeper childs dropped, size kept
    - Size refresh key: (path, sizeBytes, fileCount), display refresh only
- FolderScan
    - Mutable internal tree node owned by FolderTracker
    - Same fields as FolderItem; Codable for persistence
    - Converts to FolderItem with max depth

### FolderManager

- Actor wrapper over FolderTracker
- startScanning(root, onReport, onComplete)
- stopScanning
- Opening or selecting a root may return its completed snapshot through the same callbacks

### FolderTracker

- Maintain mutable scan state in FolderTracker on a single serial utility worker queue
- Single active scan
    - A new scan request supersedes the active request and any queued request
- State
    - Scanned tree for the active root
    - scanningFolders: pending path queue
- Start
    - Persisted queue for this root non-empty → resume
    - Else start a new tree and queue containing the selected root path

#### Scan Algorithm

- Breadth-first traversal over path queue, index cursor
- Per folder
    - List entries, non-recursive; unreadable → empty
    - Subfolders → enqueue
    - Insert into tree only when depth relative to the selected root is ≤ 6
    - Files: sum size, count
    - Propagate size and count to root and every existing ancestor
- Deeper folders: sizes counted in nearest tree ancestor
- Queue compaction: every 1000 processed, drop processed prefix, reset cursor
- Autorelease per folder
- End
    - Persist with an empty queue
    - Send the final report, then completion

#### Cancellation

- Stop the scanner itself when cancelling. Cancelling the consumer task alone is insufficient.
- Stop or a superseding request invalidates the active request, checked before each folder
- On cancel
    - Exit traversal loop
    - Persist tree and remaining queue (resumable)
    - Drop callbacks; no further report or completion
    - Mark idle
- Stop takes effect within one folder step
- Stop when idle: no-op
- Next start resumes from persisted queue

#### Filtering

- Directories
    - Real directories only, skip symlinks
    - Use the same filters for every starting path
    - Do not descend into /dev, /cores, /Volumes, or /System/Volumes when encountered during traversal
    - A custom folder selected within an excluded subtree is scanned from its selected path
    - Skip system names: .nofollow, .resolve, .vol, .Spotlight-V100, .Trashes, .TemporaryItems, .fseventsd, .DocumentRevisions-V100
- Files
    - Regular files only
    - Skip "._" prefix
    - Skip .DS_Store, .VolumeIcon.icns, .apdisk, .localized
- Size: logical file size

#### Reporting

- Snapshot: tree → FolderItem, max depth 6
- Report every ≥ 1 second
- Callbacks Sendable; consumer hops to main actor

#### Persistence

- Location: Application Support / DeskUtils / FolderTracker / {root key}
- Use `root` for `/`. For custom roots, lowercase each path component, replace spaces with hyphens, and join components with underscores. For example, `/Users/Space/Big Folder` becomes `users_space_big-folder`.
- Escape remaining characters outside ASCII letters, digits, and hyphens. Use a path digest when the readable key is reserved, overlong, or already used by a different root.
- Store the tree in `scannedFolders.json` and the pending paths in `scanningFolders.json`
- Write both files atomically and verify that the pending queue matches the saved tree before resuming. Start fresh if the pair is missing or inconsistent after an interrupted write.
- For roots without new-format state, migrate compatible legacy checkpoints stored directly in FolderTracker, including the original Mac tree and queue
- Reuse valid checkpoint pairs saved under the previous escaped root keys within FolderTracker
- Rebuild custom checkpoints created with the previous root-specific directory filter
- Save at compaction, at most every 5 seconds
- Save at completion with empty queue
- In progress: persisted queue non-empty
- Purpose: resume after quit or crash
