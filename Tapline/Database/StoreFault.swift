import Foundation
import SQLite3

enum StoreFault: Error, LocalizedError, Sendable {
    case openFailed(String)
    case prepareFailed(String)
    case stepFailed(String)
    case bindFailed(String)
    case constraint(String)
    case futureVersion(Int)
    case unexpectedNull
    case notOpen

    var errorDescription: String? {
        switch self {
        case .openFailed(let m): "Failed to open database: \(m)"
        case .prepareFailed(let m): "Failed to prepare statement: \(m)"
        case .stepFailed(let m): "Failed to step statement: \(m)"
        case .bindFailed(let m): "Failed to bind value: \(m)"
        case .constraint(let m): "Constraint violation: \(m)"
        case .futureVersion(let v): "SQLiteStore version \(v) is newer than this app supports."
        case .unexpectedNull: "Unexpected NULL column."
        case .notOpen: "SQLiteStore is not open."
        }
    }

    static func message(from db: OpaquePointer?) -> String {
        if let db, let cString = sqlite3_errmsg(db) {
            return String(cString: cString)
        }
        return "unknown error"
    }
}
