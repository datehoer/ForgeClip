import ForgeClipCore
import Foundation

let store: SQLiteClipStore

do {
    let databasePath: String
    if let configuredPath = ProcessInfo.processInfo.environment["FORGECLIP_DATABASE_PATH"] {
        databasePath = configuredPath
    } else {
        databasePath = try ForgeClipDatabase.defaultDatabasePath()
    }
    store = try SQLiteClipStore(path: databasePath)
} catch {
    let message = "forgeclip failed to open database: \(error.localizedDescription)\n"
    FileHandle.standardError.write(Data(message.utf8))
    exit(1)
}

let service = ClipService(store: store, processor: ClipProcessor())
let cli = ForgeClipCLI(service: service)
let result = cli.run(arguments: Array(CommandLine.arguments.dropFirst()))

if !result.stdout.isEmpty {
    FileHandle.standardOutput.write(Data(result.stdout.utf8))
}

if !result.stderr.isEmpty {
    FileHandle.standardError.write(Data(result.stderr.utf8))
}

exit(result.exitCode)
