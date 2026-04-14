import SwiftUI
import Foundation

struct ClipEntry: Identifiable {
    let id = UUID()
    let title: String
    let content: String
}

enum SystemClipboard {
    struct Result {
        public let statusCode: Int32
        public let output: [ClipEntry]?
    }
    static func run(environment: [String: String]? = nil,
                    executableURL: String = "/bin/bash",
                    dashc: String = "-c") -> Result {
        // create process
        func create(_ executableURL: String,
                    dashc: String,
                    environment: [String: String]?) -> Process {
            let process = Process()
            if #available(macOS 10.13, *) {
                process.executableURL = URL(fileURLWithPath: executableURL)
            } else {
                process.launchPath = "/bin/bash"
            }
            if let environment = environment {
                process.environment = environment
            }
            process.arguments = [dashc, "cb status"]
            return process
        }
        // run process
        func run(_ process: Process) throws {
            if #available(macOS 10.13, *) {
                try process.run()
            } else {
                process.launch()
            }
            print("process ends")
        }
        // read data
        struct _ClipEntry: Codable {
            let title: String
            let content: String
        }
        func fileHandleData(fileHandle: FileHandle) throws -> [ClipEntry]? {
            var outputData: Data?
            if #available(macOS 10.15.4, *) {
                outputData = try fileHandle.readToEnd()
            } else {
                outputData = fileHandle.readDataToEndOfFile()
            }
            guard let data = outputData else { return nil }
            guard let parsed = try? JSONDecoder().decode([String: String].self, from: data) else {
                return nil
            }
            return parsed.map { (title, content) in ClipEntry(title: title, content: content) }
        }
        let process = create(executableURL, dashc: dashc, environment: environment)
    
        let outputPipe = Pipe()
        process.standardOutput = outputPipe
        // add this so that it does not wait for stdin
        process.standardInput = FileHandle.nullDevice
        // let errorPipe = Pipe()
        // process.standardError = errorPipe
        do {
            print("run process:")
            try run(process)
            let output = try fileHandleData(fileHandle: outputPipe.fileHandleForReading)
            process.waitUntilExit()
            print("parse finished")
            if process.terminationStatus == EXIT_SUCCESS {
                return Result(statusCode: process.terminationStatus, output: output)
            } else {
                return Result(statusCode: process.terminationStatus, output: nil)
            }
        } catch let error {
            return Result(statusCode: process.terminationStatus, output: nil)
        }
    }
}

struct ClipboardView: View {
    @State private var entries: [ClipEntry] = []
    @State private var isEmpty = false

    var body: some View {
        Group {
            if isEmpty {
                Text("The system clipboard is empty!")
            } else {
                Table(entries) {
                    TableColumn("Title", value: \.title)
                    TableColumn("Content", value: \.content)
                }
            }
        }
        .onAppear {
            DispatchQueue.global(qos: .userInitiated).async {
                let result = SystemClipboard.run()
                DispatchQueue.main.async {
                    if let output = result.output {
                        entries = output
                    } else {
                        isEmpty = true
                    }
                }
            }
        }
    }
}

@main
struct clipboard_viewer: App {
    var body: some Scene {
        WindowGroup {
            ClipboardView()
        }
    }
}
