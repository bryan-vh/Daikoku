# Daikoku

Async MVVM for SwiftUI apps, built around a `@ViewModel` macro. You write properties and plain `async` methods; it adds observation, loading and error state, and versions of those methods that buttons can call. Dependency injection, navigation, networking and styling belong to the app. The examples inject services with Factory.

`View → ViewModel → Service`. Views never call services, and services never know about view models.

## Add it to an app

1. Add the package and link the `Daikoku` product. Requires iOS 26 and Swift 6.2 tools. `import Daikoku` includes Observation. Ask before raising an existing app's minimum iOS version for it.
2. Add Factory (`https://github.com/hmlongco/Factory.git`, product `FactoryKit`) to inject services as shown here, unless the app already has its own way. Without it, pass services to the view model's `init`. Add Swift Async Algorithms (`https://github.com/apple/swift-async-algorithms.git`, product `AsyncAlgorithms`) only when you need operators such as `debounce`.
3. Use these build settings in new apps: `SWIFT_VERSION = 6.0`, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, `SWIFT_APPROACHABLE_CONCURRENCY = YES`. The examples below assume them. Without main-actor default isolation, write `@MainActor @ViewModel`.
4. If Xcode asks whether to trust the package's macros, the user has to approve it.
5. Agents working in the app don't see this file on their own. Copy this into the app's `CLAUDE.md` or `AGENTS.md`:

   > Screens use Daikoku: view models are `@ViewModel` classes with `async throws` methods, connected with `.viewModel(viewModel)`, and services are injected with Factory from `App/Dependencies.swift`. Before adding a screen or service, read `AGENTS.md` in the Daikoku package.

In an existing app, use it for new screens and leave the others alone unless asked to convert them.

## Build a feature

### 1. Service

Put a protocol in front of anything that leaves the app: network, database, system frameworks. The protocol and its models are `nonisolated` and `Sendable`, so an implementation can be an actor or a struct. With the settings above, a struct's `async` methods run on the main actor when a view model calls them: waiting for the network is fine, but decoding a large response there freezes the screen. Mark methods that do heavy work `@concurrent`, or use an actor. Errors reach the user through `localizedDescription`, so throw a `LocalizedError` with text a person can act on.

```swift
import Foundation

nonisolated struct Recipe: Identifiable, Hashable, Codable, Sendable {
    let id: Int
    var name: String
}

nonisolated protocol RecipeService: Sendable {
    func recipes(matching query: String) async throws -> [Recipe]
    func save(_ recipe: Recipe) async throws
    func delete(_ recipe: Recipe) async throws
    func updates() -> AsyncStream<[Recipe]>
}
```

```swift
import Foundation

nonisolated extension RemoteRecipeService {
    @concurrent
    func fetch<Response: Decodable & Sendable>(_ url: URL) async throws -> Response {
        let (data, _) = try await URLSession.shared.data(from: url)
        return try JSONDecoder().decode(Response.self, from: data)
    }
}
```

### 2. Registration

Register every service in `App/Dependencies.swift`, typed as its protocol. Give it an `onPreview` version so previews stay offline.

```swift
import FactoryKit

extension Container {
    var recipeService: Factory<any RecipeService> {
        self { RemoteRecipeService() }
            .onPreview { PreviewRecipeService() }
            .singleton
    }
}
```

### 3. View model

One per screen that has logic.

```swift
import Daikoku
import FactoryKit

@ViewModel
final class RecipesViewModel {
    private(set) var recipes: [Recipe] = []

    // MARK: - Loading

    func onLoad() async throws {
        try await refresh()
    }

    func refresh() async throws {
        recipes = try await service.recipes(matching: "")
    }

    func observeUpdates() async {
        for await updated in service.updates() {
            recipes = updated
        }
    }

    // MARK: - Actions

    func delete(_ recipe: Recipe) async throws {
        try await service.delete(recipe)
        recipes.removeAll { $0.id == recipe.id }
    }

    // MARK: - Private

    @Injected(\.recipeService) private var service
}
```

- Every `async` method that isn't private and returns nothing is an **action**. Let errors throw; don't add `do`/`catch`, `isLoading` or `errorMessage`. Catch only to recover, or to show an error somewhere other than the alert.
- Don't add `@Observable`, `@ObservationIgnored @Injected`, or a `ViewModel` conformance. The macro covers them.
- Write actions in the class itself. The macro can't see methods in an extension or inside `#if`.
- Plain `var`s are observed. SwiftUI wrappers such as `@AppStorage` and `@Published` don't update views from a class, so the macro rejects them. Other property wrappers are allowed but not observed.
- Change state after the service succeeds.
- The class can't have its own nested type called `Action`.

### 4. View

```swift
import Daikoku
import SwiftUI

struct RecipesView: View {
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
        .task { await viewModel.observeUpdates() }
        .viewModel(viewModel)
    }

    // MARK: - Private

    @State private var viewModel = RecipesViewModel()
}
```

- `.viewModel(viewModel)` runs `onLoad` and shows an alert when it or an action fails. Apply it once, to the outermost view of the screen that owns the view model. Don't add a `.task` that calls `onLoad`.
- `onLoad` runs once. It runs again on a later appearance only if it hasn't succeeded.
- `loadError` stays set after the alert closes, until `onLoad` runs again. Check it when there is nothing to show, or a failed load looks like "no results". Don't cover content with it, since a refresh can succeed after a failed load. `reload()` runs `onLoad` again and sets `isLoading`; for pull to refresh, use an action.

## Calling actions

| From | Write | What happens |
|---|---|---|
| A button | `viewModel.delete(recipe)` | Runs in a tracked task |
| `.refreshable`, `.task(id:)` | `await viewModel.refresh().finish()` | Tracked, and cancelled with the view's task unless something else started or joined the same run |
| Another view model method | `try await refresh()` | A plain call; errors go to the caller |
| A loop over a stream, in `.task` | `await viewModel.observeUpdates()` | A plain call that ends with the view |

- A button's action starts at once and runs up to its first real wait before the call returns. `viewModel.send()` followed by clearing the text field still sends the text.
- `isRunning(.delete)` is true while any `delete` runs. `isLoading` covers `onLoad` only.
- An action without parameters that is already running isn't started twice; the second call joins the first. Actions with parameters always run, so disable the button while `isRunning` if repeating one would do harm.
- In an `async` function or `Task`, `viewModel.save()` on its own means the version that needs `await`, which isn't tracked. Add `.finish()`, or give the result a type: `let save: ActionTask = viewModel.save()`.
- Methods with generic, `inout`, variadic or non-escaping closure parameters stay plain `async` methods.

`finish()` returns whether the action succeeded, for closing a sheet after a save:

```swift
import Daikoku
import FactoryKit
import SwiftUI

@ViewModel
final class EditRecipeViewModel {
    var recipe: Recipe

    // MARK: - Initializer

    init(recipe: Recipe) {
        self.recipe = recipe
    }

    // MARK: - Actions

    func save() async throws {
        try await service.save(recipe)
    }

    // MARK: - Private

    @Injected(\.recipeService) private var service
}

struct EditRecipeView: View {
    // MARK: - Initializer

    init(recipe: Recipe) {
        _viewModel = State(initialValue: EditRecipeViewModel(recipe: recipe))
    }

    // MARK: - View

    var body: some View {
        Form {
            TextField("Name", text: $viewModel.recipe.name)
            Button("Save") {
                Task {
                    if await viewModel.save().finish() { dismiss() }
                }
            }
            .disabled(viewModel.isRunning(.save))
        }
        .viewModel(viewModel)
    }

    // MARK: - Private

    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: EditRecipeViewModel
}
```

SwiftUI keeps the first view model it creates. If a screen's input can change while it stays on screen, the parent adds `.id(recipe.id)`.

## Search and filters

Reload with `.task(id:)`. A new value cancels the previous search, and cancellation never shows an error.

```swift
import Daikoku
import FactoryKit
import SwiftUI

@ViewModel
final class SearchViewModel {
    var query = ""
    private(set) var results: [Recipe] = []

    // MARK: - Actions

    func search() async throws {
        if !query.isEmpty { try await Task.sleep(for: .milliseconds(300)) }
        let found = try await service.recipes(matching: query)
        try Task.checkCancellation()
        results = found
    }

    // MARK: - Private

    @Injected(\.recipeService) private var service
}

struct SearchView: View {
    // MARK: - View

    var body: some View {
        List(viewModel.results) { recipe in
            Text(recipe.name)
        }
        .searchable(text: $viewModel.query)
        .task(id: viewModel.query) { await viewModel.search().finish() }
        .viewModel(viewModel)
    }

    // MARK: - Private

    @State private var viewModel = SearchViewModel()
}
```

Keep the `checkCancellation()`: it stops an old result from replacing a newer one when a service ignores cancellation.

## React to a property

`observing` turns any property of a view model, stored or computed, into a sequence you can `for await`. Do it in a view model method, and run that method from `.task`, which ends the loop with the view.

```swift
import AsyncAlgorithms
import Daikoku
import FactoryKit
import SwiftUI

@ViewModel
final class NewRecipeViewModel {
    var name = ""
    private(set) var isNameTaken = false

    // MARK: - Observing

    func observeName() async {
        for await name in observing.name.debounce(for: .milliseconds(300)) {
            let matches = try? await service.recipes(matching: name)
            isNameTaken = matches?.contains { $0.name == name } ?? false
        }
    }

    // MARK: - Private

    @Injected(\.recipeService) private var service
}

struct NewRecipeView: View {
    // MARK: - View

    var body: some View {
        Form {
            TextField("Name", text: $viewModel.name)
            if viewModel.isNameTaken { Text("You already have a recipe with this name.") }
        }
        .task { await viewModel.observeName() }
        .viewModel(viewModel)
    }

    // MARK: - Private

    @State private var viewModel = NewRecipeViewModel()
}
```

- `debounce`, `removeDuplicates` and `combineLatest` come from Swift Async Algorithms, so import `AsyncAlgorithms` to use them.
- It gives the current value first, then the latest value after each change. Changes made together arrive as one. Add `.dropFirst()` to skip the first value.
- The same value can arrive twice in a row, mostly from computed properties. Add `.removeDuplicates()` when repeating the work would matter.
- To follow several properties, use `combineLatest(observing.name, observing.servings)`.
- `observing.recipe.name` doesn't compile. For a value inside a property, or in a store, use Apple's `Observations({ self.recipe.name })`, which is what `observing` returns.
- The property's type must be `Sendable`.
- The loop handles one value at a time. When a new value should cancel the work for the old one, as in search, use `.task(id:)`.
- For a value derived from other properties, write a computed property instead.
- Don't start these loops from a button or `onLoad`. They hold the view model until they end.

## State shared by several screens

Put it in one `@Observable` store, registered as a singleton. View models read it through computed properties and don't copy it. A store isn't a screen, so it uses `@Observable` and `@ObservationIgnored @Injected`, not `@ViewModel`.

```swift
import Daikoku
import FactoryKit

@Observable
final class RecipeStore {
    private(set) var recipes: [Recipe] = []

    // MARK: - Loading

    func load() async throws {
        recipes = try await service.recipes(matching: "")
    }

    // MARK: - Private

    @ObservationIgnored @Injected(\.recipeService) private var service
}

extension Container {
    @MainActor
    var recipeStore: Factory<RecipeStore> {
        self { RecipeStore() }.singleton
    }
}

@ViewModel
final class RecipeCountViewModel {
    var count: Int { store.recipes.count }

    // MARK: - Loading

    func onLoad() async throws {
        try await store.load()
    }

    // MARK: - Private

    @Injected(\.recipeStore) private var store
}
```

## When to use less

- A view that only shows its inputs, or holds something like an expanded flag, needs no view model.
- A type with one implementation inside the app needs no protocol.

## Working on this package

- `Sources/DaikokuMacros` generates code; `Sources/Daikoku` holds everything the generated code calls. Keep generated code thin and put behavior in `ViewModelActivity`.
- Properties are tracked by Apple's `@ObservationTracked`, which calls members that `ViewModelMacro` copies from `@Observable`. If a new Xcode reports a missing member there, expand `@Observable` on any class and copy what changed.
- `swift test` covers actions, loading, cancellation, view updates and the macro's errors. Add a test when you change any of them.
- `Sources/Daikoku/Daikoku.docc` is the hosted documentation. Update it, this file and the README when the public API changes.
- `Example/` runs the pattern with every other request failing. Run it after changing the macro.
