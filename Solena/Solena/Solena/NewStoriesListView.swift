import SwiftUI

struct NewStoriesListView: View {
    @StateObject private var repo = StoriesRepository()
    @StateObject private var favs = FavouritesStore()

    @State private var searchText: String = ""
    @State private var selectedCategory: String = "All"
    @State private var showFavouritesOnly: Bool = false

    var filteredStories: [Story] {
        repo.stories.filter { story in
            let matchesCategory = (selectedCategory == "All") || (story.category == selectedCategory)
            let matchesFavourites = !showFavouritesOnly || favs.isFavourite(id: story.id)
            let matchesSearch: Bool
            if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                matchesSearch = true
            } else {
                let s = searchText.lowercased()
                let hay = (story.title + " " + story.tags.joined(separator: " ")).lowercased()
                matchesSearch = hay.contains(s)
            }
            return matchesCategory && matchesFavourites && matchesSearch
        }
    }

    var body: some View {
        ZStack {
            SolenaScreenBackground()

            NavigationStack {
                VStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Stories")
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Gentle stories for slowing the mind and softening the body.")
                            .foregroundStyle(.white.opacity(0.74))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal)

                    // Search bar
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass").foregroundStyle(.white.opacity(0.8))
                        TextField("Search stories…", text: $searchText)
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)
                            .foregroundStyle(.white)
                    }
                    .padding(12)
                    .solenaPanel()
                    .padding(.horizontal)

                    // Filters
                    HStack(spacing: 12) {
                        Menu {
                            ForEach(repo.categories, id: \.self) { cat in
                                Button(action: { selectedCategory = cat }) {
                                    if selectedCategory == cat { Image(systemName: "checkmark") }
                                    Text(cat)
                                }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "line.3.horizontal.decrease.circle")
                                Text(selectedCategory)
                                    .lineLimit(1)
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .solenaPill(selected: true)
                        }

                        Toggle("Favourites", isOn: $showFavouritesOnly)
                            .toggleStyle(.switch)
                            .foregroundStyle(.white)
                    }
                    .padding(10)
                    .solenaPanel()
                    .padding(.horizontal)

                    // List
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(filteredStories) { story in
                                NavigationLink {
                                    NewStoryReaderView(story: story, favs: favs)
                                } label: {
                                    StoryCardView(story: story, isFavourite: favs.isFavourite(id: story.id))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 20)
                    }
                }
                .navigationTitle("Stories")
                .navigationBarTitleDisplayMode(.inline)
                .toolbarBackground(.visible, for: .navigationBar)
                .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
                .toolbarColorScheme(.dark, for: .navigationBar)
            }
        }
    }
}

private struct StoryCardView: View {
    let story: Story
    var isFavourite: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(story.title)
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                if isFavourite {
                    Image(systemName: "heart.fill").foregroundStyle(.pink)
                }
            }
            Text(storyPreview)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.8))
                .lineLimit(2)
            HStack(spacing: 8) {
                Text(story.category)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Capsule().fill(Color.white.opacity(0.08)))
                Spacer()
                Text("\(story.estimatedMinutes) min")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
        .padding(14)
        .solenaPanel()
        .shadow(color: .black.opacity(0.25), radius: 10, x: 0, y: 6)
    }

    private var storyPreview: String {
        let trimmed = story.content.trimmingCharacters(in: .whitespacesAndNewlines)
        if let firstBreak = trimmed.range(of: "\n\n") {
            return String(trimmed[..<firstBreak.lowerBound])
        }
        return String(trimmed.prefix(120))
    }
}
