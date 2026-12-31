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
