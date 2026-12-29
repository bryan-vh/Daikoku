import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

enum ViewModelMacro {}

// MARK: - MemberMacro

extension ViewModelMacro: MemberMacro {
    static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard let type = declaration.as(ClassDeclSyntax.self)?.name.trimmed else {
            throw MacroExpansionErrorMessage("@ViewModel can only be applied to a class")
        }

        var actions: [String] = []
        for member in declaration.memberBlock.members {
            if let function = member.decl.as(FunctionDeclSyntax.self), function.isAction {
                if !actions.contains(function.name.text) { actions.append(function.name.text) }
            } else if let variable = member.decl.as(VariableDeclSyntax.self), let problem = variable.trackingProblem {
                context.diagnose(Diagnostic(node: variable, message: MacroExpansionErrorMessage(problem)))
            }
        }

        let access = declaration.modifiers.accessLevel(openAs: "public")
        let cases = actions.isEmpty ? "" : "case \(actions.joined(separator: ", "))"
        return [
            "\(raw: access)nonisolated enum Action: Hashable, Sendable { \(raw: cases) }",
            "\(raw: access)let _viewModelActivity = ViewModelActivity<Action>()",
        ] + observationMembers(of: type)
    }

    /// What `@Observable` generates, for Apple's `@ObservationTracked` to call. A macro can't add `@Observable` to its
    /// own class.
    private static func observationMembers(of type: TokenSyntax) -> [DeclSyntax] {
        [
            "@ObservationIgnored private let _$observationRegistrar = ObservationRegistrar()",
            """
            private nonisolated func access<Member>(keyPath: KeyPath<\(type), Member>) {
                _$observationRegistrar.access(self, keyPath: keyPath)
            }
            """,
            """
            private nonisolated func withMutation<Member, Result>(
                keyPath: KeyPath<\(type), Member>,
                _ mutation: () throws -> Result
            ) rethrows -> Result {
                try _$observationRegistrar.withMutation(of: self, keyPath: keyPath, mutation)
            }
            """,
            "private nonisolated func shouldNotifyObservers<Member>(_ old: Member, _ new: Member) -> Bool { true }",
            """
            private nonisolated func shouldNotifyObservers<Member: Equatable>(_ old: Member, _ new: Member) -> Bool {
                old != new
            }
            """,
            """
            private nonisolated func shouldNotifyObservers<Member: AnyObject>(_ old: Member, _ new: Member) -> Bool {
                old !== new
            }
            """,
            """
            private nonisolated func shouldNotifyObservers<Member: Equatable & AnyObject>(
                _ old: Member,
                _ new: Member
            ) -> Bool {
                old != new
            }
            """,
        ]
    }
}

// MARK: - MemberAttributeMacro

extension ViewModelMacro: MemberAttributeMacro {
    static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingAttributesFor member: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [AttributeSyntax] {
        if let variable = member.as(VariableDeclSyntax.self), variable.isTracked {
            return ["@ObservationTracked"]
        }
        if let function = member.as(FunctionDeclSyntax.self), function.isAction {
            return ["@_ViewModelAction"]
        }
        return []
    }
}

// MARK: - ExtensionMacro

extension ViewModelMacro: ExtensionMacro {
    static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        guard declaration.is(ClassDeclSyntax.self), !protocols.isEmpty else { return [] }
        return [try ExtensionDeclSyntax("extension \(type.trimmed): ViewModel {}")]
    }
}
