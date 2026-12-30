import Daikoku
import SwiftUI

struct RecipesView: View {
    // MARK: - View

    var body: some View {
        List(viewModel.recipes) { recipe in
            HStack {
                Text(recipe.name)
                Spacer()
                Button("Delete", role: .destructive) { viewModel.delete(recipe) }
                    .buttonStyle(.borderless)
                    .disabled(viewModel.isRunning(.delete))
            }
        }
        .overlay {
            if viewModel.isLoading {
                ProgressView()
            } else if let error = viewModel.loadError, viewModel.recipes.isEmpty {
                ContentUnavailableView {
                    Label("Couldn't load recipes", systemImage: "wifi.slash")
                } description: {
                    Text(error.localizedDescription)
                } actions: {
                    Button("Try Again") { viewModel.reload() }
                }
            }
        }
        .refreshable { await viewModel.refresh().finish() }
        .navigationTitle("Recipes")
        .viewModel(viewModel)
    }

    // MARK: - Private

    @State private var viewModel = RecipesViewModel()
}

#Preview {
    NavigationStack {
        RecipesView()
    }
}
