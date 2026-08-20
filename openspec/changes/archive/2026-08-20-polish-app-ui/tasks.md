## 1. Visual Baseline and Boundaries

- [ ] 1.1 Build and install the current signed app bundle, then capture baseline screenshots for populated Notes, empty Notes, search miss, empty time window, each capture and summarization state that can be reproduced safely, all Settings tabs, every onboarding step, and the menu bar panel in light and dark appearances.
- [x] 1.2 Record the baseline window dimensions and realistic long-content fixtures used for comparison, including a long meeting title, endpoint, model identifier, and vault path.
- [x] 1.3 Confirm before editing that no task requires a model, storage, capture, summarization, navigation, or workflow change; stop and revise the OpenSpec artifacts if one does.

## 2. Native Visual Language and Shell

- [x] 2.1 Apply the existing Steno purple consistently as the app tint while preserving semantic system colors and system light and dark appearance.
- [x] 2.2 Add a compact native sidebar identity treatment using `BrandMark` and Steno, refine selected-row emphasis, and set a consistent practical sidebar width in `RootView` without adding navigation destinations.
- [x] 2.3 Define and verify a main-window minimum size that keeps navigation, meeting content, metadata, and essential controls usable without clipping.
- [x] 2.4 Reuse semantic SwiftUI typography, materials, SF Symbols, and a small 4/8/12/16/24 spacing rhythm; extract only a value repeated across at least three surfaces and do not introduce a component or theme framework.
- [x] 2.5 Build and run the full test suite after the shell changes.

## 3. Notes Hierarchy and Actions

- [x] 3.1 Restyle `NoteRowView` so the meeting title leads, metadata forms a quiet secondary group, summary state uses an icon or label in addition to color, and long titles truncate before fixed metadata and essential controls overlap.
- [x] 3.2 Keep one state-appropriate primary row action visible, visually subordinate the existing secondary actions, and expose every action through pointer, keyboard focus, VoiceOver, and a native context menu or accessibility action.
- [x] 3.3 Refine the count and time-window bar plus weekly headers into one compact, consistently aligned hierarchy without changing filtering, search, grouping, ordering, or counts.
- [x] 3.4 Polish the no-meetings, search-miss, and empty-time-window states with distinct concise copy and symbols; keep `BrandMark` in the no-meetings state without its decorative shadow.
- [x] 3.5 Add or update the smallest pure view-state tests needed to protect summary-state labels, primary-action selection, and accessibility labels without snapshot-testing SwiftUI layout.
- [x] 3.6 Build and run the full test suite after the Notes changes.

## 4. Capture and Summarization Status

- [x] 4.1 Restyle the Notes capture header, toolbar indicator, detail popover, and menu bar header around the existing `CapturePillState` so every state shares consistent labels, symbols, typography, and semantic colors.
- [x] 4.2 Make watching neutral, recording and permission-needed states subtly tinted, and all states understandable without color alone; do not add a manual capture-start action.
- [x] 4.3 Move non-idle `SummarizationStatusView` feedback from the detached bottom bar into the upper Notes status region while preserving every current outcome, reason, progress indicator, and open-summary action.
- [x] 4.4 Replace continuous opacity flicker with restrained live-state feedback and suppress continuous pulse when `accessibilityReduceMotion` is enabled.
- [x] 4.5 Keep status-region dimensions stable enough that activity changes do not unpredictably move meeting rows.
- [x] 4.6 Extend existing pure capture-state and timing tests only where state labels, symbols, or reduced-motion presentation helpers change, then run the full build and test suite.

## 5. Settings Composition

- [x] 5.1 Give each existing Settings tab a clear title and concise description while preserving General, AI Provider, and Advanced and every current control.
- [x] 5.2 Constrain each form to a readable maximum width with consistent margins, section rhythm, label alignment, helper text, and related-action grouping at minimum and expanded window sizes.
- [x] 5.3 Use monospaced system treatment for model identifiers, endpoints, profiles, and other technical values where it improves scanning.
- [x] 5.4 Apply consistent native emphasis to primary, secondary, reset, reveal, and destructive actions, including a destructive treatment for Remove Key, without changing any action behavior.
- [x] 5.5 Build and run the full test suite after the Settings changes.
- [x] 5.6 Replace the top Settings tabs with a compact sidebar containing Back to Notes, General, AI Provider, and Advanced while preserving every control and avoiding nested navigation rails.
- [x] 5.7 Keep the selected category in one centered, readable content column and verify selected, hover, keyboard-focus, minimum-window, and wide-window states.
- [x] 5.8 Add a small pure test for the category order and labels, then build, run the full suite, reinstall, and visually compare Settings.

## 6. Onboarding and Menu Bar Polish

- [x] 6.1 Replace the onboarding sparkles identity with `BrandMark`, add visible five-step progress, and keep the content frame and footer navigation stable through every existing step.
- [x] 6.2 Add a short non-bouncing opacity and horizontal step transition when Reduce Motion is off and remove spatial motion when it is on.
- [x] 6.3 Ensure permission, provider, destination, warning, and completion states use both meaningful text and an SF Symbol without changing setup choices or sequence.
- [x] 6.4 Align menu bar status and action typography, symbol sizing, row height, separators, hover, focus, and disabled treatment with the main window while preserving every menu action.
- [x] 6.5 Build and run the full test suite after onboarding and menu bar changes.

## 6A. Kiro CLI Summarization Reliability

- [x] 6A.1 Give Kiro CLI summary generation a bounded 20-minute timeout while retaining the shared three-minute default for credential helpers.
- [x] 6A.2 Report Kiro CLI timeouts as retryable timeout failures without incorrect login guidance, add the smallest regression test, and run the full build and test suite.

## 7. Accessibility and Responsive Verification

- [ ] 7.1 Verify every icon-only control has a meaningful accessibility label and help, every semantic state has text and an icon, and every interactive control retains a visible keyboard focus state.
- [ ] 7.2 Verify hover-revealed actions remain operable with keyboard navigation, VoiceOver, native context menus, and accessibility actions.
- [ ] 7.3 Verify system light and dark appearances, Increase Contrast, Differentiate Without Color, Reduce Motion, keyboard-only navigation, and VoiceOver across Notes, Settings, onboarding, status popovers, and the menu bar panel.
- [ ] 7.4 Verify minimum and expanded window sizes with baseline and long-content fixtures, fixing all clipping, overlap, ambiguous hierarchy, and disconnected control groups without changing behavior.

## 8. Final Installed-App Review

- [x] 8.1 Run `swift build` and `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test` on the host with no failures.
- [x] 8.2 Run `openspec validate polish-app-ui --strict` with no errors.
- [x] 8.3 Rebuild, sign, and reinstall `dist/Steno.app` using `Scripts/bundle.sh`, preserving the existing Accessibility setup procedure.
- [ ] 8.4 Capture after screenshots matching every reproducible baseline state, appearance, content fixture, and window size, then compare hierarchy, density, alignment, state clarity, contrast, clipping, and action discoverability.
- [x] 8.5 Confirm the final diff contains no dependency, custom font, icon library, theme selector, forced appearance, new feature, new navigation destination, model change, storage change, capture change, or summarization behavior change beyond the documented Kiro CLI timeout correction.
