# ``Daikoku``

Async MVVM for SwiftUI, built around a `@ViewModel` macro.

## Overview

Write a class with properties and plain `async` methods. Daikoku makes its state observable, lets buttons call its methods directly, and keeps track of what is loading, what is running and what failed.

```swift
@ViewModel
final class RecipesViewModel {
    private(set) var recipes: [Recipe] = []

    func onLoad() async throws {
        recipes = try await service.recipes()
    }

    func delete(_ recipe: Recipe) async throws {
        try await service.delete(recipe)
        recipes.removeAll { $0.id == recipe.id }
    }

    private let service = RecipeService()
}
```

Then connect it to a view:

```swift
List(viewModel.recipes) { recipe in
    Button("Delete \(recipe.name)") { viewModel.delete(recipe) }
        .disabled(viewModel.isRunning(.delete))
}
.viewModel(viewModel)
```

Dependency injection, navigation, networking and styling are left to your app. Daikoku requires iOS 26 or macOS 26, and Swift 6.2.

New to Daikoku? Start with <doc:BuildingAScreen>.

## Topics

### Essentials

- <doc:BuildingAScreen>
- ``ViewModel()``
- ``ViewModel``
- ``SwiftUICore/View/viewModel(_:)``

### Actions

- <doc:CallingActions>
- ``ActionTask``

### Reacting to changes

- <doc:FollowingAProperty>
- ``PropertyObserver``

### Generated code

- ``ViewModelActivity``

### Included from Observation

`import Daikoku` also imports Apple's Observation framework.

- ``Observable()``
- ``Observable``
- ``ObservationIgnored()``
- ``ObservationTracked()``
- ``ObservationRegistrar``
- ``Observations``
- ``ObservationTracking``
- ``withObservationTracking(_:onChange:)``
- ``withObservationTracking(options:_:onChange:)``
- ``withContinuousObservation(options:apply:)``
