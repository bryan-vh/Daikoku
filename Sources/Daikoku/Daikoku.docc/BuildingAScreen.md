# Building a screen

Load a list, show progress and errors, and delete a row.

## Write the view model

Make one view model for each screen that has logic. Give it properties for its state and `async` methods for its work:

```swift
import Daikoku

@ViewModel
final class RecipesViewModel {
    private(set) var recipes: [Recipe] = []

    // MARK: - Initializer

    init(service: any RecipeService) {
        self.service = service
    }

    // MARK: - Loading

    func onLoad() async throws {
        try await refresh()
    }

    func refresh() async throws {
        recipes = try await service.recipes()
    }

    // MARK: - Actions

    func delete(_ recipe: Recipe) async throws {
        try await service.delete(recipe)
        recipes.removeAll { $0.id == recipe.id }
    }

    // MARK: - Private

    private let service: any RecipeService
}
```

Let errors throw. Daikoku catches them, so you don't need `do` and `catch`, an `isLoading` flag or an error message property.

The examples assume your target's default actor isolation is `MainActor`. Without that setting, write `@MainActor @ViewModel`.

> Tip: To inject services instead of passing them in, use any library you like. With [Factory](https://github.com/hmlongco/Factory), replace the initializer with `@Injected(\.recipeService) private var service`.

## Connect the view

```swift
import Daikoku
import SwiftUI

struct RecipesView: View {
    // MARK: - Initializer

    init(service: any RecipeService) {
        _viewModel = State(initialValue: RecipesViewModel(service: service))
    }

    // MARK: - View

    var body: some View {
        List(viewModel.recipes) { recipe in
            Button("Delete \(recipe.name)", role: .destructive) { viewModel.delete(recipe) }
                .disabled(viewModel.isRunning(.delete))
        }
        .overlay {
            if viewModel.isLoading {
                ProgressView()
            } else if viewModel.recipes.isEmpty {
                if viewModel.loadError == nil {
                    Text("No recipes yet")
                } else {
                    Button("Try Again") { viewModel.reload() }
                }
            }
        }
        .refreshable { await viewModel.refresh().finish() }
        .viewModel(viewModel)
    }

    // MARK: - Private

    @State private var viewModel: RecipesViewModel
}
```

The `viewModel(_:)` modifier runs ``ViewModel/onLoad()`` when the screen first appears, and shows an alert when it or an action fails. Apply it once, to the outermost view of the screen.

## Handle a failed load

``ViewModel/loadError`` stays set after the alert closes. Check it when there is nothing to show, or a failed load looks like an empty list. ``ViewModel/reload()`` tries again.

``ViewModel/onLoad()`` runs again on a later appearance only if it hasn't succeeded yet.
