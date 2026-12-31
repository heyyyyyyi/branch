import Foundation
import SQLite3

/// A read-only projection of the last turn for explicitly linked threads.
/// No conversation payloads, terminal text, path lookups or client launches.
enum CodexActivity {
    static var home: URL {
        ProcessInfo.processInfo.environment["CODEX_HOME"].map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex")
    }

    private struct Index {
        let empty: Bool
        let unread: Bool
        let lastPublished: String
    }

    static func snapshot(ids: Set<String>, home: URL = home,
                         now: TimeInterval = Date().timeIntervalSince1970) -> [String:String] {
        let ids = Set(ids.compactMap(CodexEntry.uuid))
        guard !ids.isEmpty else { return [:] }
        let files = (try? FileManager.default.contentsOfDirectory(at: home, includingPropertiesForKeys: nil)) ?? []
        // One prepared, indexed lookup per ID. A locked or incompatible store
        // yields no signal, never a synthetic idle or success status.
        func read(_ prefix: String, sql: String, row: (String, OpaquePointer) -> Void) {
            guard let url = files.filter({ $0.lastPathComponent.hasPrefix(prefix) && $0.pathExtension == "sqlite" })
                .max(by: { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending })
                else { return }
            var db: OpaquePointer?
            defer { sqlite3_close(db) }
            guard sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else { return }
            sqlite3_busy_timeout(db, 150)
            var statement: OpaquePointer?
            defer { sqlite3_finalize(statement) }
            guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let statement else { return }
            for id in ids {
                sqlite3_reset(statement)
                sqlite3_bind_text(statement, 1, id, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
                switch sqlite3_step(statement) {
                case SQLITE_ROW: row(id, statement)
                case SQLITE_DONE: continue
                default: return
                }
            }
        }
        func text(_ s: OpaquePointer, _ column: Int32) -> String {
            guard let value = sqlite3_column_text(s, column) else { return "" }
            return String(cString: value)
        }
        var index = [String:Index]()
        read("state_", sql: """
            SELECT t.has_user_event = 0, r.first_unread_turn IS NOT NULL, r.last_published_turn
            FROM threads t LEFT JOIN thread_read_receipts r ON t.id = r.thread_id WHERE t.id = ?1
            """) { id, s in
            index[id] = Index(empty: sqlite3_column_int(s,0) == 1, unread: sqlite3_column_int(s,1) == 1,
                              lastPublished: text(s,2))
        }
        var result = [String:String]()
        read("thread_history_", sql: """
            SELECT status, turn_id, started_at,
              CASE WHEN status = 'inProgress' THEN
                (SELECT coalesce(completed_at_ms,created_at_ms) FROM thread_items i
                 WHERE i.thread_id = t.thread_id AND i.turn_id = t.turn_id
                 ORDER BY i.rollout_ordinal DESC LIMIT 1) END
            FROM thread_turns t WHERE thread_id = ?1 ORDER BY rollout_ordinal DESC LIMIT 1
            """) { id, s in
            switch text(s,0) {
            case "completed":
                let receipt = index[id]
                result[id] = receipt?.unread == true && receipt?.lastPublished == text(s,1) ? "done" : "completed"
            case "inProgress":
                // A crashed client can leave an unfinished turn indefinitely.
                let last = max(sqlite3_column_double(s,2), sqlite3_column_double(s,3) / 1000)
                result[id] = now - last > 900 ? "stale" : "working"
            case "interrupted": result[id] = "interrupted"
            case "failed": result[id] = "failed"
            default: result[id] = "unknown"
            }
        }
        for (id, info) in index where info.empty && result[id] == nil { result[id] = "idle" }
        return result
    }
}

extension Tree {
    var trackedThreads: Set<String> {
        Set(nodes.compactMap { n in
            guard ["codex","session"].contains(n.kind), let id = CodexEntry.uuid(n.session),
                  !ancestors(n.id).contains(where: { $0.archived }) else { return nil }
            return id
        })
    }

    /// Runtime data never replaces a card's saved navigation or manual completion.
    /// Multiple cards and terminal shortcuts can refer to the same session.
    func activity(live: [LiveAgent], codex: [String:String], starting: Set<String>,
                  connected: Bool) -> [String:[String:String]] {
        var result = [String:[String:String]]()
        for n in nodes where n.kind == "session" || n.kind == "codex" {
            guard !ancestors(n.id).contains(where: { $0.archived }) else { continue }
            let id = CodexEntry.uuid(n.session)
            guard n.kind != "codex" || id != nil else { continue }
            let matches = live.filter { a in
                if let id, !a.session.isEmpty { return a.session.lowercased() == id }
                if n.kind == "session" { return n.matches(a) }
                return !n.agent.isEmpty && a.name == n.agent
            }
            let agent = matches.first { $0.status == "blocked" } ?? matches.first { $0.status == "working" } ?? matches.first
            let thread = id ?? agent.flatMap { CodexEntry.uuid($0.session) }
            let turn = thread.flatMap { codex[$0] }
            let key = thread ?? (agent.map { "pane:" + $0.pane } ?? "card:" + n.id)
            let state: String, source: String
            if starting.contains(n.id) {
                state = "starting"; source = "Branch"
            } else if let agent, ["working","blocked"].contains(agent.status) {
                state = agent.status; source = "herdr"
            } else if turn == "working" {
                state = "working"; source = "Codex"
            } else if n.status == "error" && agent == nil {
                state = "error"; source = "Branch"
            } else if agent?.status == "done" {
                state = "done"; source = "herdr"
            } else if let turn, n.kind == "codex" || agent != nil {
                state = turn; source = "Codex"
            } else if let agent {
                state = agent.status; source = "herdr"
            } else if n.kind == "session" {
                state = connected ? "offline" : "disconnected"; source = "herdr"
            } else {
                state = "unknown"; source = "Codex"
            }
            result[n.id] = ["key":key, "state":state, "source":source]
        }
        for n in nodes where n.kind == "shortcut" && !n.archived {
            if let target = n.targetID { result[n.id] = result[target] }
        }
        return result
    }
}
