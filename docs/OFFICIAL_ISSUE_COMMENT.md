# Upstream issue comment draft

The following can be pasted into a related ZeroTier upstream issue or adapted into a new report.

```md
I hit what appears to be the same macOS menu-bar visibility failure mode.

Environment:

- macOS 26.x
- ZeroTier.app 1.16.x
- `zerotier-one` daemon running
- `zerotier-cli status` returns a valid node status
- official app is `LSUIElement=YES`, so it has no normal window fallback

Symptom:

- Launching `/Applications/ZeroTier.app` appears to do nothing.
- The daemon is active and the CLI works.
- No ZeroTier item is visibly clickable in the menu bar.
- On a mirrored/crowded menu bar setup, macOS ControlCenter appeared to host the app's status item and report it as visible/requesting visibility, but the item was effectively clipped out of the visible menu bar area.

Observed workaround:

- Reducing menu-bar crowding or reordering items with Command-drag can make the item visible again.
- The app should probably not rely on a single status item as the only discoverable UI surface on newer macOS versions.

Community workaround:

- I built a small SwiftUI `MenuBarExtra` companion app that talks to the already-installed ZeroTier service through `zerotier-cli`.
- It shows status, joined networks, assigned addresses, TCP fallback state, and provides a simple “join network” action.
- It does not replace `zerotier-one`; it is only a visibility/workaround UI for users who cannot see the official tray item.

Suggested upstream direction:

1. Add a defensive fallback if the status-item button has no visible width/image.
2. Prefer loading the status icon through a bundled resource URL and explicitly mark it as a template image, rather than relying only on `NSImage.imageNamed`.
3. Consider a very small fallback window or diagnostic alert when launched manually and no visible menu item can be presented.
4. Document the macOS Menu Bar settings and Command-drag reordering workaround for affected users.
```

