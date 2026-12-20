import Foundation

enum TaskPresetCategory: String, CaseIterable, Identifiable {
    case fitness = "Fitness"
    case health = "Health"
    case wellbeing = "Mind"
    case learning = "Learning"
    case home = "Home"
    case nutrition = "Nutrition"
    case relationships = "People"
    case focus = "Focus"
    case sleep = "Sleep"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .fitness: "figure.run"
        case .health: "heart"
        case .wellbeing: "brain.head.profile"
        case .learning: "book"
        case .home: "house"
        case .nutrition: "leaf"
        case .relationships: "person.2"
        case .focus: "scope"
        case .sleep: "moon.stars"
        }
    }
}

struct TaskPreset: Identifiable, Hashable {
    var title: String
    var category: TaskPresetCategory
    var systemImage: String
    var keywords: [String] = []

    var id: String { "\(category.id).\(title)" }

    func matches(_ query: String) -> Bool {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return true }
        return ([title, category.rawValue] + keywords)
            .contains { $0.localizedCaseInsensitiveContains(needle) }
    }
}

enum TaskPresetCatalog {
    static let all: [TaskPreset] = [
        preset("Exercise", .fitness, "figure.strengthtraining.traditional", ["workout"]),
        preset("Go for a walk", .fitness, "figure.walk", ["steps", "outside"]),
        preset("Go for a run", .fitness, "figure.run", ["jog"]),
        preset("Cycle", .fitness, "figure.outdoor.cycle", ["bike", "bicycle"]),
        preset("Go to the gym", .fitness, "dumbbell", ["workout", "weights"]),
        preset("Stretch", .fitness, "figure.flexibility", ["mobility"]),
        preset("Practice yoga", .fitness, "figure.yoga"),
        preset("Swim", .fitness, "figure.pool.swim"),

        preset("Drink water", .health, "drop", ["hydrate", "hydration"]),
        preset("Take medication", .health, "pills", ["medicine", "meds"]),
        preset("Take vitamins", .health, "cross.case", ["supplements"]),
        preset("Brush my teeth", .health, "mouth"),
        preset("Floss", .health, "sparkles"),
        preset("Do my skincare routine", .health, "face.smiling", ["skin care"]),
        preset("Wear sunscreen", .health, "sun.max"),
        preset("Check my blood pressure", .health, "waveform.path.ecg"),

        preset("Meditate", .wellbeing, "figure.mind.and.body", ["mindfulness"]),
        preset("Journal", .wellbeing, "book.pages", ["write"]),
        preset("Practice gratitude", .wellbeing, "heart.text.square"),
        preset("Do a breathing exercise", .wellbeing, "lungs", ["breathe"]),
        preset("Spend time outside", .wellbeing, "tree", ["outdoors", "nature"]),
        preset("Take a screen break", .wellbeing, "eye.slash", ["phone"]),
        preset("Check in with my mood", .wellbeing, "face.smiling.inverse"),
        preset("Pray or reflect", .wellbeing, "hands.sparkles"),

        preset("Read", .learning, "book.closed"),
        preset("Study", .learning, "graduationcap"),
        preset("Practice a language", .learning, "character.bubble", ["learn"]),
        preset("Practice an instrument", .learning, "music.note", ["music"]),
        preset("Write", .learning, "pencil.line"),
        preset("Draw", .learning, "paintbrush"),
        preset("Learn something new", .learning, "lightbulb"),
        preset("Work on a personal project", .learning, "hammer"),

        preset("Make the bed", .home, "bed.double"),
        preset("Tidy up", .home, "sparkles", ["clean"]),
        preset("Wash the dishes", .home, "water.waves", ["clean"]),
        preset("Do the laundry", .home, "washer"),
        preset("Water the plants", .home, "leaf"),
        preset("Prepare for tomorrow", .home, "checklist"),
        preset("Walk the dog", .home, "dog"),
        preset("Take out the rubbish", .home, "trash", ["garbage", "bin"]),

        preset("Eat breakfast", .nutrition, "sunrise"),
        preset("Eat a healthy meal", .nutrition, "fork.knife"),
        preset("Eat some fruit", .nutrition, "apple.logo"),
        preset("Eat vegetables", .nutrition, "carrot"),
        preset("Prepare a meal", .nutrition, "frying.pan", ["cook"]),
        preset("Pack lunch", .nutrition, "takeoutbag.and.cup.and.straw"),
        preset("Plan tomorrow’s meals", .nutrition, "list.bullet.clipboard"),
        preset("Track what I eat", .nutrition, "square.and.pencil"),

        preset("Call my family", .relationships, "phone"),
        preset("Message a friend", .relationships, "message"),
        preset("Spend quality time together", .relationships, "person.2"),
        preset("Check in with my partner", .relationships, "heart"),
        preset("Play with the kids", .relationships, "figure.2.and.child.holdinghands"),
        preset("Do something kind", .relationships, "hands.clap"),
        preset("Thank someone", .relationships, "hand.thumbsup"),
        preset("Reach out to someone", .relationships, "person.wave.2"),

        preset("Plan my day", .focus, "calendar.badge.clock"),
        preset("Review my priorities", .focus, "list.bullet.rectangle"),
        preset("Do a focus session", .focus, "timer", ["deep work"]),
        preset("Clear my inbox", .focus, "tray"),
        preset("Take a proper break", .focus, "cup.and.saucer"),
        preset("Review my progress", .focus, "chart.line.uptrend.xyaxis"),
        preset("Prepare for tomorrow", .focus, "checklist"),
        preset("Finish my end-of-day routine", .focus, "checkmark.circle"),

        preset("Get morning sunlight", .sleep, "sunrise"),
        preset("Start winding down", .sleep, "moon"),
        preset("Do my bedtime routine", .sleep, "bed.double"),
        preset("Go to bed on time", .sleep, "alarm"),
        preset("Wake up on time", .sleep, "sun.horizon"),
        preset("Stretch before bed", .sleep, "figure.flexibility"),
        preset("Put my phone away", .sleep, "iphone.slash"),
        preset("Prepare for sleep", .sleep, "moon.zzz")
    ]

    static func presets(in category: TaskPresetCategory) -> [TaskPreset] {
        all.filter { $0.category == category }
    }

    private static func preset(
        _ title: String,
        _ category: TaskPresetCategory,
        _ systemImage: String,
        _ keywords: [String] = []
    ) -> TaskPreset {
        TaskPreset(title: title, category: category, systemImage: systemImage, keywords: keywords)
    }
}
