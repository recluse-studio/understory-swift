// Lists what the practice agent does for a message, step by step.

public struct PracticeScript: Sendable, Equatable {
    public enum Step: Sendable, Equatable {
        case reply(String)
        case step(String, detail: String = "")
        case failedStep(String, detail: String)
        case command(String)
        case edit(String)
        case plan(String)
        case question(String, [String])
        /// Works on until it is stopped.
        case hold
        case fail(String)
    }

    public let steps: [Step]

    public init(_ steps: [Step]) { self.steps = steps }

    /// What a new person practises on: a reply, an approval, a question and an end.
    public static let lesson = PracticeScript([
        .reply("I am the practice agent. Nothing here is real, so try anything. First I will ask to run a command."),
        .command("ls harbour"), .step("Ran ls harbour", detail: "boats.txt\ntides.txt"),
        .reply("Thank you. Now a question."), .question("Which file should I tidy?", ["boats.txt", "tides.txt"]),
        .step("Edited the file you chose"),
        .reply("Done. A real agent works the same way: it asks, you answer, and it carries on."),
    ])

    private static let scripts: [String: PracticeScript] = [
        "Fix the tide times that are an hour early": PracticeScript([
            .reply("The times ignore summer time. I will run the tests to see which ones fail."),
            .step("Read Sources/TideTable.swift"), .command("swift test --filter TideTableTests"),
            .step("Ran swift test --filter TideTableTests", detail: "12 tests passed"),
            .reply("The tide times are right again, and all 12 tests pass."),
        ]),
        "Choose a colour for the harbour lights": PracticeScript([
            .reply("The chart can use one colour for every light, or the colour each light really has."),
            .question(
                "Which should the harbour chart use?",
                ["One colour for every light", "Each light's real colour", "Real colours, with a letter beside each"]),
            .reply("I have used that on the chart."),
        ]),
        "Add wind speed to the forecast": PracticeScript([
            .step("Read Sources/Forecast.swift"), .step("Searched for windSpeed", detail: "3 matches in 2 files"),
            .reply("The forecast already receives wind speed but never shows it. I am adding a line under each hour."),
            .step("Edited Sources/ForecastRow.swift"), .hold,
        ]),
        "Publish the summer sailing guide": PracticeScript([
            .step("Read Guide/Summer.md"),
            .failedStep("Ran git push", detail: "fatal: unable to access the remote: could not resolve host"),
            .fail(
                "The guide could not be published because this computer is offline. Reconnect, then send a message to try again."
            ),
        ]),
        "Rename the boats list to fleet": PracticeScript([
            .step("Edited Sources/Fleet.swift"), .step("Edited Sources/HarbourView.swift"),
            .step("Deleted Sources/Boats.swift"),
            .reply("The boats list is now called fleet in all three places that used it."),
        ]),
        "Explain how the harbour chart is drawn": PracticeScript([.reply(PracticeText.chart)]),
        "Check the spelling on every page": PracticeScript([
            .step("Read 14 pages"), .reply("I found and fixed two mistakes, both on the mooring page."),
        ]),
    ]

    public static func script(for message: String) -> PracticeScript { scripts[message] ?? lesson }
}
