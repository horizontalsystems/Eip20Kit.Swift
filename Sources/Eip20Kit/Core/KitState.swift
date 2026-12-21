import BigInt
import Combine
import EvmKit
import Foundation

class KitState {
    // Guards the three properties below. Not held while a subject sends, so a subscriber may read the state.
    private let lock = NSLock()
    private var _syncState: SyncState = .syncing(progress: nil)
    private var _balance: BigUInt?
    private var isSyncStateReceived = false

    let syncStateSubject = PassthroughSubject<SyncState, Never>()
    let balanceSubject = PassthroughSubject<BigUInt, Never>()

    var syncState: SyncState {
        lock.lock()
        defer { lock.unlock() }
        return _syncState
    }

    var balance: BigUInt? {
        lock.lock()
        defer { lock.unlock() }
        return _balance
    }

    func set(syncState: SyncState) {
        lock.lock()
        isSyncStateReceived = true
        let changed = _syncState != syncState
        _syncState = syncState
        lock.unlock()

        if changed {
            syncStateSubject.send(syncState)
        }
    }

    /// Sets the state read when the kit is created, unless a newer one has been received already. Returns whether it was set.
    func setInitial(syncState: SyncState) -> Bool {
        lock.lock()
        defer { lock.unlock() }

        guard !isSyncStateReceived else {
            return false
        }

        _syncState = syncState
        return true
    }

    func set(balance: BigUInt?) {
        lock.lock()
        let changed = _balance != balance
        _balance = balance
        lock.unlock()

        if changed, let balance {
            balanceSubject.send(balance)
        }
    }
}
