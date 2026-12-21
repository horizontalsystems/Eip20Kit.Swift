import BigInt
import EvmKit
import Foundation

class ApproveMethodFactory: IContractMethodFactory {
    let methodId: Data = ContractMethodHelper.methodId(signature: ApproveMethod.methodSignature)

    func createMethod(inputArguments: Data) throws -> ContractMethod {
        guard inputArguments.count >= 64 else {
            throw ContractMethodFactories.DecodeError.invalidABI
        }

        // A slice keeps the indices of its source data.
        let data = Data(inputArguments)
        let spender = Address(raw: data[12 ..< 32])
        let value = BigUInt(data[32 ..< 64])

        return ApproveMethod(spender: spender, value: value)
    }
}
