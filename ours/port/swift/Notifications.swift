// SPDX-License-Identifier: BSD-2-Clause
// What swift-foundation's NotificationCenter messages take from Foundation's private Objective-C side.

import ObjectiveC

internal typealias _NSNotificationObserverToken = NSObject

private nonisolated(unsafe) var actorQueueKey: UInt8 = 0
private let actorQueueLock = LockedState(initialState: ())

extension NotificationCenter {
    internal func _addObserver(_ name: Notification.Name, object: Any?,
                               using block: @escaping @Sendable (Notification) -> Void) -> _NSNotificationObserverToken {
        addObserver(forName: name, object: object, queue: nil, using: block) as! NSObject
    }

    internal func _removeObserver(_ token: _NSNotificationObserverToken) {
        removeObserver(token)
    }

    internal func _getActorQueueManager() -> AnyObject {
        actorQueueLock.withLock { _ in
            if let manager = objc_getAssociatedObject(self, &actorQueueKey) {
                return manager as AnyObject
            }
            let manager = _NotificationCenterActorQueueManager()
            objc_setAssociatedObject(self, &actorQueueKey, manager, .OBJC_ASSOCIATION_RETAIN)
            return manager
        }
    }
}

// macOS logs a runtime issue to os_log; Swift's os overlay is not linked here.
internal func _NSRuntimeIssuesLog() {}

// The asynchronous sequence of one notification name.  Measured on macOS 26.7.2: the observer is there when the
// sequence is made, the newest seven notifications are kept, and a cancelled task ends the loop.
extension NotificationCenter {
    public func notifications(named name: Notification.Name, object: AnyObject? = nil) -> Notifications {
        Notifications(center: self, name: name, object: object)
    }

    public final class Notifications: AsyncSequence, @unchecked Sendable {
        public typealias Element = Notification

        private final class Queue: @unchecked Sendable {
            private let lock = NSLock()
            private var kept: [Notification] = []
            private var waiting: CheckedContinuation<Notification?, Never>?
            private var ended = false
            private let center: NotificationCenter
            private var token: NSObjectProtocol?

            init(center: NotificationCenter, name: Notification.Name, object: AnyObject?) {
                self.center = center
                token = center.addObserver(forName: name, object: object, queue: nil) { [weak self] in self?.put($0) }
            }

            deinit { if let token { center.removeObserver(token) } }

            private func put(_ note: Notification) {
                lock.lock()
                if let next = waiting {
                    waiting = nil
                    lock.unlock()
                    next.resume(returning: note)
                    return
                }
                kept.append(note)
                if kept.count > 7 { kept.removeFirst() }
                lock.unlock()
            }

            func take(_ continuation: CheckedContinuation<Notification?, Never>) {
                lock.lock()
                if !kept.isEmpty {
                    let note = kept.removeFirst()
                    lock.unlock()
                    continuation.resume(returning: note)
                } else if ended {
                    lock.unlock()
                    continuation.resume(returning: nil)
                } else {
                    waiting = continuation
                    lock.unlock()
                }
            }

            func end() {
                lock.lock()
                ended = true
                kept = []
                let next = waiting
                waiting = nil
                lock.unlock()
                next?.resume(returning: nil)
            }
        }

        private let queue: Queue

        fileprivate init(center: NotificationCenter, name: Notification.Name, object: AnyObject?) {
            queue = Queue(center: center, name: name, object: object)
        }

        public struct Iterator: AsyncIteratorProtocol {
            fileprivate let notifications: Notifications

            public mutating func next() async -> Notification? {
                let queue = notifications.queue
                return await withTaskCancellationHandler {
                    await withCheckedContinuation { queue.take($0) }
                } onCancel: {
                    queue.end()
                }
            }
        }

        public func makeAsyncIterator() -> Iterator { Iterator(notifications: self) }
    }
}

extension ComparisonResult: Codable {}
