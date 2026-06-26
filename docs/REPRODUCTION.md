# Reproduction notes

These notes describe the failure mode this app was created to work around.

## User-visible symptom

1. Install the official ZeroTier macOS app.
2. Launch `ZeroTier.app`.
3. No normal app window appears.
4. The user cannot find a ZeroTier icon in the menu bar, so it is unclear whether ZeroTier is connected.

This is confusing because the official macOS app is menu-only by design. If its menu bar item is hidden, clipped, or not rendered, there is no ordinary app window to discover.

## Diagnostics that distinguish daemon health from UI visibility

```sh
pgrep -fl zerotier-one
/usr/local/bin/zerotier-cli status
/usr/local/bin/zerotier-cli listnetworks
```

If the CLI returns a node ID and version, the ZeroTier service is alive even if the official app UI is not discoverable.

## macOS menu-bar checks

- In System Settings, make sure third-party menu bar items are allowed.
- If using mirrored displays, remember that the apparent empty area on the external display may not match the internal display's effective menu-bar safe area.
- Hide or reorder less important menu bar items temporarily.
- Hold Command and drag the ZeroTier item leftward if it appears.

## What ZeroTier Status changes

ZeroTier Status avoids the official DesktopUI stack and uses SwiftUI `MenuBarExtra` with a compact icon-only label. It reads status from:

```sh
zerotier-cli -j status
zerotier-cli -j listnetworks
```

It sends join requests with:

```sh
zerotier-cli join <network-id>
```

It does not modify the ZeroTier daemon, controller, or network configuration format.

