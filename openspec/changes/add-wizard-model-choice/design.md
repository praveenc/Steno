# Design: model choice in the setup wizard

## Decisions

### One shared view
The model rows move out of `SettingsView` into `ModelChoiceRows` in `ProviderSettingsViews.swift`, which both surfaces use.
It owns the model draft, the Custom choice, and the model list refresh.
Alternative considered: copy the rows into the wizard; rejected because the two copies would drift.

### Settings keeps the controls
The wizard adds the model choice; Settings still offers it, so the user can change the model without running setup again.
Alternative considered: choose the provider and model only in the wizard; rejected by the owner.

### "Press Return" hint
The Custom field commits on Return.
The hint moves from the Settings section footer to a line under the field, so it shows in the wizard too.
