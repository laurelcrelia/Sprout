import Foundation

#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// A file that shows what the server sends. The server's tests check that it sends exactly this.
func shared(_ name: String) -> URL {
    URL(filePath: #filePath).appending(path: "../../../../../shared/\(name)").standardized
}

func response(_ code: Int) -> HTTPURLResponse {
    HTTPURLResponse(
        url: URL(string: "https://sprout.test")!, statusCode: code, httpVersion: nil,
        headerFields: nil)!
}
