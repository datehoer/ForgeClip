import Foundation

public struct CLIResult: Equatable {
    public var exitCode: Int32
    public var stdout: String
    public var stderr: String

    public init(exitCode: Int32, stdout: String = "", stderr: String = "") {
        self.exitCode = exitCode
        self.stdout = stdout
        self.stderr = stderr
    }
}

public final class ForgeClipCLI {
    private let openService: () throws -> ClipService

    public init(service: ClipService) {
        self.openService = { service }
    }

    public init(openService: @escaping () throws -> ClipService) {
        self.openService = openService
    }

    public func run(arguments: [String]) -> CLIResult {
        guard let command = arguments.first else {
            return .init(exitCode: 1, stderr: usage())
        }

        do {
            let options = try parseOptions(Array(arguments.dropFirst()), command: command)
            if options.raw && options.json {
                return .init(exitCode: 1, stderr: "--raw cannot be combined with --json\n")
            }

            switch command {
            case "recent":
                let clips = try openService().recent(limit: options.limit)
                return output(clips, asJSON: options.json)
            case "search":
                guard !options.positionals.isEmpty else {
                    return .init(exitCode: 1, stderr: "search query is required\n")
                }
                let query = options.positionals.joined(separator: " ")
                let clips = try openService().search(query: query, limit: options.limit)
                return output(clips, asJSON: options.json)
            case "get":
                guard let id = options.positionals.first else {
                    return .init(exitCode: 1, stderr: "clip id is required\n")
                }
                guard let item = try openService().get(id: id) else {
                    return .init(exitCode: 1, stderr: "clip \(id) not found\n")
                }
                if options.raw {
                    return .init(exitCode: 0, stdout: item.content)
                }
                return output(item, asJSON: options.json)
            case "pin":
                return try setPinned(options: options, isPinned: true)
            case "unpin":
                return try setPinned(options: options, isPinned: false)
            case "delete":
                return try delete(options: options)
            case "clear":
                return try clear(options: options)
            case "-h", "--help", "help":
                return .init(exitCode: 0, stdout: usage())
            default:
                return .init(exitCode: 1, stderr: "unknown command: \(command)\n\(usage())")
            }
        } catch let error as CLIArgumentError {
            return .init(exitCode: 1, stderr: "\(error.message)\n")
        } catch {
            return .init(exitCode: 1, stderr: "forgeclip failed: \(error.localizedDescription)\n")
        }
    }

    private func setPinned(options: CLIOptions, isPinned: Bool) throws -> CLIResult {
        guard let id = options.positionals.first else {
            return .init(exitCode: 1, stderr: "clip id is required\n")
        }
        guard let item = try openService().setPinned(id: id, isPinned: isPinned) else {
            return .init(exitCode: 1, stderr: "clip \(id) not found\n")
        }
        return output(item, asJSON: options.json)
    }

    private func delete(options: CLIOptions) throws -> CLIResult {
        guard let id = options.positionals.first else {
            return .init(exitCode: 1, stderr: "clip id is required\n")
        }

        let deletedCount = try openService().delete(id: id) ? 1 : 0
        guard deletedCount > 0 else {
            return .init(exitCode: 1, stderr: "clip \(id) not found\n")
        }
        return outputDeletedCount(deletedCount, asJSON: options.json)
    }

    private func clear(options: CLIOptions) throws -> CLIResult {
        let cutoff = options.cutoff
        let deletedCount = try openService().clear(
            olderThan: cutoff,
            includePinned: options.includePinned
        )
        return outputDeletedCount(deletedCount, asJSON: options.json)
    }

    private func output(_ items: [ClipItem], asJSON: Bool) -> CLIResult {
        if asJSON {
            return encode(items)
        }

        let lines = items.map { item in
            "\(item.id)\t\(item.contentType.rawValue)\t\(item.preview)"
        }
        return .init(exitCode: 0, stdout: lines.joined(separator: "\n") + (lines.isEmpty ? "" : "\n"))
    }

    private func output(_ item: ClipItem, asJSON: Bool) -> CLIResult {
        if asJSON {
            return encode(item)
        }

        return .init(exitCode: 0, stdout: "\(item.content)\n")
    }

    private func outputDeletedCount(_ count: Int, asJSON: Bool) -> CLIResult {
        if asJSON {
            return .init(exitCode: 0, stdout: "{\"deleted_count\":\(count)}\n")
        }

        let noun = count == 1 ? "clip" : "clips"
        return .init(exitCode: 0, stdout: "deleted \(count) \(noun)\n")
    }

    private func encode<T: Encodable>(_ value: T) -> CLIResult {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]

        do {
            let data = try encoder.encode(value)
            let text = String(decoding: data, as: UTF8.self)
            return .init(exitCode: 0, stdout: "\(text)\n")
        } catch {
            return .init(exitCode: 1, stderr: "failed to encode JSON output\n")
        }
    }

    private func parseOptions(_ arguments: [String], command: String) throws -> CLIOptions {
        let allowed: Set<String>
        let arity: ClosedRange<Int>
        switch command {
        case "recent": allowed = ["--json", "--limit"]; arity = 0...0
        case "search": allowed = ["--json", "--limit"]; arity = 1...Int.max
        case "get": allowed = ["--json", "--raw"]; arity = 1...1
        case "pin", "unpin", "delete": allowed = ["--json"]; arity = 1...1
        case "clear": allowed = ["--json", "--older-than", "--include-pinned"]; arity = 0...0
        default: allowed = []; arity = 0...0
        }
        var seen = Set<String>()
        var options = CLIOptions()
        var index = 0

        while index < arguments.count {
            let argument = arguments[index]
            if argument == "--", command == "search" {
                options.positionals.append(contentsOf: arguments.dropFirst(index + 1))
                break
            }
            if argument.hasPrefix("-") {
                if argument == "--raw" && command != "get" {
                    throw CLIArgumentError(message: "--raw is only supported for get")
                }
                guard allowed.contains(argument), seen.insert(argument).inserted else {
                    throw CLIArgumentError(message: "unknown, misplaced or repeated option")
                }
            }
            switch argument {
            case "--json":
                options.json = true
                index += 1
            case "--raw":
                options.raw = true
                index += 1
            case "--limit":
                guard index + 1 < arguments.count,
                      let limit = Int(arguments[index + 1]), limit > 0
                else {
                    throw CLIArgumentError(message: "--limit requires a positive integer")
                }
                options.limit = limit
                index += 2
            case "--older-than":
                guard index + 1 < arguments.count else {
                    throw CLIArgumentError(message: "--older-than requires a duration like 30d")
                }
                options.cutoff = try cutoffDate(for: arguments[index + 1])
                index += 2
            case "--include-pinned":
                options.includePinned = true
                index += 1
            default:
                options.positionals.append(argument)
                index += 1
            }
        }

        guard arity.contains(options.positionals.count),
              options.positionals.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
        else { throw CLIArgumentError(message: "invalid arguments for command") }
        return options
    }

    private func cutoffDate(for duration: String, now: Date = Date()) throws -> Date {
        guard duration.count >= 2,
              let unit = duration.last,
              let value = Int(duration.dropLast()),
              value > 0, duration.dropLast().allSatisfy({ $0.isASCII && $0.isNumber })
        else {
            throw CLIArgumentError(message: "--older-than requires a duration like 30d")
        }

        let secondsPerUnit: TimeInterval
        switch unit {
        case "d":
            secondsPerUnit = 24 * 60 * 60
        case "h":
            secondsPerUnit = 60 * 60
        case "m":
            secondsPerUnit = 60
        default:
            throw CLIArgumentError(message: "--older-than supports d, h, or m")
        }

        return now.addingTimeInterval(-TimeInterval(value) * secondsPerUnit)
    }

    private func usage() -> String {
        """
        Usage:
          forgeclip recent [--limit N] [--json]
          forgeclip search <query> [--limit N] [--json]
          forgeclip get <id> [--json] [--raw]
          forgeclip pin <id> [--json]
          forgeclip unpin <id> [--json]
          forgeclip delete <id> [--json]
          forgeclip clear [--older-than 30d] [--include-pinned] [--json]
        """
    }
}

private struct CLIOptions {
    var limit = 10
    var json = false
    var raw = false
    var includePinned = false
    var cutoff: Date?
    var positionals: [String] = []
}

private struct CLIArgumentError: Error {
    var message: String
}

private extension ClipItem {
    var preview: String {
        let oneLine = content
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if oneLine.count <= 80 {
            return oneLine
        }

        return "\(oneLine.prefix(77))..."
    }
}
