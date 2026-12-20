import SwiftUI

struct TaskCreationFlowView: View {
    @State private var initialName: String?

    var body: some View {
        Group {
            if let initialName {
                TaskEditorView(taskId: nil, initialName: initialName)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                TaskPresetChooserView { selectedName in
                    withAnimation(.easeInOut(duration: 0.22)) {
                        initialName = selectedName
                    }
                }
                .transition(.move(edge: .leading).combined(with: .opacity))
            }
        }
    }
}

private struct TaskPresetChooserView: View {
    var onSelect: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Environment(DeepLinkRouter.self) private var router
    @State private var selectedCategory: TaskPresetCategory = .fitness
    @State private var searchText = ""

    private var visiblePresets: [TaskPreset] {
        if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return TaskPresetCatalog.presets(in: selectedCategory)
        }
        return TaskPresetCatalog.all.filter { $0.matches(searchText) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppCanvas()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        customTaskButton
                        bookmarkButton
                        Text("Or choose a task idea")
                            .font(AppTypography.captionSemibold)
                            .foregroundStyle(AppColors.textSecondary(scheme))
                            .padding(.top, 2)
                        categoryPicker
                        presetGrid
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                }
            }
            .navigationTitle("Choose a task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .searchable(text: $searchText, prompt: "Search task ideas")
            .accessibilityIdentifier("taskPreset.chooser")
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private var customTaskButton: some View {
        Button { onSelect("") } label: {
            HStack(spacing: 13) {
                Image(systemName: "plus")
                    .font(.body.weight(.bold))
                    .foregroundStyle(AppColors.primaryCTAIconForeground(scheme))
                    .frame(width: 38, height: 38)
                    .background(AppColors.primaryCTAIconFill(scheme), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("Create your own task")
                        .font(AppTypography.button)
                        .foregroundStyle(AppColors.primaryCTAForeground(scheme))
                    Text("Start with a blank daily reminder")
                        .font(AppTypography.caption)
                        .foregroundStyle(AppColors.primaryCTAForeground(scheme).opacity(0.78))
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppColors.primaryCTAForeground(scheme).opacity(0.72))
            }
            .padding(16)
            .background(AppColors.primaryCTA(scheme), in: RoundedRectangle(cornerRadius: 18))
            .shadow(color: AppColors.primaryCTA(scheme).opacity(0.24), radius: 10, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("taskPreset.custom")
    }

    private var bookmarkButton: some View {
        Button {
            let day = router.selectedDay
            dismiss()
            DispatchQueue.main.async {
                router.openBookmarkEditor(bookmarkId: nil, day: day)
            }
        } label: {
            HStack(spacing: 13) {
                Image(systemName: "bookmark.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(AppColors.aquaInk(scheme))
                    .frame(width: 38, height: 38)
                    .background(AppColors.aqua.opacity(0.16), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("Create a Day Bookmark")
                        .font(AppTypography.button)
                        .foregroundStyle(AppColors.textPrimary(scheme))
                    Text("Save something that happened on this day")
                        .font(AppTypography.caption)
                        .foregroundStyle(AppColors.textSecondary(scheme))
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppColors.textTertiary(scheme))
            }
            .padding(14)
            .background(AppColors.bgElevated(scheme).opacity(0.82), in: RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("taskPreset.bookmark")
    }

    private var categoryPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(TaskPresetCategory.allCases) { category in
                    Button {
                        searchText = ""
                        withAnimation(.easeInOut(duration: 0.18)) {
                            selectedCategory = category
                        }
                    } label: {
                        Label(category.rawValue, systemImage: category.systemImage)
                            .font(AppTypography.captionSemibold)
                            .foregroundStyle(
                                selectedCategory == category
                                    ? AppColors.textPrimary(scheme)
                                    : AppColors.textSecondary(scheme)
                            )
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                selectedCategory == category
                                    ? AppColors.aqua.opacity(0.22)
                                    : AppColors.rowFill(scheme),
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("taskPreset.category.\(category.id)")
                    .accessibilityAddTraits(selectedCategory == category ? .isSelected : [])
                }
            }
        }
    }

    private var presetGrid: some View {
        LazyVGrid(columns: [
            GridItem(.flexible(), spacing: 10),
            GridItem(.flexible(), spacing: 10),
        ], spacing: 10) {
            ForEach(visiblePresets) { preset in
                Button { onSelect(preset.title) } label: {
                    VStack(alignment: .leading, spacing: 12) {
                        Image(systemName: preset.systemImage)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(AppColors.aquaInk(scheme))
                            .frame(width: 34, height: 34)
                            .background(AppColors.aqua.opacity(0.14), in: Circle())
                        Text(preset.title)
                            .font(AppTypography.secondary(15, weight: .semibold))
                            .foregroundStyle(AppColors.textPrimary(scheme))
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, minHeight: 104, alignment: .leading)
                    .padding(13)
                    .background(AppColors.bgElevated(scheme).opacity(0.72), in: RoundedRectangle(cornerRadius: 18))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("taskPreset.\(preset.title)")
            }
        }
        .overlay {
            if visiblePresets.isEmpty {
                ContentUnavailableView.search(text: searchText)
                    .padding(.top, 40)
            }
        }
    }
}
