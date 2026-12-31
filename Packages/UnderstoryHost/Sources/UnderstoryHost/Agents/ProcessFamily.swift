// Finds every program a program started, and what those started, even in groups of their own.
import Foundation

enum ProcessFamily {
    static func descendants(of id: pid_t) -> [pid_t] {
        let parents = parents()
        var found: [pid_t] = []
        var newest = [id]
        while !newest.isEmpty {
            newest = parents.filter { newest.contains($0.value) && !found.contains($0.key) }.map(\.key)
            found += newest
        }
        return found
    }

    /// Every running program's parent.
    private static func parents() -> [pid_t: pid_t] {
        #if canImport(Darwin)
            var ids = [pid_t](repeating: 0, count: Int(proc_listallpids(nil, 0)) + 256)
            let count = proc_listallpids(&ids, Int32(ids.count * MemoryLayout<pid_t>.size))
            let size = Int32(MemoryLayout<proc_bsdshortinfo>.size)
            return ids.prefix(Int(max(count, 0))).reduce(into: [:]) { parents, id in
                var facts = proc_bsdshortinfo()
                guard proc_pidinfo(id, PROC_PIDT_SHORTBSDINFO, 0, &facts, size) == size else { return }
                parents[id] = pid_t(facts.pbsi_ppid)
            }
        #else
            let names = (try? FileManager.default.contentsOfDirectory(atPath: "/proc")) ?? []
            return names.compactMap { pid_t($0) }.reduce(into: [:]) { parents, id in
                // The name in the second field may hold spaces, so read from after its last bracket.
                guard let facts = try? String(contentsOfFile: "/proc/\(id)/stat", encoding: .utf8),
                    let end = facts.lastIndex(of: ")")
                else { return }
                let fields = facts[facts.index(after: end)...].split(separator: " ")
                if fields.count > 1 { parents[id] = pid_t(fields[1]) }
            }
        #endif
    }
}
