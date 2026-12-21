import BigInt
import EvmKit

class Eip20TransactionSyncer {
    private let provider: ITransactionProvider
    private let storage: Eip20Storage

    init(provider: ITransactionProvider, storage: Eip20Storage) {
        self.provider = provider
        self.storage = storage
    }

    private func handle(transactions: [ProviderTokenTransaction]) throws {
        guard !transactions.isEmpty else {
            return
        }

        let events = transactions.map { tx in
            Event(
                hash: tx.hash,
                blockNumber: tx.blockNumber,
                contractAddress: tx.contractAddress,
                from: tx.from,
                to: tx.to,
                value: tx.value,
                tokenName: tx.tokenName,
                tokenSymbol: tx.tokenSymbol,
                tokenDecimal: tx.tokenDecimal
            )
        }

        try storage.save(events: events)
    }
}

extension Eip20TransactionSyncer: ITransactionSyncer {
    func transactions() async throws -> ([Transaction], Bool) {
        let lastBlockNumber = try storage.lastEvent()?.blockNumber ?? 0
        let initial = lastBlockNumber == 0

        // The provider may report any block number, so it must not overflow.
        let startBlock = lastBlockNumber < .max ? lastBlockNumber + 1 : lastBlockNumber
        let transactions: [ProviderTokenTransaction]

        do {
            transactions = try await provider.tokenTransactions(startBlock: startBlock).filter { $0.blockNumber >= 0 }
        } catch {
            return ([], initial)
        }

        // A storage error is thrown, unlike a provider error.
        try handle(transactions: transactions)

        let array = transactions.map { tx in
            Transaction(
                hash: tx.hash,
                timestamp: tx.timestamp,
                isFailed: false,
                blockNumber: tx.blockNumber,
                transactionIndex: tx.transactionIndex,
                nonce: tx.nonce,
                gasPrice: tx.gasPrice,
                gasLimit: tx.gasLimit,
                gasUsed: tx.gasUsed
            )
        }

        return (array, initial)
    }
}
