import SwiftUI

struct GoalsView: View {
    @EnvironmentObject var dbService: DatabaseService
    @State var showAddGoal = false
    @State var selectedGoal: LifeGoal?
    @State var filterCategory: LifeGoal.GoalCategory?
    
    var filteredGoals: [LifeGoal] {
        if let category = filterCategory {
            return dbService.goals.filter { $0.category == category }
        }
        return dbService.goals
    }
    
    /// Higher number means more important. Sorting by the raw string instead
    /// would be alphabetical ("medium" > "low" > "high" > "critical"), which
    /// put critical goals at the bottom of the list.
    static func priorityRank(_ priority: LifeGoal.Priority) -> Int {
        switch priority {
        case .critical: return 3
        case .high: return 2
        case .medium: return 1
        case .low: return 0
        }
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                if dbService.goals.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "target")
                            .font(.system(size: 60))
                            .foregroundColor(.purple)
                        
                        Text("No Goals Yet")
                            .font(.headline)
                        
                        Text("Create a life goal to inspire yourself")
                            .font(.subheadline)
                            .foregroundColor(.gray)
                            .multilineTextAlignment(.center)
                        
                        Button(action: { showAddGoal = true }) {
                            Label("Add Goal", systemImage: "plus.circle.fill")
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.purple)
                                .foregroundColor(.white)
                                .cornerRadius(8)
                        }
                        .padding()
                    }
                    .frame(maxHeight: .infinity, alignment: .center)
                } else {
                    VStack {
                        // Category filter
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                Button(action: { filterCategory = nil }) {
                                    Text("All")
                                        .font(.subheadline)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(filterCategory == nil ? Color.purple : Color.gray.opacity(0.2))
                                        .foregroundColor(filterCategory == nil ? .white : .primary)
                                        .cornerRadius(6)
                                }
                                
                                ForEach(LifeGoal.GoalCategory.allCases, id: \.self) { category in
                                    Button(action: { filterCategory = category }) {
                                        Text(category.rawValue.capitalized)
                                            .font(.subheadline)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 6)
                                            .background(filterCategory == category ? Color.purple : Color.gray.opacity(0.2))
                                            .foregroundColor(filterCategory == category ? .white : .primary)
                                            .cornerRadius(6)
                                    }
                                }
                            }
                            .padding(.horizontal)
                        }
                        .padding(.vertical, 8)
                        
                        // Goals list
                        List {
                            ForEach(filteredGoals.sorted { Self.priorityRank($0.priority) > Self.priorityRank($1.priority) }) { goal in
                                GoalRow(goal: goal)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        selectedGoal = goal
                                    }
                                    .swipeActions(edge: .trailing) {
                                        Button(role: .destructive) {
                                            dbService.deleteGoal(goal.id)
                                        } label: {
                                            Label("Delete", systemImage: "trash")
                                        }
                                    }
                            }
                        }
                        .listStyle(.insetGrouped)
                    }
                }
            }
            .navigationTitle("Life Goals")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(action: { showAddGoal = true }) {
                        Image(systemName: "plus.circle.fill")
                    }
                }
            }
            .sheet(isPresented: $showAddGoal) {
                AddLifeGoalView()
                    .environmentObject(dbService)
            }
            .sheet(item: $selectedGoal) { goal in
                EditLifeGoalView(goal: goal)
                    .environmentObject(dbService)
            }
        }
    }
}

struct GoalRow: View {
    let goal: LifeGoal
    
    /// Whole calendar days from today to the target day, or nil when the goal
    /// has no target date. targetDate is optional, so it is unwrapped before
    /// comparing, and counting from the start of each day means a goal due
    /// tomorrow shows 1d at any time of day instead of 0d.
    static func daysLeft(until targetDate: Date?, from now: Date = Date()) -> Int? {
        guard let targetDate else { return nil }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let targetDay = calendar.startOfDay(for: targetDate)
        return calendar.dateComponents([.day], from: today, to: targetDay).day
    }
    
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(goal.title)
                        .font(.headline)
                    
                    Text(goal.priority.rawValue.uppercased())
                        .font(.caption2)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.red.opacity(goal.priority == .critical ? 0.3 : 0.1))
                        .foregroundColor(goal.priority == .critical ? .red : .orange)
                        .cornerRadius(4)
                }
                
                Text(goal.category.rawValue.capitalized)
                    .font(.caption)
                    .foregroundColor(.gray)
                
                if let description = goal.description, !description.isEmpty {
                    Text(description)
                        .font(.caption)
                        .foregroundColor(.gray)
                        .lineLimit(1)
                }
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                CircularProgressView(progress: goal.progress)
                    .frame(width: 50, height: 50)
                
                if let days = Self.daysLeft(until: goal.targetDate), days > 0 {
                    Text("\(days)d")
                        .font(.caption2)
                        .foregroundColor(.gray)
                }
            }
        }
        .padding(.vertical, 8)
    }
}

struct CircularProgressView: View {
    let progress: Double
    
    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.gray.opacity(0.2), lineWidth: 3)
            
            Circle()
                .trim(from: 0, to: progress / 100)
                .stroke(Color.purple, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
            
            VStack(spacing: 2) {
                Text("\(Int(progress))%")
                    .font(.caption2)
                    .fontWeight(.bold)
            }
        }
    }
}

struct AddLifeGoalView: View {
    @EnvironmentObject var dbService: DatabaseService
    @Environment(\.dismiss) var dismiss
    
    @State var title = ""
    @State var description = ""
    @State var category: LifeGoal.GoalCategory = .personal
    @State var priority: LifeGoal.Priority = .medium
    @State var targetDate: Date? = nil
    
    /// The title without spaces or new lines at either end, so a title of
    /// only spaces counts as empty and cannot be saved as a blank goal.
    var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Goal Details") {
                    TextField("Goal title", text: $title)
                    
                    TextField("Description (optional)", text: $description)
                    
                    Picker("Category", selection: $category) {
                        ForEach(LifeGoal.GoalCategory.allCases, id: \.self) { cat in
                            Text(cat.rawValue.capitalized).tag(cat)
                        }
                    }
                    
                    Picker("Priority", selection: $priority) {
                        Text("Low").tag(LifeGoal.Priority.low)
                        Text("Medium").tag(LifeGoal.Priority.medium)
                        Text("High").tag(LifeGoal.Priority.high)
                        Text("Critical").tag(LifeGoal.Priority.critical)
                    }
                    
                    Toggle("Set target date?", isOn: Binding(
                        get: { targetDate != nil },
                        set: { if $0 { targetDate = Date() } else { targetDate = nil } }
                    ))
                    
                    if targetDate != nil {
                        DatePicker("Target date", selection: $targetDate ?? Date(), displayedComponents: .date)
                    }
                }
            }
            .navigationTitle("Add Goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Save") {
                        var goal = LifeGoal(title: trimmedTitle, category: category, priority: priority)
                        let trimmedDescription = description.trimmingCharacters(in: .whitespacesAndNewlines)
                        goal.description = trimmedDescription.isEmpty ? nil : trimmedDescription
                        goal.targetDate = targetDate
                        dbService.addGoal(goal)
                        dismiss()
                    }
                    .disabled(trimmedTitle.isEmpty)
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

struct EditLifeGoalView: View {
    @EnvironmentObject var dbService: DatabaseService
    @Environment(\.dismiss) var dismiss
    
    @State var goal: LifeGoal
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Goal Details") {
                    TextField("Title", text: $goal.title)
                    
                    TextField("Description", text: $goal.description ?? "")
                    
                    Picker("Category", selection: $goal.category) {
                        ForEach(LifeGoal.GoalCategory.allCases, id: \.self) { cat in
                            Text(cat.rawValue.capitalized).tag(cat)
                        }
                    }
                    
                    Picker("Priority", selection: $goal.priority) {
                        Text("Low").tag(LifeGoal.Priority.low)
                        Text("Medium").tag(LifeGoal.Priority.medium)
                        Text("High").tag(LifeGoal.Priority.high)
                        Text("Critical").tag(LifeGoal.Priority.critical)
                    }
                }
                
                Section("Progress") {
                    Slider(value: $goal.progress, in: 0...100, step: 5)
                    Text("\(Int(goal.progress))% complete")
                        .font(.caption)
                        .foregroundColor(.gray)
                }
                
                Section("Timeline") {
                    // Same toggle as the Add Goal form, so a goal saved without
                    // a target date can get one later, and a date can be removed.
                    Toggle("Set target date?", isOn: Binding(
                        get: { goal.targetDate != nil },
                        set: { if $0 { goal.targetDate = goal.targetDate ?? Date() } else { goal.targetDate = nil } }
                    ))

                    if goal.targetDate != nil {
                        DatePicker("Target Date", selection: $goal.targetDate ?? Date(), displayedComponents: .date)
                    }
                }
            }
            .navigationTitle("Edit Goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Save") {
                        // Match the Add Goal form: trim the title and description,
                        // so editing cannot save a blank title or leave stray spaces.
                        var updated = goal
                        updated.title = goal.title.trimmingCharacters(in: .whitespacesAndNewlines)
                        if let description = goal.description {
                            let trimmed = description.trimmingCharacters(in: .whitespacesAndNewlines)
                            updated.description = trimmed.isEmpty ? nil : trimmed
                        }
                        dbService.updateGoal(updated)
                        dismiss()
                    }
                    .disabled(goal.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }
}

/// Lets an optional value be edited by controls that need a non-optional
/// binding, such as TextField and DatePicker. SwiftUI has no built in ??
/// for Binding, so without this the description field and target date
/// pickers above do not compile. Reading nil gives the default value, and
/// editing stores the new value back into the optional.
func ?? <T>(lhs: Binding<T?>, rhs: T) -> Binding<T> {
    Binding(
        get: { lhs.wrappedValue ?? rhs },
        set: { lhs.wrappedValue = $0 }
    )
}

#Preview {
    GoalsView()
        .environmentObject(DatabaseService.shared)
}
