import Foundation
import Testing
import WakTrainerCoreModels
import WakTrainerServiceWorkoutStorage

@MainActor
struct FileWorkoutRoutineRepositoryTests {
    @Test func savesRestoresUpdatesAndIsolatesAccounts() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let owner = UUID()
        let repository = try FileWorkoutRoutineRepository(ownerUserID: owner, directory: directory)
        var plan = WorkoutRoutine(name: "Legs", exercises: [
            RoutineExercise(exerciseID: "squat", name: "Squat", equipment: .barbell,
                            sets: [RoutineSet(repetitions: 8, weightKilograms: 80)])
        ])
        try repository.saveRoutine(plan)
        let restored = try FileWorkoutRoutineRepository(ownerUserID: owner, directory: directory)
        #expect(try restored.fetchRoutines() == [plan])
        let other = try FileWorkoutRoutineRepository(ownerUserID: UUID(), directory: directory)
        let guest = try FileWorkoutRoutineRepository(ownerUserID: nil, directory: directory)
        #expect(try other.fetchRoutines().isEmpty)
        #expect(try guest.fetchRoutines().isEmpty)
        plan.name = "Leg day"
        try restored.saveRoutine(plan)
        #expect(try repository.fetchRoutines() == [plan])
        try restored.deleteRoutine(id: plan.id)
        #expect(try repository.fetchRoutines().isEmpty)
    }

    @Test func corruptDataIsNotSilentlyOverwritten() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("guest.json")
        let corrupt = Data("invalid".utf8)
        try corrupt.write(to: url)
        let repository = try FileWorkoutRoutineRepository(ownerUserID: nil, directory: directory)
        #expect(throws: (any Error).self) { try repository.fetchRoutines() }
        #expect(throws: (any Error).self) { try repository.deleteRoutine(id: UUID()) }
        #expect(try Data(contentsOf: url) == corrupt)
    }
}
