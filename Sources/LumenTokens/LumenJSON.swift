import Foundation

/// A JSON value as a file has it. A theme file may hold entries Lumen doesn't know (its author, a note, a newer
/// app's setting), and changing a theme must not lose them.
enum LumenJSON: Codable, Equatable, Sendable {
    case null
    case bool(Bool)
    case integer(Int64)
    case number(Double)
    case string(String)
    case array([LumenJSON])
    case object([String: LumenJSON])

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Int64.self) {
            self = .integer(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([LumenJSON].self) {
            self = .array(value)
        } else {
            self = .object(try container.decode([String: LumenJSON].self))
        }
    }

    /// `value` as JSON.
    init(encoding value: some Encodable) throws {
        self = try JSONDecoder().decode(LumenJSON.self, from: JSONEncoder().encode(value))
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case .bool(let value): try container.encode(value)
        case .integer(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        }
    }

    /// An object's members; `nil` for anything else.
    var members: [String: LumenJSON]? {
        if case .object(let members) = self { members } else { nil }
    }

    /// A member of an object. Setting one makes any other value an object.
    subscript(key: String) -> LumenJSON? {
        get { members?[key] }
        set {
            var members = members ?? [:]
            members[key] = newValue
            self = .object(members)
        }
    }

    /// `file` with every difference between `before` and `after` made in it, member by member, and the rest as it
    /// is. Where `after` has no object any more, the members only the file had stay, if there are any.
    static func applying(from before: LumenJSON?, to after: LumenJSON?, in file: LumenJSON?) -> LumenJSON? {
        guard before != after else { return file }
        let old = before?.members, new = after?.members
        guard (old == nil) == (before == nil), (new == nil) == (after == nil) else { return after }
        var members = file?.members ?? [:]
        for key in Set((old ?? [:]).keys).union((new ?? [:]).keys) {
            members[key] = applying(from: old?[key], to: new?[key], in: members[key])
        }
        return new == nil && members.isEmpty ? nil : .object(members)
    }

    /// The paths of the members `known` doesn't have, sorted. A member it does have is searched in turn.
    func paths(missingFrom known: LumenJSON) -> [[String]] {
        guard let members, let names = known.members else { return [] }
        return members.sorted { $0.key < $1.key }.flatMap { key, value in
            names[key].map { value.paths(missingFrom: $0).map { [key] + $0 } } ?? [[key]]
        }
    }

    /// This value without the objects that hold nothing; `nil` when it is one.
    var withoutEmptyObjects: LumenJSON? {
        guard let members else { return self }
        let kept = members.compactMapValues(\.withoutEmptyObjects)
        return kept.isEmpty ? nil : .object(kept)
    }
}
