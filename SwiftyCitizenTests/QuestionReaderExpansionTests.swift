import Testing

@testable import SwiftyCitizen

// Issue #64 (S1/S2/S5) — the reader expansion state is session-only pure logic;
// the unit target pins toggle/reveal-all/hide-all without a simulator.
@Suite
struct QuestionReaderExpansionTests {
	@Test
	func toggleExpandsThenCollapses() {
		var state = QuestionReaderExpansion()
		#expect(!state.isExpanded("2008-001"))
		state.toggle("2008-001")
		#expect(state.isExpanded("2008-001"))
		state.toggle("2008-001")
		#expect(!state.isExpanded("2008-001"))
	}

	@Test
	func revealAllAndHideAllCoverEveryId() {
		var state = QuestionReaderExpansion()
		let ids = ["2008-001", "2008-002", "2008-003"]
		state.revealAll(ids: ids)
		#expect(state == QuestionReaderExpansion(expanded: Set(ids)))
		state.hideAll()
		#expect(state == QuestionReaderExpansion())
	}

	@Test
	func toggleIsIndependentPerId() {
		var state = QuestionReaderExpansion()
		state.toggle("2008-001")
		#expect(state.isExpanded("2008-001"))
		#expect(!state.isExpanded("2008-002"))
	}
}