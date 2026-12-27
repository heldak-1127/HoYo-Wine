import AppKit
import Combine
import CryptoKit
import Darwin
import Foundation

// MARK: - Constants & Preferences

let kCompatMarkerName = ".hoyo-compat-v1"
let kAcceptedLaunchModes = ["Launcher", "Genshin", "StarRail", "ZZZ", "BH3", "PetitPlanet", "Diagnose"]
private let kFallbackVersion = "Beta-3"

enum HoYoGameID: String, CaseIterable, Identifiable {
    case genshin = "genshin"
    case starrail = "starrail"
    case zzz = "zzz"
    case bh3 = "bh3"
    case petitplanet = "petitplanet"

    var id: String { rawValue }

    var isSupported: Bool { true }

    var unsupportedReason: String { "" }

    static var supportedCases: [HoYoGameID] { allCases }

    var displayName: String {
        switch self {
        case .genshin: return "原神"
        case .starrail: return "崩坏：星穹铁道"
        case .zzz: return "绝区零"
        case .bh3: return "崩坏3"
        case .petitplanet: return "星布谷地"
        }
    }

    var englishTitle: String {
        switch self {
        case .genshin: return "GENSHIN IMPACT"
        case .starrail: return "HONKAI: STAR RAIL"
        case .zzz: return "ZENLESS ZONE ZERO"
        case .bh3: return "HONKAI IMPACT 3RD"
        case .petitplanet: return "PETIT PLANET"
        }
    }

    var tagline: String {
        switch self {
        case .genshin: return "提瓦特大陆 · 开放世界冒险"
        case .starrail: return "星穹列车 · 银河回合制冒险"
        case .zzz: return "新艾利都 · 都市动作冒险"
        case .bh3: return "休伯利安 · 为世界上所有的美好而战"
        case .petitplanet: return "居谷地，见繁星"
        }
    }

    var folderName: String {
        switch self {
        case .genshin: return "Genshin"
        case .starrail: return "StarRail"
        case .zzz: return "ZZZ"
        case .bh3: return "BH3"
        case .petitplanet: return "PetitPlanet"
        }
    }

    var launchMode: String {
        switch self {
        case .genshin: return "Genshin"
        case .starrail: return "StarRail"
        case .zzz: return "ZZZ"
        case .bh3: return "BH3"
        case .petitplanet: return "PetitPlanet"
        }
    }

    var symbolName: String {
        switch self {
        case .genshin: return "sparkles"
        case .starrail: return "moon.stars.fill"
        case .zzz: return "bolt.circle.fill"
        case .bh3: return "flame.fill"
        case .petitplanet: return "leaf.fill"
        }
    }

    var hypGameId: String {
        switch self {
        case .genshin: return "1Z8W5NHUQb"
        case .starrail: return "64kMb5iAWu"
        case .zzz: return "x6znKlJ0xK"
        case .bh3: return "osvnlOc0S8"
        case .petitplanet: return "ERYDdvf0w8"
        }
    }

    var hypBiz: String {
        switch self {
        case .genshin: return "hk4e_cn"
        case .starrail: return "hkrpg_cn"
        case .zzz: return "nap_cn"
        case .bh3: return "bh3_cn"
        case .petitplanet: return "hyg_cn"
        }
    }

    var exeCandidates: [String] {
        switch self {
        case .genshin:
            return ["YuanShen.exe", "GenshinImpact.exe",
                    "Genshin Impact Game/YuanShen.exe", "Genshin Impact Game/GenshinImpact.exe"]
        case .starrail:
            return ["StarRail.exe", "Games/StarRail.exe", "Star Rail/StarRail.exe", "Star Rail Game/StarRail.exe"]
        case .zzz:
            return ["ZenlessZoneZero.exe", "Games/ZenlessZoneZero.exe", "ZenlessZoneZero Game/ZenlessZoneZero.exe"]
        case .bh3:
            return ["BH3.exe", "Games/BH3.exe", "Honkai Impact 3rd/BH3.exe", "Honkai Impact 3rd/Games/BH3.exe",
                    "Honkai Impact 3rd Game/BH3.exe", "Honkai Impact 3/Games/BH3.exe",
                    "BH3 Game/BH3.exe", "崩坏3/BH3.exe", "崩坏3/Games/BH3.exe"]
        case .petitplanet:
            return ["PetitPlanet.exe", "Games/PetitPlanet.exe", "PetitPlanet Game/PetitPlanet.exe"]
        }
    }

    /// Hero banner bespoke gradient accent colors (left -> right)
    var heroColors: (NSColor, NSColor, NSColor) {
        switch self {
        case .genshin:
            return (
                NSColor(srgbRed: 0.045, green: 0.130, blue: 0.250, alpha: 1),
                NSColor(srgbRed: 0.080, green: 0.235, blue: 0.390, alpha: 1),
                NSColor(srgbRed: 0.125, green: 0.340, blue: 0.440, alpha: 1)
            )
        case .starrail:
            return (
                NSColor(srgbRed: 0.065, green: 0.075, blue: 0.185, alpha: 1),
                NSColor(srgbRed: 0.140, green: 0.125, blue: 0.300, alpha: 1),
                NSColor(srgbRed: 0.230, green: 0.195, blue: 0.340, alpha: 1)
            )
        case .zzz:
            return (
                NSColor(srgbRed: 0.085, green: 0.095, blue: 0.115, alpha: 1),
                NSColor(srgbRed: 0.110, green: 0.190, blue: 0.175, alpha: 1),
                NSColor(srgbRed: 0.230, green: 0.275, blue: 0.115, alpha: 1)
            )
        case .bh3:
            return (
                NSColor(srgbRed: 0.085, green: 0.065, blue: 0.175, alpha: 1),
                NSColor(srgbRed: 0.215, green: 0.095, blue: 0.275, alpha: 1),
                NSColor(srgbRed: 0.120, green: 0.230, blue: 0.380, alpha: 1)
            )
        case .petitplanet:
            return (
                NSColor(srgbRed: 0.045, green: 0.110, blue: 0.165, alpha: 1),
                NSColor(srgbRed: 0.070, green: 0.220, blue: 0.235, alpha: 1),
                NSColor(srgbRed: 0.135, green: 0.305, blue: 0.220, alpha: 1)
            )
        }
    }
}

enum HoYoRegion: String, CaseIterable {
    case cn = "cn"
    case os = "os"

    var title: String {
        switch self {
        case .cn: return "国服"
        case .os: return "国际服"
        }
    }
}

enum RuntimeSource: String, CaseIterable {
    case opensource = "opensource"
    case crossover = "crossover"

    var title: String {
        switch self {
        case .opensource: return "开源 Wine + DXMT"
        case .crossover: return "本机 CrossOver 引擎"
        }
    }
}

enum GraphicsBackend: String, CaseIterable {
    case dxmt = "dxmt"
    case d3dmetal = "d3dmetal"
    case wined3d = "wined3d"

    var title: String {
        switch self {
        case .dxmt: return "DXMT (开源 Metal，推荐)"
        case .d3dmetal: return "D3DMetal (Apple GPTK)"
        case .wined3d: return "WineD3D (兼容回退)"
        }
    }

    var shortTitle: String {
        switch self {
        case .dxmt: return "流畅模式"
        case .d3dmetal: return "苹果图形加速"
        case .wined3d: return "兼容模式"
        }
    }
}

struct GameProfileConfig: Equatable {
    var game: HoYoGameID
    var region: HoYoRegion = .cn
    var backend: GraphicsBackend = .dxmt
    var metalHUD: Bool = false
    var metalFX: Bool = false
    var msync: Bool = true
    var retina: Bool = true
    var extraArgs: String = ""
}

enum CustomBackdropPreset: String, CaseIterable, Codable {
    case aurora = "aurora"
    case cyber = "cyber"
    case sunset = "sunset"

    var title: String {
        switch self {
        case .aurora: return "深海"
        case .cyber: return "霓虹"
        case .sunset: return "暮光"
        }
    }
}

enum CustomCompatMode: String, CaseIterable, Codable {
    case direct = "direct"
    case proton = "proton"
    case jadeite = "jadeite"

    var title: String {
        switch self {
        case .direct: return "直启"
        case .proton: return "Proton Steam"
        case .jadeite: return "Jadeite"
        }
    }
}

struct CustomGameConfig: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var englishTitle: String
    var tagline: String
    var exePath: String
    var iconPath: String
    var backdrop: CustomBackdropPreset
    var compatMode: CustomCompatMode = .proton
    var timeoutFix: Bool = false
    var disableGpuSkinning: Bool = false
    var extraArgs: String
}

struct HiddenGeekConfig: Codable, Equatable {
    var msyncQLimit: Int = 256
    var dxmtMaxFPS: Int = 120
    var wineDebugChannel: String = "-all"
    var zfBrowserSoftware: Bool = true
    var globalExtraArgs: String = ""
    var customEnvText: String = ""
}

struct GameInstallInfo: Equatable {
    let game: HoYoGameID
    let prefixReady: Bool
    let executablePath: String?
    let profile: GameProfileConfig
    let installedVersion: String?
    let localGameVersion: String?
}

// MARK: - Official HoYoPlay Read-Only Feed Models

struct HoYoFeedBanner: Codable, Equatable {
    let id: String
    let imageURL: String
    let linkURL: String
}

enum HoYoFeedPostCategory: String, CaseIterable, Codable {
    case activity = "POST_TYPE_ACTIVITY"
    case announce = "POST_TYPE_ANNOUNCE"
    case info = "POST_TYPE_INFO"

    var title: String {
        switch self {
        case .activity: return "活动"
        case .announce: return "公告"
        case .info: return "资讯"
        }
    }
}

struct HoYoFeedPost: Codable, Equatable {
    let id: String
    let category: HoYoFeedPostCategory
    let title: String
    let date: String
    let linkURL: String
}

struct HoYoGameOfficialFeed: Codable, Equatable {
    let gameRawValue: String
    var backgroundURL: String?
    var videoURL: String?
    var themeURL: String?
    var featureLinkURL: String?
    var latestVersion: String?
    var preDownloadVersion: String?
    var banners: [HoYoFeedBanner]
    var posts: [HoYoFeedPost]
    var fetchedAt: TimeInterval
}

enum AppPrefs {
    static let installRoot = "hoyoInstallRoot"
    static let selectedGame = "hoyoSelectedGame"
    static let enabledGames = "hoyoEnabledGames"
    static let defaultRegion = "hoyoDefaultRegion"
    static let defaultBackend = "hoyoDefaultBackend"
    static let runtimeSource = "hoyoRuntimeSource"
    static let installerExePath = "hoyoInstallerExePath"
    static let offlineRuntimeArchive = "hoyoOfflineRuntimeArchive"
    static let offlineWineArchive = "hoyoOfflineWineArchive"
    static let offlineDXMTArchive = "hoyoOfflineDXMTArchive"
    static let createDesktopShortcuts = "hoyoCreateDesktopShortcuts"
    static let selectedTab = "hoyoSelectedTab"
    static let selectedSection = "hoyoSelectedSection"
    static let railOrder = "hoyoRailOrder"
    static let customGames = "hoyoCustomGames"
    static let hiddenGeekConfig = "hoyoHiddenGeekConfig"
    static let officialFeedEnabled = "hoyoOfficialFeedEnabled"
    static let officialVideoEnabled = "hoyoOfficialVideoEnabled"
    static let officialFeedExpanded = "hoyoOfficialFeedExpanded"
    static let globalEngineSync = "hoyoGlobalEngineSync"

    static func defaultInstallRootPath(bundleURL: URL = Bundle.main.bundleURL) -> String {
        let parent = bundleURL.resolvingSymlinksInPath().deletingLastPathComponent().standardizedFileURL
        let home = URL(fileURLWithPath: NSHomeDirectory()).standardizedFileURL
        let sharedRoots: Set<String> = [
            "/",
            "/Applications",
            "/System/Applications",
            home.path,
            home.appendingPathComponent("Applications").path,
            home.appendingPathComponent("Desktop").path,
            home.appendingPathComponent("Downloads").path,
            home.appendingPathComponent("Documents").path,
            "/tmp",
            "/private/tmp"
        ]
        let parentPath = parent.path
        if !sharedRoots.contains(parentPath),
           (!parentPath.hasPrefix("/Volumes/") || parent.pathComponents.count > 3),
           parent.lastPathComponent != "Apps" {
            return parentPath
        }
        return home.appendingPathComponent("Desktop/HoYo Wine").path
    }

    static var installRootValue: String {
        get {
            let parent = Bundle.main.bundleURL.resolvingSymlinksInPath().deletingLastPathComponent().standardizedFileURL
            if parent.lastPathComponent != "Apps",
               FileManager.default.fileExists(atPath: parent.appendingPathComponent(kCompatMarkerName).path) {
                return parent.path
            }
            let v = (UserDefaults.standard.string(forKey: installRoot) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !v.isEmpty {
                let expanded = expandUserPath(v)
                if FileManager.default.fileExists(atPath: expanded) {
                    return v
                }
            }
            return defaultInstallRootPath()
        }
        set {
            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            UserDefaults.standard.set(trimmed, forKey: installRoot)
        }
    }

    static var selectedGameValue: HoYoGameID {
        get {
            let g = HoYoGameID(rawValue: UserDefaults.standard.string(forKey: selectedGame) ?? "") ?? .genshin
            return g.isSupported ? g : .genshin
        }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: selectedGame) }
    }

    static var enabledGamesValue: Set<HoYoGameID> {
        get {
            guard let arr = UserDefaults.standard.stringArray(forKey: enabledGames), !arr.isEmpty else {
                return Set(HoYoGameID.supportedCases)
            }
            let parsed = Set(arr.compactMap { HoYoGameID(rawValue: $0) }).filter(\.isSupported)
            return parsed.isEmpty ? Set(HoYoGameID.supportedCases) : parsed
        }
        set {
            let ordered = HoYoGameID.allCases.filter { newValue.contains($0) }.map(\.rawValue)
            UserDefaults.standard.set(ordered, forKey: enabledGames)
        }
    }

    static var defaultRegionValue: HoYoRegion {
        get { .cn }
        set { UserDefaults.standard.set(HoYoRegion.cn.rawValue, forKey: defaultRegion) }
    }

    static var defaultBackendValue: GraphicsBackend {
        get { GraphicsBackend(rawValue: UserDefaults.standard.string(forKey: defaultBackend) ?? "") ?? .dxmt }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: defaultBackend) }
    }

    static var runtimeSourceValue: RuntimeSource {
        get { RuntimeSource(rawValue: UserDefaults.standard.string(forKey: runtimeSource) ?? "") ?? .opensource }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: runtimeSource) }
    }

    static var installerExePathValue: String {
        get { (UserDefaults.standard.string(forKey: installerExePath) ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        set { UserDefaults.standard.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines), forKey: installerExePath) }
    }

    static var offlineRuntimeArchiveValue: String {
        get { (UserDefaults.standard.string(forKey: offlineRuntimeArchive) ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        set { UserDefaults.standard.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines), forKey: offlineRuntimeArchive) }
    }

    static var offlineWineArchiveValue: String {
        get { (UserDefaults.standard.string(forKey: offlineWineArchive) ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        set { UserDefaults.standard.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines), forKey: offlineWineArchive) }
    }

    static var offlineDXMTArchiveValue: String {
        get { (UserDefaults.standard.string(forKey: offlineDXMTArchive) ?? "").trimmingCharacters(in: .whitespacesAndNewlines) }
        set { UserDefaults.standard.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines), forKey: offlineDXMTArchive) }
    }

    static var createDesktopShortcutsValue: Bool {
        get {
            UserDefaults.standard.object(forKey: createDesktopShortcuts) == nil
                ? true
                : UserDefaults.standard.bool(forKey: createDesktopShortcuts)
        }
        set { UserDefaults.standard.set(newValue, forKey: createDesktopShortcuts) }
    }

    static var selectedTabValue: Int {
        get { UserDefaults.standard.integer(forKey: selectedTab) }
        set { UserDefaults.standard.set(newValue, forKey: selectedTab) }
    }

    static var selectedSectionValue: Int {
        get { UserDefaults.standard.integer(forKey: selectedSection) }
        set { UserDefaults.standard.set(newValue, forKey: selectedSection) }
    }

    static var railOrderValue: [String] {
        get { UserDefaults.standard.stringArray(forKey: railOrder) ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: railOrder) }
    }

    static var customGamesValue: [CustomGameConfig] {
        get {
            guard let data = UserDefaults.standard.data(forKey: customGames),
                  let decoded = try? JSONDecoder().decode([CustomGameConfig].self, from: data) else {
                return []
            }
            return decoded
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                UserDefaults.standard.set(data, forKey: customGames)
            }
        }
    }

    static var hiddenGeekConfigValue: HiddenGeekConfig {
        get {
            guard let data = UserDefaults.standard.data(forKey: hiddenGeekConfig),
                  let decoded = try? JSONDecoder().decode(HiddenGeekConfig.self, from: data) else {
                return HiddenGeekConfig()
            }
            return decoded
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                UserDefaults.standard.set(data, forKey: hiddenGeekConfig)
            }
        }
    }

    static var officialFeedEnabledValue: Bool {
        get {
            UserDefaults.standard.object(forKey: officialFeedEnabled) == nil
                ? true
                : UserDefaults.standard.bool(forKey: officialFeedEnabled)
        }
        set { UserDefaults.standard.set(newValue, forKey: officialFeedEnabled) }
    }

    static var officialVideoEnabledValue: Bool {
        get {
            UserDefaults.standard.object(forKey: officialVideoEnabled) == nil
                ? true
                : UserDefaults.standard.bool(forKey: officialVideoEnabled)
        }
        set { UserDefaults.standard.set(newValue, forKey: officialVideoEnabled) }
    }

    static var officialFeedCollapsedValue: Bool {
        get { !UserDefaults.standard.bool(forKey: officialFeedExpanded) }
        set { UserDefaults.standard.set(!newValue, forKey: officialFeedExpanded) }
    }

    static var globalEngineSyncValue: Bool {
        get {
            UserDefaults.standard.object(forKey: globalEngineSync) == nil
                ? true
                : UserDefaults.standard.bool(forKey: globalEngineSync)
        }
        set { UserDefaults.standard.set(newValue, forKey: globalEngineSync) }
    }
}

// MARK: - Low-level Process, Locking & Relocatable Shortcut Helpers

func expandUserPath(_ raw: String) -> String {
    (raw.trimmingCharacters(in: .whitespacesAndNewlines) as NSString).expandingTildeInPath
}

func makeCleanShellEnv() -> [String: String] {
    [
        "PATH": "/usr/bin:/bin:/usr/sbin:/sbin",
        "HOME": NSHomeDirectory(),
        "TMPDIR": NSTemporaryDirectory(),
        "LANG": "zh_CN.UTF-8"
    ]
}

func makeError(_ detail: String) -> NSError {
    NSError(domain: "HoYoCompat", code: 1, userInfo: [NSLocalizedDescriptionKey: detail])
}

func showModalAlert(_ title: String, _ detail: String) {
    let a = NSAlert()
    a.messageText = title
    a.informativeText = detail
    a.addButton(withTitle: "好")
    NSApp.activate(ignoringOtherApps: true)
    a.runModal()
}

func acquireSessionLock(at root: String) throws -> Int32 {
    var directory = stat()
    guard lstat(root, &directory) == 0, (directory.st_mode & S_IFMT) == S_IFDIR else {
        throw makeError("安装目录不存在或是符号链接，请先连接外置磁盘或检查目录路径")
    }
    let fd = open(root + "/.session.lock", O_CREAT | O_RDWR | O_NOFOLLOW | O_CLOEXEC, S_IRUSR | S_IWUSR)
    guard fd >= 0 else {
        throw makeError("无法创建或打开运行锁，请检查安装目录权限（运行锁不能是符号链接）")
    }
    var info = stat()
    guard fstat(fd, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG else {
        close(fd)
        throw makeError("运行锁不是普通文件，请检查安装目录")
    }
    guard flock(fd, LOCK_EX | LOCK_NB) == 0 else {
        close(fd)
        throw makeError("当前有正在运行的安装、更新或米游任务，请先正常退出后重试")
    }
    return fd
}

// MARK: - Star Rail 15s /etc/hosts Launchd Helper (Ported from HoYoBridge)

enum StarRailStartupHelper {
    private static let label = "com.hoyocompat.StartupHelper"
    private static let installedPath = "/Library/PrivilegedHelperTools/" + label
    private static let plistPath = "/Library/LaunchDaemons/" + label + ".plist"
    private static let socketPath = "/var/run/" + label + ".sock"

    static func activateSync(helperBinaryPath: String) throws {
        let source = URL(fileURLWithPath: helperBinaryPath)
        guard FileManager.default.isExecutableFile(atPath: source.path) else {
            throw makeError("星铁启动辅助程序缺失：\(source.path)")
        }
        if !installationMatches(source) {
            try install(source)
        }
        try requestActivation()
    }

    private static func installationMatches(_ source: URL) -> Bool {
        let manager = FileManager.default
        guard let attributes = try? manager.attributesOfItem(atPath: installedPath),
              attributes[.type] as? FileAttributeType == .typeRegular,
              (attributes[.ownerAccountID] as? NSNumber)?.intValue == 0,
              let mode = (attributes[.posixPermissions] as? NSNumber)?.intValue, mode & 0o022 == 0,
              let plistAttributes = try? manager.attributesOfItem(atPath: plistPath),
              plistAttributes[.type] as? FileAttributeType == .typeRegular,
              (plistAttributes[.ownerAccountID] as? NSNumber)?.intValue == 0,
              let plistMode = (plistAttributes[.posixPermissions] as? NSNumber)?.intValue, plistMode & 0o022 == 0,
              let bytes = try? Data(contentsOf: URL(fileURLWithPath: installedPath)),
              let expected = try? Data(contentsOf: source),
              SHA256.hash(data: bytes) == SHA256.hash(data: expected),
              let plistBytes = try? Data(contentsOf: URL(fileURLWithPath: plistPath)),
              let configuration = try? PropertyListSerialization.propertyList(from: plistBytes, format: nil) as? [String: Any],
              configuration["ProgramArguments"] as? [String] == [installedPath, String(getuid())] else {
            return false
        }
        return true
    }

    private static func install(_ source: URL) throws {
        let temporary = FileManager.default.temporaryDirectory
            .appendingPathComponent("hoyowine-helper-\(UUID().uuidString).plist")
        defer { try? FileManager.default.removeItem(at: temporary) }
        let config: [String: Any] = [
            "Label": label,
            "ProgramArguments": [installedPath, String(getuid())],
            "RunAtLoad": true,
            "KeepAlive": ["SuccessfulExit": false],
            "ThrottleInterval": 5,
            "Sockets": [
                "Requests": [
                    "SockPathName": socketPath,
                    "SockPathMode": 0o666,
                    "SockType": "stream"
                ]
            ]
        ]
        try PropertyListSerialization.data(fromPropertyList: config, format: .xml, options: 0)
            .write(to: temporary, options: .atomic)
        let command = "/bin/launchctl bootout system/\(label) >/dev/null 2>&1 || true; "
            + "/usr/bin/install -d -o root -g wheel -m 755 /Library/PrivilegedHelperTools && "
            + "/usr/bin/install -o root -g wheel -m 755 \(quote(source.path)) \(quote(installedPath)) && "
            + "/usr/bin/install -o root -g wheel -m 644 \(quote(temporary.path)) \(quote(plistPath)) && "
            + "/bin/launchctl bootstrap system \(quote(plistPath))"
        let encoded = command
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", "do shell script \"\(encoded)\" with administrator privileges"]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0, installationMatches(source) else {
            throw makeError("首次启动星铁需要一次管理员授权来装 hosts 辅助程序，授权后重试即可。")
        }
    }

    private static func requestActivation() throws {
        for _ in 0..<30 {
            if FileManager.default.fileExists(atPath: socketPath) { break }
            Thread.sleep(forTimeInterval: 0.1)
        }
        let descriptor = socket(AF_UNIX, SOCK_STREAM, 0)
        guard descriptor >= 0 else { throw makeError("无法连接星铁启动辅助程序。") }
        defer { close(descriptor) }
        var timeout = timeval(tv_sec: 8, tv_usec: 0)
        setsockopt(descriptor, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout.size(ofValue: timeout)))
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(socketPath.utf8) + [0]
        withUnsafeMutableBytes(of: &address.sun_path) { buffer in buffer.copyBytes(from: bytes) }
        address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
        let connected = withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.connect(descriptor, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard connected == 0 else {
            throw makeError("星铁启动辅助程序未能连接，请重试。")
        }
        var noSignal: Int32 = 1
        setsockopt(descriptor, SOL_SOCKET, SO_NOSIGPIPE, &noSignal, socklen_t(MemoryLayout.size(ofValue: noSignal)))
        let sent = "START\n".withCString { Darwin.write(descriptor, $0, 6) }
        guard sent == 6 else { throw makeError("星铁启动辅助程序未响应。") }
        var reply = [UInt8](repeating: 0, count: 6)
        var count = 0
        while count < reply.count {
            let received = reply.withUnsafeMutableBytes {
                Darwin.read(descriptor, $0.baseAddress!.advanced(by: count), 6 - count)
            }
            guard received > 0 else { throw makeError("星铁启动辅助程序未确认完成，请稍后重试。") }
            count += received
        }
        guard String(bytes: reply, encoding: .utf8) == "READY\n" else {
            throw makeError("星铁启动辅助程序未能建立 /etc/hosts 兼容窗口，系统已有 hosts 配置保持原样。")
        }
    }

    private static func quote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}

func runActivateStarRailHostsCLI(_ arguments: [String]) -> Int32 {
    guard arguments.count >= 3 else {
        fputs("用法：HoYoCompatLauncher --activate-starrail-hosts HELPER_BINARY\n", stderr)
        return 2
    }
    do {
        try StarRailStartupHelper.activateSync(helperBinaryPath: arguments[2])
        return 0
    } catch {
        fputs(error.localizedDescription + "\n", stderr)
        return 1
    }
}

private final class HoYoBrowserFocusBridge {
    private let gameMode: String
    private let stopSem = DispatchSemaphore(value: 0)
    private let stateLock = NSLock()
    private var stopped = false
    private var thread: Thread?

    init(gameMode: String) {
        self.gameMode = gameMode
    }

    func start() {
        let t = Thread { [weak self] in
            self?.runLoop()
        }
        t.name = "com.hoyocompat.browser-focus-bridge"
        t.qualityOfService = .utility
        thread = t
        t.start()
    }

    func stop() {
        stateLock.lock()
        let alreadyStopped = stopped
        stopped = true
        stateLock.unlock()
        if !alreadyStopped {
            stopSem.signal()
        }
    }

    private func isStopped() -> Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return stopped
    }

    private func runLoop() {
        var lastZfbPid: pid_t = 0
        var lastZfbVisible = false
        while !isStopped() {
            let (gameApp, zfbApp) = findWineApps()
            let currentZfbPid = zfbApp?.processIdentifier ?? 0
            if currentZfbPid != lastZfbPid {
                lastZfbPid = currentZfbPid
                lastZfbVisible = false
            }

            if let zfbApp {
                let visible = hasVisibleBrowserWindow(pid: zfbApp.processIdentifier)
                if !lastZfbVisible && visible {
                    zfbApp.activate(options: [.activateAllWindows, .activateIgnoringOtherApps])
                    _ = stopSem.wait(timeout: .now() + 0.15)
                    if !isStopped() && hasVisibleBrowserWindow(pid: zfbApp.processIdentifier) {
                        zfbApp.activate(options: [.activateAllWindows, .activateIgnoringOtherApps])
                    }
                } else if lastZfbVisible && !visible {
                    zfbApp.hide()
                    if let gameApp {
                        gameApp.activate(options: [.activateAllWindows, .activateIgnoringOtherApps])
                    }
                }
                lastZfbVisible = visible
            }
            _ = stopSem.wait(timeout: .now() + 0.25)
        }
    }

    private func findWineApps() -> (game: NSRunningApplication?, browser: NSRunningApplication?) {
        var gameApp: NSRunningApplication?
        var zfbApp: NSRunningApplication?
        let isCustom = (gameMode == "Custom")
        let knownGameExes = [
            "yuanshen.exe", "genshinimpact.exe", "starrail.exe",
            "zenlesszonezero.exe", "bh3.exe", "petitplanet.exe"
        ]
        let ignoredExes = [
            "explorer.exe", "steam.exe", "jadeite.exe",
            "zfgamebrowser.exe", "unitycrashhandler", "crashreport"
        ]
        for app in NSWorkspace.shared.runningApplications {
            let locName = app.localizedName?.lowercased() ?? ""
            let execName = app.executableURL?.lastPathComponent.lowercased() ?? ""
            guard locName.contains("wine") || execName.contains("wine") else { continue }
            guard let cmd = Self.readProcessCmdline(app.processIdentifier)?.lowercased(), !cmd.isEmpty else { continue }
            if cmd.contains("zfgamebrowser.exe") && cmd.contains("--zfbrowserapiproxy") && !cmd.contains("--type=") {
                zfbApp = app
                continue
            }
            if gameApp == nil {
                if knownGameExes.contains(where: { cmd.contains($0) }) {
                    gameApp = app
                } else if isCustom && cmd.contains(".exe") && !ignoredExes.contains(where: { cmd.contains($0) }) {
                    gameApp = app
                }
            }
        }
        return (gameApp, zfbApp)
    }

    private func hasVisibleBrowserWindow(pid: pid_t) -> Bool {
        let opts: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(opts, kCGNullWindowID) as? [[String: Any]] else {
            return false
        }
        for w in list {
            guard let ownerPID = w[kCGWindowOwnerPID as String] as? Int, ownerPID == Int(pid) else { continue }
            let layer = w[kCGWindowLayer as String] as? Int ?? -1
            guard layer == 0 else { continue }
            guard let bounds = w[kCGWindowBounds as String] as? [String: Any] else { continue }
            let width = (bounds["Width"] as? NSNumber)?.doubleValue ?? 0
            let height = (bounds["Height"] as? NSNumber)?.doubleValue ?? 0
            if width >= 180 && height >= 120 {
                return true
            }
        }
        return false
    }

    private static func readProcessCmdline(_ pid: pid_t) -> String? {
        var mib: [Int32] = [CTL_KERN, KERN_PROCARGS2, pid]
        var size = 0
        guard sysctl(&mib, 3, nil, &size, nil, 0) == 0, size > MemoryLayout<Int32>.size else { return nil }
        var buf = [UInt8](repeating: 0, count: size)
        guard sysctl(&mib, 3, &buf, &size, nil, 0) == 0, size > MemoryLayout<Int32>.size else { return nil }
        let argc: Int32 = buf.withUnsafeBytes { $0.load(as: Int32.self) }
        var idx = MemoryLayout<Int32>.size
        while idx < size && buf[idx] != 0 { idx += 1 }
        while idx < size && buf[idx] == 0 { idx += 1 }
        var args: [String] = []
        var count: Int32 = 0
        let limit = max(argc, 16)
        while idx < size && count < limit {
            let start = idx
            while idx < size && buf[idx] != 0 { idx += 1 }
            if idx > start, let s = String(bytes: buf[start..<idx], encoding: .utf8) {
                args.append(s)
            }
            idx += 1
            count += 1
            if idx < size && buf[idx] == 0 { break }
        }
        return args.joined(separator: " ")
    }
}

func runWithLockCLI(_ arguments: [String]) -> Int32 {
    guard arguments.count >= 4 else {
        fputs("用法：HoYoCompatLauncher --with-lock ROOT SCRIPT [ARGS...]\n", stderr)
        return 2
    }
    do {
        let fd = try acquireSessionLock(at: arguments[2])
        defer { close(fd) }
        let scriptName = URL(fileURLWithPath: arguments[3]).lastPathComponent
        let modeArg = arguments.count >= 5 ? arguments[4] : ""
        let gameModes: Set<String> = ["Genshin", "StarRail", "ZZZ", "BH3", "PetitPlanet", "Custom"]
        let focusBridge: HoYoBrowserFocusBridge?
        if scriptName == "run.sh" && gameModes.contains(modeArg) {
            let bridge = HoYoBrowserFocusBridge(gameMode: modeArg)
            bridge.start()
            focusBridge = bridge
        } else {
            focusBridge = nil
        }
        defer { focusBridge?.stop() }

        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/bash")
        p.arguments = [arguments[3]] + Array(arguments.dropFirst(4))
        var env = makeCleanShellEnv()
        env["HOYO_LOCK_HELD"] = "1"
        if ProcessInfo.processInfo.environment["HOYO_SKIP_HOSTS_HELPER"] == "1" {
            env["HOYO_SKIP_HOSTS_HELPER"] = "1"
        }
        p.environment = env
        p.standardInput = FileHandle.nullDevice
        try p.run()
        p.waitUntilExit()
        return p.terminationReason == .uncaughtSignal ? 128 + p.terminationStatus : p.terminationStatus
    } catch {
        fputs(error.localizedDescription + "\n", stderr)
        return 1
    }
}

func resolveManagedInstallRoot(bundle: Bundle = .main) throws -> URL {
    let fm = FileManager.default
    let appsDir = bundle.bundleURL.resolvingSymlinksInPath().deletingLastPathComponent()
    if appsDir.lastPathComponent == "Apps" {
        let relativeRoot = appsDir.deletingLastPathComponent()
        if fm.fileExists(atPath: relativeRoot.appendingPathComponent(kCompatMarkerName).path) {
            guard fm.fileExists(atPath: relativeRoot.appendingPathComponent("run.sh").path) else {
                throw makeError("此安装目录缺少 run.sh，请打开安装器选择原目录修复（游戏文件会保留）")
            }
            return relativeRoot
        }
    }
    if let original = bundle.object(forInfoDictionaryKey: "InstallRoot") as? String {
        let root = URL(fileURLWithPath: original).standardizedFileURL
        if fm.fileExists(atPath: root.appendingPathComponent(kCompatMarkerName).path),
           fm.fileExists(atPath: root.appendingPathComponent("run.sh").path) {
            return root
        }
    }
    throw makeError("找不到此快捷方式对应的兼容层目录。若安装在外置硬盘，请先挂载硬盘，再从安装目录的 Apps 文件夹打开")
}

func runShortcutMode(_ mode: String) -> Never {
    let fm = FileManager.default
    do {
        guard kAcceptedLaunchModes.contains(mode) else {
            throw makeError("快捷方式启动模式无效：\(mode)")
        }
        let root = try resolveManagedInstallRoot()
        if CommandLine.arguments.contains("--check") {
            print("\(mode): \(root.path)")
            exit(0)
        }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()

        let logs = root.appendingPathComponent("logs", isDirectory: true)
        var logsInfo = stat()
        if lstat(logs.path, &logsInfo) == 0 {
            guard (logsInfo.st_mode & S_IFMT) == S_IFDIR else {
                throw makeError("日志目录异常或为符号链接，请检查安装目录")
            }
        } else if errno == ENOENT {
            try fm.createDirectory(at: logs, withIntermediateDirectories: true)
        } else {
            throw makeError("无法检查日志目录权限")
        }
        let logsFD = open(logs.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard logsFD >= 0 else { throw makeError("日志目录不能是符号链接") }
        defer { close(logsFD) }

        let logName = mode == "Diagnose" ? "diagnostic-shortcut-\(getpid()).log" : "shortcut-\(mode).log"
        let log = logs.appendingPathComponent(logName)
        let logAccess = mode == "Diagnose" ? O_RDWR : O_WRONLY
        let logFD = log.lastPathComponent.withCString {
            openat(logsFD, $0, logAccess | O_CREAT | O_TRUNC | O_NOFOLLOW | O_CLOEXEC, S_IRUSR | S_IWUSR)
        }
        guard logFD >= 0 else { throw makeError("无法写入启动日志（日志文件不能是符号链接）") }
        let h = FileHandle(fileDescriptor: logFD, closeOnDealloc: true)
        defer { try? h.close() }

        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/bash")
        let script = root.appendingPathComponent(mode == "Diagnose" ? "diagnose.sh" : "run.sh").path
        p.arguments = mode == "Diagnose" ? [script] : [script, mode]
        p.environment = makeCleanShellEnv()
        p.standardInput = FileHandle.nullDevice
        p.standardOutput = h
        p.standardError = h
        try p.run()
        while p.isRunning {
            if let event = app.nextEvent(matching: .any, until: Date(timeIntervalSinceNow: 0.2), inMode: .default, dequeue: true) {
                app.sendEvent(event)
            }
            app.updateWindows()
        }
        if mode == "Diagnose", p.terminationStatus == 0 {
            try? h.synchronize()
            try? h.seek(toOffset: 0)
            let output = String(decoding: (try? h.readToEnd()) ?? Data(), as: UTF8.self)
            let prefix = "DIAGNOSTIC_ZIP="
            let generatedPath = output.components(separatedBy: .newlines)
                .last { $0.hasPrefix(prefix) }
                .map { String($0.dropFirst(prefix.count)) }
            if let generatedPath {
                let generated = URL(fileURLWithPath: generatedPath)
                if generated.deletingLastPathComponent().standardizedFileURL == logs.standardizedFileURL,
                   generated.pathExtension == "zip" {
                    NSWorkspace.shared.activateFileViewerSelecting([generated])
                    showModalAlert("诊断包已生成", "已在 Finder 中选中脱敏支持包。\n不含账号或登录令牌，所有路径均已替换占位符。\n\n\(generated.path)")
                    exit(0)
                }
            }
            showModalAlert("诊断包已生成", "请查看安装目录的 logs 文件夹。")
            exit(0)
        } else if mode == "Diagnose" {
            showModalAlert("诊断包生成失败", "请查看日志：\n\(log.path)")
            exit(1)
        } else if p.terminationStatus != 0 {
            showModalAlert("未能正常启动", "请确认没有其他 Wine 任务占用，并查看日志：\n\(log.path)")
            exit(p.terminationStatus)
        }
        exit(0)
    } catch {
        if CommandLine.arguments.contains("--check") {
            fputs(error.localizedDescription + "\n", stderr)
            exit(1)
        }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        showModalAlert("无法启动", error.localizedDescription)
        exit(1)
    }
}

private struct CapturedProcess {
    let status: Int32
    let output: String
}

private func runCaptured(_ executable: String, _ arguments: [String]) -> CapturedProcess {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: executable)
    process.arguments = arguments
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = pipe
    process.standardInput = FileHandle.nullDevice
    do {
        try process.run()
    } catch {
        return CapturedProcess(status: -1, output: "")
    }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    return CapturedProcess(status: process.terminationStatus,
                           output: String(decoding: data, as: UTF8.self))
}

// MARK: - Domain Status & Script Runner

enum EnvironmentStatusKind: Equatable {
    case detecting
    case notInstalled
    case ready
    case incomplete
}

struct LogEntry: Identifiable {
    let id = UUID()
    let text: String
}

struct AlertInfo: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

enum OperationKind: String {
    case install
    case check
    case diagnose
    case cleanup
    case uninstall
    case launch

    var runningTitle: String {
        switch self {
        case .install: return "安装中"
        case .check: return "检查中"
        case .diagnose: return "导出诊断中"
        case .cleanup: return "清理中"
        case .uninstall: return "卸载中"
        case .launch: return "启动中"
        }
    }

    var successTitle: String {
        switch self {
        case .install: return "安装完成"
        case .check: return "检查通过"
        case .diagnose: return "诊断包已导出"
        case .cleanup: return "清理完成"
        case .uninstall: return "卸载完成"
        case .launch: return "已退出"
        }
    }

    var failureTitle: String {
        switch self {
        case .install: return "安装失败"
        case .check: return "检查未通过"
        case .diagnose: return "导出失败"
        case .cleanup: return "清理未完成"
        case .uninstall: return "卸载失败"
        case .launch: return "启动失败"
        }
    }
}

final class ScriptRunner {
    private let lock = NSLock()
    private var activeProcesses: [ObjectIdentifier: Process] = [:]

    func run(scriptPath: String,
             arguments: [String],
             logFile: URL? = nil,
             onLine: @escaping (String) -> Void,
             onFinish: @escaping (Int32) -> Void) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [scriptPath] + arguments
        process.currentDirectoryURL = URL(fileURLWithPath: Bundle.main.resourceURL?.path ?? "/")
        process.environment = makeCleanShellEnv()
        process.qualityOfService = .userInteractive
        process.standardInput = FileHandle.nullDevice
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        var logHandle: FileHandle?
        if let logFile {
            FileManager.default.createFile(atPath: logFile.path, contents: nil)
            logHandle = try? FileHandle(forWritingTo: logFile)
        }

        let key = ObjectIdentifier(process)
        lock.lock()
        activeProcesses[key] = process
        lock.unlock()

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            defer {
                try? logHandle?.close()
                self?.lock.lock()
                self?.activeProcesses.removeValue(forKey: key)
                self?.lock.unlock()
            }
            do {
                try process.run()
            } catch {
                DispatchQueue.main.async {
                    onLine("✗ 无法执行脚本：\(error.localizedDescription)")
                    onFinish(127)
                }
                return
            }
            let handle = pipe.fileHandleForReading
            var buffer = [UInt8]()
            while true {
                let chunk = handle.availableData
                if chunk.isEmpty { break }
                logHandle?.write(chunk)
                buffer.append(contentsOf: chunk)
                while let newline = buffer.firstIndex(of: 10) {
                    let lineBytes = Array(buffer[..<newline])
                    buffer.removeFirst(newline + 1)
                    let line = String(decoding: lineBytes, as: UTF8.self)
                    DispatchQueue.main.async { onLine(line) }
                }
            }
            if !buffer.isEmpty {
                let line = String(decoding: buffer, as: UTF8.self)
                DispatchQueue.main.async { onLine(line) }
            }
            process.waitUntilExit()
            let status = process.terminationStatus
            DispatchQueue.main.async { onFinish(status) }
        }
    }
}

private struct EnvironmentSnapshot: Equatable {
    let installRoot: String
    let status: EnvironmentStatusKind
    let statusSummary: String
    let installedVersion: String?
    let runtimeSummary: String
    let diskFormat: String
    let wineBusy: Bool
    let hoyoPlayExe: String?
    let pendingInstaller: String?
    let games: [HoYoGameID: GameInstallInfo]
    let hasEmbeddedPayload: Bool
}

// MARK: - Official HoYoPlay Read-Only Feed Service (No Auth / Zero Game Mutation)

final class HoYoFeedService {
    private static let launcherID = "jGHBHlcOq1"
    private let cacheDir: URL
    private let mediaDir: URL
    private let videosDir: URL
    private let jsonCacheFile: URL
    private let session: URLSession
    private let videoSession: URLSession
    private let stateQueue = DispatchQueue(label: "com.hoyocompat.feed.state")
    private var inFlightMedia: [String: [(URL?) -> Void]] = [:]
    private var inFlightVideos: [String: [(URL?) -> Void]] = [:]
    private var refreshInFlight = false

    init() {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        self.cacheDir = base.appendingPathComponent("HoYoWine/feed", isDirectory: true)
        self.mediaDir = cacheDir.appendingPathComponent("media", isDirectory: true)
        self.videosDir = cacheDir.appendingPathComponent("videos", isDirectory: true)
        self.jsonCacheFile = cacheDir.appendingPathComponent("official-feeds-v2.json")
        try? FileManager.default.createDirectory(at: mediaDir, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: videosDir, withIntermediateDirectories: true)

        let cfg = URLSessionConfiguration.ephemeral
        cfg.urlCache = nil
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.timeoutIntervalForRequest = 10
        cfg.timeoutIntervalForResource = 18
        cfg.httpAdditionalHeaders = ["User-Agent": "Mozilla/5.0"]
        self.session = URLSession(configuration: cfg)

        let vcfg = URLSessionConfiguration.ephemeral
        vcfg.urlCache = nil
        vcfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        vcfg.timeoutIntervalForRequest = 15
        vcfg.timeoutIntervalForResource = 90
        vcfg.httpAdditionalHeaders = ["User-Agent": "Mozilla/5.0"]
        self.videoSession = URLSession(configuration: vcfg)
    }

    func loadCachedFeeds() -> [HoYoGameID: HoYoGameOfficialFeed] {
        guard let data = try? Data(contentsOf: jsonCacheFile),
              let arr = try? JSONDecoder().decode([HoYoGameOfficialFeed].self, from: data) else {
            return [:]
        }
        var map: [HoYoGameID: HoYoGameOfficialFeed] = [:]
        for item in arr {
            if let gid = HoYoGameID(rawValue: item.gameRawValue) {
                map[gid] = item
            }
        }
        return map
    }

    private func saveCachedFeeds(_ feeds: [HoYoGameID: HoYoGameOfficialFeed]) {
        let arr = HoYoGameID.allCases.compactMap { feeds[$0] }
        if let data = try? JSONEncoder().encode(arr) {
            try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
            try? data.write(to: jsonCacheFile, options: .atomic)
        }
    }

    func cachedMediaURLIfPresent(for urlString: String) -> URL? {
        let file = localMediaURL(for: urlString)
        if let attrs = try? FileManager.default.attributesOfItem(atPath: file.path),
           let size = attrs[.size] as? NSNumber, size.intValue > 128 {
            return file
        }
        return nil
    }

    private func localMediaURL(for urlString: String) -> URL {
        let digest = SHA256.hash(data: Data(urlString.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        let extRaw = URL(string: urlString)?.pathExtension.lowercased() ?? "img"
        let ext = ["webp", "png", "jpg", "jpeg"].contains(extRaw) ? extRaw : "img"
        return mediaDir.appendingPathComponent("\(hex).\(ext)")
    }

    func fetchMediaFile(urlString: String, completion: @escaping (URL?) -> Void) {
        guard !urlString.isEmpty, let url = URL(string: urlString), url.scheme == "https" else {
            DispatchQueue.main.async { completion(nil) }
            return
        }
        if let hit = cachedMediaURLIfPresent(for: urlString) {
            DispatchQueue.main.async { completion(hit) }
            return
        }
        stateQueue.async { [weak self] in
            guard let self else { return }
            if var list = self.inFlightMedia[urlString] {
                list.append(completion)
                self.inFlightMedia[urlString] = list
                return
            }
            self.inFlightMedia[urlString] = [completion]
            let dest = self.localMediaURL(for: urlString)
            let task = self.session.dataTask(with: url) { [weak self] data, resp, _ in
                guard let self else { return }
                var saved: URL?
                if let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
                   let data, data.count > 128 {
                    try? FileManager.default.createDirectory(at: self.mediaDir, withIntermediateDirectories: true)
                    if (try? data.write(to: dest, options: .atomic)) != nil {
                        saved = dest
                        self.pruneMediaCacheIfNeeded()
                    }
                }
                self.stateQueue.async {
                    let callbacks = self.inFlightMedia.removeValue(forKey: urlString) ?? []
                    DispatchQueue.main.async {
                        for cb in callbacks { cb(saved) }
                    }
                }
            }
            task.resume()
        }
    }

    private func pruneMediaCacheIfNeeded() {
        let fm = FileManager.default
        guard let urls = try? fm.contentsOfDirectory(at: mediaDir, includingPropertiesForKeys: [.contentModificationDateKey]),
              urls.count > 48 else { return }
        let sorted = urls.sorted { a, b in
            let da = (try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let db = (try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return da < db
        }
        for old in sorted.prefix(sorted.count - 36) {
            try? fm.removeItem(at: old)
        }
    }

    func clearCache() {
        try? FileManager.default.removeItem(at: cacheDir)
        try? FileManager.default.createDirectory(at: mediaDir, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: videosDir, withIntermediateDirectories: true)
    }

    func cachedVideoURLIfPresent(for urlString: String) -> URL? {
        let file = localVideoURL(for: urlString)
        if let attrs = try? FileManager.default.attributesOfItem(atPath: file.path),
           let size = attrs[.size] as? NSNumber, size.intValue > 65536 {
            return file
        }
        return nil
    }

    private func localVideoURL(for urlString: String) -> URL {
        let digest = SHA256.hash(data: Data(urlString.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        let extRaw = URL(string: urlString)?.pathExtension.lowercased() ?? "webm"
        let ext = ["webm", "mp4"].contains(extRaw) ? extRaw : "webm"
        return videosDir.appendingPathComponent("\(hex).\(ext)")
    }

    func fetchVideoFile(urlString: String, completion: @escaping (URL?) -> Void) {
        guard !urlString.isEmpty, let url = URL(string: urlString), url.scheme == "https" else {
            DispatchQueue.main.async { completion(nil) }
            return
        }
        if let hit = cachedVideoURLIfPresent(for: urlString) {
            DispatchQueue.main.async { completion(hit) }
            return
        }
        stateQueue.async { [weak self] in
            guard let self else { return }
            if var list = self.inFlightVideos[urlString] {
                list.append(completion)
                self.inFlightVideos[urlString] = list
                return
            }
            self.inFlightVideos[urlString] = [completion]
            let dest = self.localVideoURL(for: urlString)
            // 使用 downloadTask 直接流式写盘，避免把 15-20 MB 视频整块缓存在内存里
            let task = self.videoSession.downloadTask(with: url) { [weak self] tmpURL, resp, _ in
                guard let self else { return }
                var saved: URL?
                if let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
                   let tmpURL,
                   let attrs = try? FileManager.default.attributesOfItem(atPath: tmpURL.path),
                   let size = attrs[.size] as? NSNumber, size.intValue > 65536 {
                    try? FileManager.default.createDirectory(at: self.videosDir, withIntermediateDirectories: true)
                    try? FileManager.default.removeItem(at: dest)
                    if (try? FileManager.default.moveItem(at: tmpURL, to: dest)) != nil {
                        saved = dest
                        self.pruneVideoCacheIfNeeded()
                    }
                }
                self.stateQueue.async {
                    let callbacks = self.inFlightVideos.removeValue(forKey: urlString) ?? []
                    DispatchQueue.main.async {
                        for cb in callbacks { cb(saved) }
                    }
                }
            }
            task.resume()
        }
    }

    private func pruneVideoCacheIfNeeded() {
        let fm = FileManager.default
        guard let urls = try? fm.contentsOfDirectory(at: videosDir, includingPropertiesForKeys: [.contentModificationDateKey]) else { return }
        let videos = urls.filter { $0.pathExtension.lowercased() == "webm" || $0.pathExtension.lowercased() == "mp4" }
        guard videos.count > 8 else { return }
        let sorted = videos.sorted { a, b in
            let da = (try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let db = (try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return da < db
        }
        for old in sorted.prefix(sorted.count - 6) {
            try? fm.removeItem(at: old)
        }
    }

    func refreshAll(existing: [HoYoGameID: HoYoGameOfficialFeed],
                    completion: @escaping ([HoYoGameID: HoYoGameOfficialFeed]) -> Void) {
        stateQueue.async { [weak self] in
            guard let self, !self.refreshInFlight else { return }
            self.refreshInFlight = true
            let now = Date().timeIntervalSince1970
            let byBiz = Dictionary(uniqueKeysWithValues: HoYoGameID.allCases.map { ($0.hypBiz, $0) })

            // 第 0 步：先动态拉取 getGames，自动映射 biz -> 最新官方 game_id（避免硬编码 ID 失效）
            self.fetchJSON("https://hyp-api.mihoyo.com/hyp/hyp-connect/api/getGames?launcher_id=\(Self.launcherID)&language=zh-cn") { gamesJson in
                var resolvedIdMap: [HoYoGameID: String] = Dictionary(uniqueKeysWithValues: HoYoGameID.allCases.map { ($0, $0.hypGameId) })
                var fallbackBgMap: [HoYoGameID: String] = [:]
                if let data = gamesJson?["data"] as? [String: Any],
                   let list = data["games"] as? [[String: Any]] {
                    for item in list {
                        guard let biz = item["biz"] as? String,
                              let g = byBiz[biz] else { continue }
                        if let gid = item["id"] as? String, !gid.isEmpty {
                            resolvedIdMap[g] = gid
                        }
                        if let disp = item["display"] as? [String: Any],
                           let bg = disp["background"] as? [String: Any],
                           let url = bg["url"] as? String, !url.isEmpty {
                            fallbackBgMap[g] = url
                        }
                    }
                }
                let byHypId = Dictionary(uniqueKeysWithValues: resolvedIdMap.map { ($0.value, $0.key) })

                let group = DispatchGroup()
                let lock = NSLock()
                var merged = existing

                func matchGame(_ gameObj: [String: Any]) -> HoYoGameID? {
                    if let biz = gameObj["biz"] as? String, let g = byBiz[biz] { return g }
                    if let id = gameObj["id"] as? String, let g = byHypId[id] { return g }
                    return nil
                }

                func ensureFeed(_ g: HoYoGameID) -> HoYoGameOfficialFeed {
                    var f = merged[g] ?? HoYoGameOfficialFeed(
                        gameRawValue: g.rawValue,
                        backgroundURL: fallbackBgMap[g],
                        videoURL: nil,
                        themeURL: nil,
                        featureLinkURL: nil,
                        latestVersion: nil,
                        preDownloadVersion: nil,
                        banners: [],
                        posts: [],
                        fetchedAt: now
                    )
                    if (f.backgroundURL ?? "").isEmpty, let fb = fallbackBgMap[g] {
                        f.backgroundURL = fb
                    }
                    return f
                }

                // 1. All game posters, live videos & feature links
                group.enter()
                self.fetchJSON("https://hyp-api.mihoyo.com/hyp/hyp-connect/api/getAllGameBasicInfo?launcher_id=\(Self.launcherID)&language=zh-cn") { json in
                    defer { group.leave() }
                    guard let data = json?["data"] as? [String: Any],
                          let list = data["game_info_list"] as? [[String: Any]] else { return }
                    lock.lock(); defer { lock.unlock() }
                    for item in list {
                        guard let gameObj = item["game"] as? [String: Any],
                              let g = matchGame(gameObj),
                              let bgs = item["backgrounds"] as? [[String: Any]],
                              let first = bgs.first else { continue }
                        var feed = ensureFeed(g)
                        if let bgUrl = (first["background"] as? [String: Any])?["url"] as? String, !bgUrl.isEmpty {
                            feed.backgroundURL = bgUrl
                        }
                        if let vidUrl = (first["video"] as? [String: Any])?["url"] as? String, !vidUrl.isEmpty {
                            feed.videoURL = vidUrl
                        } else {
                            feed.videoURL = nil
                        }
                        if let themeUrl = (first["theme"] as? [String: Any])?["url"] as? String, !themeUrl.isEmpty {
                            feed.themeURL = themeUrl
                        }
                        if let iconLink = (first["icon"] as? [String: Any])?["link"] as? String, !iconLink.isEmpty {
                            feed.featureLinkURL = iconLink
                        }
                        feed.fetchedAt = now
                        merged[g] = feed
                    }
                }

                // 2. Live versions & pre-download versions
                group.enter()
                self.fetchJSON("https://hyp-api.mihoyo.com/hyp/hyp-connect/api/getGameBranches?launcher_id=\(Self.launcherID)") { json in
                    defer { group.leave() }
                    guard let data = json?["data"] as? [String: Any],
                          let list = data["game_branches"] as? [[String: Any]] else { return }
                    lock.lock(); defer { lock.unlock() }
                    for item in list {
                        guard let gameObj = item["game"] as? [String: Any],
                              let g = matchGame(gameObj) else { continue }
                        var feed = ensureFeed(g)
                        if let mainObj = item["main"] as? [String: Any],
                           let tag = mainObj["tag"] as? String, !tag.isEmpty {
                            feed.latestVersion = tag
                        }
                        if let preObj = item["pre_download"] as? [String: Any],
                           let preTag = preObj["tag"] as? String, !preTag.isEmpty {
                            feed.preDownloadVersion = preTag
                        } else {
                            feed.preDownloadVersion = nil
                        }
                        feed.fetchedAt = now
                        merged[g] = feed
                    }
                }

                // 3. Per-game banners & posts (活动 / 公告 / 资讯)
                for g in HoYoGameID.allCases {
                    let gid = resolvedIdMap[g] ?? g.hypGameId
                    group.enter()
                    self.fetchJSON("https://hyp-api.mihoyo.com/hyp/hyp-connect/api/getGameContent?launcher_id=\(Self.launcherID)&game_id=\(gid)&language=zh-cn") { json in
                        defer { group.leave() }
                        guard let data = json?["data"] as? [String: Any],
                              let content = data["content"] as? [String: Any] else { return }
                        var banners: [HoYoFeedBanner] = []
                        if let rawBanners = content["banners"] as? [[String: Any]] {
                            for b in rawBanners.prefix(6) {
                                let bid = (b["id"] as? String) ?? UUID().uuidString
                                if let imgObj = b["image"] as? [String: Any],
                                   let imgURL = imgObj["url"] as? String, !imgURL.isEmpty {
                                    let link = (imgObj["link"] as? String) ?? ""
                                    banners.append(HoYoFeedBanner(id: bid, imageURL: imgURL, linkURL: link))
                                }
                            }
                        }
                        var posts: [HoYoFeedPost] = []
                        if let rawPosts = content["posts"] as? [[String: Any]] {
                            for p in rawPosts {
                                guard let typeRaw = p["type"] as? String,
                                      let cat = HoYoFeedPostCategory(rawValue: typeRaw),
                                      let title = p["title"] as? String, !title.isEmpty else { continue }
                                let pid = (p["id"] as? String) ?? UUID().uuidString
                                let date = (p["date"] as? String) ?? ""
                                let link = (p["link"] as? String) ?? ""
                                posts.append(HoYoFeedPost(id: pid, category: cat, title: title, date: date, linkURL: link))
                            }
                        }
                        lock.lock(); defer { lock.unlock() }
                        var feed = ensureFeed(g)
                        if !banners.isEmpty { feed.banners = banners }
                        if !posts.isEmpty { feed.posts = posts }
                        feed.fetchedAt = now
                        merged[g] = feed
                    }
                }

                group.notify(queue: self.stateQueue) {
                    self.refreshInFlight = false
                    if !merged.isEmpty {
                        self.saveCachedFeeds(merged)
                    }
                    DispatchQueue.main.async {
                        completion(merged)
                    }
                }
            }
        }
    }

    private func fetchJSON(_ urlString: String, completion: @escaping ([String: Any]?) -> Void) {
        guard let url = URL(string: urlString) else { completion(nil); return }
        session.dataTask(with: url) { data, resp, _ in
            guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let data,
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  (obj["retcode"] as? Int) == 0 else {
                completion(nil)
                return
            }
            completion(obj)
        }.resume()
    }
}

func isVersionNewer(_ remote: String, than local: String) -> Bool {
    let rParts = remote.split(separator: ".").map { Int($0.filter(\.isNumber)) ?? 0 }
    let lParts = local.split(separator: ".").map { Int($0.filter(\.isNumber)) ?? 0 }
    let count = max(rParts.count, lParts.count)
    for i in 0..<count {
        let rv = i < rParts.count ? rParts[i] : 0
        let lv = i < lParts.count ? lParts[i] : 0
        if rv != lv { return rv > lv }
    }
    return false
}

// MARK: - App Model

final class HoYoAppModel {
    let stateDidChange = PassthroughSubject<Void, Never>()
    let logsDidChange = PassthroughSubject<[LogEntry], Never>()
    let alertDidEmit = PassthroughSubject<AlertInfo, Never>()
    let officialFeedsDidChange = PassthroughSubject<Void, Never>()

    private(set) var logs: [LogEntry] = []
    private(set) var isRunning = false
    private(set) var activeOperation: OperationKind?
    private(set) var phase = "就绪"
    private(set) var lastExitCode: Int32?

    private(set) var status: EnvironmentStatusKind = .detecting
    private(set) var statusSummary = "正在检测…"
    private(set) var installedVersion: String?
    private(set) var runtimeSummary = "Wine"
    private(set) var diskFormat = "未知"
    private(set) var wineBusy = false
    private(set) var hoyoPlayExe: String?
    private(set) var pendingInstaller: String?
    private(set) var games: [HoYoGameID: GameInstallInfo] = [:]
    private(set) var hasEmbeddedPayload = false
    private(set) var officialFeeds: [HoYoGameID: HoYoGameOfficialFeed] = [:]

    let version: String
    let hostArch: String
    let hostIsAppleSilicon: Bool
    let macOSVersion: String
    let rosettaOK: Bool
    let crossoverAvailable: Bool
    let crossoverVersion: String?
    let crossoverD3DMetalAvailable: Bool

    private let envQueue = DispatchQueue(label: "com.hoyocompat.environment", qos: .utility)
    private let runner = ScriptRunner()
    private let feedService = HoYoFeedService()
    private var pollTimer: Timer?
    private var probeInFlight = false
    private var lastSnapshot: EnvironmentSnapshot?
    private var lastOperationLog: URL?

    init() {
        let infoVer = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        self.version = (infoVer?.isEmpty == false ? infoVer! : kFallbackVersion)
        let arch = runCaptured("/usr/bin/uname", ["-m"]).output.trimmingCharacters(in: .whitespacesAndNewlines)
        self.hostArch = arch.isEmpty ? "unknown" : arch
        self.hostIsAppleSilicon = (arch == "arm64")
        self.macOSVersion = runCaptured("/usr/bin/sw_vers", ["-productVersion"]).output.trimmingCharacters(in: .whitespacesAndNewlines)
        self.rosettaOK = hostIsAppleSilicon && (runCaptured("/usr/bin/arch", ["-x86_64", "/usr/bin/true"]).status == 0)

        let cxRoot = "/Applications/CrossOver.app/Contents/SharedSupport/CrossOver"
        let fm = FileManager.default
        self.crossoverAvailable = fm.isExecutableFile(atPath: cxRoot + "/bin/wine") && fm.isExecutableFile(atPath: cxRoot + "/bin/wineserver")
        self.crossoverD3DMetalAvailable = fm.fileExists(atPath: cxRoot + "/lib64/apple_gptk/external/D3DMetal.framework")
        if self.crossoverAvailable,
           let plist = NSDictionary(contentsOfFile: "/Applications/CrossOver.app/Contents/Info.plist"),
           let ver = plist["CFBundleShortVersionString"] as? String {
            self.crossoverVersion = ver
        } else {
            self.crossoverVersion = nil
        }

        // 自动检测 App 内置的官方启动器安装包，或扫描桌面与下载目录，零手动选择
        var bundledExe: String?
        if let offDir = Bundle.main.resourceURL?.appendingPathComponent("official-launcher"),
           let items = try? fm.contentsOfDirectory(atPath: offDir.path),
           let first = items.sorted().first(where: { $0.lowercased().hasSuffix(".exe") }) {
            bundledExe = offDir.appendingPathComponent(first).path
        }
        if AppPrefs.installerExePathValue.isEmpty || !fm.fileExists(atPath: expandUserPath(AppPrefs.installerExePathValue)) {
            if let bundledExe {
                AppPrefs.installerExePathValue = bundledExe
            } else {
                let searchDirs = [NSHomeDirectory() + "/Desktop", NSHomeDirectory() + "/Downloads"]
                outer: for dir in searchDirs {
                    if let items = try? fm.contentsOfDirectory(atPath: dir) {
                        if let match = items.sorted().reversed().first(where: { name in
                            let low = name.lowercased()
                            return low.hasSuffix(".exe") && (low.contains("zenlesszonezero") || low.contains("genshin") || low.contains("starrail") || low.contains("bh3") || low.contains("honkai") || low.contains("hoyoplay") || low.contains("mihoyo"))
                        }) {
                            AppPrefs.installerExePathValue = dir + "/" + match
                            break outer
                        }
                    }
                }
            }
        }

        let snap = probeEnvironment()
        applySnapshot(snap, notify: false)
        self.officialFeeds = feedService.loadCachedFeeds()
        if AppPrefs.officialFeedEnabledValue {
            refreshOfficialFeeds(force: false)
        }
    }

    deinit {
        pollTimer?.invalidate()
    }

    var installRootPath: String { expandUserPath(AppPrefs.installRootValue) }
    var selectedGame: HoYoGameID { AppPrefs.selectedGameValue }

    var selectedGameInfo: GameInstallInfo {
        games[selectedGame] ?? GameInstallInfo(
            game: selectedGame,
            prefixReady: false,
            executablePath: nil,
            profile: GameProfileConfig(game: selectedGame, region: AppPrefs.defaultRegionValue, backend: AppPrefs.defaultBackendValue),
            installedVersion: nil,
            localGameVersion: nil
        )
    }

    func refreshOfficialFeeds(force: Bool = false) {
        guard AppPrefs.officialFeedEnabledValue else { return }
        if !force, let newest = officialFeeds.values.map(\.fetchedAt).max(),
           Date().timeIntervalSince1970 - newest < 300 {
            return
        }
        feedService.refreshAll(existing: officialFeeds) { [weak self] updated in
            guard let self else { return }
            self.officialFeeds = updated
            self.officialFeedsDidChange.send()
            self.stateDidChange.send()
        }
    }

    func fetchOfficialMedia(urlString: String, completion: @escaping (URL?) -> Void) {
        feedService.fetchMediaFile(urlString: urlString, completion: completion)
    }

    func cachedOfficialMediaURL(urlString: String) -> URL? {
        feedService.cachedMediaURLIfPresent(for: urlString)
    }

    func fetchOfficialVideo(urlString: String, completion: @escaping (URL?) -> Void) {
        feedService.fetchVideoFile(urlString: urlString, completion: completion)
    }

    func cachedOfficialVideoURL(urlString: String) -> URL? {
        feedService.cachedVideoURLIfPresent(for: urlString)
    }

    func clearOfficialFeedCache() {
        feedService.clearCache()
    }

    func updateAvailableVersion(for game: HoYoGameID) -> String? {
        guard let local = games[game]?.localGameVersion, !local.isEmpty,
              let remote = officialFeeds[game]?.latestVersion, !remote.isEmpty else {
            return nil
        }
        return isVersionNewer(remote, than: local) ? remote : nil
    }

    func preDownloadVersion(for game: HoYoGameID) -> String? {
        guard games[game]?.executablePath != nil,
              let pre = officialFeeds[game]?.preDownloadVersion, !pre.isEmpty else {
            return nil
        }
        if let local = games[game]?.localGameVersion, !local.isEmpty, !isVersionNewer(pre, than: local) {
            return nil
        }
        return pre
    }

    var logDirectoryPath: String {
        NSHomeDirectory() + "/Library/Logs/HoYoCompat"
    }

    var logTextForCopy: String {
        logs.map(\.text).joined(separator: "\n")
    }

    private var backgroundPollingPaused = false

    func startPolling() {
        pollTimer?.invalidate()
        guard !backgroundPollingPaused else {
            pollTimer = nil
            return
        }
        pollTimer = Timer.scheduledTimer(withTimeInterval: 4.5, repeats: true) { [weak self] _ in
            guard let self, !self.backgroundPollingPaused, !self.isRunning else { return }
            self.refreshEnvironmentAsync()
        }
    }

    func setBackgroundPollingPaused(_ paused: Bool) {
        backgroundPollingPaused = paused
        if paused {
            pollTimer?.invalidate()
            pollTimer = nil
        } else {
            startPolling()
            refreshEnvironmentAsync()
        }
    }

    var customGames: [CustomGameConfig] { AppPrefs.customGamesValue }
    var hiddenGeekConfig: HiddenGeekConfig { AppPrefs.hiddenGeekConfigValue }

    func orderedRailKeys() -> [String] {
        let builtins = HoYoGameID.allCases.map(\.rawValue)
        let customs = AppPrefs.customGamesValue.map { "custom:\($0.id)" }
        let validSet = Set(builtins + customs)
        var result: [String] = []
        for k in AppPrefs.railOrderValue where validSet.contains(k) && !result.contains(k) {
            result.append(k)
        }
        for k in builtins where !result.contains(k) {
            result.append(k)
        }
        // 新加的自定义游戏默认排在星布谷地后面
        if let ppIdx = result.firstIndex(of: HoYoGameID.petitplanet.rawValue) {
            var insertAt = ppIdx + 1
            for k in customs where !result.contains(k) {
                result.insert(k, at: insertAt)
                insertAt += 1
            }
        } else {
            for k in customs where !result.contains(k) {
                result.append(k)
            }
        }
        return result
    }

    func saveRailOrder(_ keys: [String]) {
        AppPrefs.railOrderValue = keys
        stateDidChange.send()
    }

    func saveHiddenGeekConfig(_ cfg: HiddenGeekConfig) {
        AppPrefs.hiddenGeekConfigValue = cfg
        syncGeekOverridesToDisk()
        appendLog("✓ 已保存自定义隐藏参数")
        stateDidChange.send()
    }

    func syncGeekOverridesToDisk() {
        let marker = installRootPath + "/" + kCompatMarkerName
        let fm = FileManager.default
        guard fm.fileExists(atPath: marker) else { return }
        let stateDir = installRootPath + "/State"
        try? fm.createDirectory(atPath: stateDir, withIntermediateDirectories: true)
        let cfg = AppPrefs.hiddenGeekConfigValue
        var lines: [String] = [
            "# HoYo Wine 隐藏参数覆盖（自动生成）",
            "WINEMSYNC_QLIMIT=\(max(16, min(cfg.msyncQLimit, 2048)))",
            "HOYO_DXMT_MAX_FPS=\(max(30, min(cfg.dxmtMaxFPS, 240)))",
            "HOYO_ZFBROWSER_SW=\(cfg.zfBrowserSoftware ? "1" : "0")"
        ]
        let dbg = cfg.wineDebugChannel.trimmingCharacters(in: .whitespacesAndNewlines)
        if !dbg.isEmpty {
            lines.append("HOYO_WINEDEBUG=\(dbg)")
        }
        let gargs = cfg.globalExtraArgs.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        if !gargs.isEmpty {
            lines.append("HOYO_GLOBAL_EXTRA_ARGS=\(gargs)")
        }
        for rawLine in cfg.customEnvText.components(separatedBy: .newlines) {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty, !trimmed.hasPrefix("#"), let eq = trimmed.firstIndex(of: "=") else { continue }
            let key = String(trimmed[..<eq]).trimmingCharacters(in: .whitespaces)
            let val = String(trimmed[trimmed.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
            guard !key.isEmpty, key != "DYLD_INSERT_LIBRARIES",
                  key.range(of: "^[A-Za-z_][A-Za-z0-9_]*$", options: .regularExpression) != nil else { continue }
            lines.append("\(key)=\(val)")
        }
        let target = stateDir + "/geek-overrides.env"
        try? (lines.joined(separator: "\n") + "\n").write(toFile: target, atomically: true, encoding: .utf8)
    }

    func syncCustomGamesToDisk() {
        let marker = installRootPath + "/" + kCompatMarkerName
        let fm = FileManager.default
        guard fm.fileExists(atPath: marker) else { return }
        let stateDir = installRootPath + "/State"
        try? fm.createDirectory(atPath: stateDir, withIntermediateDirectories: true)
        let rows = AppPrefs.customGamesValue.map { g -> String in
            let safeExe = expandUserPath(g.exePath).replacingOccurrences(of: "\t", with: " ").replacingOccurrences(of: "\n", with: "")
            let safeArgs = g.extraArgs.replacingOccurrences(of: "\t", with: " ").replacingOccurrences(of: "\n", with: " ")
            return "\(g.id)\t\(safeExe)\t\(g.compatMode.rawValue)\t\(g.timeoutFix ? "1" : "0")\t\(g.disableGpuSkinning ? "1" : "0")\t\(safeArgs)"
        }
        let target = stateDir + "/custom-games.tsv"
        try? (rows.joined(separator: "\n") + (rows.isEmpty ? "" : "\n")).write(toFile: target, atomically: true, encoding: .utf8)
    }

    func addOrUpdateCustomGame(_ item: CustomGameConfig) {
        var list = AppPrefs.customGamesValue
        if let idx = list.firstIndex(where: { $0.id == item.id }) {
            list[idx] = item
        } else {
            list.append(item)
            var order = orderedRailKeys()
            let key = "custom:\(item.id)"
            if !order.contains(key) {
                if let ppIdx = order.firstIndex(of: HoYoGameID.petitplanet.rawValue) {
                    order.insert(key, at: ppIdx + 1)
                } else {
                    order.append(key)
                }
                AppPrefs.railOrderValue = order
            }
        }
        AppPrefs.customGamesValue = list
        syncCustomGamesToDisk()
        appendLog("✓ 已保存自定义游戏《\(item.name)》")
        stateDidChange.send()
    }

    func deleteCustomGame(id: String) {
        var list = AppPrefs.customGamesValue
        list.removeAll { $0.id == id }
        AppPrefs.customGamesValue = list
        var order = AppPrefs.railOrderValue
        order.removeAll { $0 == "custom:\(id)" }
        AppPrefs.railOrderValue = order
        syncCustomGamesToDisk()
        appendLog("✓ 已移除自定义游戏")
        stateDidChange.send()
    }

    func launchCustomGame(_ item: CustomGameConfig) {
        guard !isRunning else { return }
        let script = installRootPath + "/run.sh"
        guard FileManager.default.fileExists(atPath: script) else {
            alertDidEmit.send(AlertInfo(title: "还没安装", message: "请先安装环境。"))
            return
        }
        syncCustomGamesToDisk()
        syncGeekOverridesToDisk()
        runOperation(.launch, scriptPath: script, arguments: ["Custom", item.id])
        NotificationCenter.default.post(name: NSNotification.Name("HoYoGameDidLaunch"), object: nil)
    }

    func launchWineTool(_ tool: String, gameKey: String) {
        guard !isRunning else { return }
        let script = installRootPath + "/run.sh"
        guard FileManager.default.fileExists(atPath: script) else {
            alertDidEmit.send(AlertInfo(title: "还没安装", message: "请先安装环境。"))
            return
        }
        syncGeekOverridesToDisk()
        runOperation(.launch, scriptPath: script, arguments: ["Tool", tool, gameKey])
    }

    func clearDXMTShaderCache() {
        let dir = installRootPath + "/Cache/dxmt-shaders"
        let fm = FileManager.default
        if fm.fileExists(atPath: dir) {
            try? fm.removeItem(atPath: dir)
            try? fm.createDirectory(atPath: dir, withIntermediateDirectories: true)
            appendLog("✓ 已清空着色器缓存")
            alertDidEmit.send(AlertInfo(title: "已清空", message: "着色器缓存清掉了。"))
        } else {
            alertDidEmit.send(AlertInfo(title: "没有缓存", message: "缓存目录本来就是空的。"))
        }
    }

    func openWineTerminal(gameKey: String) {
        let root = installRootPath
        let prefix = root + "/State/\(gameKey)/prefix"
        let wineBinDir = root + "/Runtime/runtime/wine/bin"
        let cmd = "export WINEPREFIX='\(prefix.replacingOccurrences(of: "'", with: "'\\''"))' PATH='\(wineBinDir.replacingOccurrences(of: "'", with: "'\\''")):$PATH' WINEMSYNC=1; cd '\(root.replacingOccurrences(of: "'", with: "'\\''"))'; echo 'HoYo Wine 环境已加载 (WINEPREFIX='\"$WINEPREFIX\"')'"
        let escaped = cmd.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = ["-e", "tell application \"Terminal\" to do script \"\(escaped)\"", "-e", "tell application \"Terminal\" to activate"]
        try? p.run()
    }

    func selectGame(_ game: HoYoGameID) {
        AppPrefs.selectedGameValue = game
        stateDidChange.send()
    }

    func refreshEnvironmentAsync() {
        guard !probeInFlight else { return }
        probeInFlight = true
        envQueue.async { [weak self] in
            guard let self else { return }
            let snap = self.probeEnvironment()
            DispatchQueue.main.async {
                self.probeInFlight = false
                self.applySnapshot(snap, notify: true)
            }
        }
    }

    private func applySnapshot(_ snap: EnvironmentSnapshot, notify: Bool) {
        let changed = (snap != lastSnapshot)
        lastSnapshot = snap
        status = snap.status
        statusSummary = snap.statusSummary
        installedVersion = snap.installedVersion
        runtimeSummary = snap.runtimeSummary
        diskFormat = snap.diskFormat
        wineBusy = snap.wineBusy
        hoyoPlayExe = snap.hoyoPlayExe
        pendingInstaller = snap.pendingInstaller
        games = snap.games
        hasEmbeddedPayload = snap.hasEmbeddedPayload
        if notify && changed {
            stateDidChange.send()
        }
    }

    private func probeEnvironment() -> EnvironmentSnapshot {
        let fm = FileManager.default
        let root = installRootPath
        let marker = root + "/" + kCompatMarkerName
        let hasMarker = fm.fileExists(atPath: marker)
        let resURL = Bundle.main.resourceURL
        let hasEmbedded = resURL.map { fm.fileExists(atPath: $0.appendingPathComponent("payload-manifest.tsv").path) } ?? false

        let fs = detectFilesystem(for: root)
        let busy = detectWineBusy()

        var ver: String?
        if let raw = try? String(contentsOfFile: root + "/State/installed-version", encoding: .utf8) {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { ver = trimmed }
        }

        var runtimeDesc = hasEmbedded ? "内置 Wine" : "Wine"
        if let data = fm.contents(atPath: root + "/Runtime/version.json"),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if (json["runtime_source"] as? String) == "crossover-external" {
                runtimeDesc = crossoverVersion.map { "CrossOver \($0)" } ?? "CrossOver"
            } else {
                let wineRaw = (json["wine_source"] as? String) ?? ""
                let dxmtRaw = (json["dxmt_source"] as? String) ?? ""
                var parts: [String] = []
                if let m = wineRaw.range(of: #"\d+\.\d+"#, options: .regularExpression) {
                    parts.append("Wine \(wineRaw[m])")
                } else {
                    parts.append("Wine")
                }
                if let m = dxmtRaw.range(of: #"v?\d+\.\d+"#, options: .regularExpression) {
                    parts.append("DXMT \(dxmtRaw[m])")
                }
                runtimeDesc = parts.joined(separator: " · ")
            }
        }

        var gameMap: [HoYoGameID: GameInstallInfo] = [:]
        var readyCount = 0
        for g in HoYoGameID.allCases {
            let prefixReg = root + "/State/\(g.rawValue)/prefix/system.reg"
            let prefixReady = fm.fileExists(atPath: prefixReg)
            if prefixReady { readyCount += 1 }
            let exe = findGameExe(root: root, game: g, fm: fm)
            let profile = readGameProfile(root: root, game: g)
            let gVer = (try? String(contentsOfFile: root + "/State/\(g.rawValue)/installed-version", encoding: .utf8))?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let localVer = readLocalGameVersion(exePath: exe)
            gameMap[g] = GameInstallInfo(game: g, prefixReady: prefixReady, executablePath: exe, profile: profile, installedVersion: gVer, localGameVersion: localVer)
        }

        let launcherExe = findHoYoPlayExe(root: root, fm: fm)
        let pending = (try? String(contentsOfFile: root + "/Launcher/.pending-installer", encoding: .utf8))?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let envStatus: EnvironmentStatusKind
        let summary: String
        if !hasMarker {
            envStatus = .notInstalled
            summary = "未安装"
        } else if fm.fileExists(atPath: root + "/run.sh") && fm.fileExists(atPath: root + "/Runtime/CORE-SHA256.txt") && readyCount > 0 {
            envStatus = .ready
            summary = "已就绪 · \(readyCount) 款游戏"
        } else {
            envStatus = .incomplete
            summary = "安装不完整，点安装即可修复"
        }

        return EnvironmentSnapshot(
            installRoot: root,
            status: envStatus,
            statusSummary: summary,
            installedVersion: ver,
            runtimeSummary: runtimeDesc,
            diskFormat: fs,
            wineBusy: busy,
            hoyoPlayExe: launcherExe,
            pendingInstaller: (pending?.isEmpty == false) ? pending : nil,
            games: gameMap,
            hasEmbeddedPayload: hasEmbedded
        )
    }

    private func detectFilesystem(for path: String) -> String {
        let fm = FileManager.default
        var current = path
        while !fm.fileExists(atPath: current) && current != "/" && !current.isEmpty {
            current = (current as NSString).deletingLastPathComponent
        }
        guard !current.isEmpty else { return "未知" }
        let df = runCaptured("/bin/df", ["-Pk", current])
        guard df.status == 0 else { return "未知" }
        let lines = df.output.components(separatedBy: .newlines).filter { !$0.isEmpty }
        guard lines.count >= 2, let dev = lines[1].split(whereSeparator: \.isWhitespace).first else { return "未知" }
        let info = runCaptured("/usr/sbin/diskutil", ["info", "-plist", String(dev)])
        guard info.status == 0,
              let data = info.output.data(using: .utf8),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let kind = plist["FilesystemType"] as? String else {
            return "未知"
        }
        return kind.uppercased()
    }

    private func detectWineBusy() -> Bool {
        let res = runCaptured("/bin/ps", ["-ww", "-axo", "uid=,comm="])
        guard res.status == 0 else { return false }
        let myUID = String(getuid())
        for line in res.output.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix(myUID + " ") || trimmed.hasPrefix(myUID + "\t") else { continue }
            let cmd = trimmed.dropFirst(myUID.count).trimmingCharacters(in: .whitespaces)
            let base = ((cmd as NSString).lastPathComponent as NSString).pathExtension.lowercased()
            let name = (cmd as NSString).lastPathComponent
            if name == "wine" || name == "wine64" || name == "wineserver" || name == "wineboot" ||
               name.hasPrefix("wine-preloader") || name.hasPrefix("wine64-preloader") || base == "exe" {
                return true
            }
        }
        return false
    }

    private func findGameExe(root: String, game: HoYoGameID, fm: FileManager) -> String? {
        let dir = root + "/Games/" + game.folderName
        for rel in game.exeCandidates {
            let full = dir + "/" + rel
            if fm.fileExists(atPath: full) { return full }
        }
        let launcherGames = root + "/Launcher/games"
        for rel in game.exeCandidates {
            let full = launcherGames + "/" + rel
            if fm.fileExists(atPath: full) { return full }
        }
        if game == .starrail {
            let srDefault = launcherGames + "/Star Rail Game/StarRail.exe"
            if fm.fileExists(atPath: srDefault) { return srDefault }
        }
        if game == .bh3 {
            for rel in ["Honkai Impact 3rd Game/BH3.exe", "Honkai Impact 3rd/Games/BH3.exe",
                        "Honkai Impact 3rd/BH3.exe", "Honkai Impact 3/Games/BH3.exe",
                        "崩坏3/Games/BH3.exe", "崩坏3/BH3.exe", "BH3/Games/BH3.exe", "BH3/BH3.exe"] {
                let bh3Default = launcherGames + "/" + rel
                if fm.fileExists(atPath: bh3Default) { return bh3Default }
            }
            if let subdirs = try? fm.contentsOfDirectory(atPath: launcherGames) {
                for sub in subdirs {
                    for tail in ["BH3.exe", "Games/BH3.exe"] {
                        let cand = launcherGames + "/" + sub + "/" + tail
                        if fm.fileExists(atPath: cand) { return cand }
                    }
                }
            }
        }
        if game == .petitplanet {
            for rel in ["PetitPlanet Game/PetitPlanet.exe", "PetitPlanet/PetitPlanet.exe"] {
                let ppDefault = launcherGames + "/" + rel
                if fm.fileExists(atPath: ppDefault) { return ppDefault }
            }
        }
        // 动态 2 层深度兜底扫描 Games/ 与 Launcher/games/，无论官方启动器建了什么子目录名都能自动识别
        let targetExeNames: Set<String> = Set(game.exeCandidates.map { ($0 as NSString).lastPathComponent.lowercased() })
        for base in [dir, root + "/Games", launcherGames] where fm.fileExists(atPath: base) {
            if let found = scanForExe(in: base, targetLowerNames: targetExeNames, maxDepth: 2, fm: fm) {
                return found
            }
        }
        return nil
    }

    private func scanForExe(in dir: String, targetLowerNames: Set<String>, maxDepth: Int, fm: FileManager) -> String? {
        guard maxDepth >= 0, let entries = try? fm.contentsOfDirectory(atPath: dir) else { return nil }
        var subdirs: [String] = []
        for name in entries {
            guard !name.hasPrefix(".") else { continue }
            let full = dir + "/" + name
            if targetLowerNames.contains(name.lowercased()) {
                var isDir: ObjCBool = false
                if fm.fileExists(atPath: full, isDirectory: &isDir), !isDir.boolValue {
                    return full
                }
            } else if maxDepth > 0 {
                var isDir: ObjCBool = false
                if fm.fileExists(atPath: full, isDirectory: &isDir), isDir.boolValue {
                    subdirs.append(full)
                }
            }
        }
        for sub in subdirs {
            if let hit = scanForExe(in: sub, targetLowerNames: targetLowerNames, maxDepth: maxDepth - 1, fm: fm) {
                return hit
            }
        }
        return nil
    }

    func detectLocalGameVersion(exePath: String?) -> String? {
        readLocalGameVersion(exePath: exePath)
    }

    func autoDetectCustomGameInfo(exeURL: URL) -> (name: String, iconPath: String?, isUnity: Bool) {
        let fm = FileManager.default
        let rawBase = exeURL.deletingPathExtension().lastPathComponent
        let genericNames: Set<String> = ["game", "client", "launcher", "start", "app", "main", "shipping", "win64", "binaries"]
        var pickedName = rawBase
        let lowBase = rawBase.lowercased()
        if genericNames.contains(lowBase) || lowBase.contains("win64-shipping") || lowBase.contains("win32-shipping") {
            let skipDirs: Set<String> = ["binaries", "win64", "win32", "client", "games", "game", "bin", "x64", "release"]
            var cur = exeURL.deletingLastPathComponent()
            for _ in 0..<4 {
                let dName = cur.lastPathComponent
                if !dName.isEmpty, dName != "/", !skipDirs.contains(dName.lowercased()) {
                    pickedName = dName
                    break
                }
                cur = cur.deletingLastPathComponent()
            }
        }
        let dir = exeURL.deletingLastPathComponent()
        let isUnity = fm.fileExists(atPath: dir.appendingPathComponent("UnityPlayer.dll").path)

        var iconPath: String?
        let iconCandidates = ["icon.png", "logo.png", "app.png", "game.png", "icon.ico"]
        for cand in iconCandidates {
            let f = dir.appendingPathComponent(cand)
            if fm.fileExists(atPath: f.path) { iconPath = f.path; break }
        }
        return (pickedName, iconPath, isUnity)
    }

    private func readLocalGameVersion(exePath: String?) -> String? {
        guard let exePath, !exePath.isEmpty else { return nil }
        let fm = FileManager.default
        let exeDir = URL(fileURLWithPath: exePath).deletingLastPathComponent()
        let parentDir = exeDir.deletingLastPathComponent()
        let grandDir = parentDir.deletingLastPathComponent()

        // 1. 标准 config.ini（支持 game_version / version / app_version）
        for dir in [exeDir, parentDir, grandDir] {
            let file = dir.appendingPathComponent("config.ini")
            guard let text = try? String(contentsOf: file, encoding: .utf8) else { continue }
            for line in text.components(separatedBy: .newlines) {
                let t = line.trimmingCharacters(in: .whitespaces)
                let low = t.lowercased()
                for prefix in ["game_version=", "app_version=", "version="] where low.hasPrefix(prefix) {
                    let v = String(t.dropFirst(prefix.count))
                        .trimmingCharacters(in: CharacterSet(charactersIn: " \"'\r\n\t"))
                    if !v.isEmpty, v.range(of: #"\d+\.\d+"#, options: .regularExpression) != nil {
                        return v
                    }
                }
            }
        }
        // 2. 常见 Unity/自定义游戏版本文件兜底（version.txt / *_Data/Persistent/ScriptVersion）
        for dir in [exeDir, parentDir] {
            for fname in ["version.txt", "GameVersion.txt", "version"] {
                let f = dir.appendingPathComponent(fname)
                if let raw = try? String(contentsOf: f, encoding: .utf8) {
                    let v = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                    if let m = v.range(of: #"\d+\.\d+(\.\d+)?"#, options: .regularExpression) {
                        return String(v[m])
                    }
                }
            }
        }
        if let items = try? fm.contentsOfDirectory(atPath: exeDir.path) {
            for name in items where name.hasSuffix("_Data") {
                let sv = exeDir.appendingPathComponent("\(name)/Persistent/ScriptVersion")
                if let raw = try? String(contentsOf: sv, encoding: .utf8) {
                    let v = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                    if let m = v.range(of: #"\d+\.\d+(\.\d+)?"#, options: .regularExpression) {
                        return String(v[m])
                    }
                }
            }
        }
        return nil
    }

    private func findHoYoPlayExe(root: String, fm: FileManager) -> String? {
        for rel in ["Launcher/launcher.exe", "Launcher/HoYoPlay/launcher.exe", "Launcher/miHoYo Launcher/launcher.exe"] {
            let full = root + "/" + rel
            if fm.fileExists(atPath: full) { return full }
        }
        if let ver = (try? String(contentsOfFile: root + "/Launcher/.official-version", encoding: .utf8))?
            .trimmingCharacters(in: .whitespacesAndNewlines), !ver.isEmpty {
            let hyp = root + "/Launcher/\(ver)/HYP.exe"
            if fm.fileExists(atPath: hyp) { return hyp }
        }
        return nil
    }

    private func readGameProfile(root: String, game: HoYoGameID) -> GameProfileConfig {
        var cfg = GameProfileConfig(game: game, region: AppPrefs.defaultRegionValue, backend: AppPrefs.defaultBackendValue)
        let path = root + "/State/\(game.rawValue)/profile.env"
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { return cfg }
        for line in text.components(separatedBy: .newlines) {
            let t = line.trimmingCharacters(in: .whitespaces)
            guard !t.isEmpty, !t.hasPrefix("#"), let eq = t.firstIndex(of: "=") else { continue }
            let k = String(t[..<eq]).trimmingCharacters(in: .whitespaces)
            var v = String(t[t.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
            if v.hasPrefix("\""), v.hasSuffix("\""), v.count >= 2 {
                v = String(v.dropFirst().dropLast())
            }
            switch k {
            case "HOYO_REGION": cfg.region = .cn
            case "HOYO_BACKEND": cfg.backend = GraphicsBackend(rawValue: v) ?? cfg.backend
            case "HOYO_METAL_HUD": cfg.metalHUD = (v == "1")
            case "HOYO_METALFX": cfg.metalFX = (v == "1")
            case "HOYO_MSYNC": cfg.msync = (v != "0")
            case "HOYO_RETINA": cfg.retina = (v != "0")
            case "HOYO_EXTRA_ARGS": cfg.extraArgs = v
            default: break
            }
        }
        return cfg
    }

    func saveGameProfile(_ cfg: GameProfileConfig) {
        var normalized = cfg
        normalized.region = .cn
        AppPrefs.defaultRegionValue = .cn
        if AppPrefs.globalEngineSyncValue {
            AppPrefs.defaultBackendValue = normalized.backend
        }
        let marker = installRootPath + "/" + kCompatMarkerName
        let fm = FileManager.default
        // 仅在目录已完成初始化后才写入磁盘 profile.env，避免安装前提前建壳目录
        guard fm.fileExists(atPath: marker) else {
            appendLog("✓ 已记住《\(normalized.game.displayName)》设置，安装后生效")
            stateDidChange.send()
            return
        }
        writeProfileFile(normalized)
        syncDXMTDLLs(forGameKey: normalized.game.rawValue, backend: normalized.backend)
        appendLog("✓ 已保存《\(normalized.game.displayName)》设置")
        refreshEnvironmentAsync()
    }

    private func resolveBundledWineRootPath(root: String) -> String? {
        let fm = FileManager.default
        let rtDir = root + "/Runtime/runtime"
        let candidates = [
            rtDir + "/wine",
            rtDir + "/Wine Devel.app/Contents/Resources/wine",
            rtDir + "/Wine Staging.app/Contents/Resources/wine",
            rtDir + "/Wine Stable.app/Contents/Resources/wine"
        ]
        for c in candidates where fm.fileExists(atPath: c + "/lib/wine/x86_64-windows") {
            return c
        }
        return nil
    }

    func syncDXMTDLLs(forGameKey gameKey: String, backend: GraphicsBackend) {
        let fm = FileManager.default
        let sys32 = installRootPath + "/State/\(gameKey)/prefix/drive_c/windows/system32"
        guard fm.fileExists(atPath: sys32) else { return }
        let dlls = ["d3d11.dll", "dxgi.dll", "d3d10core.dll", "winemetal.dll", "nvapi64.dll", "nvngx.dll"]
        if backend == .d3dmetal {
            for dll in dlls {
                try? fm.removeItem(atPath: sys32 + "/" + dll)
            }
            return
        }
        guard let wineRoot = resolveBundledWineRootPath(root: installRootPath) else { return }
        let srcDir = wineRoot + "/lib/wine/x86_64-windows"
        for dll in dlls {
            let src = srcDir + "/" + dll
            let dst = sys32 + "/" + dll
            guard fm.fileExists(atPath: src) else { continue }
            if fm.contentsEqual(atPath: src, andPath: dst) { continue }
            try? fm.removeItem(atPath: dst)
            try? fm.copyItem(atPath: src, toPath: dst)
        }
    }

    func readBackendForGameKey(_ gameKey: String) -> GraphicsBackend {
        let fallback: GraphicsBackend = {
            if AppPrefs.runtimeSourceValue == .crossover && crossoverAvailable && crossoverD3DMetalAvailable {
                return .d3dmetal
            }
            return AppPrefs.defaultBackendValue == .wined3d ? .wined3d : .dxmt
        }()
        let path = installRootPath + "/State/\(gameKey)/profile.env"
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { return fallback }
        for line in text.components(separatedBy: .newlines) {
            let t = line.trimmingCharacters(in: .whitespaces)
            guard t.hasPrefix("HOYO_BACKEND="), let eq = t.firstIndex(of: "=") else { continue }
            var v = String(t[t.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
            if v.hasPrefix("\""), v.hasSuffix("\""), v.count >= 2 {
                v = String(v.dropFirst().dropLast())
            }
            if let b = GraphicsBackend(rawValue: v) {
                return (b == .d3dmetal && !(crossoverAvailable && crossoverD3DMetalAvailable)) ? .dxmt : b
            }
        }
        return fallback
    }

    private func writeProfileBackendOnly(gameKey: String, displayName: String, backend: GraphicsBackend) {
        let fm = FileManager.default
        let dir = installRootPath + "/State/\(gameKey)"
        let file = dir + "/profile.env"
        if !fm.fileExists(atPath: dir) {
            try? fm.createDirectory(atPath: dir, withIntermediateDirectories: true)
        }
        if let text = try? String(contentsOfFile: file, encoding: .utf8), !text.isEmpty {
            var lines = text.components(separatedBy: .newlines)
            var updated = false
            for i in lines.indices {
                if lines[i].trimmingCharacters(in: .whitespaces).hasPrefix("HOYO_BACKEND=") {
                    lines[i] = "HOYO_BACKEND=\"\(backend.rawValue)\""
                    updated = true
                }
            }
            if !updated {
                lines.append("HOYO_BACKEND=\"\(backend.rawValue)\"")
            }
            try? lines.joined(separator: "\n").write(toFile: file, atomically: true, encoding: .utf8)
        } else {
            let content = """
            # \(displayName) 运行配置
            HOYO_GAME="\(gameKey)"
            HOYO_REGION="cn"
            HOYO_BACKEND="\(backend.rawValue)"
            HOYO_METAL_HUD="0"
            HOYO_METALFX="0"
            HOYO_MSYNC="1"
            HOYO_RETINA="1"
            HOYO_EXTRA_ARGS=""
            """
            try? content.write(toFile: file, atomically: true, encoding: .utf8)
        }
        syncDXMTDLLs(forGameKey: gameKey, backend: backend)
    }

    func saveSingleGameBackend(gameKey: String, displayName: String, backend requestedBackend: GraphicsBackend) {
        let effectiveBackend: GraphicsBackend = (requestedBackend == .d3dmetal && !(crossoverAvailable && crossoverD3DMetalAvailable))
            ? .dxmt
            : requestedBackend
        let marker = installRootPath + "/" + kCompatMarkerName
        guard FileManager.default.fileExists(atPath: marker) else {
            appendLog("✓ 请先完成环境安装再为《\(displayName)》单独切引擎")
            stateDidChange.send()
            return
        }
        if let g = HoYoGameID(rawValue: gameKey) {
            var cfg = readGameProfile(root: installRootPath, game: g)
            cfg.region = .cn
            cfg.backend = effectiveBackend
            writeProfileFile(cfg)
            syncDXMTDLLs(forGameKey: g.rawValue, backend: effectiveBackend)
        } else {
            writeProfileBackendOnly(gameKey: gameKey, displayName: displayName, backend: effectiveBackend)
        }
        let label = effectiveBackend == .d3dmetal ? "CrossOver" : (effectiveBackend == .wined3d ? "兼容模式" : "Wine")
        appendLog("✓ 已将《\(displayName)》切到 \(label)")
        refreshEnvironmentAsync()
        stateDidChange.send()
    }

    private func writeProfileFile(_ cfg: GameProfileConfig) {
        let fm = FileManager.default
        let dir = installRootPath + "/State/\(cfg.game.rawValue)"
        let file = dir + "/profile.env"
        if !fm.fileExists(atPath: dir) {
            try? fm.createDirectory(atPath: dir, withIntermediateDirectories: true)
        }
        let sanitizedArgs = cfg.extraArgs.replacingOccurrences(of: "\"", with: "")
            .replacingOccurrences(of: "\n", with: " ")
        let content = """
        # \(cfg.game.displayName) 运行配置
        HOYO_GAME="\(cfg.game.rawValue)"
        HOYO_REGION="cn"
        HOYO_BACKEND="\(cfg.backend.rawValue)"
        HOYO_METAL_HUD="\(cfg.metalHUD ? "1" : "0")"
        HOYO_METALFX="\(cfg.metalFX ? "1" : "0")"
        HOYO_MSYNC="\(cfg.msync ? "1" : "0")"
        HOYO_RETINA="\(cfg.retina ? "1" : "0")"
        HOYO_EXTRA_ARGS="\(sanitizedArgs)"
        """
        try? content.write(toFile: file, atomically: true, encoding: .utf8)
    }

    func applyRuntimeSourceSelection(_ requested: RuntimeSource, backendOverride: GraphicsBackend? = nil, forceSyncAll: Bool = false) {
        let useCrossover = (requested == .crossover && crossoverAvailable)
        let effectiveSource: RuntimeSource = useCrossover ? .crossover : .opensource
        let targetBackend: GraphicsBackend = {
            if let override = backendOverride {
                if override == .d3dmetal && !(useCrossover && crossoverD3DMetalAvailable) {
                    return .dxmt
                }
                return override
            }
            return (useCrossover && crossoverD3DMetalAvailable) ? .d3dmetal : .dxmt
        }()
        AppPrefs.runtimeSourceValue = effectiveSource
        AppPrefs.defaultBackendValue = targetBackend

        let shouldSyncAll = forceSyncAll || AppPrefs.globalEngineSyncValue
        let marker = installRootPath + "/" + kCompatMarkerName
        if shouldSyncAll && FileManager.default.fileExists(atPath: marker) {
            for g in HoYoGameID.allCases {
                let profilePath = installRootPath + "/State/\(g.rawValue)/profile.env"
                if FileManager.default.fileExists(atPath: profilePath) || games[g]?.prefixReady == true {
                    var cfg = readGameProfile(root: installRootPath, game: g)
                    cfg.region = .cn
                    cfg.backend = targetBackend
                    writeProfileFile(cfg)
                    syncDXMTDLLs(forGameKey: g.rawValue, backend: targetBackend)
                }
            }
            for c in AppPrefs.customGamesValue {
                let key = "custom-\(c.id)"
                let dir = installRootPath + "/State/\(key)"
                if FileManager.default.fileExists(atPath: dir) {
                    writeProfileBackendOnly(gameKey: key, displayName: c.name, backend: targetBackend)
                }
            }
        }
        let scopeSuffix = shouldSyncAll ? "（全局生效）" : "（已设为新游戏默认）"
        if useCrossover {
            appendLog("✓ 已切到 CrossOver（Metal 4）\(scopeSuffix)，下次启动生效")
        } else if targetBackend == .wined3d {
            appendLog("✓ 已切到兼容模式\(scopeSuffix)，下次启动生效")
        } else {
            appendLog("✓ 已切到 Wine（MSync + DXMT）\(scopeSuffix)，下次启动生效")
        }
        refreshEnvironmentAsync()
        stateDidChange.send()
    }

    // MARK: - Logging & Operations

    func appendLog(_ line: String) {
        logs.append(LogEntry(text: line))
        if logs.count > 2000 { logs.removeFirst(logs.count - 2000) }
        logsDidChange.send(logs)
    }

    func clearLogs() {
        logs.removeAll()
        logsDidChange.send(logs)
    }

    private func makeLogURL(prefix: String) -> URL? {
        let dir = URL(fileURLWithPath: logDirectoryPath, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("\(prefix)-\(Int(Date().timeIntervalSince1970)).log")
    }

    func installOrUpdate(autoLaunchMode: String? = nil) {
        guard !isRunning else { return }
        guard let res = Bundle.main.resourceURL else {
            alertDidEmit.send(AlertInfo(title: "资源缺失", message: "应用包 Contents/Resources 不完整，请重新构建安装器"))
            return
        }
        let root = installRootPath
        guard root.hasPrefix("/"), root != "/" else {
            alertDidEmit.send(AlertInfo(title: "路径不对", message: "请先选一个有效的存放目录。"))
            return
        }
        let selected = HoYoGameID.allCases.filter { AppPrefs.enabledGamesValue.contains($0) }
        guard !selected.isEmpty else {
            alertDidEmit.send(AlertInfo(title: "没选游戏", message: "请至少勾一款游戏。"))
            return
        }
        let gamesCSV = selected.map(\.rawValue).joined(separator: ",")
        let cfg = selectedGameInfo.profile

        let useCrossover = (AppPrefs.runtimeSourceValue == .crossover && crossoverAvailable)
        let effectiveBackend: GraphicsBackend = {
            if useCrossover { return crossoverD3DMetalAvailable ? .d3dmetal : .dxmt }
            return AppPrefs.defaultBackendValue == .wined3d ? .wined3d : .dxmt
        }()
        AppPrefs.defaultBackendValue = effectiveBackend

        var args = [
            "--res", res.path,
            "--dest", root,
            "--games", gamesCSV,
            "--region", "cn",
            "--backend", effectiveBackend.rawValue,
            "--runtime-source", useCrossover ? "crossover" : "opensource",
            "--metal-hud", cfg.metalHUD ? "1" : "0",
            "--metalfx", cfg.metalFX ? "1" : "0",
            "--msync", cfg.msync ? "1" : "0",
            "--retina", cfg.retina ? "1" : "0",
            "--version", version
        ]
        if hoyoPlayExe == nil, !AppPrefs.installerExePathValue.isEmpty {
            args += ["--installer-exe", expandUserPath(AppPrefs.installerExePathValue)]
        }
        if !useCrossover && !AppPrefs.offlineRuntimeArchiveValue.isEmpty {
            args += ["--runtime-archive", expandUserPath(AppPrefs.offlineRuntimeArchiveValue)]
        }
        if !AppPrefs.offlineWineArchiveValue.isEmpty {
            args += ["--wine-archive", expandUserPath(AppPrefs.offlineWineArchiveValue)]
        }
        if !AppPrefs.offlineDXMTArchiveValue.isEmpty {
            args += ["--dxmt-archive", expandUserPath(AppPrefs.offlineDXMTArchiveValue)]
        }

        runOperation(.install,
                     scriptPath: res.appendingPathComponent("setup.sh").path,
                     arguments: args,
                     postSuccess: { [weak self] code in
            guard let self else { return }
            if code == 0 {
                if AppPrefs.createDesktopShortcutsValue {
                    let notes = self.createDesktopShortcuts()
                    for n in notes { self.appendLog("⚠ \(n)") }
                }
                if let autoLaunchMode {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                        self?.launchMode(autoLaunchMode)
                    }
                }
            }
        })
    }

    /// 全自动主按钮：环境未就绪时自动一键部署三游戏环境并随后自动启动；已就绪则直接启动
    func smartPrimaryAction(for game: HoYoGameID) {
        guard !isRunning else { return }
        guard game.isSupported else {
            alertDidEmit.send(AlertInfo(title: "\(game.displayName) 暂不支持", message: game.unsupportedReason))
            return
        }
        let info = games[game]
        if status != .ready || info?.prefixReady != true {
            var enabled = AppPrefs.enabledGamesValue
            enabled.insert(game)
            AppPrefs.enabledGamesValue = enabled
            let nextMode = (info?.executablePath != nil) ? game.launchMode : "Launcher"
            appendLog("▸ 开始安装，完成后自动启动")
            installOrUpdate(autoLaunchMode: nextMode)
        } else if info?.executablePath != nil {
            launchMode(game.launchMode)
        } else {
            launchMode("Launcher")
        }
    }

    func runCheck() {
        guard !isRunning else { return }
        let script = installRootPath + "/test-installation.sh"
        guard FileManager.default.fileExists(atPath: script) else {
            alertDidEmit.send(AlertInfo(title: "还没安装", message: "请先安装环境。"))
            return
        }
        runOperation(.check, scriptPath: script, arguments: [installRootPath])
    }

    func runDiagnose() {
        guard !isRunning else { return }
        let script = installRootPath + "/diagnose.sh"
        guard FileManager.default.fileExists(atPath: script) else {
            alertDidEmit.send(AlertInfo(title: "还没安装", message: "请先安装环境。"))
            return
        }
        var generatedZip: String?
        runOperation(.diagnose, scriptPath: script, arguments: [], lineObserver: { line in
            if line.hasPrefix("DIAGNOSTIC_ZIP=") {
                generatedZip = String(line.dropFirst("DIAGNOSTIC_ZIP=".count))
            }
        }) { [weak self] code in
            if code == 0, let zip = generatedZip {
                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: zip)])
                self?.alertDidEmit.send(AlertInfo(
                    title: "诊断包已导出",
                    message: "已在 Finder 中打开：\n\(zip)"
                ))
            }
        }
    }

    func runCleanup() {
        guard !isRunning else { return }
        let script = installRootPath + "/cleanup.sh"
        guard FileManager.default.fileExists(atPath: script) else {
            alertDidEmit.send(AlertInfo(title: "还没安装", message: "请先安装环境。"))
            return
        }
        runOperation(.cleanup, scriptPath: script, arguments: [installRootPath])
    }

    func runUninstall(purgeState: Bool) {
        guard !isRunning else { return }
        guard let res = Bundle.main.resourceURL else { return }
        var args = ["--dest", installRootPath]
        if purgeState { args.append("--purge-state") }
        runOperation(.uninstall, scriptPath: res.appendingPathComponent("uninstall.sh").path, arguments: args)
    }

    func stopAllWineProcesses() {
        let root = installRootPath
        appendLog("▸ 正在停止当前运行的米游 / Wine 进程……")
        envQueue.async { [weak self] in
            guard let self else { return }
            let runtimeRoot = root + "/Runtime/runtime"
            let fm = FileManager.default
            var wineserverBin: String?
            if let ext = try? String(contentsOfFile: root + "/Runtime/external-engine.path", encoding: .utf8) {
                let p = ext.trimmingCharacters(in: .whitespacesAndNewlines) + "/bin/wineserver"
                if fm.isExecutableFile(atPath: p) { wineserverBin = p }
            }
            if wineserverBin == nil {
                for cand in [
                    runtimeRoot + "/Wine Devel.app/Contents/Resources/wine/bin/wineserver",
                    runtimeRoot + "/Wine Staging.app/Contents/Resources/wine/bin/wineserver",
                    runtimeRoot + "/Wine Stable.app/Contents/Resources/wine/bin/wineserver",
                    runtimeRoot + "/wine/bin/wineserver"
                ] {
                    if fm.isExecutableFile(atPath: cand) { wineserverBin = cand; break }
                }
            }
            if let ws = wineserverBin {
                var keys = HoYoGameID.allCases.map(\.rawValue)
                keys += AppPrefs.customGamesValue.map { "custom-\($0.id)" }
                for k in keys {
                    let prefix = root + "/State/\(k)/prefix"
                    guard fm.fileExists(atPath: prefix) else { continue }
                    let p = Process()
                    p.executableURL = URL(fileURLWithPath: ws)
                    p.arguments = ["-k"]
                    var env = makeCleanShellEnv()
                    env["WINEPREFIX"] = prefix
                    p.environment = env
                    p.standardOutput = FileHandle.nullDevice
                    p.standardError = FileHandle.nullDevice
                    try? p.run()
                    p.waitUntilExit()
                }
            }
            DispatchQueue.main.async {
                self.appendLog("✓ 已发送停止信号，请稍候数秒等待窗口退出")
                self.refreshEnvironmentAsync()
            }
        }
    }

    func launchMode(_ mode: String, extraArg: String? = nil) {
        guard !isRunning else { return }
        if let g = HoYoGameID.allCases.first(where: { $0.launchMode == mode }), !g.isSupported {
            alertDidEmit.send(AlertInfo(title: "\(g.displayName) 暂不支持", message: g.unsupportedReason))
            return
        }
        let script = installRootPath + "/run.sh"
        guard FileManager.default.fileExists(atPath: script) else {
            alertDidEmit.send(AlertInfo(title: "还没安装", message: "请先安装环境。"))
            return
        }
        syncGeekOverridesToDisk()
        syncCustomGamesToDisk()
        var args = [mode]
        if let extraArg, !extraArg.isEmpty { args.append(extraArg) }
        runOperation(.launch, scriptPath: script, arguments: args)
        // 启动具体游戏时自动进入极致低占用后台模式（释放窗口显存与 GIF 帧缓存、暂停轮询并隐藏）
        if ["Genshin", "StarRail", "ZZZ", "BH3", "PetitPlanet"].contains(mode) {
            NotificationCenter.default.post(name: NSNotification.Name("HoYoGameDidLaunch"), object: nil)
        }
    }

    private func runOperation(_ op: OperationKind,
                              scriptPath: String,
                              arguments: [String],
                              lineObserver: ((String) -> Void)? = nil,
                              postSuccess: ((Int32) -> Void)? = nil) {
        isRunning = true
        activeOperation = op
        phase = op.runningTitle + "…"
        lastExitCode = nil
        let logURL = makeLogURL(prefix: op.rawValue)
        lastOperationLog = logURL
        appendLog("━━ \(op.runningTitle) (\(DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium))) ━━")
        stateDidChange.send()

        runner.run(scriptPath: scriptPath, arguments: arguments, logFile: logURL, onLine: { [weak self] line in
            self?.appendLog(line)
            lineObserver?(line)
            if line.hasPrefix("▸ ") || line.hasPrefix("正在") {
                self?.phase = String(line.replacingOccurrences(of: "▸ ", with: "").prefix(56))
                self?.stateDidChange.send()
            }
        }, onFinish: { [weak self] code in
            guard let self else { return }
            self.isRunning = false
            self.activeOperation = nil
            self.lastExitCode = code
            self.phase = code == 0 ? op.successTitle : "\(op.failureTitle)（退出码 \(code)）"
            if code == 0 {
                self.appendLog("✓ \(op.successTitle)")
            } else {
                self.appendLog("✗ \(op.failureTitle)，退出码：\(code)")
            }
            postSuccess?(code)
            self.stateDidChange.send()
            self.refreshEnvironmentAsync()
        })
    }

    // MARK: - Desktop Aliases & Folder Actions

    @discardableResult
    func createDesktopShortcuts() -> [String] {
        let fm = FileManager.default
        guard let desktop = try? fm.url(for: .desktopDirectory, in: .userDomainMask, appropriateFor: nil, create: false) else {
            return ["无法定位桌面目录"]
        }
        let appsRoot = URL(fileURLWithPath: installRootPath).appendingPathComponent("Apps")
        var warnings: [String] = []
        var names = ["米哈游启动器.app"]
        for g in HoYoGameID.allCases where games[g]?.prefixReady == true || AppPrefs.enabledGamesValue.contains(g) {
            names.append("\(g.displayName).app")
        }
        var created = 0
        for name in names {
            let src = appsRoot.appendingPathComponent(name)
            guard fm.fileExists(atPath: src.path) else { continue }
            let dst = desktop.appendingPathComponent(name)
            if fm.fileExists(atPath: dst.path) || (try? fm.destinationOfSymbolicLink(atPath: dst.path)) != nil {
                if let target = resolveAliasTarget(dst), target.standardizedFileURL == src.standardizedFileURL {
                    try? fm.removeItem(at: dst)
                } else {
                    warnings.append("桌面已有其他同名入口，未覆盖：\(name)")
                    continue
                }
            }
            do {
                let bookmark = try src.bookmarkData(options: [.suitableForBookmarkFile], includingResourceValuesForKeys: nil, relativeTo: nil)
                try URL.writeBookmarkData(bookmark, to: dst)
                created += 1
            } catch {
                warnings.append("创建桌面入口失败（\(name)）：\(error.localizedDescription)")
            }
        }
        if created > 0 {
            appendLog("✓ 已在桌面创建/更新 \(created) 个米游快捷入口")
        }
        return warnings
    }

    private func resolveAliasTarget(_ file: URL) -> URL? {
        if let sym = try? FileManager.default.destinationOfSymbolicLink(atPath: file.path) {
            return URL(fileURLWithPath: sym, relativeTo: file.deletingLastPathComponent()).standardizedFileURL
        }
        guard let data = try? URL.bookmarkData(withContentsOf: file) else { return nil }
        var stale = false
        return try? URL(resolvingBookmarkData: data, options: [.withoutUI, .withoutMounting], relativeTo: nil, bookmarkDataIsStale: &stale)
    }

    func openInstallRoot() {
        let p = installRootPath
        try? FileManager.default.createDirectory(atPath: p, withIntermediateDirectories: true)
        NSWorkspace.shared.open(URL(fileURLWithPath: p))
    }

    func openGameFolder(_ game: HoYoGameID) {
        let p = installRootPath + "/Games/" + game.folderName
        try? FileManager.default.createDirectory(atPath: p, withIntermediateDirectories: true)
        NSWorkspace.shared.open(URL(fileURLWithPath: p))
    }

    func openPrefixFolder(_ game: HoYoGameID) {
        let p = installRootPath + "/State/\(game.rawValue)/prefix"
        guard FileManager.default.fileExists(atPath: p) else {
            alertDidEmit.send(AlertInfo(title: "容器还没建好", message: "请先安装环境。"))
            return
        }
        NSWorkspace.shared.open(URL(fileURLWithPath: p))
    }

    func openLogFolder() {
        let installLogs = installRootPath + "/logs"
        let target = FileManager.default.fileExists(atPath: installLogs) ? installLogs : logDirectoryPath
        try? FileManager.default.createDirectory(atPath: target, withIntermediateDirectories: true)
        NSWorkspace.shared.open(URL(fileURLWithPath: target))
    }

    func linkExistingGameFolder(_ sourceDir: URL, for game: HoYoGameID) {
        let fm = FileManager.default
        let dst = URL(fileURLWithPath: installRootPath + "/Games/" + game.folderName)
        do {
            try fm.createDirectory(at: dst.deletingLastPathComponent(), withIntermediateDirectories: true)
            let items = try fm.contentsOfDirectory(atPath: sourceDir.path)
            let hasGame = items.contains { name in
                let lower = name.lowercased()
                return lower == "yuanshen.exe" || lower == "genshinimpact.exe" ||
                       lower == "starrail.exe" || lower == "zenlesszonezero.exe" ||
                       lower == "bh3.exe" || lower == "petitplanet.exe" ||
                       lower == "honkai impact 3rd game" || lower == "petitplanet game" ||
                       lower == "genshin impact game" || lower == "games"
            }
            guard hasGame else {
                alertDidEmit.send(AlertInfo(title: "没找到游戏程序", message: "这个目录里没找到《\(game.displayName)》的 .exe，请确认选对了文件夹。"))
                return
            }
            if fm.fileExists(atPath: dst.path) {
                let existing = (try? fm.contentsOfDirectory(atPath: dst.path)) ?? []
                if !existing.isEmpty {
                    alertDidEmit.send(AlertInfo(title: "目录非空", message: "\(dst.path) 里已有文件，先清一下再导入。"))
                    return
                }
                try fm.removeItem(at: dst)
            }
            try fm.createSymbolicLink(at: dst, withDestinationURL: sourceDir)
            appendLog("✓ 已关联《\(game.displayName)》目录：\(sourceDir.path)")
            refreshEnvironmentAsync()
        } catch {
            alertDidEmit.send(AlertInfo(title: "关联目录失败", message: error.localizedDescription))
        }
    }
}
