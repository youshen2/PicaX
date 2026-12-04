import XCTest
@testable import PicaX

final class AsyncRequestCoalescerTests: XCTestCase {
    func testCancellingOneWaiterKeepsSharedRequestAlive() async throws {
        let coalescer = AsyncRequestCoalescer<Data>()
        let probe = CoalescerProbe()

        let first = Task {
            try await coalescer.value(for: "cover") {
                try await probe.load()
            }
        }
        let second = Task {
            try await coalescer.value(for: "cover") {
                try await probe.load()
            }
        }

        try await Task.sleep(nanoseconds: 30_000_000)
        first.cancel()

        do {
            _ = try await first.value
            XCTFail("The cancelled waiter should not receive the shared value.")
        } catch is CancellationError {
            // Expected.
        }

        let secondValue = try await second.value
        let startCount = await probe.startCount
        XCTAssertEqual(secondValue, Data("shared".utf8))
        XCTAssertEqual(startCount, 1)
    }

    func testCancelledWaiterReturnsPromptlyWhileAnotherWaiterRemainsActive() async throws {
        let coalescer = AsyncRequestCoalescer<Data>()
        let probe = SlowCoalescerProbe()

        let first = Task {
            try await coalescer.value(for: "slow-cover") {
                try await probe.load()
            }
        }
        let second = Task {
            try await coalescer.value(for: "slow-cover") {
                try await probe.load()
            }
        }

        try await Task.sleep(nanoseconds: 25_000_000)
        let cancelStart = Date()
        first.cancel()

        do {
            _ = try await first.value
            XCTFail("The cancelled waiter should throw CancellationError.")
        } catch is CancellationError {
            let elapsed = Date().timeIntervalSince(cancelStart)
            XCTAssertLessThan(elapsed, 0.25, "Cancelled waiter should exit promptly without waiting for the slow request.")
        }

        let secondValue = try await second.value
        XCTAssertEqual(secondValue, Data("slow".utf8))
    }
}

private actor SlowCoalescerProbe {
    func load() async throws -> Data {
        try await Task.sleep(nanoseconds: 450_000_000)
        return Data("slow".utf8)
    }
}

private actor CoalescerProbe {
    private(set) var startCount = 0

    func load() async throws -> Data {
        startCount += 1
        try await Task.sleep(nanoseconds: 120_000_000)
        return Data("shared".utf8)
    }
}
