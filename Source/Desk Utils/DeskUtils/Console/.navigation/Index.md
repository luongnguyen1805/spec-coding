# Console Navigation

Non-GUI managers, trackers, and domain models.

- [AppManager.swift](<Source/Desk Utils/DeskUtils/Console/AppManager.swift>) — application scanning and path resolution.
- [PackageManager.swift](<Source/Desk Utils/DeskUtils/Console/PackageManager.swift>) — concurrent ecosystem scans and result aggregation.
- [FolderManager.swift](<Source/Desk Utils/DeskUtils/Console/FolderManager.swift>) — folder tracker callbacks and persisted scan status.
- [FolderSyncManager.swift](<Source/Desk Utils/DeskUtils/Console/FolderSyncManager.swift>) — serializes folder sync operations and refreshes comparison results.
- [FolderFillManager.swift](<Source/Desk Utils/DeskUtils/Console/FolderFillManager.swift>) — archive installation, saved destinations, and filesystem monitoring.
- [FolderSyncItem.swift](<Source/Desk Utils/DeskUtils/Console/FolderSyncItem.swift>) — comparison entries, profiles, and roots.
- [FolderItem.swift](<Source/Desk Utils/DeskUtils/Console/FolderItem.swift>) — folder snapshots and path-based identity.
- [SoftwareItem.swift](<Source/Desk Utils/DeskUtils/Console/SoftwareItem.swift>) — software data, source cases, and stable identity.
- [FolderSyncTracker.swift](<Source/Desk Utils/DeskUtils/Console/FolderSyncTracker.swift>) — folder comparison, bounded file reads, metadata-preserving copies and counterpart deletion; does not traverse symbolic links.

- [AppTracker.swift](<Source/Desk Utils/DeskUtils/Console/AppTracker.swift>) — installed application queries.
- [PackageTracker.swift](<Source/Desk Utils/DeskUtils/Console/PackageTracker.swift>) — ecosystem availability checks and delegation.
- [PackageTrackerProtocol.swift](<Source/Desk Utils/DeskUtils/Console/PackageTrackerProtocol.swift>) — synchronous ecosystem query contract.
- [HomebrewPackageTracker.swift](<Source/Desk Utils/DeskUtils/Console/HomebrewPackageTracker.swift>) — Homebrew scanning and parsing.
- [NpmPackageTracker.swift](<Source/Desk Utils/DeskUtils/Console/NpmPackageTracker.swift>) — npm scanning and parsing.
- [PipPackageTracker.swift](<Source/Desk Utils/DeskUtils/Console/PipPackageTracker.swift>) — pip discovery, scanning, and path resolution.
- [ShellHelper.swift](<Source/Desk Utils/DeskUtils/Console/ShellHelper.swift>) — synchronous process execution.
- [FolderTracker.swift](<Source/Desk Utils/DeskUtils/Console/FolderTracker.swift>) — queued filesystem scanning, callbacks, and persistence.
- [FolderScan.swift](<Source/Desk Utils/DeskUtils/Console/FolderScan.swift>) — internal folder scan tree.
- [ScanResult.swift](<Source/Desk Utils/DeskUtils/Console/ScanResult.swift>) — scan items and errors.
- [Knowledge](<Source/Desk Utils/DeskUtils/Console/.knowledge/Index.md>).
- [Operational memory](<Source/Desk Utils/DeskUtils/Console/.memory/Index.md>).

## File Guides

- [AppManager.swift](<Source/Desk Utils/DeskUtils/Console/.navigation/AppManager.swift.md>)
- [FolderManager.swift](<Source/Desk Utils/DeskUtils/Console/.navigation/FolderManager.swift.md>)
- [PackageManager.swift](<Source/Desk Utils/DeskUtils/Console/.navigation/PackageManager.swift.md>)
- [FolderItem.swift](<Source/Desk Utils/DeskUtils/Console/.navigation/FolderItem.swift.md>)
- [SoftwareItem.swift](<Source/Desk Utils/DeskUtils/Console/.navigation/SoftwareItem.swift.md>)
- [AppTracker.swift](<Source/Desk Utils/DeskUtils/Console/.navigation/AppTracker.swift.md>)
- [FolderScan.swift](<Source/Desk Utils/DeskUtils/Console/.navigation/FolderScan.swift.md>)
- [FolderTracker.swift](<Source/Desk Utils/DeskUtils/Console/.navigation/FolderTracker.swift.md>)
- [HomebrewPackageTracker.swift](<Source/Desk Utils/DeskUtils/Console/.navigation/HomebrewPackageTracker.swift.md>)
- [NpmPackageTracker.swift](<Source/Desk Utils/DeskUtils/Console/.navigation/NpmPackageTracker.swift.md>)
- [PackageTracker.swift](<Source/Desk Utils/DeskUtils/Console/.navigation/PackageTracker.swift.md>)
- [PackageTrackerProtocol.swift](<Source/Desk Utils/DeskUtils/Console/.navigation/PackageTrackerProtocol.swift.md>)
- [PipPackageTracker.swift](<Source/Desk Utils/DeskUtils/Console/.navigation/PipPackageTracker.swift.md>)
- [ScanResult.swift](<Source/Desk Utils/DeskUtils/Console/.navigation/ScanResult.swift.md>)
- [ShellHelper.swift](<Source/Desk Utils/DeskUtils/Console/.navigation/ShellHelper.swift.md>)
