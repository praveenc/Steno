## 1. Model
- [x] 1.1 Add a NoteTimeWindow type (This Week, This Month, All) and a pure,
      nonisolated static filter that keeps entries whose date falls in the window
      relative to a reference now and calendar.
- [x] 1.2 Add a window parameter to sections() that applies the filter before the
      existing weekly grouping and search, defaulting to All.

## 2. Surface
- [x] 2.1 Add a time-window picker, a total-meetings stat line, and a per-week
      meeting count in the section header to the Notes surface, with a clear
      empty state when a window (not a search) hides every meeting.

## 3. Tests and gates
- [x] 3.1 Add tests for the window filter (this week, this month, all), its
      composition with grouping, and the window labels and order.
- [x] 3.2 Run the Swift build and tests, the dash lint, and openspec validate.
