// Turns a file an agent names into a link, and that link back into a path in the thread's folder.
import Foundation

enum FileLink {
    private static let scheme = "understory-file"

    static func url(for path: String) -> URL? {
        var link = URLComponents()
        link.scheme = scheme
        link.path = path
        return link.url
    }

    /// True for text such as `Sources/Fleet.swift`, and false for a command or a branch.
    static func isPath(_ text: String) -> Bool {
        text.wholeMatch(of: /[\w.@~\/+-]*\/[\w.@+-]+\.[A-Za-z]\w{0,9}(:\d+)*/) != nil
    }

    /// Nil for a link to somewhere else, such as a web page.
    static func path(in url: URL) -> String? {
        let text: String
        switch url.scheme {
        case scheme, nil, "file": text = url.path(percentEncoded: false)
        // `Fleet.swift:12` reads as a scheme and a number.
        case let name? where name.contains("."): text = url.absoluteString
        default: return nil
        }
        let path = text.replacing(/(:\d+)+$/, with: "")
        return path.isEmpty ? nil : path
    }
}
