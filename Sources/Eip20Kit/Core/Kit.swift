import BigInt
import Combine
import EvmKit
import Foundation
import HsToolKit

public class Kit {
    private var cancellables = Set<AnyCancellable>()

    private let contractAddress: Address
    private let evmKit: EvmKit.Kit
    private let transactionManager: ITransactionManager
    private let balanceManager: IBalanceManager
    private let allowanceManager: AllowanceManager

    private let state: KitState

    init(contractAddress: Address, evmKit: EvmKit.Kit, transactionManager: ITransactionManager, balanceManager: IBalanceManager, allowanceManager: AllowanceManager, state: KitState = KitState()) {
        self.contractAddress = contractAddress
        self.evmKit = evmKit
        self.transactionManager = transactionManager
        self.balanceManager = balanceManager
        self.allowanceManager = allowanceManager
        self.state = state

        do {
            try state.set(balance: balanceManager.balance)
        } catch {
            // The next sync replaces the cached balance, so the kit works without it.
            evmKit.logger.error("Can't read balance: \(type(of: error))")
        }

        // Set before the first sync can start, so its result is not missed.
        balanceManager.delegate = self

        evmKit.syncStatePublisher
            .sink { [weak self] in
                self?.onUpdateSyncState(syncState: $0)
            }
            .store(in: &cancellables)

        // Read after subscribing, so a change in between is not missed.
        let syncState = evmKit.syncState

        if state.setInitial(syncState: Self.state(evmKitSyncState: syncState)), case .synced = syncState {
            balanceManager.sync()
        }

        transactionManager.transactionsPublisher
            .sink { [weak self] _ in
                self?.balanceManager.sync()
            }
            .store(in: &cancellables)
    }

    /// The kit is synced only when the balance is, which is requested after EvmKit has synced.
    private static func state(evmKitSyncState: EvmKit.SyncState) -> SyncState {
        switch evmKitSyncState {
        case .synced, .syncing: return .syncing(progress: nil)
        case let .notSynced(error): return .notSynced(error: error)
        }
    }

    private func onUpdateSyncState(syncState: EvmKit.SyncState) {
        state.set(syncState: Self.state(evmKitSyncState: syncState))

        if case .synced = syncState {
            balanceManager.sync()
        }
    }
}

public extension Kit {
    func start() {
        if case .synced = evmKit.syncState {
            balanceManager.sync()
        }
    }

    func stop() {}

    func refresh() {}

    var syncState: SyncState {
        state.syncState
    }

    var transactionsSyncState: SyncState {
        evmKit.transactionsSyncState
    }

    var balance: BigUInt? {
        state.balance
    }

    func transactions(from hash: Data?, limit: Int?) throws -> [FullTransaction] {
        try transactionManager.transactions(from: hash, limit: limit)
    }

    func pendingTransactions() throws -> [FullTransaction] {
        try transactionManager.pendingTransactions()
    }

    var syncStatePublisher: AnyPublisher<SyncState, Never> {
        state.syncStateSubject.eraseToAnyPublisher()
    }

    var transactionsSyncStatePublisher: AnyPublisher<SyncState, Never> {
        evmKit.transactionsSyncStatePublisher
    }

    var balancePublisher: AnyPublisher<BigUInt, Never> {
        state.balanceSubject.eraseToAnyPublisher()
    }

    var transactionsPublisher: AnyPublisher<[FullTransaction], Never> {
        transactionManager.transactionsPublisher
    }

    func allowance(spenderAddress: Address, defaultBlockParameter: DefaultBlockParameter = .latest) async throws -> String {
        try await allowanceManager.allowance(spenderAddress: spenderAddress, defaultBlockParameter: defaultBlockParameter).description
    }

    func approveTransactionData(spenderAddress: Address, amount: BigUInt) -> TransactionData {
        allowanceManager.approveTransactionData(spenderAddress: spenderAddress, amount: amount)
    }

    // static variant for callers that build approve calldata without a Kit instance
    static func approveTransactionData(contractAddress: Address, spenderAddress: Address, amount: BigUInt) -> TransactionData {
        TransactionData(
            to: contractAddress,
            value: 0,
            input: ApproveMethod(spender: spenderAddress, value: amount).encodedABI()
        )
    }

    func transferTransactionData(to: Address, value: BigUInt) -> TransactionData {
        transactionManager.transferTransactionData(to: to, value: value)
    }
}

extension Kit: IBalanceManagerDelegate {
    func onSyncBalanceSuccess(balance: BigUInt) {
        state.set(syncState: .synced)
        state.set(balance: balance)
    }

    func onSyncBalanceFailed(error: Error) {
        state.set(syncState: .notSynced(error: error))
    }
}

public extension Kit {
    static func instance(evmKit: EvmKit.Kit, contractAddress: Address) throws -> Kit {
        let address = evmKit.address

        let dataProvider: IDataProvider = DataProvider(evmKit: evmKit)
        let transactionManager = TransactionManager(evmKit: evmKit, contractAddress: contractAddress, contractMethodFactories: Eip20ContractMethodFactories.shared)
        let balanceManager = BalanceManager(storage: evmKit.eip20Storage, contractAddress: contractAddress, address: address, dataProvider: dataProvider, logger: evmKit.logger)
        let allowanceManager = AllowanceManager(evmKit: evmKit, contractAddress: contractAddress, address: address)

        return Kit(contractAddress: contractAddress, evmKit: evmKit, transactionManager: transactionManager, balanceManager: balanceManager, allowanceManager: allowanceManager)
    }

    static func transactionSyncer(for evmKit: EvmKit.Kit) -> ITransactionSyncer {
        Eip20TransactionSyncer(provider: evmKit.transactionProvider, storage: evmKit.eip20Storage)
    }

    static func addTransactionSyncer(to evmKit: EvmKit.Kit) {
        evmKit.add(transactionSyncer: transactionSyncer(for: evmKit))
    }

    static func addDecorators(to evmKit: EvmKit.Kit) {
        evmKit.add(methodDecorator: Eip20MethodDecorator(contractMethodFactories: Eip20ContractMethodFactories.shared))
        evmKit.add(eventDecorator: Eip20EventDecorator(userAddress: evmKit.address, storage: evmKit.eip20Storage))
        evmKit.add(transactionDecorator: Eip20TransactionDecorator(userAddress: evmKit.address))
    }
}

public extension Kit {
    static func tokenInfo(networkManager: NetworkManager, rpcSource: RpcSource, contractAddress: Address) async throws -> TokenInfo {
        async let name = try DataProvider.fetchName(networkManager: networkManager, rpcSource: rpcSource, contractAddress: contractAddress)
        async let symbol = try DataProvider.fetchSymbol(networkManager: networkManager, rpcSource: rpcSource, contractAddress: contractAddress)
        async let decimals = try DataProvider.fetchDecimals(networkManager: networkManager, rpcSource: rpcSource, contractAddress: contractAddress)

        return try await TokenInfo(name: name, symbol: symbol, decimals: decimals)
    }
}

public extension Kit {
    struct TokenInfo {
        public let name: String
        public let symbol: String
        public let decimals: Int
    }
}
