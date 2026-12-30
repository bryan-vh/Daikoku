import Daikoku

struct TestError: Error {}

/// Holds work until the test lets it continue. Cancelling the work ends the wait with a `CancellationError`.
final class Gate {
    func open(throwing error: (any Error)? = nil) {
        self.error = error
        continuation.finish()
    }

    func wait() async throws {
        for await _ in stream {}
        try Task.checkCancellation()
        if let error { throw error }
    }

    // MARK: - Private

    private var error: (any Error)?
    private let (stream, continuation) = AsyncStream<Void>.makeStream()
}

/// Whether `change` would update a view that reads what `read` reads.
func updatesView(reading read: () -> Void, when change: () -> Void) -> Bool {
    nonisolated(unsafe) var updated = false
    withObservationTracking(read) { updated = true }
    change()
    return updated
}

/// Calls an action as a button would. In an async function, Swift would otherwise pick the version that needs `await`.
@discardableResult
func tap(_ button: () -> ActionTask) -> ActionTask {
    button()
}
