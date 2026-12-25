// Copyright (C) 2026 Lubos Dolezel

#if os(macOS)
import AppKit
#if OPENSWIFTUI_OPENCOMBINE
import OpenCombine
#else
import Combine
#endif
@testable import OpenSwiftUI
import OpenSwiftUICore
import Testing

@MainActor
struct AppKitOnReceiveTests {
    private final class Log {
        var shown: [Int] = []
        var received: [Int] = []
    }

    private struct Receiver: View {
        let subject: CurrentValueSubject<Int, Never>
        let log: Log
        @State private var latest = 0

        var body: some View {
            log.shown.append(latest)
            return Color.clear.onReceive(subject) {
                log.received.append($0)
                latest = $0
            }
        }
    }

    @Test
    func theFirstAndLaterValuesReachState() {
        let subject = CurrentValueSubject<Int, Never>(1)
        let log = Log()
        let frame = CGRect(x: 0, y: 0, width: 200, height: 100)
        let host = NSHostingView(rootView: Receiver(subject: subject, log: log))
        host.sizingOptions = []
        host.frame = frame
        let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer { window.close() }

        func settle(showing value: Int) {
            let end = Date(timeIntervalSinceNow: 3)
            repeat {
                host.layoutSubtreeIfNeeded()
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.02))
            } while log.shown.last != value && Date() < end
        }
        settle(showing: 1)
        #expect(log.received == [1])
        #expect(log.shown.last == 1)

        subject.send(2)
        #expect(log.received == [1, 2])
        settle(showing: 2)
        #expect(log.shown.last == 2)
    }

    private struct SwappableReceiver: View {
        let subject: CurrentValueSubject<Int, Never>
        let log: Log

        var body: some View {
            Color.clear.onReceive(subject) {
                log.received.append($0)
            }
        }
    }

    @Test
    func replacingPublisherDropsQueuedValuesFromOldPublisher() {
        let first = CurrentValueSubject<Int, Never>(1)
        let second = CurrentValueSubject<Int, Never>(2)
        let log = Log()
        let frame = CGRect(x: 0, y: 0, width: 200, height: 100)
        let host = NSHostingView(rootView: SwappableReceiver(subject: first, log: log))
        host.sizingOptions = []
        host.frame = frame
        let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer { window.close() }

        Update.ensure {
            host.layoutSubtreeIfNeeded()
            host.rootView = SwappableReceiver(subject: second, log: log)
            host.layoutSubtreeIfNeeded()
        }
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
        #expect(log.received == [2])
    }
}
#endif
