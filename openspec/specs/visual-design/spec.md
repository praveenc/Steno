# visual-design Specification

## Purpose
The visual-design capability defines Steno's visual language across the main window, onboarding, popovers, and the menu bar.
It requires native macOS surfaces, system typography, SF Symbols, and the Steno purple accent, with semantic state colors, purposeful motion, accessible interaction states, and enough contrast in both light and dark appearance.
It also requires that visual changes are checked in the installed app, not only in previews.
## Requirements
### Requirement: Native visual language
Steno SHALL use native macOS semantic surfaces, system typography, standard controls, SF Symbols, and the existing Steno purple accent to present a coherent visual language across the main window, onboarding, popovers, and menu bar.
The app SHALL follow the system light or dark appearance and SHALL NOT require a custom font, icon library, UI framework, forced appearance, or theme selector.

#### Scenario: System appearance changes
- **WHEN** macOS changes between light and dark appearance
- **THEN** Steno's surfaces, text, separators, controls, and state indicators remain legible and visually coherent using the active system appearance

#### Scenario: Visual language remains native
- **WHEN** the user moves among Notes, Settings, onboarding, a status popover, and the menu bar panel
- **THEN** those surfaces use a consistent system typography, icon, spacing, corner-radius, and action hierarchy without replacing standard macOS controls

### Requirement: Semantic state presentation
Every capture and summarization state shown by Steno SHALL be communicated with a meaningful text label and icon in addition to any semantic color.
Purple SHALL be reserved for Steno identity, current selection, primary action, and summary-ready emphasis, while green, red, and orange SHALL retain their established success or watching, recording or destructive, and warning meanings.

#### Scenario: Color is unavailable as a cue
- **WHEN** the user enables Differentiate Without Color or cannot distinguish a state color
- **THEN** the state's icon and text still identify watching, recording, permission-needed, inactive, summarizing, success, failure, skipped, or not-configured status

#### Scenario: Semantic colors are used
- **WHEN** Steno presents brand selection, recording, success, warning, or destructive action
- **THEN** the color matches the defined semantic role and inactive content does not receive saturated emphasis

### Requirement: Purposeful motion
Steno SHALL limit interface animation to live-state feedback, progress, direct interaction feedback, and onboarding step changes.
Motion SHALL be short and non-bouncing, SHALL NOT animate layout dimensions, and SHALL stop continuous pulsing or spatial step movement when the macOS Reduce Motion preference is enabled.

#### Scenario: Standard motion preference
- **WHEN** Reduce Motion is disabled and a live state or onboarding step changes
- **THEN** Steno may use a subtle state transition that completes without bounce or decorative choreography

#### Scenario: Reduced motion preference
- **WHEN** Reduce Motion is enabled
- **THEN** capture status remains visible without continuous pulsing and onboarding changes without spatial movement

### Requirement: Accessible interaction states
Every interactive visual control SHALL preserve a visible keyboard focus state and an accessible name.
Any action that recedes until pointer hover SHALL also remain available through keyboard focus and VoiceOver, and list-row secondary actions SHALL be available from a native context menu or accessibility action.

#### Scenario: Keyboard-only use
- **WHEN** the user navigates Steno without a pointer
- **THEN** every available action can receive visible focus and be activated without requiring hover

#### Scenario: VoiceOver use
- **WHEN** VoiceOver reads an icon-only action or semantic status
- **THEN** it announces a meaningful action or state rather than only the symbol name or color

### Requirement: Practical window adaptation
The main Steno window SHALL define a minimum size at which navigation, meeting titles, metadata, essential actions, and Settings controls remain usable without overlap or clipping.
At larger window sizes, form content SHALL retain a readable line length and list content SHALL use the available space without stretching controls into visually disconnected groups.

#### Scenario: Window reaches its minimum size
- **WHEN** the user reduces the main window to its supported minimum
- **THEN** navigation remains operable, essential content remains visible, and controls do not overlap or clip

#### Scenario: Window expands
- **WHEN** the user expands the main window substantially
- **THEN** Settings retains a readable content width and Notes preserves a clear relationship among title, metadata, and actions

### Requirement: Installed-app visual verification
The UI polish SHALL be verified in the rebuilt and installed Steno app using matching before-and-after states in system light and dark appearances.
The verification set SHALL cover populated, empty, filtered, active, success, failure, permission, Settings, onboarding, menu bar, minimum-window, expanded-window, and long-content states.

#### Scenario: Final visual review
- **WHEN** implementation and automated tests are complete
- **THEN** the installed app is reviewed against the visual verification set with no unexplained clipping, overlap, missing state, inaccessible action, or appearance-specific contrast problem

### Requirement: Accent contrast in both appearances
Text and symbols drawn in the Steno purple SHALL reach at least 4.5:1 contrast against the window background in both light and dark appearance, so the purple adapts to the appearance rather than using one fixed value.
The Steno brand mark SHALL keep its fixed icon colors in both appearances.

#### Scenario: Purple text in light appearance
- **WHEN** Steno shows purple link or label text on a light window background
- **THEN** its contrast against that background is at least 4.5:1

#### Scenario: Purple text in dark appearance
- **WHEN** Steno shows purple link or label text on a dark window background
- **THEN** its contrast against that background is at least 4.5:1

#### Scenario: Brand mark keeps its colors
- **WHEN** the appearance changes between light and dark
- **THEN** the Steno brand mark is drawn with the same colors as the app icon

