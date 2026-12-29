/// Turns a main-actor class into a view model.
///
/// - Stored `var` properties are observed, as with `@Observable`. Properties with a wrapper, such as `@Injected`,
///   are left alone.
/// - Each `async` method that isn't private and returns nothing becomes an action. It gains a version that can be
///   called without `await`, and a case in the generated `Action` enum for use with `isRunning(_:)`.
/// - The class conforms to ``ViewModel``.
@attached(
    member,
    names: named(Action), named(_viewModelActivity), named(_$observationRegistrar), named(access), named(withMutation),
    named(shouldNotifyObservers)
)
@attached(memberAttribute)
@attached(extension, conformances: ViewModel)
public macro ViewModel() = #externalMacro(module: "DaikokuMacros", type: "ViewModelMacro")

/// Applied by `@ViewModel`. Don't use it directly.
@attached(peer, names: overloaded)
public macro _ViewModelAction() = #externalMacro(module: "DaikokuMacros", type: "ActionMacro")
