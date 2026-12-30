import Daikoku
import Testing

struct ActionTests {
    @ViewModel
    final class ListViewModel {
        var draft = ""
        private(set) var sent: [String] = []
        private(set) var refreshCount = 0
        private(set) var deleted: [Int] = []
        @ObservationIgnored let gate = Gate()

        func refresh() async throws {
            refreshCount += 1
            try await gate.wait()
        }

        func delete(_ id: Int) async throws {
            try await gate.wait()
            deleted.append(id)
        }

        func save() async throws {
            try await gate.wait()
        }

        func send() async {
            sent.append(draft)
        }
    }

    let viewModel = ListViewModel()

    @Test func isRunningUntilTheActionEnds() async {
        let refresh = tap { viewModel.refresh() }
        #expect(viewModel.isRunning(.refresh))

        viewModel.gate.open()
        #expect(await refresh.finish())
        #expect(!viewModel.isRunning(.refresh))
    }

    @Test func readsStateFromTheMomentOfTheTap() {
        viewModel.draft = "hello"
        viewModel.send()
        viewModel.draft = ""
        #expect(viewModel.sent == ["hello"])
    }

    @Test func joinsARunningActionWithoutParameters() async {
        let first = tap { viewModel.refresh() }
        let second = tap { viewModel.refresh() }
        viewModel.gate.open()
        await first.finish()
        await second.finish()
        #expect(viewModel.refreshCount == 1)
    }

    @Test func runsAgainAfterFinishingImmediately() {
        viewModel.send()
        viewModel.send()
        #expect(viewModel.sent.count == 2)
    }

    @Test func runsEveryCallWithParameters() async {
        let first = tap { viewModel.delete(1) }
        let second = tap { viewModel.delete(1) }
        viewModel.gate.open()
        await first.finish()
        await second.finish()
        #expect(viewModel.deleted == [1, 1])
    }

    // MARK: - Errors

    @Test func keepsAnErrorUntilTheSameActionRunsAgain() async {
        viewModel.gate.open(throwing: TestError())
        #expect(await !tap { viewModel.save() }.finish())
        #expect(viewModel.error is TestError)

        tap { viewModel.send() }
        #expect(viewModel.error is TestError)

        viewModel.gate.open()
        #expect(await tap { viewModel.save() }.finish())
        #expect(viewModel.error == nil)
    }

    // MARK: - Cancellation

    @Test func cancellingTheOnlyCallerCancelsTheAction() async {
        let caller = Task.immediate { await viewModel.refresh().finish() }
        caller.cancel()
        #expect(await !caller.value)
        #expect(viewModel.error == nil)
        #expect(!viewModel.isRunning(.refresh))
    }

    @Test func cancellingOneCallerLeavesTheActionRunningForOthers() async {
        let button = tap { viewModel.refresh() }
        let pullToRefresh = Task.immediate { await viewModel.refresh().finish() }
        pullToRefresh.cancel()
        #expect(viewModel.isRunning(.refresh))

        viewModel.gate.open()
        #expect(await button.finish())
    }

    @Test func startsAgainAfterACancelledRun() async {
        let cancelled = tap { viewModel.refresh() }
        cancelled.cancel()
        let next = tap { viewModel.refresh() }
        #expect(viewModel.refreshCount == 2)

        viewModel.gate.open()
        #expect(await next.finish())
        #expect(await !cancelled.finish())
    }

    // MARK: - View updates

    @Test func isRunningOnlyUpdatesViewsThatReadTheSameAction() {
        #expect(!updatesView { _ = viewModel.isRunning(.delete) } when: { viewModel.refresh() })
        #expect(updatesView { _ = viewModel.isRunning(.delete) } when: { viewModel.delete(1) })
        #expect(!updatesView { _ = viewModel.isRunning(.delete) } when: { viewModel.delete(2) })
    }
}
