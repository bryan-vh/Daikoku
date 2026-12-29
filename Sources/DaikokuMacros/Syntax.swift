import SwiftSyntax

extension VariableDeclSyntax {
    var identifier: TokenSyntax? {
        guard bindings.count == 1 else { return nil }
        return bindings.first?.pattern.as(IdentifierPatternSyntax.self)?.identifier.trimmed
    }

    var isTracked: Bool {
        isCandidate && trackingProblem == nil
    }

    /// Why a property that should be observed can't be.
    var trackingProblem: String? {
        guard isCandidate else { return nil }
        if identifier == nil { return "Declare each property of a view model separately, so it can be observed" }
        if modifiers.contains(anyOf: .lazy, .weak, .unowned) {
            return "@ViewModel can't observe a lazy, weak or unowned property. Mark it @ObservationIgnored"
        }
        return nil
    }

    // MARK: - Private

    /// Stored instance `var`s without a wrapper or other macro.
    private var isCandidate: Bool {
        guard bindingSpecifier.tokenKind == .keyword(.var), !modifiers.contains(anyOf: .static, .class) else { return false }
        let hasWrapper = attributes.contains { attribute in
            guard let name = attribute.as(AttributeSyntax.self)?.attributeName.trimmedDescription else { return true }
            return name != "MainActor" && name != "available"
        }
        return !hasWrapper && bindings.allSatisfy(\.isStored)
    }
}

extension FunctionDeclSyntax {
    var isAction: Bool {
        let result = signature.returnClause?.type.trimmedDescription
        return signature.effectSpecifiers?.asyncSpecifier != nil
            && (result == nil || result == "Void" || result == "()")
            && !modifiers.contains(anyOf: .private, .fileprivate, .static, .class, .nonisolated)
            && name.text != "onLoad"
            && canRunWithoutAwait
    }

    /// Whether every parameter can be captured by a task.
    var canRunWithoutAwait: Bool {
        genericParameterClause == nil && signature.parameterClause.parameters.allSatisfy { parameter in
            if parameter.ellipsis != nil || parameter.type.is(FunctionTypeSyntax.self) { return false }
            guard let type = parameter.type.as(AttributedTypeSyntax.self) else { return true }
            if type.specifiers.contains(where: { $0.trimmedDescription == "inout" }) { return false }
            return !type.baseType.is(FunctionTypeSyntax.self) || type.attributes.trimmedDescription.contains("@escaping")
        }
    }
}

extension DeclModifierListSyntax {
    func contains(anyOf keywords: Keyword...) -> Bool {
        contains { modifier in keywords.contains { modifier.name.tokenKind == .keyword($0) } }
    }

    /// The access level with a trailing space, or an empty string when there is none.
    func accessLevel(openAs open: String) -> String {
        for modifier in self where modifier.detail == nil {
            switch modifier.name.tokenKind {
            case .keyword(.open): return "\(open) "
            case .keyword(.public), .keyword(.package): return "\(modifier.name.text) "
            default: continue
            }
        }
        return ""
    }
}

private extension PatternBindingSyntax {
    var isStored: Bool {
        guard let accessorBlock else { return true }
        guard case .accessors(let accessors) = accessorBlock.accessors else { return false }
        return accessors.allSatisfy {
            [.keyword(.willSet), .keyword(.didSet)].contains($0.accessorSpecifier.tokenKind)
        }
    }
}
