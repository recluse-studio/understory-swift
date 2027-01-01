// Keeps the computer from sleeping while a thread works, and only then.
import Foundation
import UnderstoryKit

#if canImport(IOKit)
    import IOKit.pwr_mgt
#endif

actor AwakeWhileWorking {
    private var working: Set<ThreadID> = []
    private var asking: Set<ThreadID> = []
    /// Whether the host could stop now without cutting an agent short.
    var isIdle: Bool { working.isEmpty && asking.isEmpty }
    private var isAllowed: Bool
    #if canImport(IOKit)
        private var assertion: IOPMAssertionID?
    #else
        private var inhibitor: ChildProcess?
        private let environment = AgentEnvironment(ProcessInfo.processInfo.environment)
    #endif

    init(isAllowed: Bool) { self.isAllowed = isAllowed }

    func watch(_ updates: AsyncStream<ServiceUpdate>) async {
        for await update in updates {
            switch update {
            case .summary(let thread) where thread.status == .waiting: asking.insert(thread.id)
            case .summary(let thread): asking.remove(thread.id)
            case .removed(let thread): asking.remove(thread)
            default: break
            }
            switch update {
            case .summary(let thread) where thread.status == .working: working.insert(thread.id)
            case .summary(let thread): working.remove(thread.id)
            case .removed(let thread): working.remove(thread)
            default: continue
            }
            await apply()
        }
    }

    func allow(_ isAllowed: Bool) async {
        self.isAllowed = isAllowed
        await apply()
    }

    func stop() async {
        working = []
        await apply()
    }

    private func apply() async {
        let shouldHold = isAllowed && !working.isEmpty
        #if canImport(IOKit)
            if shouldHold, assertion == nil {
                var id = IOPMAssertionID(0)
                let made = IOPMAssertionCreateWithName(
                    kIOPMAssertionTypePreventUserIdleSystemSleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
                    "Understory is running an agent" as CFString, &id)
                if made == kIOReturnSuccess { assertion = id }
            } else if !shouldHold, let held = assertion {
                IOPMAssertionRelease(held)
                assertion = nil
            }
        #else
            if shouldHold, inhibitor == nil, let program = environment.find("systemd-inhibit") {
                inhibitor = try? ChildProcess(
                    program,
                    ["--what=sleep:idle", "--who=Understory", "--why=An agent is running", "sleep", "infinity"],
                    folder: "/", environment: environment.variables)
            } else if !shouldHold, let held = inhibitor {
                inhibitor = nil
                await held.end()
            }
        #endif
    }
}
