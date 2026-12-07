import AppKit
import XCTest

@testable import FuzzyClock

/// AppResources is the single lookup for everything shipped via
/// `.copy("Resources")` (Issue #24): the fuzzy JSONs and the Support QR.
final class AppResourcesTests: XCTestCase {
  func testFuzzyJsonResolves() {
    XCTAssertNotNil(AppResources.url(resource: "fuzzy.de", ext: "json"))
    XCTAssertNotNil(AppResources.url(resource: "fuzzy.en", ext: "json"))
  }

  func testSupportQrResolvesAndDecodes() throws {
    let url = try XCTUnwrap(AppResources.url(resource: "bmc_qr", ext: "png"))
    let data = try Data(contentsOf: url)
    XCTAssertNotNil(NSImage(data: data), "bmc_qr.png must be a decodable PNG")
  }

  func testUnknownResourceIsNil() {
    XCTAssertNil(AppResources.url(resource: "nope", ext: "xyz"))
  }
}
