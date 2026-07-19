## Where capture lives

Today the `CaptureEngine` is created as view state inside `RecordView`, and
`RecordView.onDisappear` stops polling. That ties watching to one tab: leaving
Record stops capture, and returning rebuilds a fresh engine. To keep watching
alive for the app's lifetime, ownership moves up to a new `AppModel`, held by
`RootView` as the single long-lived instance.

`AppModel` is `@MainActor @Observable` and owns `engine`, `summarizer`, and
`capture` (the capture settings model). Its `start()` runs once at launch:
refresh permission, prepare notifications, apply the configured grace window,
register a live grace-window observer, and start polling when
`startWatchingOnLaunch` is set. `startPolling()` already guards on the
Accessibility permission, so an ungranted permission simply leaves the engine in
the needs-permission phase rather than spinning.

The engine's saved-transcript signal is wired to the summarizer in `RootView`
via `onChange`, which is always mounted, so summarize-on-end fires no matter
which tab is showing. `RecordView` takes the `AppModel`, reads engine state, and
drives the engine's controls; it no longer owns the engine or stops it on
disappear. It keeps a light permission recheck on appear.

## Grace window as a setting

`CaptureSettings` is a small `Codable` value with `startWatchingOnLaunch` and
`graceWindowSeconds`, persisted to `capture-settings.json` using the same lenient
decode and defaults pattern as `SummarizationSettings`. The grace window is
clamped to 30 to 180 seconds on decode and on set: the floor keeps a quick
mid-meeting reconnect inside one transcript, the ceiling bounds how long a
finished meeting waits before finalizing.

`CaptureSettingsModel` (`@MainActor @Observable`) loads and persists the value
and exposes an `onGraceWindowChange` callback. `AppModel.start()` sets that
callback to `engine.setGraceWindow`, so changing the stepper in Settings updates
the live session coordinator without a relaunch. `SessionCoordinator.graceWindow`
becomes a `var` so the engine can update it on the value-type coordinator without
disturbing an active session (only the finalize timing changes).

The Settings model instance is created once in `AppModel` and passed to
`SettingsView`, so the section the user edits is the same instance the engine
observes.
