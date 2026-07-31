import Foundation
import SQLite3

final class RowHandle: @unchecked Sendable {
    private var pointer: OpaquePointer?
    private let database: OpaquePointer

    init(database: OpaquePointer, sql: String) throws {
        self.database = database
        var stmt: OpaquePointer?
        let code = sqlite3_prepare_v2(database, sql, -1, &stmt, nil)
        guard code == SQLITE_OK, let stmt else {
            throw StoreFault.prepareFailed(StoreFault.message(from: database))
        }
        pointer = stmt
    }

    func finalize() {
        if let pointer {
            sqlite3_finalize(pointer)
            self.pointer = nil
        }
    }

    deinit {
        finalize()
    }

    private var stmt: OpaquePointer {
        get throws {
            guard let pointer else { throw StoreFault.notOpen }
            return pointer
        }
    }

    func reset() throws {
        let code = sqlite3_reset(try stmt)
        guard code == SQLITE_OK else {
            throw StoreFault.stepFailed(StoreFault.message(from: database))
        }
        _ = sqlite3_clear_bindings(try stmt)
    }

    @discardableResult
    func step() throws -> Bool {
        let code = sqlite3_step(try stmt)
        switch code {
        case SQLITE_ROW: return true
        case SQLITE_DONE: return false
        default:
            throw StoreFault.stepFailed(StoreFault.message(from: database))
        }
    }

    func bindNull(_ index: Int32) throws {
        guard sqlite3_bind_null(try stmt, index) == SQLITE_OK else {
            throw StoreFault.bindFailed(StoreFault.message(from: database))
        }
    }

    func bind(_ value: Int, at index: Int32) throws {
        guard sqlite3_bind_int64(try stmt, index, Int64(value)) == SQLITE_OK else {
            throw StoreFault.bindFailed(StoreFault.message(from: database))
        }
    }

    func bind(_ value: Int64, at index: Int32) throws {
        guard sqlite3_bind_int64(try stmt, index, value) == SQLITE_OK else {
            throw StoreFault.bindFailed(StoreFault.message(from: database))
        }
    }

    func bind(_ value: Double, at index: Int32) throws {
        guard sqlite3_bind_double(try stmt, index, value) == SQLITE_OK else {
            throw StoreFault.bindFailed(StoreFault.message(from: database))
        }
    }

    func bind(_ value: String, at index: Int32) throws {
        let code = sqlite3_bind_text(try stmt, index, value, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
        guard code == SQLITE_OK else {
            throw StoreFault.bindFailed(StoreFault.message(from: database))
        }
    }

    func bind(_ value: Bool, at index: Int32) throws {
        try bind(value ? 1 : 0, at: index)
    }

    func bind(_ value: UUID, at index: Int32) throws {
        try bind(value.uuidString.lowercased(), at: index)
    }

    func bind(_ value: Date, at index: Int32) throws {
        try bind(try Self.epochSeconds(value), at: index)
    }

    static func epochSeconds(_ date: Date) throws -> Int64 {
        let seconds = date.timeIntervalSince1970
        guard seconds.isFinite,
              seconds >= Double(Int64.min),
              seconds <= Double(Int64.max) else {
            throw StoreFault.bindFailed("Date out of representable range")
        }
        return Int64(seconds)
    }

    func bindOptional(_ value: Double?, at index: Int32) throws {
        if let value { try bind(value, at: index) } else { try bindNull(index) }
    }

    func bindOptional(_ value: Int?, at index: Int32) throws {
        if let value { try bind(value, at: index) } else { try bindNull(index) }
    }

    func bindOptional(_ value: Date?, at index: Int32) throws {
        if let value { try bind(value, at: index) } else { try bindNull(index) }
    }

    func bindOptional(_ value: String?, at index: Int32) throws {
        if let value { try bind(value, at: index) } else { try bindNull(index) }
    }

    func bindOptional(_ value: UUID?, at index: Int32) throws {
        if let value { try bind(value, at: index) } else { try bindNull(index) }
    }

    func int(at index: Int32) -> Int {
        Int(sqlite3_column_int64(pointer, index))
    }

    func int64(at index: Int32) -> Int64 {
        sqlite3_column_int64(pointer, index)
    }

    func double(at index: Int32) -> Double {
        sqlite3_column_double(pointer, index)
    }

    func bool(at index: Int32) -> Bool {
        sqlite3_column_int64(pointer, index) != 0
    }

    func string(at index: Int32) throws -> String {
        guard let cString = sqlite3_column_text(pointer, index) else {
            throw StoreFault.unexpectedNull
        }
        return String(cString: cString)
    }

    func optionalString(at index: Int32) -> String? {
        guard sqlite3_column_type(pointer, index) != SQLITE_NULL,
              let cString = sqlite3_column_text(pointer, index) else { return nil }
        return String(cString: cString)
    }

    func optionalDouble(at index: Int32) -> Double? {
        guard sqlite3_column_type(pointer, index) != SQLITE_NULL else { return nil }
        return sqlite3_column_double(pointer, index)
    }

    func optionalInt(at index: Int32) -> Int? {
        guard sqlite3_column_type(pointer, index) != SQLITE_NULL else { return nil }
        return Int(sqlite3_column_int64(pointer, index))
    }

    func date(at index: Int32) -> Date {
        Date(timeIntervalSince1970: TimeInterval(sqlite3_column_int64(pointer, index)))
    }

    func optionalDate(at index: Int32) -> Date? {
        guard sqlite3_column_type(pointer, index) != SQLITE_NULL else { return nil }
        return date(at: index)
    }

    func uuid(at index: Int32) throws -> UUID {
        let string = try string(at: index)
        guard let uuid = UUID(uuidString: string) else {
            throw StoreFault.stepFailed("Invalid UUID: \(string)")
        }
        return uuid
    }

    func optionalUUID(at index: Int32) throws -> UUID? {
        guard let string = optionalString(at: index) else { return nil }
        guard let uuid = UUID(uuidString: string) else {
            throw StoreFault.stepFailed("Invalid UUID: \(string)")
        }
        return uuid
    }
}
