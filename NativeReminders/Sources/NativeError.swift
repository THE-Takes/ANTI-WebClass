import Foundation

enum NativeErrorCode: String, CaseIterable, Equatable {
    case invalidRequest = "invalid_request"
    case unsupportedProtocol = "unsupported_protocol"
    case invalidPayload = "invalid_payload"
    case framingError = "framing_error"
    case unregisteredOrigin = "unregistered_origin"
    case hostBusy = "host_busy"
    case permissionDenied = "permission_denied"
    case listUnavailable = "list_unavailable"
    case listConflict = "list_conflict"
    case userCancelled = "user_cancelled"
    case reminderNotFound = "reminder_not_found"
    case completedDeleteForbidden = "completed_delete_forbidden"
    case metadataCorrupt = "metadata_corrupt"
    case storageIOError = "storage_io_error"
    case internalError = "internal_error"
}

struct HostError: LocalizedError, Equatable {
    let code: NativeErrorCode
    let message: String

    init(_ code: NativeErrorCode, _ message: String) {
        self.code = code
        self.message = message
    }

    init(_ message: String, code: NativeErrorCode = .internalError) {
        self.code = code
        self.message = message
    }

    var errorDescription: String? { message }
}
