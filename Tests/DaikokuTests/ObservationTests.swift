import Daikoku
import Testing

struct ObservationTests {
    @ViewModel
    final class FormViewModel {
        var name = ""
        var servings = 1
        var summary: String { "\(name) for \(servings)" }
    }

    let viewModel = FormViewModel()

    @Test func updatesViewsOnlyWhenTheValueChanges() {
        #expect(updatesView { _ = viewModel.name } when: { viewModel.name = "Ramen" })
        #expect(updatesView { _ = viewModel.name } when: { viewModel.name.append("!") })
        #expect(updatesView { _ = viewModel.summary } when: { viewModel.servings = 2 })
        #expect(!updatesView { _ = viewModel.name } when: { viewModel.name = "Ramen!" })
        #expect(!updatesView { _ = viewModel.name } when: { viewModel.servings = 3 })
    }

    @Test func observingFollowsAComputedProperty() async {
        var summaries = viewModel.observing.summary.makeAsyncIterator()
        #expect(await summaries.next() == " for 1")

        viewModel.name = "Ramen"
        viewModel.servings = 2
        #expect(await summaries.next() == "Ramen for 2")
    }

    @Test func viewModelIsReleasedAfterItsActionsEnd() async {
        weak var released: ActionTests.ListViewModel?
        do {
            let viewModel = ActionTests.ListViewModel()
            released = viewModel
            viewModel.gate.open()
            await viewModel.refresh().finish()
        }
        #expect(released == nil)
    }
}
