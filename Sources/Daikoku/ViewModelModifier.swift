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
            .task(id: ObjectIdentifier(viewModel)) { await load() }
            .alert(
                "Something went wrong",
                isPresented: $activity.failure.isPresent,
                presenting: activity.failure
            ) { failure in
                if failure.action == nil {
                    Button("Try Again") { Task { await load() } }
                    Button("Cancel", role: .cancel) {}
                }
            } message: { failure in
                Text(failure.error.localizedDescription)
            }
    }

    // MARK: - Private

    private func load() async {
        await activity.load { try await viewModel.onLoad() }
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
