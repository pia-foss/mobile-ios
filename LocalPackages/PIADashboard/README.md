# PIADashboard

The Dashboard feature. Targets iOS 15 and tvOS 17.

- `UseCases/` — connection and selected-server use cases, used by the tvOS dashboard.
- `Dashboard/` — the iOS dashboard screen in SwiftUI (`DashboardView`), the app's dashboard.
- `Tiles/` — the iOS dashboard tiles in SwiftUI (iOS only, wrapped in `#if os(iOS)`).

## Dashboard

`DashboardView` lists the tiles in a `List`: the fixed tile on top, then the tiles the user chose, in their order. Edit puts the list in edit mode: every tile shows its show/hide button, and the list its reorder control; Done goes back. Order and visibility are saved through `TileProvider`. The app creates the view as `DashboardView(dependencies: .live(...))`, as with the other feature packages; the tiles' `live` stay internal, since only `Dashboard.Dependencies.live` builds them. The host gets `Dashboard.Output` through `emit`: the region list, the promo offer's details, a quick setting's banner, `.showAddEmail` when the account has no email, and `.showLogin` once the account logs out.

- **Adding a migrated tile**: replace its placeholder in `Dashboard/UI/DashboardTileContent.swift`. A tile with no outputs, which builds its dependencies from `Client` (Connection, IP), needs nothing else.
- **A tile with outputs, or with dependencies only the app has** (Favorite Servers, Quick Connect): `Dashboard.Dependencies` gets a factory for the tile's dependencies, which takes the tile's `emit`; `DashboardView` passes one that sends `Dashboard.Action.<tile>(Output)`; the reducer handles it (a picked server connects) or turns it into a `Dashboard.Output` for the host. The app's own objects (the shared favorites use case, the dedicated IP addresses) come in as parameters of `Dashboard.Dependencies.live`.
- **Fixed tile** (`Dashboard.FixedTile`): the promo offer banner, an in-app message or Feedback, whichever is due first in that order. It hides while editing and follows `.PIAUpdateFixedTiles`.
- **Connect button**: `ConnectionButton` (`Dashboard/UI/`), 150 pt, with a colour per status, a pressed look and a ring animation (`ConnectionButtonRing` holds the timings). A plain view: `DashboardView` gives it `State.connectionButtonStatus` and sends `.connectButtonTapped`.
- **Layout** (`Dashboard.Layout`): the connect button sits above the tiles, 250 pt tall and shrinking to 180 pt below 680 pt of usable height; beside them (250 pt wide) in a compact height such as iPhone landscape; and on its own page when a foldable iPhone is folded like a book (iOS 27.1+, `reservedRegions`). Editing hides it in every layout. The menu button is hidden while editing too, as in UIKit.
- **Wide screens**: in a regular width (iPad, Mac), the list keeps to the readable width and stays centred with `readableContentGuide`; `readableContentInset(_:)` reads it from a UIKit view, since SwiftUI has no readable width.
- **Alerts**: `DashboardView` shows the store's alerts (see Connection below).
- **Status header**: the header is the host's navigation bar. `Dashboard.HeaderStyle` holds the title (with the time connected), its font and colour, the bar's gradient and the status bar style; `DashboardView` passes it to `onHeaderChange` whenever it changes, every second while connected, and the host paints its bar with it.
- **In the app**: `DashboardCoordinator` (ADR-0007) creates `DashboardView` with its live dependencies and hosts it in `DashboardHostingController`, which only does what needs UIKit (the navigation bar header, the status bar, the loading spinner). The menu button is in `DashboardView`'s toolbar and reaches the coordinator as `.toggleMenu`. The coordinator also asks for notification permission each time the dashboard appears (`NotificationPermission`). The coordinator decides what every output opens, implements `DashboardRouting` for the side menu, shortcuts and messages, and reports logging out to `RootCoordinator`.
- **Tech debt**: the package depends on `PIAFavorites` (the favorites use case, its Keychain store and `Server.favoriteKey`), which ADR-0003 rules out between feature packages; it should move to `PIALibrary`, or come in as injected closures. `PIARegionList` has the same dependency.
- **Theme and unauthorized**: the hosting controller reloads `Theme` on `.PIAThemeShouldChange` for the older UIKit screens, and the coordinator shows the "unauthorized" note on the login screen after a forced logout.

## Connection

The store owns everything around the VPN connection (`Dashboard+Connection.swift`, `Dashboard+ConnectionReducer.swift`); the view only draws it.

- **Status**: `State.connection` follows `.PIADaemonsDidUpdateVPNStatus` and the app becoming active, and ignores both while logged out. `State.header` and `State.connectionButtonStatus` say what to draw; `.unknown` keeps the last known status. The trusted network is read only while disconnected, and the start time only while connected.
- **Timer**: a one-second tick stream runs while connected and refreshes `connection.now` and `connectedSince`, so the "Protected" time restarts when a new server is picked.
- **Connect button** (`.connectButtonTapped`): connects from disconnected, otherwise disconnects (which also cancels an attempt). It goes by the VPN's own status, not the last one shown, so a quick second tap disconnects. Usage and the account refresh right away, and usage again 5 s after connecting, 1 s after disconnecting.
- **Servers** (`.serverSelected`, also what Favorite Servers and Quick Connect send, and the host's region list through `AppConnection.serverSelections`): disconnected connects right away; connected leaves the selected server alone, and asks first when "Show reconnect notifications" is on.
- **Alerts** live in `State.alert` and resolve through `.alertConfirmed(Alert)` / `.alertDismissed`: Automation keeping the VPN off on a trusted network, changing location, and reconnecting after a setting changed while connected (`.PIAQuickSettingsHaveChanged`, `.PIASettingsHaveChanged`; disconnected, the profile is saved again and the connection read again, as Automation may have changed). The kill switch alerts belong to the Quick Settings tile.
- **Widget, Live Activity and tiles** hear about every status update, so coming back to the app restores a Live Activity the system ended: the store posts `.PIAServerHasBeenUpdated`, `.PIAVPNUsageUpdate` and `.PIADaemonsDidUpdateConnectivity` for the tiles, updates the widget and the Live Activity, and saves the widget's connection details when the tunnel reports them. Logging out resets the widget, ends the Live Activity and asks the host for the login screen (`.showLogin`).
- **From the app**: the widget, Live Activity, trusted network, selected server, account check, rating manager, status bar style and "No internet" banner live in the app target, so the app passes them in as `Dashboard.Widgets` and `Dashboard.AppConnection`.
- **Add email**: `.showAddEmail` goes out on every account refresh while the account has no email; the host shows the screen once.
- **Not handled**: the "Please wait" / "Still trying" titles (`.PIADaemonsConnectingVPNStatus` is only ever posted with 0), and the `.PIAAccountLapsed` and `.PIAVPNDidFail` observers (never posted).

## Tile contract

Every tile is drawn inside `TileContainer`:

```swift
TileContainer(
    tile: .region,
    status: status,                  // .edit shows the show/hide button
    isVisible: isVisible,            // picks the show/hide icon and accessibility label
    showsDisclosure: true,           // chevron in normal mode, for tiles that open a screen
    onToggleVisibility: { ... }
) {
    RegionTileView(...)
}
```

The container owns the row: height (116 pt, 150 pt for the connection tile, self-sized for the promo banner), background, accessories (show/hide button in edit mode, chevron in normal mode) and the accessibility identifier. A tile only draws its content and never knows about edit mode, visibility or order; those belong to the dashboard (`TileProvider`).

- Use `AvailableTiles` and `TileStatus` from `PIALibrary`. Their raw values are persisted, never redefine them.
- Fixed tiles (`messages`, `feedback`, `promoOffer`) never show these accessories.
- Keep `A11y.Tiles.*Cell` as the row identifiers (`AvailableTiles.accessibilityIdentifier`); the E2E tests find tiles by them and find the show/hide button by its label. New identifiers go in `A11y.Tiles` (ADR-0015).
- Quick Connect and Favorite Servers draw their flags with `Tiles/Shared/ServerSlot.swift`.
- Colours, type and spacing come from `PIADesignSystem` (`Color.pia`, `.typography`, `PIASpacing`, `.piaShadow()`), images from `PIAAssetsMobile`, strings from `PIALocalizations`.

## Plain view or store

- **No state of its own** (Feedback): a plain `public struct` view taking closures. See `Tiles/Feedback/FeedbackTileView.swift`.
- **State, async data or observation** (Region, Quick Connect, IP, ...): a `CoreArchitecture` feature, following `PIASideMenu` and `PIADebugMenu` (ADR-0009).

```
Tiles/<Name>/Presentation/<Name>Tile.swift           enum <Name>Tile { State, Action, Output, Dependencies }
Tiles/<Name>/Presentation/<Name>Tile+Reducer.swift
Tiles/<Name>/Presentation/<Name>Tile+Live.swift      the only file that touches Client / NotificationCenter
Tiles/<Name>/Presentation/<Name>TileStore.swift
Tiles/<Name>/UI/<Name>TileView.swift                 owns the store as @StateObject; previews
Tests/PIADashboardTests/<Name>Tile*Tests.swift       Swift Testing, TestStore, a dependency spy
```

- Data the tile observes (notifications, publishers) comes in as `AsyncStream`s from `Dependencies`, started with `.stream(id:)` on `.onAppear`.
- What the tile asks the dashboard to do leaves through `Dependencies.emit(Output)`:
  - tiles that change the server (Quick Connect, Favorite Servers) emit `.selectServer(Server)`; the dashboard decides whether to connect, ask first or ignore it;
  - Region emits `.selectRegion`;
  - other outputs are named after what the user asked for (`.openPrivateBrowser`, ...).
- Don't post `NotificationCenter` notifications from the reducer; put them behind a dependency if the app still needs them.

## Tests

`PIADashboardTests` is in `TestPlans/PIA-VPN-iOS.xctestplan`. Run it with:

```bash
xcodebuild test -scheme PIADashboard -destination "platform=iOS Simulator,name=iPhone 17 Pro"
```
