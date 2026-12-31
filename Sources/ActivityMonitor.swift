import Foundation

extension Branch {
    // Do not wait for the terminal service to respond before refreshing GUI cards.
    func pollCodex() {
        guard !checkingActivity else { return }
        let ids = tree.trackedThreads
        guard !ids.isEmpty else { codexActivity = [:]; return }
        checkingActivity = true
        let boardFile = file
        DispatchQueue.global(qos: .utility).async {
            let snapshot = CodexActivity.snapshot(ids: ids)
            DispatchQueue.main.async {
                self.checkingActivity = false
                guard self.file == boardFile, ids == self.tree.trackedThreads else {
                    self.pollCodex()
                    return
                }
                guard snapshot != self.codexActivity else { return }
                self.codexActivity = snapshot
                self.emit(false)
            }
        }
    }
}
