import Foundation
import WakTrainerCoreModels
import WakTrainerDomainWorkout

/// Separate local JSON store: no change to the existing SwiftData session schema.
/// Files are account-scoped; a local guest never falls back to another account.
@MainActor
public final class FileWorkoutRoutineRepository: WorkoutRoutineRepository {
    private let fileURL: URL
    private let fileManager: FileManager

    public init(ownerUserID: UUID?, directory: URL? = nil,
                fileManager: FileManager = .default) throws {
        self.fileManager = fileManager
        let base: URL
        if let directory {
            base = directory
        } else {
            base = try fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                       appropriateFor: nil, create: true)
                .appendingPathComponent("WakTrainer", isDirectory: true)
                .appendingPathComponent("Routines", isDirectory: true)
        }
        let owner = ownerUserID.map { "account-" + $0.uuidString.lowercased() } ?? "guest"
        self.fileURL = base.appendingPathComponent(owner + ".json")
    }

    public func fetchRoutines() throws -> [WorkoutRoutine] {
        let data: Data
        do { data = try Data(contentsOf: fileURL) }
        catch let error as CocoaError where error.code == .fileReadNoSuchFile { return [] }
        let routines = try JSONDecoder().decode([WorkoutRoutine].self, from: data)
        for routine in routines { try routine.validate() }
        guard Set(routines.map(\.id)).count == routines.count else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return routines.sorted {
            if $0.updatedAt == $1.updatedAt { return $0.id.uuidString < $1.id.uuidString }
            return $0.updatedAt > $1.updatedAt
        }
    }

    public func saveRoutine(_ routine: WorkoutRoutine) throws {
        try routine.validate()
        var routines = try fetchRoutines()
        if let index = routines.firstIndex(where: { $0.id == routine.id }) {
            routines[index] = routine
        } else {
            routines.append(routine)
        }
        try write(routines)
    }

    public func deleteRoutine(id: UUID) throws {
        var routines = try fetchRoutines()
        routines.removeAll { $0.id == id }
        try write(routines)
    }

    private func write(_ routines: [WorkoutRoutine]) throws {
        try fileManager.createDirectory(at: fileURL.deletingLastPathComponent(),
                                        withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(routines)
        try data.write(to: fileURL, options: .atomic)
    }
}
