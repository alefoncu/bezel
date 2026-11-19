# Bezel widgets

Three widgets (Collection, Today's Watch, Next Service) read a small summary the app writes to a shared
App Group container (`Shared/WidgetSnapshot.swift`, written by `WidgetSnapshotWriter`). The summary leaves
out values while Hide Values is on.

They are **off by default** because the App Group entitlement only works when the app is signed with a
development team, and this project signs ad-hoc. Without the entitlement the app simply writes nothing.

To turn them on:

1. In `project.yml`, set `DEVELOPMENT_TEAM` and change `CODE_SIGN_IDENTITY` to `Apple Development`.
2. Add `com.apple.security.application-groups: [group.com.chronocomparador.app]` to the entitlements
   properties of both `Bezel` and `BezelWidgets` (the group id may need your team prefix on macOS).
3. Under `Bezel`, add `dependencies: [{ target: BezelWidgets, embed: true }]`.
4. Run `xcodegen generate`, build, then add the widgets from Edit Widgets.
