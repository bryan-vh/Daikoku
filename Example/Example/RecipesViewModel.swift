import Daikoku
import FactoryKit

@ViewModel
final class RecipesViewModel {
    private(set) var recipes: [Recipe] = []

    // MARK: - Loading

    func onLoad() async throws {
        try await refresh()
    }

    func refresh() async throws {
        recipes = try await service.recipes()
    }

    // MARK: - Actions

    func delete(_ recipe: Recipe) async throws {
        try await service.delete(recipe)
        recipes.removeAll { $0.id == recipe.id }
    }

    // MARK: - Private

    @Injected(\.recipeService) private var service
}
