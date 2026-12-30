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
        if let wrapper = viewOnlyWrapper {
            return wrapper == "Published"
                ? "@Published doesn't update views in a view model. Remove it; plain properties are observed"
                : "@\(wrapper) only works in a view. Move it there, or mark it @ObservationIgnored if views don't show it"
        }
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
        return attributeNames.isSubset(of: ["MainActor", "available"]) && bindings.allSatisfy(\.isStored)
    }

    /// A wrapper that compiles in a class but never updates the views that read it.
    private var viewOnlyWrapper: String? {
        guard !attributeNames.contains("ObservationIgnored") else { return nil }
        return attributeNames.intersection([
            "AppStorage", "Bindable", "Binding", "Environment", "EnvironmentObject", "FetchRequest", "FocusState",
            "GestureState", "Namespace", "ObservedObject", "Published", "Query", "SceneStorage", "SectionedFetchRequest",
            "State", "StateObject",
        ]).first
    }

    /// Without modules or generic arguments: `State` for `@SwiftUI.State<Int>`.
    private var attributeNames: Set<String> {
        Set(attributes.map { attribute in
            guard let type = attribute.as(AttributeSyntax.self)?.attributeName else { return "#if" }
            return type.as(MemberTypeSyntax.self)?.name.text
                ?? type.as(IdentifierTypeSyntax.self)?.name.text
                ?? type.trimmedDescription
        })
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
