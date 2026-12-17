import ForgeClipCore
import Foundation

let cli = ForgeClipCLI {
    let path = try ForgeClipDatabase.databasePath()
    return try ClipStorage(path: path).service()
}
let result = cli.run(arguments: Array(CommandLine.arguments.dropFirst()))

if !result.stdout.isEmpty {
    FileHandle.standardOutput.write(Data(result.stdout.utf8))
}

if !result.stderr.isEmpty {
    FileHandle.standardError.write(Data(result.stderr.utf8))
}

exit(result.exitCode)
