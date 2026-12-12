import AppKit

let arguments = Array(CommandLine.arguments.dropFirst())
if arguments.first == "check" {
    exit(Check.run(Array(arguments.dropFirst())))
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
