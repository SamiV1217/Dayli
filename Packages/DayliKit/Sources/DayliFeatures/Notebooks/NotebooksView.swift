import SwiftUI
import SwiftData
import DayliCore
import DayliDesignSystem

struct NotebooksView: View {
    private static let notDeleted: Predicate<Notebook> = #Predicate { $0.deletedAt == nil }
    private static let newestFirst: [SortDescriptor<Notebook>] = [
        SortDescriptor(\.year, order: .reverse),
        SortDescriptor(\.order),
    ]

    @Query(filter: notDeleted, sort: newestFirst)
    private var notebooks: [Notebook]

    @State private var isCreating = false
    @State private var showsSettings = false

    private let columns = [GridItem(.adaptive(minimum: 150, maximum: 220), spacing: 20)]

    var body: some View {
        Group {
            if notebooks.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 24) {
                        ForEach(notebooks) { notebook in
                            NavigationLink(value: Route.notebook(notebook)) {
                                NotebookCover(notebook: notebook)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(24)
                }
            }
        }
        // Fill the whole screen so the background isn't just as tall as the content.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dayliBackground()
        .navigationTitle("Notebooks")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // Left-aligned title on the same row as the + button.
            titleItem
            // Blanks the centered system title, which would repeat it. The
            // navigation title stays for the back button.
            ToolbarItem(placement: .principal) {
                Color.clear.frame(width: 1, height: 1).accessibilityHidden(true)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { showsSettings = true } label: { Label("Settings", systemImage: "gearshape") }
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isCreating = true
                } label: {
                    Label("New notebook", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $isCreating) {
            NewNotebookSheet()
        }
        .sheet(isPresented: $showsSettings) {
            AppSettingsView()
        }
    }

    /// Since iOS 26 a toolbar item sits in a round glass button, which cuts a
    /// title down to "N...". Keep its full width and drop the glass.
    @ToolbarContentBuilder
    private var titleItem: some ToolbarContent {
        let item = ToolbarItem(placement: .topBarLeading) {
            PageTitle("Notebooks", size: 30).fixedSize().padding(.leading, 12)
        }
        // CI's older Xcode doesn't know this modifier, even inside #available.
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            item.sharedBackgroundVisibility(.hidden)
        } else {
            item
        }
        #else
        item
        #endif
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            PageTitle("Your first notebook", size: 34)
            Text("A notebook holds a year of pages: moods, thoughts, trackers and more.")
                .font(DayliFont.body())
                .foregroundStyle(DayliColor.mutedInk)
                .multilineTextAlignment(.center)
            Button("New notebook") { isCreating = true }
                .buttonStyle(.dayliPrimary)
        }
        .padding(32)
        .frame(maxWidth: 420)
    }
}

struct NotebookCover: View {
    let notebook: Notebook

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(hex: notebook.accentHex))
                .overlay(alignment: .bottomLeading) {
                    Text(String(notebook.year))
                        .font(DayliFont.title(34))
                        .foregroundStyle(DayliColor.ink)
                        .padding(16)
                }
                .aspectRatio(0.75, contentMode: .fit)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(DayliColor.ink, lineWidth: 1.5)
                )
            Text(notebook.title)
                .font(DayliFont.body(17, weight: .bold))
                .foregroundStyle(DayliColor.ink)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(notebook.title), \(notebook.year)")
    }
}

struct NewNotebookSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var year = Calendar.current.component(.year, from: .now)
    @State private var accentHex = NewNotebookSheet.accents[0]

    static let accents = ["#F58A3C", "#1B6B61", "#5FB8A8", "#F5B83C", "#A8325E", "#6A4C9C"]

    /// The system color picker. Picking a color makes it the cover color;
    /// the preset swatches then show no selection.
    private var customColor: Binding<Color> {
        Binding(
            get: { Color(hex: accentHex) },
            set: { accentHex = $0.hexString }
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("e.g. My 2027", text: $title)
                        .font(DayliFont.body())
                }
                Section("Year") {
                    Stepper(String(year), value: $year, in: 2000...2100)
                        .font(DayliFont.body())
                }
                Section("Cover color") {
                    HStack(spacing: 12) {
                        ForEach(Self.accents, id: \.self) { hex in
                            Button {
                                accentHex = hex
                            } label: {
                                Swatch(hex: hex, size: 40, isSelected: hex == accentHex)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(hex)
                            .accessibilityAddTraits(hex == accentHex ? .isSelected : [])
                        }
                    }
                    ColorPicker("Custom color", selection: customColor, supportsOpacity: false)
                        .font(DayliFont.body())
                }
            }
            .scrollContentBackground(.hidden)
            .dayliBackground()
            .navigationTitle("New notebook")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create", action: create)
                }
            }
        }
    }

    private func create() {
        let name = title.trimmingCharacters(in: .whitespaces)
        DefaultContent.makeNotebook(title: name.isEmpty ? String(year) : name, year: year, accentHex: accentHex, in: context)
        try? context.save()
        dismiss()
    }
}
