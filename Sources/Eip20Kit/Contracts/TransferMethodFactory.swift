import BigInt
import EvmKit
import Foundation

public class TransferMethodFactory: IContractMethodFactory {
    public let methodId: Data = ContractMethodHelper.methodId(signature: TransferMethod.methodSignature)

    public init() {}

    public func createMethod(inputArguments: Data) throws -> ContractMethod {
        guard inputArguments.count >= 64 else {
            throw ContractMethodFactories.DecodeError.invalidABI
        }

        // A slice keeps the indices of its source data.
        let data = Data(inputArguments)
        let to = Address(raw: data[12 ..< 32])
        let value = BigUInt(data[32 ..< 64])

        return TransferMethod(to: to, value: value)
    }
}
