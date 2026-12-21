import BigInt
import EvmKit
import Foundation
import HsExtensions
import HsToolKit

public class DataProvider {
    private let evmKit: EvmKit.Kit

    public init(evmKit: EvmKit.Kit) {
        self.evmKit = evmKit
    }
}

extension DataProvider: IDataProvider {
    public func fetchBalance(contractAddress: Address, address: Address) async throws -> BigUInt {
        let data = try await evmKit.fetchCall(contractAddress: contractAddress, data: BalanceOfMethod(owner: address).encodedABI())

        guard let value = BigUInt(data.prefix(32).hs.hex, radix: 16) else {
            throw Eip20Kit.TokenError.invalidHex
        }

        return value
    }
}

extension DataProvider {
    static func fetchName(networkManager: NetworkManager, rpcSource: RpcSource, contractAddress: Address) async throws -> String {
        let data = try await EvmKit.Kit.call(networkManager: networkManager, rpcSource: rpcSource, contractAddress: contractAddress, data: NameMethod().encodedABI())

        return try decodeString(data)
    }

    static func fetchSymbol(networkManager: NetworkManager, rpcSource: RpcSource, contractAddress: Address) async throws -> String {
        let data = try await EvmKit.Kit.call(networkManager: networkManager, rpcSource: rpcSource, contractAddress: contractAddress, data: SymbolMethod().encodedABI())

        return try decodeString(data)
    }

    static func fetchDecimals(networkManager: NetworkManager, rpcSource: RpcSource, contractAddress: Address) async throws -> Int {
        let data = try await EvmKit.Kit.call(networkManager: networkManager, rpcSource: rpcSource, contractAddress: contractAddress, data: DecimalsMethod().encodedABI())

        guard !data.isEmpty else {
            throw Eip20Kit.TokenError.invalidHex
        }

        guard let bigIntValue = BigUInt(data.prefix(32).hs.hex, radix: 16) else {
            throw Eip20Kit.TokenError.invalidHex
        }

        // `decimals` is a `uint8`; a larger value comes from a broken contract.
        guard bigIntValue <= 255 else {
            throw Eip20Kit.TokenError.invalidHex
        }

        return Int(bigIntValue)
    }

    /// Decodes an ABI `string`. Old tokens return the name and the symbol as `bytes32`, padded with zeros.
    static func decodeString(_ data: Data) throws -> String {
        if let stringData = try? ContractMethodHelper.decodeABIThrowing(inputArguments: data, argumentTypes: [Data.self]).first as? Data,
           let string = String(data: stringData, encoding: .utf8)
        {
            return string
        }

        guard data.count == 32, let lastIndex = data.lastIndex(where: { $0 != 0 }),
              let string = String(data: data[...lastIndex], encoding: .utf8)
        else {
            throw Eip20Kit.TokenError.invalidHex
        }

        return string
    }
}

extension DataProvider {
    class NameMethod: ContractMethod {
        override var methodSignature: String { "name()" }
        override var arguments: [Any] { [] }
    }

    class SymbolMethod: ContractMethod {
        override var methodSignature: String { "symbol()" }
        override var arguments: [Any] { [] }
    }

    class DecimalsMethod: ContractMethod {
        override var methodSignature: String { "decimals()" }
        override var arguments: [Any] { [] }
    }
}
