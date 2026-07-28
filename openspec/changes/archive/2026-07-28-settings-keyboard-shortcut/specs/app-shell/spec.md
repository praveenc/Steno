## ADDED Requirements

### Requirement: Standard Settings keyboard shortcut
Steno SHALL provide the standard macOS application Settings menu item bound to the Command+, shortcut. Invoking it SHALL select the in-window Settings surface in the main window, rather than opening a separate settings window.

#### Scenario: Command+, selects Settings
- **WHEN** the user presses Command+, while the main window is active and any surface is shown
- **THEN** the main content area displays the Settings surface

#### Scenario: Settings menu item is present
- **WHEN** the user opens the application menu
- **THEN** a "Settings…" item is shown in its conventional place with the Command+, shortcut
