import SwiftUI
import AppKit

public struct CalendarView: View {
    @ObservedObject var state: CortexAppState
    
    @State private var viewMode: CalendarViewMode = .day
    @State private var selectedDate: Date = Date()
    @State private var selectedTypeFilter: CalendarItemType? = nil
    @State private var showOnlyIncomplete = false
    @State private var showNewEventModal = false
    @State private var selectedEventForDetail: CalendarEvent? = nil
    @State private var newEventPreFillHour: Int = 10
    @State private var preselectedType: CalendarItemType = .todo
    
    public init(state: CortexAppState) {
        self.state = state
    }
    
    private let calendar = Calendar.current
    private let hoursOfDay = Array(7...22) // 7:00 AM to 10:00 PM
    
    public var body: some View {
        ZStack(alignment: .top) {
            ScrollView(.vertical, showsIndicators: true) {
                VStack(spacing: 20) {
                    // ── Header & Toolbar ──
                    topToolbar
                    
                    // ── Filter Strip (Meetings, Todos, Events) ──
                    filterStrip
                    
                    // ── Main Calendar Content ──
                    Group {
                        switch viewMode {
                        case .day:
                            dayPlannerView
                        case .workWeek:
                            weekPlannerView(daysCount: 5)
                        case .week:
                            weekPlannerView(daysCount: 7)
                        case .month:
                            monthGridView
                        }
                    }
                }
                .padding(26)
                .padding(.top, 8)
            }
            
            // ── Floating Proactive Reminder Pop-up (Outlook & Teams style) ──
            if let reminder = state.activeUpcomingReminder {
                reminderPopUpBanner(reminder: reminder)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .padding(.top, 16)
                    .padding(.horizontal, 32)
            }
        }
        .background(CortexTheme.canvasBackground)
        .sheet(isPresented: $showNewEventModal) {
            NewItemComposerView(
                initialDate: selectedDate,
                initialHour: newEventPreFillHour,
                initialType: preselectedType,
                onSave: { newEvent in
                    state.addCalendarEvent(newEvent)
                }
            )
        }
        .sheet(item: $selectedEventForDetail) { event in
            ItemDetailSheetView(
                event: event,
                onToggleComplete: {
                    state.toggleCalendarEventCompletion(id: event.id)
                },
                onDelete: {
                    state.deleteCalendarEvent(id: event.id)
                }
            )
        }
    }
    
    // MARK: - Top Toolbar
    
    private var topToolbar: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Calendar & Schedule")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
                Text("Todo tasks, meetings, and events with proactive reminders")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundColor(CortexTheme.textSecondary)
            }
            
            Spacer()
            
            // Date Navigator (< Today >)
            HStack(spacing: 6) {
                Button {
                    navigateDate(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(CortexTheme.textSecondary)
                        .padding(6)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(CortexTheme.cardBorder, lineWidth: 0.8))
                }
                .buttonStyle(.plain)
                
                Button("Today") {
                    selectedDate = Date()
                }
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundColor(CortexTheme.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(CortexTheme.cardBorder, lineWidth: 0.8))
                .buttonStyle(.plain)
                
                Button {
                    navigateDate(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(CortexTheme.textSecondary)
                        .padding(6)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(CortexTheme.cardBorder, lineWidth: 0.8))
                }
                .buttonStyle(.plain)
                
                Text(formattedCurrentDate)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
                    .padding(.leading, 6)
            }
            
            // View Mode Selector (Day | Work Week | Week | Month)
            HStack(spacing: 2) {
                ForEach(CalendarViewMode.allCases) { mode in
                    let isSelected = viewMode == mode
                    Button {
                        viewMode = mode
                    } label: {
                        Text(mode.rawValue)
                            .font(.system(size: 11, weight: isSelected ? .bold : .medium, design: .rounded))
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(isSelected ? Color.white : Color.clear)
                                    .shadow(color: isSelected ? Color.black.opacity(0.04) : Color.clear, radius: 2, y: 1)
                            )
                            .foregroundColor(isSelected ? CortexTheme.textPrimary : CortexTheme.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2)
            .background(CortexTheme.pillBackground)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            
            // + New Item Button (Strict #374151 Primary)
            CortexPrimaryButton(title: "New Item", icon: "plus") {
                newEventPreFillHour = calendar.component(.hour, from: Date())
                preselectedType = .todo
                showNewEventModal = true
            }
        }
    }
    
    // MARK: - Filter Strip
    
    private var filterStrip: some View {
        HStack(spacing: 8) {
            Button {
                selectedTypeFilter = nil
            } label: {
                Text("All Items (\(eventsForSelectedDate.count))")
                    .font(.system(size: 11, weight: selectedTypeFilter == nil ? .bold : .medium, design: .rounded))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(selectedTypeFilter == nil ? CortexTheme.deepInk : Color.white)
                    .foregroundColor(selectedTypeFilter == nil ? .white : CortexTheme.textPrimary)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(selectedTypeFilter == nil ? Color.clear : CortexTheme.cardBorder, lineWidth: 0.8))
            }
            .buttonStyle(.plain)
            
            ForEach(CalendarItemType.allCases, id: \.self) { type in
                let count = eventsForSelectedDate.filter { $0.type == type }.count
                let isSelected = selectedTypeFilter == type
                Button {
                    selectedTypeFilter = (selectedTypeFilter == type) ? nil : type
                } label: {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(isSelected ? .white : CortexTheme.textSecondary)
                            .frame(width: 5, height: 5)
                        Text(type.rawValue)
                            .font(.system(size: 11, weight: isSelected ? .bold : .medium, design: .rounded))
                        Text("\(count)")
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundColor(isSelected ? .white.opacity(0.9) : CortexTheme.textMuted)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(isSelected ? CortexTheme.deepInk : Color.white)
                    .foregroundColor(isSelected ? .white : CortexTheme.textPrimary)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(isSelected ? Color.clear : CortexTheme.cardBorder, lineWidth: 0.8))
                }
                .buttonStyle(.plain)
            }
            
            Spacer()
            
            // Incomplete toggle
            Toggle("Pending only", isOn: $showOnlyIncomplete)
                .toggleStyle(.checkbox)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(CortexTheme.textSecondary)
        }
    }
    
    // MARK: - Day Planner View (Zero Overlaps, Clean Outlook Rows)
    
    private var dayPlannerView: some View {
        VStack(spacing: 10) {
            ForEach(hoursOfDay, id: \.self) { hour in
                let itemsInHour = filteredEventsForHour(hour)
                let isCurrentHour = calendar.isDateInToday(selectedDate) && calendar.component(.hour, from: Date()) == hour
                
                HStack(alignment: .top, spacing: 14) {
                    // Time Label Column
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(String(format: "%02d:00", hour))
                            .font(.system(size: 11, weight: isCurrentHour ? .bold : .medium, design: .monospaced))
                            .foregroundColor(isCurrentHour ? CortexTheme.deepInk : CortexTheme.textMuted)
                        
                        if isCurrentHour {
                            Text("NOW")
                                .font(.system(size: 8, weight: .bold, design: .rounded))
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(CortexTheme.deepInk)
                                .foregroundColor(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                        }
                    }
                    .frame(width: 52, alignment: .trailing)
                    
                    // Slot Content Container
                    VStack(spacing: 8) {
                        if itemsInHour.isEmpty {
                            // Empty Hour Slot (Clean Wireframe Hover Slot)
                            emptyHourSlot(hour: hour)
                        } else {
                            // Stacked Event Cards with full spacing
                            ForEach(itemsInHour) { item in
                                itemCard(item)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                
                Divider().opacity(0.4)
            }
        }
    }
    
    private func emptyHourSlot(hour: Int) -> some View {
        HStack {
            Text("No scheduled items")
                .font(.system(size: 10))
                .foregroundColor(CortexTheme.textMuted.opacity(0.7))
            Spacer()
            Button {
                newEventPreFillHour = hour
                preselectedType = .todo
                showNewEventModal = true
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: "plus")
                        .font(.system(size: 8, weight: .semibold))
                    Text("Add")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                }
                .foregroundColor(CortexTheme.textSecondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(CortexTheme.cardBorder, lineWidth: 0.8))
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 10)
    }
    
    private func itemCard(_ item: CalendarEvent) -> some View {
        HStack(spacing: 12) {
            // Checkbox
            Button {
                state.toggleCalendarEventCompletion(id: item.id)
            } label: {
                Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(item.isCompleted ? CortexTheme.textMuted : CortexTheme.deepInk)
            }
            .buttonStyle(.plain)
            
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .center, spacing: 8) {
                    Text(item.title)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(item.isCompleted ? CortexTheme.textMuted : CortexTheme.textPrimary)
                        .strikethrough(item.isCompleted)
                    
                    // Type Badge
                    CortexPill(text: item.type.rawValue, icon: item.type.icon)
                    
                    // Priority Badge
                    CortexPill(text: item.priority.rawValue.uppercased())
                    
                    Spacer()
                    
                    // Time Range
                    Text("\(timeFormatter.string(from: item.startTime)) – \(timeFormatter.string(from: item.endTime))")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(CortexTheme.textMuted)
                }
                
                HStack(spacing: 12) {
                    if !item.locationOrLink.isEmpty {
                        HStack(spacing: 3) {
                            Image(systemName: "mappin.and.ellipse")
                                .font(.system(size: 9))
                            Text(item.locationOrLink)
                                .font(.system(size: 10))
                        }
                        .foregroundColor(CortexTheme.textSecondary)
                    }
                    if item.reminderMinutesBefore > 0 {
                        HStack(spacing: 3) {
                            Image(systemName: "bell.fill")
                                .font(.system(size: 9))
                            Text("\(item.reminderMinutesBefore)m reminder")
                                .font(.system(size: 10, weight: .medium, design: .rounded))
                        }
                        .foregroundColor(CortexTheme.textSecondary)
                    }
                    if !item.notes.isEmpty {
                        Text(item.notes)
                            .font(.system(size: 10))
                            .foregroundColor(CortexTheme.textSecondary)
                            .lineLimit(1)
                    }
                }
            }
            
            Spacer()
        }
        .padding(12)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(CortexTheme.cardBorder, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.015), radius: 3, y: 1)
        .contentShape(Rectangle())
        .onTapGesture {
            selectedEventForDetail = item
        }
    }
    
    // MARK: - Week Planner View
    
    private func weekPlannerView(daysCount: Int) -> some View {
        let days = daysInWeek(for: selectedDate, count: daysCount)
        return VStack(spacing: 14) {
            HStack(alignment: .top, spacing: 10) {
                ForEach(days, id: \.self) { day in
                    let isToday = calendar.isDateInToday(day)
                    let dayItems = events(for: day)
                    
                    VStack(alignment: .leading, spacing: 8) {
                        // Day Header
                        VStack(spacing: 2) {
                            Text(dayOfWeekString(day).uppercased())
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(isToday ? CortexTheme.deepInk : CortexTheme.textSecondary)
                            
                            Text("\(calendar.component(.day, from: day))")
                                .font(.system(size: 13, weight: isToday ? .bold : .medium, design: .rounded))
                                .foregroundColor(isToday ? .white : CortexTheme.textPrimary)
                                .frame(width: 24, height: 24)
                                .background(isToday ? Circle().fill(CortexTheme.deepInk) : Circle().fill(Color.clear))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.02))
                        .cornerRadius(6)
                        
                        Divider().opacity(0.2)
                        
                        // Stacked Cards for Day
                        if dayItems.isEmpty {
                            Text("No items")
                                .font(.system(size: 9))
                                .foregroundColor(CortexTheme.textMuted.opacity(0.5))
                                .padding(.top, 10)
                                .frame(maxWidth: .infinity, alignment: .center)
                        } else {
                            ForEach(dayItems) { item in
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.title)
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .foregroundColor(item.isCompleted ? CortexTheme.textMuted : CortexTheme.textPrimary)
                                        .lineLimit(2)
                                    Text("\(timeFormatter.string(from: item.startTime))")
                                        .font(.system(size: 9, design: .monospaced))
                                        .foregroundColor(CortexTheme.textSecondary)
                                }
                                .padding(8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.white)
                                .cornerRadius(6)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .stroke(CortexTheme.cardBorder, lineWidth: 1)
                                )
                                .shadow(color: Color.black.opacity(0.02), radius: 2, y: 1)
                                .onTapGesture {
                                    selectedEventForDetail = item
                                }
                            }
                        }
                        Spacer()
                    }
                    .frame(maxWidth: .infinity)
                    .padding(8)
                    .background(Color.white.opacity(0.015))
                    .cornerRadius(8)
                }
            }
        }
    }
    
    // MARK: - Month Grid View
    
    private var monthGridView: some View {
        let monthDays = daysInMonth(for: selectedDate)
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
        let weekDaySymbols = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        
        return VStack(spacing: 8) {
            HStack {
                ForEach(weekDaySymbols, id: \.self) { symbol in
                    Text(symbol.uppercased())
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(CortexTheme.textMuted)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.top, 4)
            
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(monthDays, id: \.self) { day in
                    let isToday = calendar.isDateInToday(day)
                    let isSelected = calendar.isDate(day, inSameDayAs: selectedDate)
                    let dayItems = events(for: day)
                    let isCurrentMonth = calendar.isDate(day, equalTo: selectedDate, toGranularity: .month)
                    
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text("\(calendar.component(.day, from: day))")
                                .font(.system(size: 11, weight: isToday ? .bold : .medium, design: .rounded))
                                .foregroundColor(isToday ? CortexTheme.deepInk : (isCurrentMonth ? CortexTheme.textPrimary : CortexTheme.textMuted.opacity(0.4)))
                            Spacer()
                        }
                        
                        ForEach(dayItems.prefix(2)) { it in
                            HStack(spacing: 3) {
                                Circle().fill(CortexTheme.textSecondary).frame(width: 4, height: 4)
                                Text(it.title)
                                    .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .background(CortexTheme.pillBackground)
                            .foregroundColor(CortexTheme.textPrimary)
                            .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                        }
                        
                        if dayItems.count > 2 {
                            Text("+\(dayItems.count - 2) more")
                                .font(.system(size: 8, weight: .medium, design: .rounded))
                                .foregroundColor(CortexTheme.textMuted)
                        }
                        Spacer()
                    }
                    .padding(6)
                    .frame(height: 80, alignment: .topLeading)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(isSelected ? CortexTheme.deepInk : CortexTheme.cardBorder, lineWidth: isSelected ? 1.5 : 1)
                    )
                    .shadow(color: Color.black.opacity(isSelected ? 0.03 : 0.01), radius: 2, y: 1)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        selectedDate = day
                        viewMode = .day
                    }
                }
            }
        }
    }
    
    // MARK: - Proactive Reminder Notification Pop-up Banner
    
    private func reminderPopUpBanner(reminder: CalendarEvent) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(CortexTheme.pillBackground)
                    .frame(width: 38, height: 38)
                Image(systemName: "bell.badge.fill")
                    .font(.system(size: 15))
                    .foregroundColor(CortexTheme.deepInk)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("⏰ UPCOMING \(reminder.type.rawValue.uppercased())")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(CortexTheme.deepInk)
                    
                    Text("Due \(timeFormatter.string(from: reminder.startTime))")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(CortexTheme.textMuted)
                }
                
                Text(reminder.title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
                    .lineLimit(1)
                
                if !reminder.locationOrLink.isEmpty {
                    Text(reminder.locationOrLink)
                        .font(.system(size: 10))
                        .foregroundColor(CortexTheme.textSecondary)
                }
            }
            
            Spacer()
            
            // Actions
            HStack(spacing: 8) {
                Button {
                    state.snoozeReminder(id: reminder.id, minutes: 5)
                } label: {
                    Text("Snooze 5m")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundColor(CortexTheme.textPrimary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Color.white)
                        .cornerRadius(6)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(CortexTheme.cardBorder, lineWidth: 1))
                }
                .buttonStyle(.plain)
                
                Button {
                    state.toggleCalendarEventCompletion(id: reminder.id)
                } label: {
                    Text("Done")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(CortexTheme.deepInk)
                        .foregroundColor(.white)
                        .cornerRadius(6)
                }
                .buttonStyle(.plain)
                
                Button {
                    state.dismissReminder(id: reminder.id)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(CortexTheme.textMuted)
                        .padding(6)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white)
                .shadow(color: Color.black.opacity(0.08), radius: 10, x: 0, y: 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(CortexTheme.cardBorder, lineWidth: 1)
        )
    }
    
    // MARK: - Helpers
    
    private var eventsForSelectedDate: [CalendarEvent] {
        events(for: selectedDate)
    }
    
    private func events(for date: Date) -> [CalendarEvent] {
        let items = state.calendarEvents.filter { calendar.isDate($0.startTime, inSameDayAs: date) }
        var result = items
        if let type = selectedTypeFilter {
            result = result.filter { $0.type == type }
        }
        if showOnlyIncomplete {
            result = result.filter { !$0.isCompleted }
        }
        return result.sorted(by: { $0.startTime < $1.startTime })
    }
    
    private func filteredEventsForHour(_ hour: Int) -> [CalendarEvent] {
        eventsForSelectedDate.filter { calendar.component(.hour, from: $0.startTime) == hour }
    }
    
    private func navigateDate(by delta: Int) {
        switch viewMode {
        case .day:
            selectedDate = calendar.date(byAdding: .day, value: delta, to: selectedDate) ?? selectedDate
        case .workWeek, .week:
            selectedDate = calendar.date(byAdding: .weekOfYear, value: delta, to: selectedDate) ?? selectedDate
        case .month:
            selectedDate = calendar.date(byAdding: .month, value: delta, to: selectedDate) ?? selectedDate
        }
    }
    
    private var formattedCurrentDate: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMMM d, yyyy"
        return formatter.string(from: selectedDate)
    }
    
    private var timeFormatter: DateFormatter {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }
    
    private func dayOfWeekString(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "EEE"
        return f.string(from: date)
    }
    
    private func daysInWeek(for date: Date, count: Int) -> [Date] {
        var cal = calendar
        cal.firstWeekday = 2 // Monday
        guard let weekInterval = cal.dateInterval(of: .weekOfYear, for: date) else { return [] }
        var result: [Date] = []
        for i in 0..<count {
            if let d = cal.date(byAdding: .day, value: i, to: weekInterval.start) {
                result.append(d)
            }
        }
        return result
    }
    
    private func daysInMonth(for date: Date) -> [Date] {
        guard let monthInterval = calendar.dateInterval(of: .month, for: date) else { return [] }
        var result: [Date] = []
        var curr = monthInterval.start
        while curr < monthInterval.end {
            result.append(curr)
            curr = calendar.date(byAdding: .day, value: 1, to: curr) ?? monthInterval.end
        }
        return result
    }
}

// MARK: - New Item Composer Modal (Outlook & Teams Inspired)

struct NewItemComposerView: View {
    @Environment(\.dismiss) var dismiss
    
    let initialDate: Date
    let initialHour: Int
    let initialType: CalendarItemType
    let onSave: (CalendarEvent) -> Void
    
    @State private var itemType: CalendarItemType
    @State private var title: String = ""
    @State private var priority: TaskPriority = .medium
    @State private var startDate: Date
    @State private var endDate: Date
    @State private var locationOrLink: String = ""
    @State private var notes: String = ""
    @State private var reminderMinutes: Int = 10
    
    init(initialDate: Date, initialHour: Int, initialType: CalendarItemType, onSave: @escaping (CalendarEvent) -> Void) {
        self.initialDate = initialDate
        self.initialHour = initialHour
        self.initialType = initialType
        self.onSave = onSave
        
        _itemType = State(initialValue: initialType)
        
        let cal = Calendar.current
        let start = cal.date(bySettingHour: initialHour, minute: 0, second: 0, of: initialDate) ?? initialDate
        let end = cal.date(byAdding: .minute, value: 45, to: start) ?? start
        
        _startDate = State(initialValue: start)
        _endDate = State(initialValue: end)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            HStack {
                Text("Schedule Item")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
            
            Divider().opacity(0.3)
            
            // Item Type Picker (Meeting, Todo Task, Event)
            HStack(spacing: 8) {
                ForEach(CalendarItemType.allCases, id: \.self) { type in
                    Button {
                        itemType = type
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: type.icon)
                            Text(type.rawValue)
                        }
                        .font(.system(size: 11, weight: itemType == type ? .bold : .medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(itemType == type ? type.color.opacity(0.2) : Color.white.opacity(0.04))
                        .foregroundColor(itemType == type ? type.color : .secondary)
                        .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                }
            }
            
            // Title
            VStack(alignment: .leading, spacing: 4) {
                Text("TITLE")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.secondary)
                TextField(itemType == .meeting ? "e.g. Sprint Planning, 1:1 Sync" : (itemType == .todo ? "e.g. Fix SQLite batch insert, review PR" : "e.g. Focus Sprint, Milestone Demo"), text: $title)
                    .textFieldStyle(.roundedBorder)
            }
            
            // Priority & Reminder
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("PRIORITY")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.secondary)
                    Picker("", selection: $priority) {
                        ForEach(TaskPriority.allCases, id: \.self) { p in
                            Text(p.rawValue).tag(p)
                        }
                    }
                    .labelsHidden()
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("REMINDER")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.secondary)
                    Picker("", selection: $reminderMinutes) {
                        Text("At time of event").tag(0)
                        Text("5 minutes before").tag(5)
                        Text("10 minutes before").tag(10)
                        Text("15 minutes before").tag(15)
                        Text("30 minutes before").tag(30)
                    }
                    .labelsHidden()
                }
            }
            
            // Date & Time
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("START TIME")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.secondary)
                    DatePicker("", selection: $startDate, displayedComponents: [.date, .hourAndMinute])
                        .labelsHidden()
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("END TIME")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.secondary)
                    DatePicker("", selection: $endDate, displayedComponents: [.date, .hourAndMinute])
                        .labelsHidden()
                }
            }
            
            // Location or Platform Link
            VStack(alignment: .leading, spacing: 4) {
                Text(itemType == .meeting ? "PLATFORM / LINK" : "LOCATION / TOOL")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.secondary)
                TextField(itemType == .meeting ? "e.g. Microsoft Teams, Zoom, Google Meet" : "e.g. Antigravity IDE, Terminal, Desk", text: $locationOrLink)
                    .textFieldStyle(.roundedBorder)
            }
            
            // Notes
            VStack(alignment: .leading, spacing: 4) {
                Text("AGENDA / NOTES")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(.secondary)
                TextEditor(text: $notes)
                    .font(.system(size: 11))
                    .frame(height: 50)
                    .padding(4)
                    .background(Color(nsColor: .controlBackgroundColor))
                    .cornerRadius(6)
            }
            
            Spacer()
            
            // Save Button
            HStack {
                Spacer()
                Button {
                    let event = CalendarEvent(
                        type: itemType,
                        title: title.isEmpty ? "New \(itemType.rawValue)" : title,
                        startTime: startDate,
                        endTime: endDate,
                        priority: priority,
                        locationOrLink: locationOrLink.isEmpty ? (itemType == .meeting ? "Teams / Zoom" : "Workspace") : locationOrLink,
                        notes: notes,
                        reminderMinutesBefore: reminderMinutes
                    )
                    onSave(event)
                    dismiss()
                } label: {
                    Text("Save to Calendar")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 7)
                        .background(CortexTheme.deepInk)
                        .foregroundColor(.white)
                        .cornerRadius(6)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 480, height: 430)
    }
}

// MARK: - Item Detail Sheet View

struct ItemDetailSheetView: View {
    let event: CalendarEvent
    let onToggleComplete: () -> Void
    let onDelete: () -> Void
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            HStack {
                HStack(spacing: 8) {
                    Circle().fill(event.type.color).frame(width: 8, height: 8)
                    Text(event.title)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                }
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
            
            Divider().opacity(0.3)
            
            // Type & Priority Pills
            HStack(spacing: 8) {
                Text(event.type.rawValue)
                    .font(.system(size: 9.5, weight: .bold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(event.type.color.opacity(0.15))
                    .foregroundColor(event.type.color)
                    .cornerRadius(4)
                
                Text("Priority: \(event.priority.rawValue)")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundColor(event.priority.color)
                
                Spacer()
                
                Label("\(timeString(event.startTime)) - \(timeString(event.endTime))", systemImage: "clock")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundColor(.secondary)
            }
            
            if !event.locationOrLink.isEmpty {
                Label(event.locationOrLink, systemImage: "mappin.circle.fill")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
            
            if event.reminderMinutesBefore > 0 {
                Label("Popup reminder scheduled \(event.reminderMinutesBefore) minutes before", systemImage: "bell.badge.fill")
                    .font(.system(size: 10))
                    .foregroundColor(.orange)
            }
            
            // Notes
            if !event.notes.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("NOTES / AGENDA")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.secondary)
                    Text(event.notes)
                        .font(.system(size: 11))
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.white.opacity(0.03))
                        .cornerRadius(6)
                }
            }
            
            Spacer()
            
            // Actions
            HStack {
                Button {
                    onToggleComplete()
                    dismiss()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: event.isCompleted ? "checkmark.circle.fill" : "circle")
                        Text(event.isCompleted ? "Mark Pending" : "Mark Completed")
                    }
                    .font(.system(size: 11, weight: .semibold))
                }
                
                Spacer()
                
                Button("Delete") {
                    onDelete()
                    dismiss()
                }
                .foregroundColor(.red)
                .font(.system(size: 11))
            }
        }
        .padding(20)
        .frame(width: 440, height: 290)
    }
    
    private func timeString(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }
}
