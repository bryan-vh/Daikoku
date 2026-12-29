import Foundation

nonisolated struct Recipe: Identifiable, Hashable, Sendable {
    let id: Int
    let name: String
}

nonisolated protocol RecipeService: Sendable {
    func recipes() async throws -> [Recipe]
    func delete(_ recipe: Recipe) async throws
}

nonisolated enum RecipeError: LocalizedError {
    case offline

    var errorDescription: String? {
        switch self {
        case .offline: "You're offline. Check your connection and try again."
        }
    }
}

actor SampleRecipeService {
    // MARK: - Private

    private var requestCount = 0
    private var stored = [
        Recipe(id: 1, name: "Shoyu Ramen"),
        Recipe(id: 2, name: "Cacio e Pepe"),
        Recipe(id: 3, name: "Green Curry"),
    ]

    /// Every other request fails, starting with the first, to show the failure states.
    private func respond() async throws {
        requestCount += 1
        let fails = !requestCount.isMultiple(of: 2)
        try await Task.sleep(for: .seconds(1))
        if fails { throw RecipeError.offline }
    }
}

// MARK: - RecipeService

extension SampleRecipeService: RecipeService {
    func recipes() async throws -> [Recipe] {
        try await respond()
        return stored
    }

    func delete(_ recipe: Recipe) async throws {
        try await respond()
        stored.removeAll { $0.id == recipe.id }
    }
}
