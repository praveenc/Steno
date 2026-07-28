## Why

The capture status indicator lives as a pill pinned to the very bottom of the navigation
sidebar, under the Notes and Settings rows. It reads as an afterthought: the single most
time-sensitive thing the app does (am I watching? am I recording? how long?) sits in the
quietest corner of the window. The Notes surface, meanwhile, is where the user actually
looks when a meeting is captured, and it carries no capture context at all.

Three related gaps:

1. Capture status placement. The bottom-of-sidebar pill is easy to miss and gives the
   live session no prominence. The status belongs where the user's attention is: the top
   of the Notes surface, as a header that shows a pulsing "watching" icon, and, once a
   session starts, the meeting title and a running timer beside it.
2. Notes visual quality. The current list is functional but plain: tight rows, small
   status glyphs, and a bare section header. It can be made to read as a polished,
   scannable list without changing what it does.
3. The app's brand mark exists only as an icon file (`Assets/AppIcon.svg` / `.icns`) used
   for the bundle. It never appears inside the running app, so the empty state and the new
   status header look generic.

## What Changes

- Move the capture status out of the sidebar bottom and into a status header at the top of
  the Notes surface. The header shows the pulsing state icon and label while watching, and
  the active meeting's title with a live elapsed timer while recording. Clicking it opens
  the same detail popover (platform, captured line count, last saved transcript with
  Summarize and Reveal, permission controls) that the pill opened.
- Keep the status reachable from every surface. Because the header lives on Notes only, a
  compact pulsing-dot indicator is added to the window toolbar (visible on Settings too)
  that opens the same detail popover. The persistent, everywhere-visible guarantee is
  preserved; only its primary location moves.
- The indicator still offers no manual start control. It keeps the existing Stop action in
  the detail popover for an active session (an explicit user affordance that already
  exists), and adds no new start/stop surface.
- Redesign the Notes list for legibility: card-style rows with clearer title and metadata
  typography, a summary-state badge, better section headers, and a refreshed empty state.
- Draw the brand mark in SwiftUI (`BrandMark`) from the same speech-bubble-and-waveform
  shape as the app icon, and place it in the Notes empty state and the status header, so
  the app shows its own identity in-app without adding bundled image resources.

## Impact

- Affected specs: `meeting-capture` (the persistent capture status indicator requirement:
  its primary location moves from the sidebar to the Notes surface header, with a
  toolbar indicator preserving the from-every-surface guarantee).
- Affected code: `RootView` (remove the sidebar `safeAreaInset` pill, add the toolbar
  indicator), `CaptureStatusPill.swift` (extract the reusable status face and detail
  popover; add the Notes-header and toolbar presentations), `NotesView.swift` (host the
  status header, restyle rows / sections / empty state), a new `BrandMark` view. No change
  to the capture engine, the summarizer, or any persisted data. The `CapturePillState`
  derivation and `CaptureTiming` formatting are unchanged and stay unit tested.
