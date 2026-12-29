import SwiftSyntax
import SwiftSyntaxMacros

enum ActionMacro {}

// MARK: - PeerMacro

extension ActionMacro: PeerMacro {
    static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard let function = declaration.as(FunctionDeclSyntax.self) else { return [] }
        let parameters = function.signature.parameterClause.parameters
        let arguments = parameters.map { parameter in
            let value = (parameter.secondName ?? parameter.firstName).text
            return parameter.firstName.tokenKind == .wildcard ? value : "\(parameter.firstName.text): \(value)"
        }
        let effects = function.signature.effectSpecifiers?.throwsClause == nil ? "await" : "try await"
        let access = function.modifiers.accessLevel(openAs: "public")
        return [
            """
            @discardableResult
            \(raw: access)func \(function.name)\(function.signature.parameterClause.trimmed) -> ActionTask {
                _viewModelActivity.run(.\(function.name), joinsRunning: \(raw: parameters.isEmpty)) {
                    \(raw: effects) self.\(function.name)(\(raw: arguments.joined(separator: ", ")))
                }
            }
            """,
        ]
    }
}
