import Foundation
import Darwin

struct FolderSyncProfileTracker {
    private let fileManager = FileManager()

    private func profileDirectories() throws -> (current: URL, legacy: URL) {
        let support = try fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                         appropriateFor: nil, create: false)
        let destination = support.appendingPathComponent("DeskUtils", isDirectory: true)
            .appendingPathComponent("Sync Profiles", isDirectory: true)
        let previous = support.appendingPathComponent("Desk Utils", isDirectory: true)
            .appendingPathComponent("Sync Profiles", isDirectory: true)
        return (destination, previous)
    }

    private func directory() throws -> URL {
        let (destination, previous) = try profileDirectories()
        if fileManager.fileExists(atPath: previous.path) {
            try fileManager.createDirectory(at: destination, withIntermediateDirectories: true)
            let entries = try fileManager.contentsOfDirectory(at: previous,
                includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            for entry in entries where entry.pathExtension == "txt" {
                let values = try entry.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
                guard values.isRegularFile == true, values.isSymbolicLink != true else { continue }
                let target = destination.appendingPathComponent(entry.lastPathComponent)
                guard !fileManager.fileExists(atPath: target.path) else { continue }
                try fileManager.moveItem(at: entry, to: target)
            }
        }
        return destination
    }

    private func file(named name: String) throws -> URL {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              name != ".", name != "..",
              name.rangeOfCharacter(from: .controlCharacters) == nil,
              !name.contains("/"), !name.contains(":") else {
            throw failure("Enter a profile name without slashes, colons, or control characters.")
        }
        return try directory().appendingPathComponent(name + ".txt", isDirectory: false)
    }

    func names() throws -> [String] {
        let directory = try directory()
        guard fileManager.fileExists(atPath: directory.path) else { return [] }
        return try fileManager.contentsOfDirectory(at: directory,
            includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            .filter {
                let values = try $0.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
                return $0.pathExtension == "txt" && values.isRegularFile == true
                    && values.isSymbolicLink != true
            }
            .map { $0.deletingPathExtension().lastPathComponent }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    func load(named name: String) throws -> FolderSyncProfile {
        let url = try file(named: name)
        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        guard values.isRegularFile == true, values.isSymbolicLink != true else {
            throw failure("The profile must be a regular text file.")
        }
        let text = try String(contentsOf: url, encoding: .utf8)
        var fields: [String: String] = [:]
        let keys: Set<String> = ["LeftFolder", "Right Folder", "Ignores"]
        for line in text.components(separatedBy: .newlines) where !line.isEmpty {
            guard let separator = line.firstIndex(of: "=") else {
                throw failure("Invalid profile format: expected key=value.")
            }
            let key = String(line[..<separator])
            guard keys.contains(key), fields[key] == nil else {
                throw failure("Invalid or duplicate profile field: \(key).")
            }
            fields[key] = String(line[line.index(after: separator)...])
        }
        guard let left = fields["LeftFolder"], let right = fields["Right Folder"],
              let ignores = fields["Ignores"] else {
            throw failure("The profile must contain LeftFolder, Right Folder, and Ignores.")
        }
        return FolderSyncProfile(leftPath: left, rightPath: right, ignorePatterns: ignores)
    }

    func create(named name: String, profile: FolderSyncProfile) throws {
        do {
            try write(profile, named: name, options: [.withoutOverwriting])
        } catch let error as NSError where error.domain == NSCocoaErrorDomain
            && error.code == NSFileWriteFileExistsError {
            throw failure("A profile named \(name) already exists.")
        }
    }

    func delete(named name: String) throws {
        let url = try file(named: name)
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey]
        let values = try url.resourceValues(forKeys: keys)
        guard values.isRegularFile == true, values.isSymbolicLink != true else {
            throw failure("The profile must be a regular text file.")
        }
        // A legacy copy with this name would otherwise be imported again.
        let legacy = try profileDirectories().legacy.appendingPathComponent(url.lastPathComponent)
        if let values = try? legacy.resourceValues(forKeys: keys),
           values.isRegularFile == true, values.isSymbolicLink != true {
            try fileManager.trashItem(at: legacy, resultingItemURL: nil)
        }
        try fileManager.trashItem(at: url, resultingItemURL: nil)
    }

    func save(named name: String, profile: FolderSyncProfile) throws {
        try write(profile, named: name, options: [.atomic])
    }

    func rename(named name: String, to newName: String) throws {
        let source = try file(named: name)
        let target = try file(named: newName)
        guard source.lastPathComponent != target.lastPathComponent else { return }
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey, .fileResourceIdentifierKey]
        let values = try source.resourceValues(forKeys: keys)
        guard values.isRegularFile == true, values.isSymbolicLink != true else {
            throw failure("The profile must be a regular text file.")
        }
        // A case-only rename on a case-insensitive volume resolves the target to the source itself.
        let targetIdentifier = try? target.resourceValues(forKeys: keys).fileResourceIdentifier
        let isSameFile = targetIdentifier.map { $0.isEqual(values.fileResourceIdentifier) } ?? false
        let result = source.withUnsafeFileSystemRepresentation { sourcePath in
            target.withUnsafeFileSystemRepresentation { targetPath in
                guard let sourcePath, let targetPath else { return Int32(-1) }
                return isSameFile ? Darwin.rename(sourcePath, targetPath)
                    : renamex_np(sourcePath, targetPath, UInt32(RENAME_EXCL))
            }
        }
        guard result == 0 else {
            if errno == EEXIST { throw failure("A profile named \(newName) already exists.") }
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
        }
    }

    private func write(_ profile: FolderSyncProfile, named name: String, options: Data.WritingOptions) throws {
        let url = try file(named: name)
        guard [profile.leftPath, profile.rightPath, profile.ignorePatterns].allSatisfy({
            $0.rangeOfCharacter(from: .newlines) == nil
        }) else {
            throw failure("Profile fields cannot contain line breaks.")
        }
        try fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let text = "LeftFolder=\(profile.leftPath)\nRight Folder=\(profile.rightPath)\nIgnores=\(profile.ignorePatterns)\n"
        try Data(text.utf8).write(to: url, options: options)
    }

    private func failure(_ message: String) -> NSError {
        NSError(domain: "FolderSyncProfile", code: 1,
                userInfo: [NSLocalizedDescriptionKey: message])
    }
}

struct FolderSyncTracker {
    private static let defaultIgnoredNames: Set<String> = [
        ".DS_Store", ".git", ".gitignore", "node-modules", ".swift-module-cache", ".build",
        "xcshareddata", "xcuserdata"
    ]

    private struct IgnorePattern {
        let expression: NSRegularExpression
        let foldersOnly: Bool

        init?(_ pattern: String) {
            // A trailing "/" restricts the pattern to folders.
            foldersOnly = pattern.hasSuffix("/")
            let components = pattern.split(separator: "/").map(String.init)
            guard !components.isEmpty else { return nil }
            // Anchored to the root. "*" stays within one component;
            // a "**" component spans zero or more components.
            var regex = ""
            for (index, component) in components.enumerated() {
                let isLast = index == components.count - 1
                if component == "**" {
                    regex += isLast ? "[^/]+(?:/[^/]+)*" : "(?:[^/]+/)*"
                } else {
                    regex += component.components(separatedBy: "*")
                        .map { NSRegularExpression.escapedPattern(for: $0) }
                        .joined(separator: "[^/]*")
                    if !isLast { regex += "/" }
                }
            }
            guard let expression = try? NSRegularExpression(pattern: "\\A" + regex + "\\z") else { return nil }
            self.expression = expression
        }

        func matches(_ relativePath: String) -> Bool {
            let range = NSRange(relativePath.startIndex..., in: relativePath)
            return expression.firstMatch(in: relativePath, range: range) != nil
        }
    }

    // ">yyyy-MM-dd" ignores entries modified after that local day;
    // "<yyyy-MM-dd" ignores entries modified before it. The day itself is kept.
    private struct DateFilter {
        let isAfter: Bool
        let boundary: Date

        static func isExpression(_ expression: String) -> Bool {
            expression.hasPrefix(">") || expression.hasPrefix("<")
        }

        init?(_ expression: String) {
            guard Self.isExpression(expression) else { return nil }
            isAfter = expression.hasPrefix(">")
            let text = expression.dropFirst().trimmingCharacters(in: .whitespaces)
            let parts = text.split(separator: "-", omittingEmptySubsequences: false)
            guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
                  parts.allSatisfy({ part in part.allSatisfy { $0.isASCII && $0.isNumber } }),
                  let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]) else {
                return nil
            }
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = .current
            let components = DateComponents(year: year, month: month, day: day)
            guard components.isValidDate(in: calendar),
                  let dayStart = calendar.date(from: components) else { return nil }
            if isAfter {
                guard let nextDayStart = calendar.date(byAdding: .day, value: 1, to: dayStart) else { return nil }
                boundary = nextDayStart
            } else {
                boundary = dayStart
            }
        }

        func matches(_ modificationDate: Date) -> Bool {
            isAfter ? modificationDate >= boundary : modificationDate < boundary
        }
    }

    private let fileManager = FileManager()
    private let ignorePatterns: [IgnorePattern]
    private let dateFilters: [DateFilter]

    init(ignoredPathPatterns: [String] = []) {
        ignorePatterns = ignoredPathPatterns.filter { !DateFilter.isExpression($0) }
            .compactMap(IgnorePattern.init)
        dateFilters = ignoredPathPatterns.compactMap(DateFilter.init)
    }

    private func isIgnored(relativePath: String, urls: [URL]) -> Bool {
        let matched = ignorePatterns.filter { $0.matches(relativePath) }
        if matched.contains(where: { !$0.foldersOnly }) { return true }
        guard !matched.isEmpty || !dateFilters.isEmpty else { return false }
        // Attributes describe the entry itself; symbolic links are not followed.
        let attributes = urls.map { try? fileManager.attributesOfItem(atPath: $0.path) }
        let hasFolder = attributes.contains { $0?[.type] as? FileAttributeType == .typeDirectory }
        // Folder-only patterns drop the entry from both sides when either side is a folder.
        if hasFolder { return !matched.isEmpty }
        // Date filters drop non-folder entries from both sides when either side matches.
        return attributes.contains { values in
            guard let date = values?[.modificationDate] as? Date else { return false }
            return dateFilters.contains { $0.matches(date) }
        }
    }

    func compare(roots: FolderSyncRoots) -> FolderSyncComparison {
        var result = FolderSyncComparison()
        do {
            for root in [roots.left, roots.right] {
                guard try entry(at: root).kind == .folder else {
                    throw failure("Choose a folder: \(root.path)")
                }
            }
            result.items = try compareChildren(
                left: roots.left, right: roots.right,
                relativePath: "", errors: &result.errors
            )
        } catch {
            result.errors.append(error.localizedDescription)
        }
        return result
    }

    // Recompare the changed branch, including any one-sided or mismatched
    // ancestor whose counterpart may have been created by copying a child.
    func refresh(item: FolderSyncItem, roots: FolderSyncRoots,
                 previousItems: [FolderSyncItem]) -> FolderSyncComparison {
        var result = FolderSyncComparison()

        func existingURL(_ url: URL) throws -> URL? {
            do {
                _ = try entry(at: url)
                return url
            } catch let error as NSError where error.domain == NSCocoaErrorDomain &&
                (error.code == NSFileReadNoSuchFileError || error.code == NSFileNoSuchFileError) {
                return nil
            }
        }

        func update(_ nodes: [FolderSyncItem]) -> [FolderSyncItem] {
            nodes.compactMap { node -> FolderSyncItem? in
                let isTarget = node.id == item.id
                let isAncestor = item.relativePath.utf8.starts(with: (node.relativePath + "/").utf8)
                guard isTarget || isAncestor else { return node }
                if isTarget || node.left?.kind != .folder || node.right?.kind != .folder {
                    do {
                        let left = try existingURL(roots.left.appendingPathComponent(node.relativePath))
                        let right = try existingURL(roots.right.appendingPathComponent(node.relativePath))
                        guard left != nil || right != nil else { return nil }
                        return try compareItem(left: left, right: right,
                                               relativePath: node.relativePath, name: node.name,
                                               errors: &result.errors)
                    } catch {
                        result.errors.append("\(node.relativePath): \(error.localizedDescription)")
                        // Retain differences that could not be inspected.
                        return node
                    }
                }
                let children = update(node.children)
                guard !children.isEmpty else { return nil }
                return FolderSyncItem(relativePath: node.relativePath, name: node.name,
                                      left: node.left, right: node.right, children: children)
            }
        }

        do {
            for root in [roots.left, roots.right] {
                guard try entry(at: root).kind == .folder else {
                    throw failure("Choose a folder: \(root.path)")
                }
            }
            result.items = update(previousItems)
        } catch {
            result.items = previousItems
            result.errors.append(error.localizedDescription)
        }
        return result
    }

    private func entry(at url: URL) throws -> FolderSyncEntry {
        let attributes = try fileManager.attributesOfItem(atPath: url.path)
        let kind: FolderSyncEntry.Kind
        switch attributes[.type] as? FileAttributeType {
        case .typeDirectory: kind = .folder
        case .typeRegular: kind = .file
        case .typeSymbolicLink: kind = .symbolicLink
        default: throw failure("Unsupported entry: \(url.path)")
        }
        return FolderSyncEntry(
            kind: kind,
            size: (attributes[.size] as? NSNumber)?.uint64Value ?? 0
        )
    }

    private func compareChildren(
        left: URL?, right: URL?, relativePath: String, errors: inout [String]
    ) throws -> [FolderSyncItem] {
        // Include hidden files and package contents; filter explicit ignores below.
        let leftNames = try left.map { try fileManager.contentsOfDirectory(atPath: $0.path) } ?? []
        let rightNames = try right.map { try fileManager.contentsOfDirectory(atPath: $0.path) } ?? []
        // Swift String equality normalizes Unicode. Match filename bytes instead.
        let leftByName = Dictionary(uniqueKeysWithValues: leftNames.map { (Data($0.utf8), $0) })
        let rightByName = Dictionary(uniqueKeysWithValues: rightNames.map { (Data($0.utf8), $0) })
        let names = Set(leftByName.keys).union(rightByName.keys).sorted { $0.lexicographicallyPrecedes($1) }
        var items: [FolderSyncItem] = []
        for key in names {
            guard let name = leftByName[key] ?? rightByName[key] else { continue }
            // Filter before comparing or descending into either side.
            guard !Self.defaultIgnoredNames.contains(name) else { continue }
            let path = relativePath.isEmpty ? name : "\(relativePath)/\(name)"
            let leftURL = leftByName[key].flatMap { left?.appendingPathComponent($0) }
            let rightURL = rightByName[key].flatMap { right?.appendingPathComponent($0) }
            guard !isIgnored(relativePath: path, urls: [leftURL, rightURL].compactMap { $0 }) else { continue }
            do {
                if let item = try compareItem(left: leftURL, right: rightURL, relativePath: path, name: name, errors: &errors) {
                    items.append(item)
                }
            } catch {
                errors.append("\(path): \(error.localizedDescription)")
            }
        }
        return items
    }

    private func compareItem(
        left: URL?, right: URL?, relativePath: String, name: String,
        errors: inout [String]
    ) throws -> FolderSyncItem? {
        let leftEntry = try left.map { try entry(at: $0) }
        let rightEntry = try right.map { try entry(at: $0) }
        var children: [FolderSyncItem] = []
        if leftEntry?.kind == .folder || rightEntry?.kind == .folder {
            children = try compareChildren(
                left: leftEntry?.kind == .folder ? left : nil,
                right: rightEntry?.kind == .folder ? right : nil,
                relativePath: relativePath, errors: &errors
            )
        }
        if let left, let right, let leftEntry, let rightEntry,
           leftEntry.kind == rightEntry.kind {
            switch leftEntry.kind {
            case .folder:
                if children.isEmpty { return nil }
            case .file:
                if leftEntry.size == rightEntry.size,
                   try contentsEqual(left, right) { return nil }
            case .symbolicLink:
                // Compare the links themselves; never traverse their targets.
                if leftEntry.size == rightEntry.size,
                   try fileManager.destinationOfSymbolicLink(atPath: left.path)
                    == fileManager.destinationOfSymbolicLink(atPath: right.path) { return nil }
            }
        }
        return FolderSyncItem(relativePath: relativePath, name: name, left: leftEntry, right: rightEntry, children: children)
    }

    private static let contentBlockSize = 1024

    private func contentsEqual(_ left: URL, _ right: URL) throws -> Bool {
        let leftHandle = try FileHandle(forReadingFrom: left)
        defer { try? leftHandle.close() }
        let rightHandle = try FileHandle(forReadingFrom: right)
        defer { try? rightHandle.close() }
        while true {
            let leftData = try leftHandle.read(upToCount: Self.contentBlockSize) ?? Data()
            let rightData = try rightHandle.read(upToCount: Self.contentBlockSize) ?? Data()
            if leftData != rightData { return false }
            if leftData.isEmpty { return true }
        }
    }

    func synchronize(item: FolderSyncItem, source: FolderSyncSide, roots: FolderSyncRoots) throws {
        let destination = roots.root(on: source.opposite).appendingPathComponent(item.relativePath)
        guard item.entry(on: source) != nil else {
            try fileManager.removeItem(at: destination)
            return
        }

        let sourceURL = roots.root(on: source).appendingPathComponent(item.relativePath)
        let parent = destination.deletingLastPathComponent()
        try ensureDirectory(parent, within: roots.root(on: source.opposite))
        let staging = parent.appendingPathComponent(".DeskUtils-sync-\(UUID().uuidString)")
        defer { try? fileManager.removeItem(at: staging) }

        // Stage the full source before removing the destination. copyfile preserves
        // timestamps, permissions, ACLs and extended attributes, including recursively.
        let flags = copyfile_flags_t(COPYFILE_ALL | COPYFILE_RECURSIVE | COPYFILE_NOFOLLOW)
        let status = sourceURL.path.withCString { sourcePath in
            staging.path.withCString { stagingPath in
                copyfile(sourcePath, stagingPath, nil, flags)
            }
        }
        guard status == 0 else {
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno), userInfo: [NSFilePathErrorKey: sourceURL.path])
        }
        if item.entry(on: source.opposite) != nil {
            try fileManager.removeItem(at: destination)
        }
        try fileManager.moveItem(at: staging, to: destination)
    }

    private func ensureDirectory(_ directory: URL, within root: URL) throws {
        if directory.path == root.path { return }
        try ensureDirectory(directory.deletingLastPathComponent(), within: root)
        do {
            guard try entry(at: directory).kind == .folder else {
                throw failure("Destination parent is not a folder: \(directory.path)")
            }
        } catch let error as NSError where error.domain == NSCocoaErrorDomain &&
            (error.code == NSFileReadNoSuchFileError || error.code == NSFileNoSuchFileError) {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: false)
        }
    }

    private func failure(_ message: String) -> NSError {
        NSError(domain: "DeskUtils.FolderSync", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }
}
