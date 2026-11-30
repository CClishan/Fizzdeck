import Darwin
import FizzDeckContext
import Foundation

enum AgentDocuments {
    static func memory(at path: String, root: String) throws -> (path: String, text: String) {
        let allowed = ["md", "markdown", "txt"]
        guard let file = AgentSourceFile(path: path, root: root),
              allowed.contains(URL(fileURLWithPath: file.relative).pathExtension.lowercased()) else {
            throw CocoaError(.fileReadNoPermission)
        }
        let (data, truncated) = try file.read(upTo: ProjectMemory.maxBytes)
        guard !truncated else { throw CocoaError(.fileReadTooLarge) }
        guard let text = String(data: data, encoding: .utf8), !text.unicodeScalars.contains("\0") else {
            throw CocoaError(.fileReadInapplicableStringEncoding)
        }
        return (file.relative, text)
    }
}

struct AgentSourceFile {
    let relative: String
    private let root: String

    init?(path: String, root: String) {
        guard let physical = ProjectContextDisk.canonical(path) else { return nil }
        let prefix = root == "/" ? "/" : root + "/"
        guard physical.hasPrefix(prefix), physical != root else { return nil }
        relative = String(physical.dropFirst(prefix.count))
        self.root = root
    }

    func read(upTo limit: Int) throws -> (Data, Bool) {
        let parts = relative.split(separator: "/").map(String.init)
        guard let name = parts.last else { throw CocoaError(.fileReadNoSuchFile) }
        let directoryFlags = O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC
        var directory = open(root, directoryFlags)
        guard directory >= 0 else { throw CocoaError(.fileReadNoPermission) }
        defer { close(directory) }
        for part in parts.dropLast() {
            let next = openat(directory, part, directoryFlags)
            guard next >= 0 else { throw CocoaError(.fileReadNoPermission) }
            close(directory)
            directory = next
        }
        let descriptor = openat(directory, name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard descriptor >= 0 else { throw CocoaError(.fileReadNoPermission) }
        let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        var metadata = stat()
        guard fstat(descriptor, &metadata) == 0, metadata.st_mode & S_IFMT == S_IFREG else {
            throw CocoaError(.fileReadNoPermission)
        }
        let data = try handle.read(upToCount: limit + 1) ?? Data()
        return data.count > limit ? (Data(data.prefix(limit)), true) : (data, false)
    }
}
