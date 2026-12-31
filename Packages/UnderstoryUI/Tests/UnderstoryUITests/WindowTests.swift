// Runs every test that opens a window one at a time, since windows share one keyboard.
import Testing

@Suite(.serialized)
enum WindowTests {}
