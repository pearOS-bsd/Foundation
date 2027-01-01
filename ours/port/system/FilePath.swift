// SPDX-License-Identifier: BSD-2-Clause
// The System overlay that macOS keeps inside Foundation (module _System_Foundation).
import Foundation
import System

extension FilePath {
    public init?(_ url: URL) {
        guard url.isFileURL else { return nil }
        self.init(url.path)
    }
}
