import Foundation

/// Hand-off of a PDF from the sandboxed share extension to the PrintShare app.
///
/// The extension writes the PDF to a temporary file that only the current user
/// can read (mode 0600), then opens `printshare://print?file=<name>`. The app
/// checks the name, checks that the file is a regular file owned by the current
/// user, reads it and deletes it immediately.
enum HandOff {
    static let urlScheme = "printshare"
    static let directory = "/private/tmp"
    static let prefix = "PrintShare-"
    static let suffix = ".pdf"

    /// Creates a new file readable by the current user only.
    /// O_EXCL | O_NOFOLLOW: never reuses an existing file and never follows a symlink.
    static func writePrivateFile(_ data: Data) -> String? {
        let name = prefix + UUID().uuidString + suffix
        let path = directory + "/" + name
        let fd = open(path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
        guard fd >= 0 else { return nil }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        do {
            try handle.write(contentsOf: data)
            try handle.close()
        } catch {
            unlink(path)
            return nil
        }
        return name
    }

    static func url(forFileName name: String) -> URL? {
        var components = URLComponents()
        components.scheme = urlScheme
        components.host = "print"
        components.queryItems = [URLQueryItem(name: "file", value: name)]
        return components.url
    }

    /// Accepts only names of the form PrintShare-<UUID>.pdf, and returns the full path.
    static func path(forFileName name: String) -> String? {
        guard name.hasPrefix(prefix), name.hasSuffix(suffix) else { return nil }
        let uuid = name.dropFirst(prefix.count).dropLast(suffix.count)
        guard UUID(uuidString: String(uuid)) != nil else { return nil }
        return directory + "/" + name
    }

    /// Reads then deletes the file, only if it is a regular file owned by the current user.
    static func takeFile(at path: String) -> Data? {
        let fd = open(path, O_RDONLY | O_NOFOLLOW)
        guard fd >= 0 else { return nil }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        var info = stat()
        guard fstat(fd, &info) == 0,
              (info.st_mode & S_IFMT) == S_IFREG,
              info.st_uid == getuid() else { return nil }
        unlink(path)
        return try? handle.readToEnd()
    }

    /// Deletes files left behind (for example if the app was interrupted).
    static func removeLeftovers(olderThan seconds: TimeInterval = 600) {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: directory) else { return }
        let now = Date().timeIntervalSince1970
        for name in names {
            guard let path = path(forFileName: name) else { continue }
            var info = stat()
            guard lstat(path, &info) == 0, info.st_uid == getuid() else { continue }
            if now - TimeInterval(info.st_mtimespec.tv_sec) > seconds { unlink(path) }
        }
    }
}

/// French or English text, following the user's first preferred language.
func L(_ french: String, _ english: String) -> String {
    (Locale.preferredLanguages.first ?? "en").hasPrefix("fr") ? french : english
}
