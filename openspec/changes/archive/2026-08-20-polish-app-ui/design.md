## Context

Steno is a native macOS 26 SwiftUI app with two main-window destinations, Notes and Settings, plus onboarding and an always-present menu bar item.
The recent Notes refresh added the current capture header, compact meeting rows, `BrandMark`, toolbar status, and menu bar presentation.
The remaining problem is not missing structure or behavior.
It is inconsistent visual hierarchy, excess emphasis on row actions, flat surfaces, uneven spacing, weak wide-window composition, and state communication that sometimes relies on small color marks.

bb demonstrates disciplined density, subdued surfaces, and contextual actions.
emdash demonstrates layered neutral surfaces, strong state presentation, and consistent panel separation.
Steno will translate those qualities into native SwiftUI rather than copy their Electron chrome, developer-tool complexity, forced dark styling, or custom web controls.

The change must preserve all capture, summarization, storage, settings, onboarding, navigation, menu bar, and file-opening behavior.
The app has no UI framework dependency or asset catalog, and the macOS target already provides the semantic colors, typography, SF Symbols, materials, accessibility environment values, and standard controls needed for this work.

## Goals / Non-Goals

**Goals:**

- Give Steno a coherent, restrained visual language built from native macOS primitives and its existing purple identity.
- Make meeting content and capture state easier to scan than controls and decorative chrome.
- Keep status, action hierarchy, spacing, typography, and icon treatment consistent across the main window, onboarding, popovers, and menu bar.
- Work cleanly in system light and dark appearances, at practical window sizes, and with macOS accessibility display and motion preferences.
- Leave an explicit visual verification matrix so polish is reviewed in the installed app rather than inferred from compilation alone.

**Non-Goals:**

- No new feature, setting, navigation destination, data field, capture control, transcript viewer, note editor, dashboard, or statistic.
- No custom font, icon package, UI framework, theme selector, forced appearance, or dependency.
- No capture, storage, file-opening, provider selection, authentication, or summary-content behavior change beyond correcting the Kiro CLI process deadline that currently aborts valid long-running summaries.
- No wholesale imitation of bb or emdash, card-heavy redesign, glass effect, decorative gradient, or page-load choreography.

## Decisions

### Decision: Translate reference qualities through native macOS controls

Keep `NavigationSplitView`, `List`, `Form`, `TabView`, `Picker`, `ContentUnavailableView`, popovers, standard button styles, system materials, SF Symbols, and semantic colors.
Use bb as the reference for density and contextual action priority, and emdash as the reference for surface layering and state clarity.
Do not reproduce their custom title bars, multi-pane developer layouts, web hover mechanics, hidden scrollbars, or fixed dark themes.

A custom component library was considered and rejected.
The app has too few surfaces to justify one, and a parallel control vocabulary would make a native macOS app less familiar.

### Decision: Use one restrained visual language, not a theme system

The app follows the system appearance.
The existing Steno purple is the sole brand accent and is reserved for identity, current selection, primary actions, and summary-ready emphasis.
Green, red, and orange retain semantic meaning for watching or success, recording or destructive action, and warning or missing permission.
Every semantic color is paired with text or an SF Symbol.

Use system semantic typography throughout.
Meeting titles and important status labels use medium or semibold weight, metadata and help text use secondary styles, and timers, durations, endpoints, profiles, and model identifiers use monospaced digits or the monospaced system design where appropriate.

Use a small spacing rhythm of 4, 8, 12, 16, and 24 points and corner radii of approximately 6 to 8 points for compact surfaces.
Do not add a token framework.
If three or more surfaces need the same nonsemantic value, place only that repeated value in a small private style namespace rather than creating generalized components.

### Decision: Preserve the information architecture and strengthen hierarchy in place

The shell remains a two-item sidebar and detail pane.
Add a compact branded sidebar header, clearer selected-row treatment, a practical sidebar width, and sensible minimum window size.
The main window remains native and follows standard toolbar behavior.

Notes remains one grouped `List` with search and the existing time-window filter.
Restyle each meeting row so the title leads, metadata forms one quiet line, and one contextual primary action remains easy to reach.
Secondary actions may recede until hover or keyboard focus, but must also remain available through a native context menu and accessibility actions.
Long titles yield space before metadata and controls disappear.

The capture header remains the visual anchor at the top of Notes.
Summarization feedback moves into the same upper status region so app activity is not detached at the bottom of the window.
This is presentation-only and keeps the same coordinator status and actions.

Settings retains its three categories and every existing field.
Replace the top tab strip with a compact category rail inspired by bb's focused Settings navigation.
When Settings is active, the category rail replaces Steno's normal app-navigation sidebar and provides a Back to Notes action, avoiding a nested three-column layout while keeping native controls.
The selected category opens in one centered content column with a readable maximum width, consistent section rhythm, technical-value typography, and clearer primary, secondary, reset, and destructive action styling.

Onboarding retains its fixed sequence and state bindings.
The generic header icon becomes the Steno mark, progress becomes visible, footer controls stay positionally stable, and step changes receive a short motion transition when Reduce Motion is off.

### Decision: Motion communicates live state and navigation only

Use motion only for capture activity, summarization progress, hover or press feedback, popover presentation supplied by the platform, and onboarding step changes.
Transitions should generally complete in 150 to 220 milliseconds with a non-bouncing ease-out curve.
Do not animate layout dimensions.

Read `accessibilityReduceMotion` from the environment.
When it is enabled, the capture indicator remains visible but does not continuously pulse, and onboarding step changes use no spatial movement.

### Decision: Accessibility state is part of the visual contract

Status cannot depend on color alone.
Watching, recording, permission-needed, inactive, summarizing, success, failure, skipped, and not-configured states each expose a meaningful icon and label.
Icon-only controls receive labels and help.
Hover-revealed controls must also appear or remain operable through keyboard focus, VoiceOver, accessibility actions, and a native context menu.
System focus rings and control behavior remain intact.

The implementation must be checked with Increase Contrast, Differentiate Without Color, Reduce Motion, keyboard-only navigation, and VoiceOver.
No custom contrast mode or accessibility preference storage is introduced.

### Decision: Kiro CLI summaries use a provider-specific bounded timeout

Installed-app verification exposed that the shared 180-second subprocess timeout aborts valid Kiro CLI summarizations.
Durable logs show successful summaries taking 266 seconds and 880 seconds, while the repeatedly failing transcript is 175 KB and always stops at the 180-second boundary.
The exact non-interactive Kiro command succeeds from Steno's working directory, confirming authentication is healthy.

Keep the shared three-minute default for short-lived subprocesses such as AWS credential helpers, but pass a 20-minute timeout for Kiro CLI summary generation.
This remains bounded while covering the longest routinely observed valid run with margin.
A timeout SHALL report that Kiro took too long, not suggest login; login guidance remains appropriate only for launch or nonzero-exit failures.

### Decision: Visual verification uses an installed bundle and a fixed state matrix

Compilation and unit tests cannot establish visual quality.
Before implementation, capture reference screenshots of the current installed app where practical.
After implementation, capture the same window sizes and states in light and dark appearance.

The matrix covers Notes with meetings, Notes empty, no search results, empty time window, watching, recording, permission-needed, not-watching, summarizing, success, failure, not-configured, all Settings tabs, every onboarding step, and the menu bar panel.
Verify minimum and expanded window sizes with long realistic meeting titles and provider values.
The installed bundle is required because Accessibility and menu bar behavior belong to the bundle rather than a bare Swift executable.

## Risks / Trade-offs

- [Contextual actions become hard to discover] -> Keep one primary row action visible and duplicate secondary actions in a native context menu and accessibility actions.
- [A branded sidebar can feel non-native] -> Keep it compact, use standard materials and typography, and avoid custom title-bar chrome.
- [Visual constants drift across files] -> Prefer SwiftUI semantic values and extract only values that are actually repeated across at least three surfaces.
- [A minimum window size excludes compact layouts] -> Set the minimum from the narrowest layout that preserves title, metadata, and essential actions, then verify it manually rather than choosing an arbitrary large size.
- [Animation distracts during meetings] -> Restrict motion to state communication, keep it short and subtle, and honor Reduce Motion.
- [A Kiro summary still exceeds 20 minutes] -> Keep the process bounded and report an accurate retry message; revisit only with observed valid runtimes above the new ceiling.
- [Presentation edits accidentally change behavior] -> Keep existing model methods and action closures intact, with the documented Kiro timeout correction as the sole behavior exception, and run the full suite after each phase.
- [Screenshot review becomes subjective] -> Use identical state, appearance, content, and window-size pairs, then check the explicit hierarchy, clipping, state, contrast, and accessibility criteria from the specs.

## Migration Plan

This is a presentation-only change with no data migration or feature flag.
Implement it in shell, Notes, status, Settings, and onboarding phases so each phase remains buildable and reviewable.
Run the full build and test suite after each phase.
Rebuild, sign, and reinstall `dist/Steno.app`, then complete the visual verification matrix before archiving the change.
Rollback is a normal source revert because no persisted data or configuration changes.

## Open Questions

None.
The restrained native direction, preserved information architecture, visual-only boundary, and reference interpretation are fixed by this design.

## Notes moved from STATUS.md (2026-12-04)

Verified: the 175 KB transcript that failed at 180 seconds completed through the signed installed app in 263 seconds and wrote its note.
