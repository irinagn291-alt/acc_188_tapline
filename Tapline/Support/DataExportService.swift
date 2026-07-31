import Foundation

enum DataExportService {
    static func exportSessionsCSV(_ sessions: [SessionResult]) throws -> URL {
        var csv = "id,training_id,started_at,duration_seconds,score,hits,misses,decoy_hits,expired,accuracy,avg_reaction_ms,best_reaction_ms,stability,rhythm_accuracy,endurance_ratio,max_combo,rank,xp,personal_best\n"
        let formatter = ISO8601DateFormatter()
        for s in sessions {
            let rhythm = s.rhythmAccuracy.map { String($0) } ?? ""
            csv += [
                s.id.uuidString,
                s.trainingID.uuidString,
                formatter.string(from: s.startedAt),
                String(s.durationSeconds),
                String(s.score),
                String(s.hits),
                String(s.misses),
                String(s.decoyHits),
                String(s.expiredTargets),
                String(s.accuracy),
                String(s.averageReactionMs),
                String(s.bestReactionMs),
                String(s.stability),
                rhythm,
                String(s.enduranceRatio),
                String(s.maxCombo),
                s.rank.rawValue,
                String(s.experienceEarned),
                s.wasPersonalBest ? "1" : "0"
            ].joined(separator: ",") + "\n"
        }
        let docs = try FileManager.default.url(
            for: .documentDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let dir = docs.appendingPathComponent("Exports", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let name = "sessions-\(formatter.string(from: Date()).replacingOccurrences(of: ":", with: "-")).csv"
        let url = dir.appendingPathComponent(name)
        try csv.write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}
