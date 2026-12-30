@testable import DaikokuMacros
import SwiftParser
import SwiftSyntax
import SwiftSyntaxMacroExpansion
import Testing

/// Mistakes that would otherwise compile and quietly not work.
struct DiagnosticTests {
    @Test(arguments: [
        "@Published var name = \"\"",
        "@AppStorage(\"name\") var name = \"\"",
        "@SwiftUI.State private var name = \"\"",
        "@Environment(\\.dismiss) private var dismiss",
        "lazy var name = \"\"",
        "weak var parent: Parent?",
        "var first = 1, last = 2",
    ])
    func rejects(_ property: String) {
        #expect(errors(for: property).count == 1)
    }

    @Test(arguments: [
        "var name = \"\"",
        "let id: Int",
        "@Injected(\\.service) private var service",
        "@ObservationIgnored lazy var name = \"\"",
        "@ObservationIgnored @AppStorage(\"name\") var name = \"\"",
        "var name = \"\" { didSet {} }",
        "static var shared = 1",
    ])
    func accepts(_ property: String) {
        #expect(errors(for: property).isEmpty)
    }

    // MARK: - Private

    private func errors(for property: String) -> [String] {
        let source = Parser.parse(source: "@ViewModel final class Model { \(property) }")
        let context = BasicMacroExpansionContext(sourceFiles: [source: .init(moduleName: "Test", fullFilePath: "Test.swift")])
        _ = source.expand(macros: ["ViewModel": ViewModelMacro.self]) { _ in context }
        return context.diagnostics.map(\.message)
    }
}
