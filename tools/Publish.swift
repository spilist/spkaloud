import Darwin

let source = CommandLine.arguments[1]
let destination = CommandLine.arguments[2]
let mode = CommandLine.arguments[3] == "replace" ? RENAME_SWAP : RENAME_EXCL
if renamex_np(source, destination, UInt32(mode)) != 0 {
    perror("Cannot publish bundle")
    exit(1)
}
