import BigInt
import EvmKit
import Foundation
import HsExtensions
import HsToolKit

class BalanceManager {
    weak var delegate: IBalanceManagerDelegate?

    private let storage: Eip20Storage
    private let contractAddress: Address
    private let address: Address
    private let dataProvider: IDataProvider
    private let logger: Logger?

    // Guards the two properties below. Not held while a task is cancelled or the delegate is called.
    private let lock = NSLock()
    private var syncTask: AnyTask?
    /// Identifies the latest sync; the result of a replaced one, including its cancellation error, is ignored.
    private var syncGeneration = 0

    init(storage: Eip20Storage, contractAddress: Address, address: Address, dataProvider: IDataProvider, logger: Logger? = nil) {
        self.storage = storage
        self.contractAddress = contractAddress
        self.address = address
        self.dataProvider = dataProvider
        self.logger = logger
    }

    private func save(balance: BigUInt) {
        do {
            try storage.save(balance: balance, contractAddress: contractAddress)
        } catch {
            // The fetched balance is correct, so it is reported even if it could not be cached.
            logger?.error("Can't save balance: \(type(of: error))")
        }
    }

    private func isCurrent(generation: Int) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return generation == syncGeneration
    }

    private func _sync(generation: Int) async {
        do {
            let balance = try await dataProvider.fetchBalance(contractAddress: contractAddress, address: address)

            guard isCurrent(generation: generation) else {
                return
            }

            save(balance: balance)
            delegate?.onSyncBalanceSuccess(balance: balance)
        } catch {
            guard isCurrent(generation: generation) else {
                return
            }

            delegate?.onSyncBalanceFailed(error: error)
        }
    }
}

extension BalanceManager: IBalanceManager {
    var balance: BigUInt? {
        get throws {
            try storage.balance(contractAddress: contractAddress)
        }
    }

    func sync() {
        lock.lock()
        syncGeneration += 1
        let generation = syncGeneration
        let replacedTask = syncTask
        syncTask = Task { [weak self] in await self?._sync(generation: generation) }.erased()
        lock.unlock()

        replacedTask?.cancel()
    }
}
