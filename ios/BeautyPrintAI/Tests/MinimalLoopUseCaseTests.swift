import XCTest
@testable import BeautyPrintAI

/// Placeholder unit test target. Not executed on this Linux host (no Swift toolchain / simulator).
final class MinimalLoopUseCaseTests: XCTestCase {
    func testApiModelsDecodeMockFlag() throws {
        let json = """
        {"id":"t1","design_id":1,"type":"brow_design","status":"succeeded","result":{"is_mock":true,"provider":"MockProvider","confidence":null}}
        """.data(using: .utf8)!
        let task = try JSONDecoder().decode(AiTaskDTO.self, from: json)
        XCTAssertEqual(task.status, "succeeded")
        XCTAssertEqual(task.result?.isMock, true)
    }
}
