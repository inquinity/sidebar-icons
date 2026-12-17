import Foundation
import Testing
@testable import SidebarIconCore

/// A row's Apply Now changes that row alone; Apply All (`applyNow()`) changes every row.
@Suite struct RowApplyTests {
    /// `dev` (S001) and `docs` (S002), both applied.
    private func twoMappings(_ fixture: ManagerFixture) async throws -> (MappingManager, dev: MappingRow, docs: MappingRow) {
        let manager = try await fixture.manager()
        _ = try await manager.add(folder: URL(fileURLWithPath: fixture.dev), image: fixture.png)
        let rows = try await manager.add(folder: URL(fileURLWithPath: fixture.docs), image: fixture.png).rows
        return (manager, rows[0], rows[1])
    }

    private func override(_ fixture: ManagerFixture, _ path: String) -> String? {
        fixture.system.state.withLock { $0.favorites.first { $0.path == path }?.overrideIcon }
    }

    /// What a macOS update did on 27.3: every override gone, the mappings intact.
    private func clearEveryOverride(_ fixture: ManagerFixture) {
        fixture.system.state.withLock { state in
            for index in state.favorites.indices { state.favorites[index].overrideIcon = nil }
        }
    }

    private func callsSince(_ fixture: ManagerFixture, _ start: Int) -> [String] {
        Array(fixture.system.calls.dropFirst(start))
    }

    private func state(_ result: ActionResult, _ row: MappingRow) -> MappingState? {
        result.rows.first { $0.id == row.id }?.state
    }

    @Test func rowApplySetsOnlyThatRowsOverride() async throws {
        let fixture = try ManagerFixture()
        let (manager, dev, docs) = try await twoMappings(fixture)
        let bundle = try currentRegistryBundle(fixture.container)
        clearEveryOverride(fixture)
        let start = fixture.system.calls.count

        let result = try await manager.applyNow(for: dev.id)

        #expect(state(result, dev) == .applied)
        #expect(state(result, docs) == .notApplied)
        #expect(override(fixture, fixture.docs) == nil)
        #expect(!callsSince(fixture, start).contains { $0.hasPrefix("set S002") || $0.hasPrefix("clear") })
        // The shared registry is the one a full apply leaves: reused, not rewritten.
        #expect(try currentRegistryBundle(fixture.container) == bundle)
        #expect(!callsSince(fixture, start).contains("register"))
    }

    @Test func applyAllStillSetsEveryRow() async throws {
        let fixture = try ManagerFixture()
        let (manager, dev, docs) = try await twoMappings(fixture)
        clearEveryOverride(fixture)

        let result = try await manager.applyNow()

        #expect(state(result, dev) == .applied)
        #expect(state(result, docs) == .applied)
    }

    @Test func rowApplyLeavesAnotherRowsFailedClearAlone() async throws {
        let fixture = try ManagerFixture()
        let (manager, dev, docs) = try await twoMappings(fixture)
        fixture.system.state.withLock { $0.failClearing = ["S002"] }
        _ = try await manager.setEnabled(false, for: docs.id)
        fixture.system.state.withLock {
            $0.failClearing = []
            for index in $0.favorites.indices where $0.favorites[index].path == fixture.dev {
                $0.favorites[index].overrideIcon = nil
            }
        }
        let start = fixture.system.calls.count

        let result = try await manager.applyNow(for: dev.id)

        #expect(state(result, dev) == .applied)
        guard case .error = state(result, docs) else { Issue.record("expected docs to keep its error"); return }
        #expect(override(fixture, fixture.docs) == "S002")
        #expect(!callsSince(fixture, start).contains("clear S002"))

        // Apply All retries it.
        let all = try await manager.applyNow()
        #expect(state(all, docs) == .off)
        #expect(override(fixture, fixture.docs) == nil)
    }

    @Test func rowApplyLeavesARemovedMappingsFailedClearForApplyAll() async throws {
        let fixture = try ManagerFixture()
        let (manager, dev, docs) = try await twoMappings(fixture)
        fixture.system.state.withLock { $0.failClearing = ["S002"] }
        _ = try await manager.remove(docs.id)
        fixture.system.state.withLock {
            $0.failClearing = []
            for index in $0.favorites.indices where $0.favorites[index].path == fixture.dev {
                $0.favorites[index].overrideIcon = nil
            }
        }
        let start = fixture.system.calls.count

        let result = try await manager.applyNow(for: dev.id)

        #expect(state(result, dev) == .applied)
        #expect(override(fixture, fixture.docs) == "S002")
        #expect(!callsSince(fixture, start).contains("clear S002"))
        let recorded = try LedgerStore(url: fixture.container.ledgerURL).entries()
        #expect(recorded.contains { $0.kind == .sidebarOverride && $0.osType == "S002" })

        _ = try await manager.applyNow()
        #expect(override(fixture, fixture.docs) == nil)
    }

    @Test func rowApplyRetriesItsOwnFailedClear() async throws {
        let fixture = try ManagerFixture()
        let (manager, _, docs) = try await twoMappings(fixture)
        fixture.system.state.withLock { $0.failClearing = ["S002"] }
        _ = try await manager.setEnabled(false, for: docs.id)
        fixture.system.state.withLock { $0.failClearing = [] }

        let result = try await manager.applyNow(for: docs.id)

        #expect(state(result, docs) == .off)
        #expect(override(fixture, fixture.docs) == nil)
    }

    @Test func rowApplyKeepsAnotherRowsFailureAndReportsOnlyItsOwn() async throws {
        let fixture = try ManagerFixture()
        let (manager, dev, docs) = try await twoMappings(fixture)
        clearEveryOverride(fixture)
        fixture.system.state.withLock { $0.failSetting = [fixture.docs] }
        let failed = try await manager.applyNow()
        guard case .error(let reason) = state(failed, docs) else { Issue.record("expected docs to fail"); return }
        fixture.system.state.withLock { state in
            for index in state.favorites.indices where state.favorites[index].path == fixture.dev {
                state.favorites[index].overrideIcon = nil
            }
        }

        let result = try await manager.applyNow(for: dev.id)

        #expect(state(result, dev) == .applied)
        #expect(state(result, docs) == .error(reason))
        #expect(!result.messages.contains { $0.contains("DevDocs") })
    }

    @Test func rowApplyWithNothingToChangeAsksForNoRefresh() async throws {
        let fixture = try ManagerFixture()
        let (manager, dev, _) = try await twoMappings(fixture)

        #expect(try await manager.applyNow(for: dev.id).needsRefresh == false)
    }

    @Test func rowApplyRefusesAnUnknownMapping() async throws {
        let fixture = try ManagerFixture()
        let (manager, _, _) = try await twoMappings(fixture)

        await #expect(throws: ManagerError.unknownMapping) { try await manager.applyNow(for: UUID()) }
    }
}
