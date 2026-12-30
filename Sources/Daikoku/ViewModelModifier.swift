import SwiftUI

public extension View {
    /// Connects a screen to its view model: runs `onLoad`, and shows an alert when it or an action fails.
    ///
    /// Apply it once, to the outermost view of the screen that owns the view model.
    func viewModel(_ viewModel: some ViewModel) -> some View {
        modifier(ViewModelModifier(viewModel: viewModel, activity: viewModel._viewModelActivity))
    }
}

private struct ViewModelModifier<Model: ViewModel>: ViewModifier {
    let viewModel: Model
    @Bindable var activity: ViewModelActivity<Model.Action>

    // MARK: - ViewModifier

    func body(content: Content) -> some View {
        content
            .task(id: ObjectIdentifier(viewModel)) {
                await activity.loadIfNeeded { try await viewModel.onLoad() }
            }
            .alert(
                "Something went wrong",
                isPresented: $activity.failure.isPresent,
                presenting: activity.failure
            ) { failure in
                if failure.action == nil {
                    // Waits for the alert to close, which would otherwise clear an error from the new attempt.
                    Button("Try Again") { Task { viewModel.reload() } }
                    Button("Cancel", role: .cancel) {}
                }
            } message: { failure in
                Text(failure.error.localizedDescription)
            }
    }
}

private extension Optional {
    var isPresent: Bool {
        get { self != nil }
        set {
            if !newValue { self = nil }
        }
    }
}
