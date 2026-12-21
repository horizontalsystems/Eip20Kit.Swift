import BigInt
@testable import Eip20Kit
import EvmKit
import Foundation
import XCTest

final class MethodFactoryTests: XCTestCase {
    private let address = Address(raw: Data(repeating: 0x11, count: 20))

    func testTransferWithSliceInput() throws {
        let arguments = Data(repeating: 0, count: 12) + address.raw + Data(repeating: 0, count: 31) + Data([7])
        let slice = (Data(repeating: 0xFF, count: 4) + arguments).dropFirst(4)
        XCTAssertEqual(slice.startIndex, 4)

        let method = try XCTUnwrap(TransferMethodFactory().createMethod(inputArguments: slice) as? TransferMethod)

        XCTAssertEqual(method.to, address)
        XCTAssertEqual(method.value, 7)
    }

    func testTransferWithShortInputThrows() {
        XCTAssertThrowsError(try TransferMethodFactory().createMethod(inputArguments: Data(repeating: 0, count: 63)))
    }
}
