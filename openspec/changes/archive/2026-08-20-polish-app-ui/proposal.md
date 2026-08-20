## Why

Steno is functionally complete, but its current SwiftUI surfaces still feel visually basic and inconsistent beside polished desktop tools such as bb and emdash.
A focused UI polish pass can improve hierarchy, scanability, feedback, and native macOS fit while preserving existing behavior, apart from the Kiro CLI timeout regression discovered during installed-app verification.

## What Changes

- Establish a restrained visual language based on native macOS materials, semantic system typography, SF Symbols, the existing Steno purple accent, and a small consistent spacing and corner-radius scale.
- Refine the app shell and sidebar so selection, branding, sizing, and surface hierarchy are clearer while preserving the two existing destinations.
- Improve the Notes surface so meeting content leads, metadata scans cleanly, and row actions no longer dominate the list.
- Unify capture and summarization status presentations across Notes, the toolbar, popovers, and the menu bar.
- Improve Settings layout, alignment, readable width, technical-value typography, and action hierarchy without changing any setting.
- Polish onboarding hierarchy, progress, transitions, and state presentation without adding or removing setup steps.
- Support system light and dark appearances, Reduce Motion, Increase Contrast, Differentiate Without Color, keyboard navigation, VoiceOver, and practical window resizing.
- Add screenshot-based visual verification for the important app states.
- Fix the installed-app Kiro CLI summarization regression found during final review by allowing long-running summary jobs a bounded 20-minute provider timeout and reporting timeouts without incorrect login guidance.

## Capabilities

### New Capabilities

- `visual-design`: Defines the shared visual language, semantic state presentation, motion, accessibility, responsive window behavior, and visual verification standards for Steno's native macOS interface.

### Modified Capabilities

- `app-shell`: Refines the existing shell, sidebar, toolbar status, menu bar presentation, and window sizing without changing navigation or app behavior.
- `notes-browser`: Refines Notes hierarchy, meeting rows, filters, section headers, empty states, and summarization feedback without changing list actions or filtering behavior.
- `summarization-settings`: Refines Settings layout and action hierarchy without changing available settings or persistence.
- `onboarding-setup`: Refines setup hierarchy, progress, transitions, and status presentation without changing the setup sequence or choices.
- `transcript-summarization`: Corrects the Kiro CLI provider deadline so valid long-running summaries are not aborted at the shared short-lived-helper timeout and timeout failures do not incorrectly imply the login is invalid.

## Impact

The change affects SwiftUI views under `Sources/StenoCore/Surfaces/`, the shell in `Sources/StenoCore/RootView.swift`, the scene tint and window configuration in `Sources/Steno/StenoApp.swift`, the Kiro CLI subprocess deadline in `Sources/StenoCore/Summarize/KiroCLIProvider.swift`, relevant tests under `Tests/StenoTests/`, and the modified capability specs.
It introduces no dependency, data migration, API change, new navigation destination, custom font, custom icon library, or forced theme.
The only functional correction is a provider-specific timeout fix for Kiro CLI summarization discovered during installed-app verification.
Historical logs include a successful 880-second summary, so Kiro receives a bounded 20-minute deadline while short-lived helpers retain the existing three-minute default.
