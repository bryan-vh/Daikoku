import FactoryKit

extension Container {
    var recipeService: Factory<any RecipeService> {
        self { SampleRecipeService() }.singleton
    }
}
