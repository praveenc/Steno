## Why

Steno still exposes a Record tab with manual Start Watching and Stop controls,
and watching has to be kicked off from that tab. In practice this leaks: a
recent build shipped watching that did not resume after a late Accessibility
grant, so the app sat idle showing "Ready to record" even though the user had
just granted permission. The Record surface is also redundant now that capture
runs above the tabs: it is a whole surface whose only job is to show status the
user needs at a glance from anywhere.

The app should watch continuously with no manual start, surface that status
everywhere, and heal itself when permission is granted after launch.

## What Changes

- Remove the Record surface entirely. Notes becomes the default surface on
  launch; the sidebar lists Notes and Settings only.
- Add an always-visible capture status indicator pinned to the bottom of the
  sidebar (visible on every surface): a colored, optionally pulsing dot plus a
  short label for Watching, Recording (with the meeting title and a live
  elapsed timer), Not watching, and Grant Accessibility.
- Move the live capture detail (elapsed time, line count, last saved
  transcript, Summarize and Reveal, and the permission controls) into a small
  popover opened from the indicator, so nothing is lost with the Record tab.
- Resume watching automatically when Accessibility permission transitions to
  granted after launch, and when the user turns the launch toggle on, so a late
  grant no longer leaves the app idle. No manual Start or Stop control remains.

## Capabilities

### Modified Capabilities
- `app-shell`: the app presents two surfaces (Notes and Settings) and opens on
  Notes; the Record surface is removed.
- `meeting-capture`: capture status is a persistent indicator rather than a
  Record surface, there is no manual stop control, and watching resumes
  automatically when permission is granted after launch.

## Impact

- `Surface` drops its `record` case; `RootView` defaults to Notes and renders
  the status indicator in the sidebar footer.
- `RecordView` is retired; its permission, capturing, and last-saved views move
  into the new status indicator popover.
- `AppModel` gains `refreshAndResume()`, called on launch and whenever the app
  becomes active, to resume watching after a late permission grant.
- `CaptureSettingsModel` gains an `onStartWatchingChange` hook so toggling the
  launch setting starts or stops watching live.
- No change to the capture engine's transcript output, the summarization
  pipeline, or any on-disk artifact.
