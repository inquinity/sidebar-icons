import Foundation
import Testing
@testable import SidebarIconCore

/// 005: a glyph can carry one folder icon, stored in `Glyphs/` by the glyph's id.
@Suite struct GlyphFolderIconTests {
    private let svgArt = """
    <svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">\
    <rect width="1024" height="1024" fill="#3366cc"/></svg>
    """

    private func manager(_ setup: ManagerFixture, folderIcons: FakeFolderIcons? = nil) async throws -> MappingManager {
        let manager = MappingManager(container: setup.container, system: setup.system, restartFinder: {},
                                     isValidSystemSymbol: { $0 == "folder" }, glyphTool: FakeActool().runner(),
                                     folderIconWriter: folderIcons ?? SystemFolderIconWriter())
        try await manager.load()
        return manager
    }

    private func png(_ setup: ManagerFixture, _ name: String = "art.png", pixels: Int = 1024) throws -> URL {
        try writeSolidPNG(in: setup.dir.url, name: name, pixels: pixels)
    }

    private func svg(_ setup: ManagerFixture, _ name: String = "art.svg") throws -> URL {
        let url = setup.dir.url.appending(path: name)
        try Data(svgArt.utf8).write(to: url)
        return url
    }

    private func glyphFile(_ setup: ManagerFixture, _ name: String) -> URL {
        setup.container.glyphsDirectory.appending(path: name)
    }

    private func artName(_ glyph: CustomGlyph, _ ext: String) -> String {
        "\(glyph.id.uuidString.lowercased()).folder-art.\(ext)"
    }

    // MARK: - Foundation (T002)

    @Test func aZeroFourConfigurationLoadsWithNoIcons() throws {
        let setup = try ManagerFixture()
        try FileManager.default.createDirectory(at: setup.container.root, withIntermediateDirectories: true)
        let id = UUID()
        let version = UUID()
        let json = """
        {"schemaVersion": 2, "mappings": [], "assets": [],
         "glyphs": [{"id": "\(id.uuidString)", "name": "git", "versionID": "\(version.uuidString)",
                     "templateFileName": "\(version.uuidString.lowercased()).template.svg"}]}
        """
        try Data(json.utf8).write(to: setup.container.configURL)

        let loaded = try ConfigStore(container: setup.container).load()

        #expect(loaded.schemaVersion == 2)
        #expect(loaded.glyphs.map(\.folderArtFileName) == [nil])
    }

    @Test func problemsRequireTheDerivedArtFileName() {
        var glyph = CustomGlyph(name: "git")
        for good in ["png", "pdf", "svg"] {
            glyph.folderArtFileName = artName(glyph, good)
            #expect(AppConfiguration(glyphs: [glyph]).problems.isEmpty)
        }
        for bad in ["Assets.car", "../x.png", artName(glyph, "icns"), "\(UUID().uuidString.lowercased()).folder-art.png",
                    glyph.id.uuidString + ".folder-art.png"] {
            glyph.folderArtFileName = bad
            #expect(AppConfiguration(glyphs: [glyph]).problems.contains { $0.contains("unexpected file names") })
        }
    }

    @Test func saveKeepsTheArtFileWhileNamedAndDeletesItOtherwise() throws {
        let setup = try ManagerFixture()
        let store = ConfigStore(container: setup.container)
        var glyph = CustomGlyph(name: "git")
        glyph.folderArtFileName = artName(glyph, "png")
        try FileManager.default.createDirectory(at: setup.container.glyphsDirectory, withIntermediateDirectories: true)
        let file = glyphFile(setup, glyph.folderArtFileName!)
        try Data("art".utf8).write(to: file)

        try store.save(AppConfiguration(glyphs: [glyph]))
        #expect(FileManager.default.fileExists(atPath: file.path))

        var cleared = glyph
        cleared.folderArtFileName = nil
        try store.save(AppConfiguration(glyphs: [cleared]))
        #expect(!FileManager.default.fileExists(atPath: file.path))

        try Data("art".utf8).write(to: file)
        try store.save(AppConfiguration(glyphs: [glyph]))
        try store.save(AppConfiguration(glyphs: []))
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }

    // MARK: - Story 1 (T006)

    @Test func createStoresTheIconByGlyphID() async throws {
        let setup = try ManagerFixture()
        let manager = try await manager(setup)
        let art = try png(setup)

        _ = try await manager.createGlyph(name: "layers", svg: try fixture("layers-filled.svg"), folderArt: art)

        let glyph = try #require(await manager.glyphs().first)
        #expect(glyph.folderArtFileName == artName(glyph, "png"))
        #expect(try Data(contentsOf: glyphFile(setup, artName(glyph, "png"))) == Data(contentsOf: art))
        #expect(try ConfigStore(container: setup.container).load().glyphs == [glyph])
        #expect(manager.glyphFolderIconURL(for: glyph) == glyphFile(setup, artName(glyph, "png")))
    }

    @Test func refusedArtCreatesNothing() async throws {
        let setup = try ManagerFixture()
        let manager = try await manager(setup)
        let small = try png(setup, "small.png", pixels: 256)
        let before = try setup.snapshot()

        await #expect(throws: ManagerError.folderArtRefused(.masterTooSmall(name: "small.png", pixels: 256))) {
            try await manager.createGlyph(name: "layers", svg: try fixture("layers-filled.svg"), folderArt: small)
        }

        #expect(await manager.glyphs().isEmpty)
        #expect(try setup.snapshot() == before)
    }

    @Test func importAlsoTakesArt() async throws {
        let setup = try ManagerFixture()
        let manager = try await manager(setup)

        _ = try await manager.importGlyph(name: "git", template: try fixture("template-regular-m.svg"), folderArt: try png(setup))

        let glyph = try #require(await manager.glyphs().first)
        #expect(manager.glyphFolderIconURL(for: glyph) != nil)
    }

    @Test func setReplaceAndRemove() async throws {
        let setup = try ManagerFixture()
        let manager = try await manager(setup)
        _ = try await manager.createGlyph(name: "layers", svg: try fixture("layers-filled.svg"))
        let glyph = try #require(await manager.glyphs().first)
        #expect(glyph.folderArtFileName == nil)

        _ = try await manager.setGlyphFolderIcon(glyph.id, art: try png(setup))
        #expect(FileManager.default.fileExists(atPath: glyphFile(setup, artName(glyph, "png")).path))

        // A different type replaces the file; the old one is removed.
        _ = try await manager.setGlyphFolderIcon(glyph.id, art: try svg(setup))
        #expect(!FileManager.default.fileExists(atPath: glyphFile(setup, artName(glyph, "png")).path))
        #expect(FileManager.default.fileExists(atPath: glyphFile(setup, artName(glyph, "svg")).path))
        #expect(try #require(await manager.glyphs().first).folderArtFileName == artName(glyph, "svg"))

        // Refused art keeps the earlier icon.
        await #expect(throws: ManagerError.self) {
            try await manager.setGlyphFolderIcon(glyph.id, art: try png(setup, "small.png", pixels: 256))
        }
        #expect(FileManager.default.fileExists(atPath: glyphFile(setup, artName(glyph, "svg")).path))

        _ = try await manager.setGlyphFolderIcon(glyph.id, art: nil)
        #expect(try #require(await manager.glyphs().first).folderArtFileName == nil)
        #expect(!FileManager.default.fileExists(atPath: glyphFile(setup, artName(glyph, "svg")).path))
    }

    @Test func settingForAnUnknownGlyphThrows() async throws {
        let setup = try ManagerFixture()
        let manager = try await manager(setup)
        await #expect(throws: ManagerError.unknownGlyph) {
            try await manager.setGlyphFolderIcon(UUID(), art: try png(setup))
        }
    }

    @Test func redrawKeepsTheIconAndItsFile() async throws {
        let setup = try ManagerFixture()
        let manager = try await manager(setup)
        _ = try await manager.createGlyph(name: "layers", svg: try fixture("layers-filled.svg"), folderArt: try png(setup))
        let first = try #require(await manager.glyphs().first)

        _ = try await manager.updateGlyph(first.id, svg: try fixture("layers-filled.svg"))

        let second = try #require(await manager.glyphs().first)
        #expect(second.versionID != first.versionID)
        #expect(second.folderArtFileName == first.folderArtFileName)
        #expect(FileManager.default.fileExists(atPath: glyphFile(setup, artName(second, "png")).path))
    }

    @Test func reimportingATemplateKeepsTheIcon() async throws {
        let setup = try ManagerFixture()
        let manager = try await manager(setup)
        _ = try await manager.importGlyph(name: "git", template: try fixture("template-regular-m.svg"), folderArt: try png(setup))
        let first = try #require(await manager.glyphs().first)

        _ = try await manager.importGlyph(name: "git", template: try fixture("template-regular-m.svg"))

        let second = try #require(await manager.glyphs().first)
        #expect(second.id == first.id && second.folderArtFileName == first.folderArtFileName)
    }

    @Test func deletingTheGlyphRemovesTheFile() async throws {
        let setup = try ManagerFixture()
        let manager = try await manager(setup)
        _ = try await manager.createGlyph(name: "layers", svg: try fixture("layers-filled.svg"), folderArt: try png(setup))
        let glyph = try #require(await manager.glyphs().first)

        _ = try await manager.deleteGlyph(glyph.id)

        #expect(!FileManager.default.fileExists(atPath: glyphFile(setup, artName(glyph, "png")).path))
    }

    @Test func aMissingFileMeansNoIconAndNothingThrows() async throws {
        let setup = try ManagerFixture()
        let manager = try await manager(setup)
        _ = try await manager.createGlyph(name: "layers", svg: try fixture("layers-filled.svg"), folderArt: try png(setup))
        let glyph = try #require(await manager.glyphs().first)
        try FileManager.default.removeItem(at: glyphFile(setup, artName(glyph, "png")))

        #expect(manager.glyphFolderIconURL(for: glyph) == nil)
        _ = try await manager.setGlyphFolderIcon(glyph.id, art: nil)
        #expect(try #require(await manager.glyphs().first).folderArtFileName == nil)
    }

    // MARK: - Story 2 (T012)

    private func folderSetup() async throws -> (ManagerFixture, FakeFolderIcons, MappingManager) {
        let setup = try ManagerFixture()
        let fake = FakeFolderIcons(ledger: LedgerStore(url: setup.container.ledgerURL))
        return (setup, fake, try await manager(setup, folderIcons: fake))
    }

    @Test func aGlyphIconSetsTheFolderIconThroughTheUsualPath() async throws {
        let (setup, fake, manager) = try await folderSetup()
        _ = try await manager.createGlyph(name: "dev", svg: try fixture("layers-filled.svg"), folderArt: try png(setup))
        let glyph = try #require(await manager.glyphs().first)
        let added = try await manager.add(folder: URL(fileURLWithPath: setup.dev), style: .customGlyph(glyphID: glyph.id))
        let id = try #require(added.rows.first?.id)
        // Nothing is set until the owner ticks the box.
        #expect(fake.icon(setup.dev) == nil)

        let stored = try #require(manager.glyphFolderIconURL(for: glyph))
        let result = try await manager.setFolderIcon(FolderArt(master: stored), for: id)

        #expect(result.rows.first?.folderIcon == .set)
        #expect(fake.icon(setup.dev) != nil)
        let saved = try ConfigStore(container: setup.container).load()
        let setting = try #require(saved.mappings.first?.folderIcon)
        #expect(saved.assets.contains { $0.id == setting.artAssetID })
    }

    @Test func deletingTheGlyphLeavesAFolderThatAlreadyHasTheIcon() async throws {
        let (setup, fake, manager) = try await folderSetup()
        _ = try await manager.createGlyph(name: "dev", svg: try fixture("layers-filled.svg"), folderArt: try png(setup))
        let glyph = try #require(await manager.glyphs().first)
        let added = try await manager.add(folder: URL(fileURLWithPath: setup.dev), style: .customGlyph(glyphID: glyph.id))
        let id = try #require(added.rows.first?.id)
        _ = try await manager.setFolderIcon(FolderArt(master: try #require(manager.glyphFolderIconURL(for: glyph))), for: id)
        _ = try await manager.setStyle(.systemSymbol(name: "folder"), for: id)

        _ = try await manager.deleteGlyph(glyph.id)

        #expect(fake.icon(setup.dev) != nil)
        let saved = try ConfigStore(container: setup.container).load()
        let setting = try #require(saved.mappings.first?.folderIcon)
        #expect(FileManager.default.fileExists(atPath: setup.container.iconsDirectory
            .appending(path: try #require(saved.assets.first { $0.id == setting.artAssetID }).fileName).path))
    }

    @Test func mappingToAGlyphWithAnIconTouchesNoFolder() async throws {
        let (setup, fake, manager) = try await folderSetup()
        _ = try await manager.createGlyph(name: "dev", svg: try fixture("layers-filled.svg"), folderArt: try png(setup))
        let glyph = try #require(await manager.glyphs().first)

        let added = try await manager.add(folder: URL(fileURLWithPath: setup.dev), style: .customGlyph(glyphID: glyph.id))

        #expect(added.rows.first?.folderIconOptedIn == false)
        #expect(fake.state.withLock { $0.calls }.isEmpty)
        #expect(fake.icon(setup.dev) == nil)
    }

    // MARK: - Story 3 (T016)

    @Test func theGlyphKeepsItsIconWhenTheMappingIsRemoved() async throws {
        let (setup, _, manager) = try await folderSetup()
        _ = try await manager.createGlyph(name: "dev", svg: try fixture("layers-filled.svg"), folderArt: try png(setup))
        let glyph = try #require(await manager.glyphs().first)
        let added = try await manager.add(folder: URL(fileURLWithPath: setup.dev), style: .customGlyph(glyphID: glyph.id))
        let id = try #require(added.rows.first?.id)
        _ = try await manager.setFolderIcon(FolderArt(master: try #require(manager.glyphFolderIconURL(for: glyph))), for: id)

        _ = try await manager.remove(id)

        #expect(manager.glyphFolderIconURL(for: glyph) != nil)
    }

    // MARK: - Story 4 (T017)

    @Test func resetAllKeepsTheLibraryWithItsIcons() async throws {
        let (setup, fake, manager) = try await folderSetup()
        _ = try await manager.createGlyph(name: "dev", svg: try fixture("layers-filled.svg"), folderArt: try png(setup))
        _ = try await manager.importGlyph(name: "git", template: try fixture("template-regular-m.svg"))
        let glyphs = await manager.glyphs()
        let dev = try #require(glyphs.first { $0.name == "dev" })
        let added = try await manager.add(folder: URL(fileURLWithPath: setup.dev), style: .customGlyph(glyphID: dev.id))
        let id = try #require(added.rows.first?.id)
        fake.preset(setup.docs, icon: "someone-elses")
        _ = try await manager.setFolderIcon(FolderArt(master: try #require(manager.glyphFolderIconURL(for: dev))), for: id)

        let result = try await manager.resetAll()

        // What was applied is undone...
        #expect(result.rows.isEmpty)
        #expect(fake.icon(setup.dev) == nil)
        #expect(fake.icon(setup.docs) == "someone-elses")
        #expect(!FileManager.default.fileExists(atPath: setup.container.iconsDirectory.path))
        #expect(!FileManager.default.fileExists(atPath: setup.container.buildDirectory.path))
        #expect(try registryBundlesOnDisk(setup.container).isEmpty)
        // ...and the library is untouched.
        #expect(await manager.glyphs() == glyphs)
        #expect(try ConfigStore(container: setup.container).load().glyphs == glyphs)
        for glyph in glyphs {
            #expect(FileManager.default.fileExists(atPath: glyphFile(setup, glyph.templateFileName).path))
        }
        #expect(manager.glyphFolderIconURL(for: dev) != nil)
        #expect(FileManager.default.fileExists(atPath: glyphFile(setup, "Assets.car").path))
        #expect(result.messages.first?.contains("library") == true)

        // The kept glyph can be used again, and its icon is still there to offer.
        let again = try await manager.add(folder: URL(fileURLWithPath: setup.dev), style: .customGlyph(glyphID: dev.id))
        #expect(again.rows.count == 1)
        #expect(try currentRegistryBundle(setup.container).path.isEmpty == false)
    }

    // MARK: - Story 4 (T018): an unreadable configuration

    @Test func resetAllOnAnUnreadableConfigurationLeavesGlyphsFilesAlone() async throws {
        let setup = try ManagerFixture()
        try FileManager.default.createDirectory(at: setup.container.glyphsDirectory, withIntermediateDirectories: true)
        let drawing = glyphFile(setup, "kept.template.svg")
        try Data("drawing".utf8).write(to: drawing)
        try Data(#"{"schemaVersion": 3, "mappings": [], "assets": [], "glyphs": []}"#.utf8).write(to: setup.container.configURL)
        let manager = MappingManager(container: setup.container, system: setup.system, restartFinder: {},
                                     isValidSystemSymbol: { $0 == "folder" }, glyphTool: FakeActool().runner())
        try? await manager.load()

        _ = try await manager.resetAll()

        #expect(!FileManager.default.fileExists(atPath: setup.container.configURL.path))
        #expect(FileManager.default.fileExists(atPath: drawing.path))
    }

    // MARK: - Review fixes

    @Test func aLinkedArtFileIsStoredAsARealFileWithItsContent() async throws {
        let setup = try ManagerFixture()
        let manager = try await manager(setup)
        _ = try await manager.createGlyph(name: "layers", svg: try fixture("layers-filled.svg"))
        let glyph = try #require(await manager.glyphs().first)
        let real = try png(setup, "real.png")
        let link = setup.dir.url.appending(path: "link.png")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)

        _ = try await manager.setGlyphFolderIcon(glyph.id, art: link)

        let stored = glyphFile(setup, artName(glyph, "png"))
        #expect(!container(setup).isSymbolicLink(stored))
        #expect(try Data(contentsOf: stored) == Data(contentsOf: real))
    }

    @Test func aNewTypeIsInstalledBeforeTheSaveSoTheOldIconIsNeverLostFirst() async throws {
        let setup = try ManagerFixture()
        let manager = try await manager(setup)
        _ = try await manager.createGlyph(name: "layers", svg: try fixture("layers-filled.svg"), folderArt: try png(setup))
        let glyph = try #require(await manager.glyphs().first)

        _ = try await manager.setGlyphFolderIcon(glyph.id, art: try svg(setup))

        // After the call both the config and the file agree, and the old file is gone.
        let now = try #require(await manager.glyphs().first)
        #expect(now.folderArtFileName == artName(glyph, "svg"))
        #expect(FileManager.default.fileExists(atPath: glyphFile(setup, artName(glyph, "svg")).path))
        #expect(!FileManager.default.fileExists(atPath: glyphFile(setup, artName(glyph, "png")).path))
        #expect(manager.glyphFolderIconURL(for: now) != nil)
    }

    @Test func staleStagingFilesAreCleanedUp() async throws {
        let setup = try ManagerFixture()
        let manager = try await manager(setup)
        _ = try await manager.createGlyph(name: "layers", svg: try fixture("layers-filled.svg"))
        let glyph = try #require(await manager.glyphs().first)
        let stale = glyphFile(setup, artName(glyph, "png") + ".new")
        try Data("left behind".utf8).write(to: stale)

        _ = try await manager.setGlyphFolderIcon(glyph.id, art: try png(setup))

        #expect(!FileManager.default.fileExists(atPath: stale.path))
    }

    @Test func resetAllStillRemovesALinkedGlyphsFolder() async throws {
        let setup = try ManagerFixture()
        let elsewhere = setup.dir.url.appending(path: "elsewhere", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: elsewhere, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: setup.container.root, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: setup.container.glyphsDirectory, withDestinationURL: elsewhere)
        let manager = try await manager(setup)

        _ = try await manager.resetAll()

        #expect(!FileManager.default.fileExists(atPath: setup.container.glyphsDirectory.path))
        #expect(FileManager.default.fileExists(atPath: elsewhere.path))
    }

    private func container(_ setup: ManagerFixture) -> ContainerLocator { setup.container }
}
