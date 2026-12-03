# PIADashboard

The Dashboard feature. Targets iOS 15 and tvOS 17.

- `UseCases/` — connection and selected-server use cases, used by the tvOS dashboard.
- `Dashboard/` — the iOS dashboard screen in SwiftUI (`DashboardView`), not wired into the app yet; `DashboardViewController` is still the dashboard.
- `Tiles/` — the iOS dashboard tiles in SwiftUI (iOS only, wrapped in `#if os(iOS)`). They replace the UIKit tiles and xibs in `PIA VPN/Core/Tiles` and `PIA VPN/UI/Tiles`, which stay in use until the SwiftUI dashboard is wired into the app.

## Dashboard

`DashboardView` lists the tiles in a `List`: the fixed tile on top, then the tiles the user chose, in their order. Edit puts the list in edit mode: every tile shows its show/hide button, and the list its reorder control; Done goes back. Order and visibility are saved through `TileProvider` (`Dashboard.Dependencies.live(tileProvider:feedback:emit:)`).

- **Adding a migrated tile**: replace its placeholder in `Dashboard/UI/DashboardTileContent.swift`. Nothing else in the dashboard changes.
- **Fixed tile**: only Feedback for now (`Dashboard.FixedTile`). It hides while editing and follows `.PIAUpdateFixedTiles`. The promo banner and messages join later, with the priority promo > messages > feedback.
- **Not there yet**: the header and connect button, the menu button, the promo banner and messages, and wiring it into the app in place of `DashboardViewController`.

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
