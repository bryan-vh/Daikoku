import Daikoku

extension Container {
    var recipeService: Factory<any RecipeService> {
        self { SampleRecipeService() }.singleton
    }
}
