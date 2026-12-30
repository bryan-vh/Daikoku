# Following a property

Run work each time a property changes.

## Overview

``ViewModel/observing`` turns any property of a view model, stored or computed, into a sequence. Loop over it in a view model method:

```swift
func observeName() async {
    for await name in observing.name {
        isNameTaken = await service.hasRecipe(named: name)
    }
}
```

Run that method from the view, so the loop ends when the view goes away:

```swift
.task { await viewModel.observeName() }
```

The sequence gives the current value first, then the latest value after each change. Values can repeat, and changes made together arrive as one. The property's type must be `Sendable`.

Don't start these loops from a button or ``ViewModel/onLoad()``. They keep the view model in memory until they end.

## Add operators

Sequences work with [Swift Async Algorithms](https://github.com/apple/swift-async-algorithms), which you add to your app separately:

```swift
import AsyncAlgorithms

for await name in observing.name.debounce(for: .milliseconds(300)) {
    isNameTaken = await service.hasRecipe(named: name)
}
```

## Choose something simpler

- For a value that depends on other properties, write a computed property.
- When a new value should cancel the work for the old one, use `task(id:)`. See <doc:CallingActions>.
