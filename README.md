# Daikoku

Async MVVM for SwiftUI, built around a `@ViewModel` macro.

[![Supported Swift versions](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fbryan-vh%2FDaikoku%2Fbadge%3Ftype%3Dswift-versions)](https://swiftpackageindex.com/bryan-vh/Daikoku)
[![Supported platforms](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fbryan-vh%2FDaikoku%2Fbadge%3Ftype%3Dplatforms)](https://swiftpackageindex.com/bryan-vh/Daikoku)

You write a class with properties and plain `async` methods. Daikoku makes its state observable, lets buttons call its methods directly, and keeps track of what is loading, what is running and what failed.

## The name

Daikoku (大黒, "dye-koh-koo") is one of Japan's Seven Lucky Gods, associated with prosperity and the household. The main pillar of a traditional Japanese house, the *daikokubashira* (大黒柱), shares his name, and the word is also used for the person a family depends on.

This package aims to be that pillar for an app: the part that holds up every screen, so you can concentrate on what goes in the rooms.

## What it does

```swift
import Daikoku
import FactoryKit
import SwiftUI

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

    @Injected(\.recipeService) private var service
}

struct RecipesView: View {
    @State private var viewModel = RecipesViewModel()

    var body: some View {
        List(viewModel.recipes) { recipe in
            Button("Delete \(recipe.name)", role: .destructive) { viewModel.delete(recipe) }
                .disabled(viewModel.isRunning(.delete))
        }
        .overlay {
            if viewModel.isLoading { ProgressView() }
        }
        .viewModel(viewModel)
    }
}
```

- **Observation:** stored properties update the views that read them, as with `@Observable`.
- **Actions:** `async` methods that return nothing and aren't private can be called from a button without a `Task`. `isRunning(.delete)` tells you whether one is in progress.
- **Loading:** `.viewModel(viewModel)` runs `onLoad()` when the screen first appears, and `isLoading` is true until it finishes. If it fails, `loadError` says why and `reload()` tries again.
- **Errors:** methods just throw. `.viewModel(viewModel)` shows an alert, with Try Again when loading failed. Cancelled work never shows an error.
- **Services:** use any dependency injection you like, or pass services to `init`. `@Injected` from [Factory](https://github.com/hmlongco/Factory) works as is.
- **Reacting to changes:** `for await name in observing.name` runs work when a property changes, and works with operators such as `debounce` from [Swift Async Algorithms](https://github.com/apple/swift-async-algorithms).

Dependency injection, navigation, networking and styling are left to the app.

## Requirements

- iOS 26 or macOS 26
- Swift 6.2 or later

## Installation

In Xcode, choose **File → Add Package Dependencies**, enter `https://github.com/bryan-vh/Daikoku.git`, and choose **Up to Next Minor Version** from `0.2.0`.

Or add it to a `Package.swift`:

```swift
.package(url: "https://github.com/bryan-vh/Daikoku.git", .upToNextMinor(from: "0.2.0"))
```

Until 1.0, a new minor version such as 0.3.0 can include breaking changes.

Xcode asks you to trust the package's macros the first time you build.

The examples assume the target's default actor isolation is `MainActor`. Without that setting, write `@MainActor @ViewModel`.

## Dependencies

| Package | Version | Used for |
|---|---|---|
| [SwiftSyntax](https://github.com/swiftlang/swift-syntax) | 602 up to 700 | Generating the macro's code at build time. It isn't included in your app |

`import Daikoku` also gives you Apple's Observation framework. The examples use Factory, which you add to your app separately.

**Upgrading from 0.1.0:** Daikoku no longer includes Factory or Swift Async Algorithms. If you use them, add them to your app, then import `FactoryKit` or `AsyncAlgorithms` in the files that need them.

## Learn more

- [Documentation](https://swiftpackageindex.com/bryan-vh/Daikoku/documentation) covers building a screen, calling actions and following a property.
- [AGENTS.md](AGENTS.md) is the full guide: services, search, sheets, state shared between screens, and when to use less.
- [Example](Example) is a small app where every other request fails on purpose, so you can see loading and error handling. Open `Example/Example.xcodeproj` and run it.
- Run the tests with `swift test`.

## License

Daikoku is available under the [MIT license](LICENSE).
