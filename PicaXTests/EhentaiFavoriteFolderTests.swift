import XCTest
@testable import PicaX

final class EhentaiFavoriteFolderTests: XCTestCase {
    func testNestedFieldsPreserveSlotAndDecodeName() throws {
        let html = """
        <div class="fp" onclick="location.href='?favcat=3'">
            <div>1,024</div><div class="i"></div><div>旅行 &amp; <b>日常</b></div>
        </div>
        <div class="fp fps"><div>0</div><div></div><div>待看</div></div>
        <div class="fp" onclick="location.href='?favcat=all'"><div>1,024</div><div></div><div>All</div></div>
        <select name="favcat"><option value="0">待读</option><option value="3">备用名</option></select>
        """
        let folders = try EhentaiFavoriteFolder.parse(html)
        XCTAssertEqual(folders.map(\.id), ["0", "1", "3"])
        XCTAssertEqual(folders.map(\.name), ["待读", "待看", "旅行 & 日常"])
        XCTAssertEqual(folders.last?.count, "1,024")
    }
}
