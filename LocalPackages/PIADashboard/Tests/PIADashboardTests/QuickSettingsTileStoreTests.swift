//
//  QuickSettingsTileStoreTests.swift
//  PIADashboardTests
//
//  Copyright © 2026 Private Internet Access, Inc.
//
//  This file is part of the Private Internet Access iOS Client.
//
//  The Private Internet Access iOS Client is free software: you can redistribute it and/or
//  modify it under the terms of the GNU General Public License as published by the Free
//  Software Foundation, either version 3 of the License, or (at your option) any later version.
//
//  The Private Internet Access iOS Client is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY
//  or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more
//  details.
//
//  You should have received a copy of the GNU General Public License along with the Private
//  Internet Access iOS Client.  If not, see <https://www.gnu.org/licenses/>.
//

#if os(iOS)
    import CoreArchitecture
    import Testing

    @testable import PIADashboard

    @MainActor
    final class QuickSettingsTileDependencySpy {
        var settings = QuickSettingsTile.Settings()
        private(set) var savedSettings: [QuickSettingsTile.Settings] = []
        private(set) var browserOpenings = 0
        private(set) var emittedOutputs: [QuickSettingsTile.Output] = []

        /// Each `yield()` is one settings update. Buffered, so a test can yield before the stream effect
        /// starts listening.
        let settingsUpdates: AsyncStream<Void>.Continuation
        private let settingsUpdateStream: AsyncStream<Void>

        init() {
            (settingsUpdateStream, settingsUpdates) = AsyncStream.makeStream()
        }

        func makeDependencies() -> QuickSettingsTile.Dependencies {
            .init(
                currentSettings: { [self] in settings },
                settingsUpdates: { [settingsUpdateStream] in settingsUpdateStream },
                saveSettings: { [self] in savedSettings.append($0) },
                openBrowser: { [self] in browserOpenings += 1 },
                emit: { [self] in emittedOutputs.append($0) }
            )
        }
    }

    typealias Settings = QuickSettingsTile.Settings

    extension Settings {
        static let off = Settings()
        static let killSwitchOnly = Settings(isKillSwitchEnabled: true)
        static let both = Settings(isKillSwitchEnabled: true, isAutomationEnabled: true)
    }

    @MainActor
    struct QuickSettingsTileStoreTests {

        private let spy = QuickSettingsTileDependencySpy()

        private func makeStore(
            _ settings: Settings = .off,
            alert: QuickSettingsTile.Alert? = nil
        ) -> TestStore<QuickSettingsTile.State, QuickSettingsTile.Action> {
            TestStore(
                initial: QuickSettingsTile.State(settings: settings, alert: alert),
                reduce: QuickSettingsTile.Reducer(dependencies: spy.makeDependencies()).reduce
            )
        }

        @Test("Appearing reads the settings, then rereads them on every update")
        func appearing() async throws {
            let sut = makeStore()
            spy.settings = .killSwitchOnly

            sut.send(.onAppear)
            #expect(try #require(await sut.receive()) == .settingsChanged(.killSwitchOnly))

            spy.settings = .both
            spy.settingsUpdates.yield()
            #expect(try #require(await sut.receive()) == .settingsChanged(.both))
            spy.settingsUpdates.finish()
            await sut.finish()

            #expect(sut.state.settings == .both)
        }

        @Test(
            "Switching a setting saves it and names it to the host",
            arguments: [
                (Settings.off, QuickSettingsTile.Action.killSwitchTapped, Settings.killSwitchOnly, QuickSettingsTile.Output.killSwitchChanged(isEnabled: true)),
                (.killSwitchOnly, .killSwitchTapped, .off, .killSwitchChanged(isEnabled: false)),
                (.killSwitchOnly, .automationTapped, .both, .automationChanged(isEnabled: true)),
                (.both, .automationTapped, .killSwitchOnly, .automationChanged(isEnabled: false))
            ]
        )
        func switching(initial: Settings, action: QuickSettingsTile.Action, expected: Settings, output: QuickSettingsTile.Output) async {
            let sut = makeStore(initial)

            sut.send(action)
            await sut.finish()

            #expect(sut.state.settings == expected)
            #expect(sut.state.alert == nil)
            #expect(spy.savedSettings == [expected])
            #expect(spy.emittedOutputs == [output])
        }

        @Test(
            "A tap that would leave Automation on without the kill switch asks first",
            arguments: [
                (Settings.both, QuickSettingsTile.Action.killSwitchTapped, QuickSettingsTile.Alert.disableKillSwitch),
                (.off, .automationTapped, .automationRequiresKillSwitch)
            ]
        )
        func asking(initial: Settings, action: QuickSettingsTile.Action, alert: QuickSettingsTile.Alert) async {
            let sut = makeStore(initial)

            sut.send(action)
            await sut.finish()

            #expect(sut.state.alert == alert)
            #expect(sut.state.settings == initial)
            #expect(spy.savedSettings.isEmpty)
        }

        @Test(
            "Confirming switches the kill switch and Automation together, without a banner",
            arguments: [
                (QuickSettingsTile.Alert.disableKillSwitch, Settings.both, Settings.off),
                (.automationRequiresKillSwitch, .off, .both)
            ]
        )
        func confirming(alert: QuickSettingsTile.Alert, initial: Settings, expected: Settings) async {
            let sut = makeStore(initial, alert: alert)

            // SwiftUI may report the dismissal first.
            sut.send(.alertDismissed)
            sut.send(.alertConfirmed(alert))
            await sut.finish()

            #expect(sut.state.alert == nil)
            #expect(sut.state.settings == expected)
            #expect(spy.savedSettings == [expected])
            #expect(spy.emittedOutputs.isEmpty)
        }

        @Test("Cancelling the alert changes nothing")
        func cancelling() async {
            let sut = makeStore(.both, alert: .disableKillSwitch)

            sut.send(.alertDismissed)
            await sut.finish()

            #expect(sut.state.alert == nil)
            #expect(sut.state.settings == .both)
            #expect(spy.savedSettings.isEmpty)
        }

        @Test("Tapping the browser opens it")
        func browser() async {
            let sut = makeStore()

            sut.send(.browserTapped)
            await sut.finish()

            #expect(spy.browserOpenings == 1)
        }
    }
#endif
