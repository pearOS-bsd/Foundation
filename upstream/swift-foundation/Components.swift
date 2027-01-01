//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift.org open source project
//
// Copyright (c) 2014-2023 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
// See https://swift.org/CONTRIBUTORS.txt for the list of Swift project authors
//
//===----------------------------------------------------------------------===//

// Modified for pearOS: declarations of swift-foundation 6.3.3 (FormatStyle, Locale.LanguageCode, URL.DirectoryHint,
// the public face of Date.ISO8601FormatStyle) taken into the module of the 5.3 overlay. Availability attributes and
// the parts that need the rest of swift-foundation are left out. The bodies of ISO8601Format, of the URL methods and
// of formatted(_:) are pearOS's (in ours/port/swift).

extension URL {
    public enum DirectoryHint {
        /// Specifies that the `URL` does reference a directory
        case isDirectory
        /// Specifies that the `URL` does **not** reference a directory
        case notDirectory
        /// Specifies that `URL` should check with the file system to determine whether it references a directory
        case checkFileSystem
        /// Specifies that `URL` should infer whether it references a directory based on whether it has a trailing slash
        case inferFromPath
    }
}

