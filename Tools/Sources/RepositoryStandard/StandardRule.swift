// Checks one file against each rule of the code standard in AGENTS.md.
import Foundation

public struct StandardRule: Sendable {
    public struct Problem: Sendable, CustomStringConvertible {
        public let file: String
        public let line: Int
        public let rule: String
        public var description: String { "\(file):\(line): \(rule)" }
    }

    public static let hardLimit = 500
    public static let aim = 300

    let check: @Sendable (SourceFile) -> [(line: Int, rule: String)]

    public static let all = [length, opening, typeName, plainName, unfinished, fileKind, outsidePackage]

    static let length = StandardRule { file in
        guard file.isSwift, file.lineCount > hardLimit else { return [] }
        return [(hardLimit, "\(file.lineCount) lines; the limit is \(hardLimit)")]
    }

    static let opening = StandardRule { file in
        guard file.isSwift else { return [] }
        let index = file.isManifest ? 1 : 0
        let line = file.lines.indices.contains(index) ? file.lines[index] : ""
        let isSentence = line.hasPrefix("// ") && line.split(separator: " ").count >= 6
        return isSentence ? [] : [(index + 1, "must open with a sentence saying what the file does")]
    }

    static let typeName = StandardRule { file in
        guard file.isSwift, !file.isManifest else { return [] }
        let name = file.stem.split(separator: "+").first.map(String.init) ?? file.stem
        let kinds = ["struct", "class", "enum", "actor", "protocol", "extension", "typealias"]
        let isDeclared = file.lines.contains { line in
            let words = line.split { !($0.isLetter || $0.isNumber || $0 == "_") }
            return zip(words, words.dropFirst()).contains { kinds.contains(String($0)) && $1 == name }
        }
        return isDeclared ? [] : [(1, "no type named \(name) is declared here")]
    }

    static let plainName = StandardRule { file in
        guard file.isSwift, !file.isManifest else { return [] }
        let banned = ["Util", "Helper", "Manager", "Common", "Shared", "Core", "Misc", "Types", "Models", "Stage"]
        return banned.filter { word in
            guard let range = file.stem.range(of: word) else { return false }
            return file.stem[range.upperBound...].first.map { !$0.isLowercase } ?? true || word == "Util"
        }.map { (1, "the name says \($0), not what the file is") }
    }

    static let unfinished = StandardRule { file in
        guard file.isSwift else { return [] }
        let marks = ["TO" + "DO", "FIX" + "ME", "XX" + "X"]
        return file.lines.enumerated().filter { _, line in marks.contains { line.contains($0) } }
            .map { ($0.offset + 1, "unfinished work is not committed") }
    }

    static let fileKind = StandardRule { file in
        let kinds = [
            "swift", "md", "tsv", "json", "jsonl", "plist", "xcconfig", "entitlements", "pbxproj", "xcscheme",
            "png", "txt", "resolved", "xcworkspacedata",
        ]
        let plain = ["LICENSE", ".gitignore", ".swift-format"]
        guard !file.path.hasPrefix(".github/") else { return [(1, "nothing runs on GitHub Actions")] }
        let ending = file.fileName.split(separator: ".").last.map(String.init) ?? ""
        return plain.contains(file.fileName) || kinds.contains(ending) ? [] : [(1, "this kind of file is not allowed")]
    }

    static let outsidePackage = StandardRule { file in
        guard file.isManifest else { return [] }
        let allowed = ["swift-nio", "swift-nio-ssl", "swift-crypto", "swift-certificates"]
        return file.lines.enumerated().filter { _, line in
            guard let start = line.range(of: "https://") else { return false }
            let address = line[start.lowerBound...].prefix { $0 != "\"" }
            return !allowed.contains { address == "https://github.com/apple/\($0).git" }
        }.map { ($0.offset + 1, "only Apple's four networking packages are allowed") }
    }
}
