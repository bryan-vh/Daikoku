@testable import Daikoku
import Testing

struct LoadingTests {
    @ViewModel
    final class DetailViewModel {
        private(set) var loadCount = 0
        @ObservationIgnored var gate = Gate()

        func onLoad() async throws {
            loadCount += 1
            try await gate.wait()
        }
    }

    let viewModel = DetailViewModel()

    /// What `.viewModel(_:)` does when its view appears.
    func appear() async {
        await viewModel._viewModelActivity.loadIfNeeded { try await viewModel.onLoad() }
    }

    func failToLoad() async {
        viewModel.gate.open(throwing: TestError())
        await appear()
    }

    @Test func loadsOnceWhenItSucceeds() async {
        #expect(viewModel.isLoading)
        viewModel.gate.open()
        await appear()
        await appear()
        #expect(!viewModel.isLoading)
        #expect(viewModel.loadCount == 1)
    }

    @Test func loadsAgainOnTheNextAppearanceAfterFailing() async {
        await failToLoad()
        await appear()
        #expect(viewModel.loadCount == 2)
    }

    @Test func loadErrorStaysAfterTheAlertCloses() async {
        await failToLoad()
        viewModel._viewModelActivity.failure = nil
        #expect(viewModel.error == nil)
        #expect(viewModel.loadError is TestError)
        #expect(!viewModel.isLoading)
    }

    @Test func reloadClearsTheLoadError() async {
        await failToLoad()
        viewModel.gate = Gate()
        let reload = viewModel.reload()
        #expect(viewModel.isLoading)
        #expect(viewModel.loadError == nil)

        viewModel.gate.open()
        #expect(await reload.finish())
        #expect(!viewModel.isLoading)
    }

    @Test func reloadJoinsALoadInProgress() async {
        let appearance = Task.immediate { await appear() }
        let reload = viewModel.reload()
        viewModel.gate.open()
        await reload.finish()
        await appearance.value
        #expect(viewModel.loadCount == 1)
    }

    @Test func leavingDuringTheFirstLoadKeepsItPending() async {
        let appearance = Task.immediate { await appear() }
        appearance.cancel()
        await appearance.value
        #expect(viewModel.isLoading)
        #expect(viewModel.error == nil)
    }

    @Test func cancellingAReloadKeepsWhatWasLoaded() async {
        viewModel.gate.open()
        await appear()
        viewModel.gate = Gate()
        let reload = viewModel.reload()
        reload.cancel()
        #expect(await !reload.finish())
        #expect(!viewModel.isLoading)
        #expect(viewModel.loadError == nil)
    }
}
