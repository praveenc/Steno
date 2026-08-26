import Foundation
import Testing
@testable import StenoCore

@Suite("Capture timing")
struct CaptureTimingTests {
    private let start = Date(timeIntervalSinceReferenceDate: 0)

    private func elapsed(after seconds: TimeInterval) -> String {
        CaptureTiming.elapsed(from: start, to: start.addingTimeInterval(seconds))
    }

    @Test("Under a minute pads to mm:ss")
    func underAMinute() {
        #expect(elapsed(after: 0) == "00:00")
        #expect(elapsed(after: 5) == "00:05")
        #expect(elapsed(after: 59) == "00:59")
    }

    @Test("Minutes roll over without an hours field")
    func minutes() {
        #expect(elapsed(after: 60) == "01:00")
        #expect(elapsed(after: 65) == "01:05")
        #expect(elapsed(after: 3599) == "59:59")
    }

    @Test("An hour adds the hours field and pads minutes")
    func hours() {
        #expect(elapsed(after: 3600) == "1:00:00")
        #expect(elapsed(after: 3605) == "1:00:05")
        #expect(elapsed(after: 3660) == "1:01:00")
        #expect(elapsed(after: 7325) == "2:02:05")
    }

    @Test("A clock that has gone backwards reads as zero rather than negative")
    func negativeClamps() {
        #expect(CaptureTiming.elapsed(from: start, to: start.addingTimeInterval(-30)) == "00:00")
    }

    @Test("Sub-second fractions truncate rather than round up")
    func fractionsTruncate() {
        #expect(elapsed(after: 0.9) == "00:00")
        #expect(elapsed(after: 59.9) == "00:59")
    }
}

@Suite("Model picker state")
struct ModelPickerStateTests {
    private let options = [
        ModelOption(id: "model-a", label: "Model A"),
        ModelOption(id: "model-b", label: "Model B")
    ]

    @Test("A listed active model shows the picker, not the custom field")
    func listedModelShowsPicker() {
        let state = ModelPickerState(options: options, activeModel: "model-a")
        #expect(state.showsCustomField == false)
        #expect(state.selectionTag == "model-a")
    }

    @Test("An unlisted active model reads as custom")
    func unlistedModelReadsAsCustom() {
        let state = ModelPickerState(options: options, activeModel: "some.other.model")
        #expect(state.showsCustomField == true)
        #expect(state.selectionTag == ModelPickerState.customTag)
    }

    @Test("Choosing custom is sticky even while a listed model is active")
    func customChoiceIsSticky() {
        let state = ModelPickerState(
            options: options,
            activeModel: "model-a",
            userChoseCustom: true
        )
        #expect(state.showsCustomField == true)
        #expect(state.selectionTag == ModelPickerState.customTag)
    }

    @Test("An empty option list reads as custom rather than selecting nothing")
    func emptyOptionsReadAsCustom() {
        let state = ModelPickerState(options: [], activeModel: "model-a")
        #expect(state.showsCustomField == true)
    }

    @Test("Selecting a listed model commits it")
    func selectingListedModelCommits() {
        #expect(ModelPickerState.selection(for: "model-b") == .commit("model-b"))
    }

    @Test("Selecting custom reveals the field without committing a model")
    func selectingCustomRevealsField() {
        #expect(ModelPickerState.selection(for: ModelPickerState.customTag) == .revealCustomField)
    }
}
