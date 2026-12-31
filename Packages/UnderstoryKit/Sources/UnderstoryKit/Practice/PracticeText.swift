// Holds the long practice reply, which shows headings, lists, a table and code.

enum PracticeText {
    static let chart = """
        ## How the harbour chart is drawn

        The chart is built in three passes. Each one draws over the last, so the order matters.

        1. **Water.** Depth is read from the survey and turned into bands.
        2. **Land.** The shoreline is one closed shape, so it always covers the water behind it.
        3. **Marks.** Lights, buoys and moorings are drawn last and are never hidden.

        ### Reading the depth

        Depth arrives as a grid of numbers in metres. A band covers every depth between two numbers:

        ```swift
        struct DepthBand {
            let shallowest: Double
            let deepest: Double

            func holds(_ depth: Double) -> Bool {
                depth >= shallowest && depth < deepest
            }
        }
        ```

        The bands come from `DepthBands.swift`. Changing one changes the whole chart.

        | Band | From | To | Drawn as |
        |---|---:|---:|---|
        | Drying | -2 m | 0 m | Close dots |
        | Shallow | 0 m | 5 m | Open dots |
        | Safe | 5 m | 20 m | Plain |
        | Deep | 20 m | 200 m | Fine lines |

        ### Where the time goes

        Most of the work is in the first pass. The survey has about 90,000 depths, but only those near the harbour are drawn:

        - Depths outside the window are skipped before any drawing starts.
        - Neighbouring depths in the same band are joined into one shape.
        - The result is kept, so moving the chart does not read the survey again.

        > A chart that is redrawn on every move feels slow even when each drawing is quick.

        ### What to change first

        If you want the chart to open faster, keep the joined shapes between launches. It is a small change in `ChartStore.swift`, and nothing else has to know about it.
        """
}
