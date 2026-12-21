import BigInt
@testable import Eip20Kit
import Foundation
import XCTest

final class DataProviderDecodingTests: XCTestCase {
    private func word(_ value: BigUInt) -> Data {
        let data = value.serialize()
        return Data(repeating: 0, count: 32 - data.count) + data
    }

    private func padded(_ string: String) -> Data {
        let data = Data(string.utf8)
        return data + Data(repeating: 0, count: 32 - data.count)
    }

    private func assertInvalid(_ data: Data, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try DataProvider.decodeString(data), file: file, line: line) { error in
            guard case TokenError.invalidHex = error else {
                return XCTFail("Unexpected error \(error)", file: file, line: line)
            }
        }
    }

    func testAbiString() throws {
        XCTAssertEqual(try DataProvider.decodeString(word(32) + word(10) + padded("Tether USD")), "Tether USD")
    }

    func testBytes32Strings() throws {
        XCTAssertEqual(try DataProvider.decodeString(padded("Maker")), "Maker")
        XCTAssertEqual(try DataProvider.decodeString(padded("A name of more than 24 bytes")), "A name of more than 24 bytes")
    }

    func testMalformedData() {
        assertInvalid(Data())
        assertInvalid(Data([1]))
        assertInvalid(word(BigUInt(1) << 255) + word(0))
        assertInvalid(word(32) + word(BigUInt(Int.max)) + word(0))
        assertInvalid(Data(repeating: 0xFF, count: 32))
    }

    func testAllowance() throws {
        XCTAssertEqual(try AllowanceManager.decodeAllowance(word(5)), 5)
        XCTAssertThrowsError(try AllowanceManager.decodeAllowance(Data()))
        XCTAssertThrowsError(try AllowanceManager.decodeAllowance(Data(repeating: 1, count: 31)))
    }
}
