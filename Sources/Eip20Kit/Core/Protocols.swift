import BigInt
import Combine
import EvmKit
import Foundation

protocol IBalanceManagerDelegate: AnyObject {
    func onSyncBalanceSuccess(balance: BigUInt)
    func onSyncBalanceFailed(error: Error)
}

protocol ITransactionManager {
    var transactionsPublisher: AnyPublisher<[FullTransaction], Never> { get }

    func transactions(from hash: Data?, limit: Int?) throws -> [FullTransaction]
    func pendingTransactions() throws -> [FullTransaction]
    func transferTransactionData(to: Address, value: BigUInt) -> TransactionData
}

protocol IBalanceManager: AnyObject {
    var delegate: IBalanceManagerDelegate? { get set }

    var balance: BigUInt? { get throws }
    func sync()
}

protocol IDataProvider {
    func fetchBalance(contractAddress: Address, address: Address) async throws -> BigUInt
}
