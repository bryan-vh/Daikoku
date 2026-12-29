import Observation

public extension ViewModel {
    /// This view model's properties as sequences: `for await name in observing.name`.
    ///
    /// Each sequence gives the current value first, then the latest value after each change. Values can repeat.
    var observing: PropertyObserver<Self> { PropertyObserver(viewModel: self) }
}

/// Turns the properties of a view model into sequences. Use `observing` on the view model to get one.
@dynamicMemberLookup
public struct PropertyObserver<Model: ViewModel> {
    let viewModel: Model

    public subscript<Value: Sendable>(dynamicMember property: KeyPath<Model, Value>) -> Observations<Value, Never> {
        Observations { [viewModel] in viewModel[keyPath: property] }
    }
}
