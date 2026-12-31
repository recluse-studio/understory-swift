// Starts the understory command and names the folder it works from.
import UnderstoryHost

@main
struct UnderstoryCommand {
    static func main() { print("Understory keeps its threads in \(HostHome().folder.path())") }
}
