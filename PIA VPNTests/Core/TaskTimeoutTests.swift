//
//  TaskTimeoutTests.swift
//  PIA VPNTests
//
//  Copyright © 2026 Private Internet Access Inc. All rights reserved.
//

import Foundation
import Testing

@testable import PIA_VPN

@Suite("Task.value(within:)")
struct TaskTimeoutTests {
    @Test("A task that finishes in time gives its value")
    func returnsTheValue() async {
        let task = Task { "value" }

        #expect(await task.value(within: 5) == "value")
    }

    @Test("A slow task times out to nil and keeps running, so its value can still be read")
    func timesOutWithoutCancelling() async {
        let gate = AsyncStream<Void>.makeStream()
        let task = Task {
            for await _ in gate.stream {}
            return "late value"
        }

        #expect(await task.value(within: 0.05) == nil)
        #expect(!task.isCancelled)

        gate.continuation.finish()
        #expect(await task.value == "late value")
    }
}
