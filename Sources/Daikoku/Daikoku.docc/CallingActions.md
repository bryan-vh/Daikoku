# Calling actions

Run a view model's methods from buttons, refreshes and other methods.

## Overview

Every `async` method of a ``ViewModel()`` class that isn't private and returns nothing is an action. You can call it without `await`, and Daikoku runs it in a task that it keeps track of.

| From | Write |
|---|---|
| A button | `viewModel.delete(recipe)` |
| `refreshable` or `task(id:)` | `await viewModel.refresh().finish()` |
| Another view model method | `try await refresh()` |

A call from another method is a plain call. Its errors go to the caller, not to the alert.

## Show that an action is running

`isRunning(.delete)` is true while any `delete` runs. The macro generates one `Action` case for each method name.

An action without parameters isn't started twice. A second call joins the one that is running. Actions with parameters always run, so disable the button if repeating one would do harm.

## Wait for the result

``ActionTask/finish()`` returns whether the action succeeded. Use it to close a sheet after a save:

```swift
Button("Save") {
    Task {
        if await viewModel.save().finish() { dismiss() }
    }
}
.disabled(viewModel.isRunning(.save))
```

> Important: Inside a `Task` or an `async` function, `viewModel.save()` on its own means your original method, which needs `await` and isn't tracked. Add `finish()`, or give the result a type: `let save: ActionTask = viewModel.save()`.

## Cancel an action

Cancelling the task that waits in ``ActionTask/finish()`` cancels the action, unless something else started or joined the same run. ``ActionTask/cancel()`` stops it for everyone. Cancelled work never shows an error.

Search uses this. A new query cancels the previous search:

```swift
.searchable(text: $viewModel.query)
.task(id: viewModel.query) { await viewModel.search().finish() }
```

```swift
func search() async throws {
    if !query.isEmpty { try await Task.sleep(for: .milliseconds(300)) }
    let found = try await service.recipes(matching: query)
    try Task.checkCancellation()
    results = found
}
```

`checkCancellation()` stops an old result from replacing a newer one when the service ignores cancellation.
