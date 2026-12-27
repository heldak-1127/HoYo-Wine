import AppKit
import Combine
import Darwin
import Foundation
import ImageIO
import QuartzCore
import WebKit

// =============================================================================
//  HoYo Wine — 米哈游官方启动器（HoYoPlay）旗舰风 macOS 原生界面
//  全画幅游戏氛围舞台 + 左侧 78px 官方游戏图标栏 + 左下磨砂快捷浮卡 + 右下标志性明黄主按钮
//  单二进制三模式入口：主界面 / --with-lock 独占锁 / 可搬动独立游戏与诊断快捷应用
// =============================================================================

enum HubNavItem: Equatable {
    case game(HoYoGameID)
    case customGame(String)
    case deploy
    case console
}

private enum HoYoStyle {
    static let hoyoYellow = NSColor(srgbRed: 1.000, green: 0.812, blue: 0.180, alpha: 1)       // #FFCF2E HoYoPlay 标志明黄
    static let hoyoYellowHover = NSColor(srgbRed: 1.000, green: 0.862, blue: 0.340, alpha: 1)  // #FFDC57 悬停亮金
    static let hoyoYellowText = NSColor(srgbRed: 0.095, green: 0.105, blue: 0.135, alpha: 1)   // 深炭黑按钮字
    static let railBg = NSColor(srgbRed: 0.055, green: 0.065, blue: 0.092, alpha: 0.84)
    static let glassCard = NSColor(srgbRed: 0.082, green: 0.095, blue: 0.132, alpha: 0.78)
    static let glassPanel = NSColor(srgbRed: 0.085, green: 0.098, blue: 0.135, alpha: 0.90)
    static let glassField = NSColor(srgbRed: 0.055, green: 0.064, blue: 0.092, alpha: 0.92)
    static let glassBorder = NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.13)
    static let glassBorderSoft = NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.08)
    static let terminalBg = NSColor(srgbRed: 0.042, green: 0.048, blue: 0.068, alpha: 0.94)
    static let textPrimary = NSColor(srgbRed: 0.975, green: 0.982, blue: 1.000, alpha: 1)
    static let textSecondary = NSColor(srgbRed: 0.780, green: 0.815, blue: 0.885, alpha: 1)
    static let textMuted = NSColor(srgbRed: 0.560, green: 0.605, blue: 0.690, alpha: 1)
    static let success = NSColor(srgbRed: 0.220, green: 0.855, blue: 0.565, alpha: 1)
    static let successSoft = NSColor(srgbRed: 0.220, green: 0.855, blue: 0.565, alpha: 0.18)
    static let warning = NSColor(srgbRed: 1.000, green: 0.765, blue: 0.240, alpha: 1)
    static let warningSoft = NSColor(srgbRed: 1.000, green: 0.765, blue: 0.240, alpha: 0.18)
    static let danger = NSColor(srgbRed: 0.960, green: 0.360, blue: 0.410, alpha: 1)
    static let dangerSoft = NSColor(srgbRed: 0.960, green: 0.360, blue: 0.410, alpha: 0.18)
    static let accentBlue = NSColor(srgbRed: 0.320, green: 0.680, blue: 1.000, alpha: 1)
}

private extension HoYoGameID {
    var signatureColor: NSColor {
        switch self {
        case .genshin: return NSColor(srgbRed: 0.260, green: 0.780, blue: 0.920, alpha: 1)
        case .starrail: return NSColor(srgbRed: 0.610, green: 0.520, blue: 1.000, alpha: 1)
        case .zzz: return NSColor(srgbRed: 0.830, green: 0.960, blue: 0.180, alpha: 1)
        case .bh3: return NSColor(srgbRed: 0.340, green: 0.720, blue: 1.000, alpha: 1)
        case .petitplanet: return NSColor(srgbRed: 0.420, green: 0.880, blue: 0.680, alpha: 1)
        }
    }

    var backdropPalette: (topLeft: NSColor, center: NSColor, bottomRight: NSColor, glowA: NSColor, glowB: NSColor) {
        switch self {
        case .genshin:
            return (
                NSColor(srgbRed: 0.040, green: 0.110, blue: 0.225, alpha: 1),
                NSColor(srgbRed: 0.075, green: 0.230, blue: 0.375, alpha: 1),
                NSColor(srgbRed: 0.055, green: 0.130, blue: 0.205, alpha: 1),
                NSColor(srgbRed: 0.340, green: 0.840, blue: 0.960, alpha: 0.34),
                NSColor(srgbRed: 1.000, green: 0.845, blue: 0.460, alpha: 0.22)
            )
        case .starrail:
            return (
                NSColor(srgbRed: 0.055, green: 0.055, blue: 0.170, alpha: 1),
                NSColor(srgbRed: 0.150, green: 0.120, blue: 0.325, alpha: 1),
                NSColor(srgbRed: 0.070, green: 0.062, blue: 0.140, alpha: 1),
                NSColor(srgbRed: 0.560, green: 0.480, blue: 1.000, alpha: 0.36),
                NSColor(srgbRed: 0.990, green: 0.790, blue: 0.420, alpha: 0.24)
            )
        case .zzz:
            return (
                NSColor(srgbRed: 0.065, green: 0.070, blue: 0.088, alpha: 1),
                NSColor(srgbRed: 0.115, green: 0.145, blue: 0.120, alpha: 1),
                NSColor(srgbRed: 0.050, green: 0.055, blue: 0.068, alpha: 1),
                NSColor(srgbRed: 0.820, green: 0.960, blue: 0.140, alpha: 0.30),
                NSColor(srgbRed: 1.000, green: 0.420, blue: 0.140, alpha: 0.22)
            )
        case .bh3:
            return (
                NSColor(srgbRed: 0.045, green: 0.068, blue: 0.145, alpha: 1),
                NSColor(srgbRed: 0.095, green: 0.140, blue: 0.275, alpha: 1),
                NSColor(srgbRed: 0.145, green: 0.058, blue: 0.135, alpha: 1),
                NSColor(srgbRed: 0.220, green: 0.720, blue: 1.000, alpha: 0.34),
                NSColor(srgbRed: 1.000, green: 0.290, blue: 0.520, alpha: 0.28)
            )
        case .petitplanet:
            return (
                NSColor(srgbRed: 0.048, green: 0.082, blue: 0.190, alpha: 1),
                NSColor(srgbRed: 0.075, green: 0.195, blue: 0.235, alpha: 1),
                NSColor(srgbRed: 0.052, green: 0.135, blue: 0.135, alpha: 1),
                NSColor(srgbRed: 0.450, green: 0.920, blue: 0.720, alpha: 0.32),
                NSColor(srgbRed: 1.000, green: 0.880, blue: 0.480, alpha: 0.28)
            )
        }
    }

    func loadOfficialIcon() -> NSImage? {
        if let url = Bundle.main.url(forResource: rawValue, withExtension: "png", subdirectory: "game-icons"),
           let img = NSImage(contentsOf: url) {
            return img
        }
        if let url = Bundle.main.url(forResource: rawValue, withExtension: "png"),
           let img = NSImage(contentsOf: url) {
            return img
        }
        return NSImage(systemSymbolName: symbolName, accessibilityDescription: displayName)
    }
}

// MARK: - Full-Bleed HoYoPlay Atmospheric Stage Backdrop

private enum BackdropTheme: Equatable {
    case builtin(HoYoGameID)
    case custom(CustomBackdropPreset)
}

// MARK: - Ephemeral Hardware-Accelerated Official Video Backdrop (Zero RAM When Gaming)

private final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?
    init(_ target: WKScriptMessageHandler) { self.target = target }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(userContentController, didReceive: message)
    }
}

private final class NonInteractiveWKWebView: WKWebView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override var mouseDownCanMoveWindow: Bool { true }
    override var acceptsFirstResponder: Bool { false }
}

private final class OfficialVideoBackdropLayer: NSView, WKScriptMessageHandler {
    private var webView: NonInteractiveWKWebView?
    private var loadedFileName: String?
    private var htmlReady = false
    private var pendingFileName: String?
    private(set) var isPlaying = false
    var onVisibilityChanged: (() -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        alphaValue = 0
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override var mouseDownCanMoveWindow: Bool { true }

    func playVideo(fileURL: URL) {
        let fileName = fileURL.lastPathComponent
        if loadedFileName == fileName, webView != nil { return }
        loadedFileName = fileName
        let videosDir = fileURL.deletingLastPathComponent()
        let htmlURL = videosDir.appendingPathComponent("hoyo-bg-player.html")
        writePlayerHTMLIfNeeded(at: htmlURL)

        if let wv = webView, htmlReady {
            let escaped = fileName.replacingOccurrences(of: "'", with: "\\'")
            wv.evaluateJavaScript("window.loadVideo('\(escaped)')", completionHandler: nil)
            return
        }

        destroyAndFreeAllMemory(keepLoadedName: true)
        loadedFileName = fileName
        pendingFileName = fileName
        htmlReady = false

        let cfg = WKWebViewConfiguration()
        cfg.websiteDataStore = .nonPersistent()
        cfg.mediaTypesRequiringUserActionForPlayback = []
        cfg.userContentController.add(WeakScriptMessageHandler(self), name: "videoReady")

        let wv = NonInteractiveWKWebView(frame: bounds, configuration: cfg)
        wv.translatesAutoresizingMaskIntoConstraints = false
        wv.setValue(false, forKey: "drawsBackground")
        addSubview(wv)
        NSLayoutConstraint.activate([
            wv.leadingAnchor.constraint(equalTo: leadingAnchor),
            wv.trailingAnchor.constraint(equalTo: trailingAnchor),
            wv.topAnchor.constraint(equalTo: topAnchor),
            wv.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        webView = wv

        var comps = URLComponents(url: htmlURL, resolvingAgainstBaseURL: false)
        comps?.queryItems = [URLQueryItem(name: "v", value: fileName)]
        if let loadURL = comps?.url {
            wv.loadFileURL(loadURL, allowingReadAccessTo: videosDir)
        }
    }

    func destroyAndFreeAllMemory(keepLoadedName: Bool = false) {
        if let wv = webView {
            wv.evaluateJavaScript("window.stopVideo && window.stopVideo()", completionHandler: nil)
            wv.stopLoading()
            wv.configuration.userContentController.removeScriptMessageHandler(forName: "videoReady")
            wv.removeFromSuperview()
            webView = nil
        }
        htmlReady = false
        pendingFileName = nil
        isPlaying = false
        if !keepLoadedName { loadedFileName = nil }
        alphaValue = 0
        onVisibilityChanged?()
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "videoReady", webView != nil else { return }
        let body = message.body as? String ?? ""
        if body == "dom" {
            htmlReady = true
            if let pending = pendingFileName {
                pendingFileName = nil
                let escaped = pending.replacingOccurrences(of: "'", with: "\\'")
                webView?.evaluateJavaScript("window.loadVideo('\(escaped)')", completionHandler: nil)
            }
            return
        }
        if body == "playing" {
            isPlaying = true
            onVisibilityChanged?()
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.34
                self.animator().alphaValue = 1.0
            }
        }
    }

    private func writePlayerHTMLIfNeeded(at url: URL) {
        let html = """
        <!doctype html>
        <html><head><meta charset="utf-8"><style>
        html,body{margin:0;padding:0;width:100%;height:100%;overflow:hidden;background:transparent;}
        video{width:100%;height:100%;object-fit:cover;object-position:calc(50% + 20px) center;display:block;opacity:0;transition:opacity .32s ease;}
        video.ready{opacity:1;}
        </style></head><body>
        <video id="v" autoplay loop muted playsinline preload="auto"></video>
        <script>
        const v=document.getElementById('v');
        v.addEventListener('playing',()=>{v.classList.add('ready');try{window.webkit.messageHandlers.videoReady.postMessage('playing');}catch(e){}});
        window.loadVideo=function(name){
          v.classList.remove('ready');
          v.pause();
          v.src=name;
          v.load();
          const p=v.play();
          if(p&&p.catch)p.catch(()=>{});
        };
        window.stopVideo=function(){
          v.classList.remove('ready');
          v.pause();
          v.removeAttribute('src');
          v.load();
        };
        window.addEventListener('DOMContentLoaded',()=>{
          try{window.webkit.messageHandlers.videoReady.postMessage('dom');}catch(e){}
          const q=new URLSearchParams(location.search).get('v');
          if(q)window.loadVideo(q);
        });
        </script></body></html>
        """
        if (try? String(contentsOf: url, encoding: .utf8)) != html {
            try? html.write(to: url, atomically: true, encoding: .utf8)
        }
    }
}

private func decodeDownsampledImage(fileURL: URL, maxPixelSize: Int) -> NSImage? {
    guard let src = CGImageSourceCreateWithURL(fileURL as CFURL, nil) else {
        return NSImage(contentsOf: fileURL)
    }
    let opts: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        kCGImageSourceShouldCacheImmediately: false
    ]
    guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else {
        return NSImage(contentsOf: fileURL)
    }
    return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
}

private final class StageScrimOverlayView: NSView {
    private let topGrad = CAGradientLayer()
    private let leftGrad = CAGradientLayer()
    private let botGrad = CAGradientLayer()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        let dark = NSColor(srgbRed: 0.03, green: 0.04, blue: 0.06, alpha: 1)
        let clear = dark.withAlphaComponent(0).cgColor

        topGrad.colors = [dark.withAlphaComponent(0.52).cgColor, clear]
        topGrad.startPoint = CGPoint(x: 0.5, y: 1.0)
        topGrad.endPoint = CGPoint(x: 0.5, y: 0.0)

        leftGrad.colors = [dark.withAlphaComponent(0.76).cgColor, clear]
        leftGrad.startPoint = CGPoint(x: 0.0, y: 0.5)
        leftGrad.endPoint = CGPoint(x: 1.0, y: 0.5)

        botGrad.colors = [dark.withAlphaComponent(0.86).cgColor, clear]
        botGrad.startPoint = CGPoint(x: 0.5, y: 0.0)
        botGrad.endPoint = CGPoint(x: 0.5, y: 1.0)

        layer?.addSublayer(leftGrad)
        layer?.addSublayer(botGrad)
        layer?.addSublayer(topGrad)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override var mouseDownCanMoveWindow: Bool { true }
    override var isOpaque: Bool { false }

    override func layout() {
        super.layout()
        let b = bounds
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        topGrad.frame = CGRect(x: 0, y: b.height * 0.78, width: b.width, height: b.height * 0.22)
        leftGrad.frame = CGRect(x: 0, y: 0, width: b.width * 0.56, height: b.height)
        botGrad.frame = CGRect(x: 0, y: 0, width: b.width, height: b.height * 0.52)
        CATransaction.commit()
    }
}

private final class HoYoStageBackdropView: NSView {
    private var theme: BackdropTheme = .builtin(.genshin)
    private var officialPosterImage: NSImage?
    private var officialPosterURLKey: String?
    private var officialPosterFileURL: URL?
    private var officialVideoURLKey: String?
    private var officialVideoFileURL: URL?

    private let videoLayer = OfficialVideoBackdropLayer()
    private let scrimOverlay = StageScrimOverlayView()

    override var isOpaque: Bool { true }

    func setGame(_ g: HoYoGameID) {
        setTheme(.builtin(g))
    }

    func setCustomPreset(_ preset: CustomBackdropPreset) {
        clearOfficialMedia(animated: false)
        setTheme(.custom(preset))
    }

    func setOfficialPoster(urlKey: String, fileURL: URL) {
        if officialPosterURLKey == urlKey, (officialPosterImage != nil || videoLayer.isPlaying) { return }
        officialPosterURLKey = urlKey
        officialPosterFileURL = fileURL
        guard let img = decodeDownsampledImage(fileURL: fileURL, maxPixelSize: 1440) else { return }
        officialPosterImage = img
        updateScrimVisibility()
        let transition = CATransition()
        transition.type = .fade
        transition.duration = 0.28
        layer?.add(transition, forKey: "posterFade")
        needsDisplay = true
    }

    func setOfficialVideo(urlKey: String, fileURL: URL) {
        officialVideoURLKey = urlKey
        officialVideoFileURL = fileURL
        videoLayer.playVideo(fileURL: fileURL)
        updateScrimVisibility()
    }

    func clearOfficialVideo() {
        officialVideoURLKey = nil
        officialVideoFileURL = nil
        videoLayer.destroyAndFreeAllMemory()
        updateScrimVisibility()
    }

    func clearOfficialMedia(animated: Bool = true) {
        clearOfficialVideo()
        clearOfficialPoster(animated: animated)
    }

    func clearOfficialPoster(animated: Bool = true) {
        let had = (officialPosterImage != nil || officialPosterURLKey != nil)
        officialPosterImage = nil
        officialPosterURLKey = nil
        officialPosterFileURL = nil
        updateScrimVisibility()
        guard had else { return }
        if animated {
            let transition = CATransition()
            transition.type = .fade
            transition.duration = 0.24
            layer?.add(transition, forKey: "posterFade")
        }
        needsDisplay = true
    }

    /// 进游戏/隐藏窗口时彻底销毁 WebKit 视频进程并释放静态海报位图内存
    func destroyVideoAndReleasePosterMemory() {
        videoLayer.destroyAndFreeAllMemory()
        if officialPosterImage != nil {
            officialPosterImage = nil
            needsDisplay = true
        }
        updateScrimVisibility()
    }

    func restoreMediaIfNeeded(videoEnabled: Bool) {
        if officialPosterImage == nil, let file = officialPosterFileURL,
           FileManager.default.fileExists(atPath: file.path),
           let img = decodeDownsampledImage(fileURL: file, maxPixelSize: 1440) {
            officialPosterImage = img
            needsDisplay = true
        }
        if videoEnabled, let vfile = officialVideoFileURL,
           FileManager.default.fileExists(atPath: vfile.path) {
            videoLayer.playVideo(fileURL: vfile)
        }
        updateScrimVisibility()
    }

    private func updateScrimVisibility() {
        scrimOverlay.isHidden = (officialPosterImage == nil && !videoLayer.isPlaying)
        // 动态视频正式起播覆盖全屏后，自动释放底层静态海报位图，避免静态图与视频双占内存
        if videoLayer.isPlaying, officialPosterImage != nil {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
                guard let self, self.videoLayer.isPlaying else { return }
                self.officialPosterImage = nil
            }
        }
    }

    private func setTheme(_ next: BackdropTheme) {
        guard theme != next else { return }
        theme = next
        let transition = CATransition()
        transition.type = .fade
        transition.duration = 0.26
        layer?.add(transition, forKey: "stageFade")
        needsDisplay = true
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        addSubview(videoLayer)
        addSubview(scrimOverlay)
        scrimOverlay.isHidden = true
        videoLayer.onVisibilityChanged = { [weak self] in
            self?.updateScrimVisibility()
        }
        NSLayoutConstraint.activate([
            videoLayer.leadingAnchor.constraint(equalTo: leadingAnchor),
            videoLayer.trailingAnchor.constraint(equalTo: trailingAnchor),
            videoLayer.topAnchor.constraint(equalTo: topAnchor),
            videoLayer.bottomAnchor.constraint(equalTo: bottomAnchor),

            scrimOverlay.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrimOverlay.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrimOverlay.topAnchor.constraint(equalTo: topAnchor),
            scrimOverlay.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func palette(for theme: BackdropTheme) -> (topLeft: NSColor, center: NSColor, bottomRight: NSColor, glowA: NSColor, glowB: NSColor) {
        switch theme {
        case .builtin(let g):
            return g.backdropPalette
        case .custom(.aurora):
            return (
                NSColor(srgbRed: 0.032, green: 0.072, blue: 0.165, alpha: 1),
                NSColor(srgbRed: 0.048, green: 0.200, blue: 0.255, alpha: 1),
                NSColor(srgbRed: 0.042, green: 0.115, blue: 0.195, alpha: 1),
                NSColor(srgbRed: 0.220, green: 0.960, blue: 0.780, alpha: 0.34),
                NSColor(srgbRed: 0.380, green: 0.620, blue: 1.000, alpha: 0.24)
            )
        case .custom(.cyber):
            return (
                NSColor(srgbRed: 0.070, green: 0.042, blue: 0.165, alpha: 1),
                NSColor(srgbRed: 0.185, green: 0.065, blue: 0.245, alpha: 1),
                NSColor(srgbRed: 0.055, green: 0.075, blue: 0.165, alpha: 1),
                NSColor(srgbRed: 1.000, green: 0.240, blue: 0.680, alpha: 0.32),
                NSColor(srgbRed: 0.160, green: 0.880, blue: 1.000, alpha: 0.28)
            )
        case .custom(.sunset):
            return (
                NSColor(srgbRed: 0.125, green: 0.058, blue: 0.130, alpha: 1),
                NSColor(srgbRed: 0.285, green: 0.125, blue: 0.165, alpha: 1),
                NSColor(srgbRed: 0.110, green: 0.070, blue: 0.105, alpha: 1),
                NSColor(srgbRed: 1.000, green: 0.680, blue: 0.300, alpha: 0.36),
                NSColor(srgbRed: 1.000, green: 0.360, blue: 0.440, alpha: 0.24)
            )
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let pal = palette(for: theme)
        let b = bounds

        // 0. 若已加载官方高清海报，直接全画幅 Aspect-Fill 铺底（暗角由上层 scrimOverlay 统一叠加在视频与海报之上）
        if let poster = officialPosterImage, poster.size.width > 1, poster.size.height > 1 {
            ctx.saveGState()
            let scale = max(b.width / poster.size.width, b.height / poster.size.height)
            let drawW = poster.size.width * scale
            let drawH = poster.size.height * scale
            let drawX = (b.width - drawW) * 0.5 + 20
            let drawY = (b.height - drawH) * 0.5
            NSGraphicsContext.current?.imageInterpolation = .high
            poster.draw(in: NSRect(x: drawX, y: drawY, width: drawW, height: drawH),
                        from: .zero, operation: .copy, fraction: 1.0)
            ctx.restoreGState()
            return
        }

        // 1. 主对角氛围渐变底
        if let grad = NSGradient(colors: [pal.topLeft, pal.center, pal.bottomRight]) {
            grad.draw(in: b, angle: -28)
        }

        ctx.saveGState()

        // 2. 右上方主光晕 + 左中暖色副光晕
        func drawRadialGlow(center: CGPoint, radius: CGFloat, color: NSColor) {
            let clear = color.withAlphaComponent(0)
            if let g = NSGradient(starting: color, ending: clear) {
                g.draw(fromCenter: center, radius: 0, toCenter: center, radius: radius, options: [.drawsAfterEndingLocation])
            }
        }
        drawRadialGlow(center: CGPoint(x: b.width * 0.74, y: b.height * 0.72), radius: b.width * 0.56, color: pal.glowA)
        drawRadialGlow(center: CGPoint(x: b.width * 0.34, y: b.height * 0.34), radius: b.width * 0.42, color: pal.glowB)

        // 3. 按主题绘制专属几何背景
        switch theme {
        case .builtin(.genshin):
            // 柔和风纹星芒圆环与四角星徽
            let center = CGPoint(x: b.width * 0.73, y: b.height * 0.62)
            for (r, alpha, width) in [(180.0, 0.14, 1.2), (285.0, 0.09, 1.0), (410.0, 0.06, 0.8)] {
                ctx.setStrokeColor(NSColor.white.withAlphaComponent(alpha).cgColor)
                ctx.setLineWidth(width)
                ctx.addArc(center: center, radius: r, startAngle: 0, endAngle: .pi * 2, clockwise: false)
                ctx.strokePath()
            }
            // 四芒星高光
            ctx.setFillColor(NSColor(srgbRed: 1.0, green: 0.94, blue: 0.76, alpha: 0.22).cgColor)
            drawFourPointStar(ctx: ctx, center: center, outerR: 56, innerR: 9)
            drawFourPointStar(ctx: ctx, center: CGPoint(x: b.width * 0.56, y: b.height * 0.79), outerR: 20, innerR: 3.5)
            drawFourPointStar(ctx: ctx, center: CGPoint(x: b.width * 0.86, y: b.height * 0.36), outerR: 16, innerR: 3)

        case .builtin(.starrail):
            // 银汉椭圆星轨弧线 + 繁星微尘
            ctx.saveGState()
            ctx.translateBy(x: b.width * 0.70, y: b.height * 0.56)
            ctx.rotate(by: -0.24)
            for (rx, ry, alpha, lw) in [(390.0, 118.0, 0.22, 1.4), (500.0, 155.0, 0.12, 1.0), (265.0, 78.0, 0.16, 0.9)] {
                ctx.setStrokeColor(NSColor(srgbRed: 0.86, green: 0.84, blue: 1.0, alpha: alpha).cgColor)
                ctx.setLineWidth(lw)
                ctx.strokeEllipse(in: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2))
            }
            ctx.restoreGState()
            let stars: [(CGFloat, CGFloat, CGFloat)] = [
                (0.45, 0.82, 2.2), (0.58, 0.74, 3.0), (0.64, 0.86, 1.8), (0.78, 0.81, 2.6),
                (0.84, 0.68, 3.2), (0.91, 0.75, 2.0), (0.52, 0.58, 1.6), (0.76, 0.44, 2.4),
                (0.88, 0.48, 1.9), (0.63, 0.36, 1.7), (0.41, 0.71, 2.1), (0.93, 0.60, 2.2)
            ]
            for (fx, fy, rad) in stars {
                ctx.setFillColor(NSColor.white.withAlphaComponent(0.55).cgColor)
                ctx.fillEllipse(in: CGRect(x: b.width * fx - rad, y: b.height * fy - rad, width: rad * 2, height: rad * 2))
            }
            ctx.setFillColor(NSColor(srgbRed: 1.0, green: 0.88, blue: 0.56, alpha: 0.34).cgColor)
            drawFourPointStar(ctx: ctx, center: CGPoint(x: b.width * 0.78, y: b.height * 0.67), outerR: 42, innerR: 6)

        case .builtin(.zzz):
            // 新艾利都潮流斜切网格与霓虹警示条纹
            ctx.saveGState()
            for i in 0..<6 {
                let offset = CGFloat(i) * 58
                let path = CGMutablePath()
                path.move(to: CGPoint(x: b.width * 0.52 + offset, y: b.height + 20))
                path.addLine(to: CGPoint(x: b.width * 0.36 + offset, y: -20))
                ctx.addPath(path)
                ctx.setStrokeColor(NSColor(srgbRed: 0.85, green: 0.98, blue: 0.16, alpha: i == 2 ? 0.16 : 0.06).cgColor)
                ctx.setLineWidth(i == 2 ? 22 : 2)
                ctx.strokePath()
            }
            // 细微点阵潮流肌理
            ctx.setFillColor(NSColor.white.withAlphaComponent(0.055).cgColor)
            var gx: CGFloat = b.width * 0.56
            while gx < b.width - 24 {
                var gy: CGFloat = b.height * 0.28
                while gy < b.height - 28 {
                    ctx.fillEllipse(in: CGRect(x: gx, y: gy, width: 2.2, height: 2.2))
                    gy += 24
                }
                gx += 24
            }
            ctx.restoreGState()

        case .builtin(.bh3):
            // 休伯利安舰桥机甲 HUD：六边形蜂巢护盾阵列 + 女武神双翼斜切光刃 + 崩坏能棱晶
            ctx.saveGState()
            let hexR: CGFloat = 34
            let dx = hexR * 1.732
            let dy = hexR * 1.5
            let originX = b.width * 0.54
            let originY = b.height * 0.26
            for row in 0..<8 {
                for col in 0..<9 {
                    let cx = originX + CGFloat(col) * dx + (row % 2 == 1 ? dx * 0.5 : 0)
                    let cy = originY + CGFloat(row) * dy
                    let dist = hypot((cx - b.width * 0.76) / 280.0, (cy - b.height * 0.64) / 220.0)
                    guard dist < 1.35 else { continue }
                    let fade = max(0, 1.0 - dist / 1.35)
                    let hex = CGMutablePath()
                    for k in 0..<6 {
                        let a = CGFloat(k) * (.pi / 3.0) + (.pi / 6.0)
                        let pt = CGPoint(x: cx + cos(a) * (hexR - 2.5), y: cy + sin(a) * (hexR - 2.5))
                        if k == 0 { hex.move(to: pt) } else { hex.addLine(to: pt) }
                    }
                    hex.closeSubpath()
                    if (row + col) % 5 == 0 {
                        ctx.addPath(hex)
                        ctx.setFillColor(NSColor(srgbRed: 0.28, green: 0.78, blue: 1.0, alpha: 0.09 * fade).cgColor)
                        ctx.fillPath()
                    }
                    ctx.addPath(hex)
                    ctx.setStrokeColor(NSColor(srgbRed: 0.52, green: 0.86, blue: 1.0, alpha: 0.18 * fade).cgColor)
                    ctx.setLineWidth(1.0)
                    ctx.strokePath()
                }
            }

            // 女武神光翼双折线光刃（冰蓝 + 绯红双色机甲流光）
            let wingSpecs: [(CGFloat, CGFloat, CGFloat, CGFloat, NSColor)] = [
                (0.56, 0.92, 0.96, 0.44, NSColor(srgbRed: 0.34, green: 0.84, blue: 1.0, alpha: 0.32)),
                (0.61, 0.96, 1.02, 0.48, NSColor(srgbRed: 1.0, green: 0.34, blue: 0.56, alpha: 0.26)),
                (0.49, 0.84, 0.88, 0.37, NSColor(srgbRed: 0.78, green: 0.94, blue: 1.0, alpha: 0.16))
            ]
            for (i, spec) in wingSpecs.enumerated() {
                let blade = CGMutablePath()
                blade.move(to: CGPoint(x: b.width * spec.0, y: b.height * spec.1))
                blade.addLine(to: CGPoint(x: b.width * (spec.0 + 0.16), y: b.height * (spec.1 - 0.12)))
                blade.addLine(to: CGPoint(x: b.width * spec.2, y: b.height * spec.3))
                ctx.addPath(blade)
                ctx.setStrokeColor(spec.4.cgColor)
                ctx.setLineWidth(i == 0 ? 3.0 : (i == 1 ? 2.0 : 1.1))
                ctx.strokePath()
            }

            // 悬浮菱形崩坏能晶体碎片 + 舰桥精密刻度线
            let shards: [(CGFloat, CGFloat, CGFloat, CGFloat, NSColor)] = [
                (0.75, 0.66, 22, 42, NSColor(srgbRed: 1.0, green: 0.42, blue: 0.64, alpha: 0.24)),
                (0.82, 0.74, 14, 28, NSColor(srgbRed: 0.42, green: 0.86, blue: 1.0, alpha: 0.30)),
                (0.67, 0.52, 11, 22, NSColor(srgbRed: 0.88, green: 0.96, blue: 1.0, alpha: 0.22)),
                (0.88, 0.56, 16, 30, NSColor(srgbRed: 1.0, green: 0.52, blue: 0.72, alpha: 0.18))
            ]
            for (fx, fy, w, h, color) in shards {
                let cx = b.width * fx, cy = b.height * fy
                let diamond = CGMutablePath()
                diamond.move(to: CGPoint(x: cx, y: cy + h))
                diamond.addLine(to: CGPoint(x: cx + w, y: cy))
                diamond.addLine(to: CGPoint(x: cx, y: cy - h))
                diamond.addLine(to: CGPoint(x: cx - w, y: cy))
                diamond.closeSubpath()
                ctx.addPath(diamond)
                ctx.setFillColor(color.cgColor)
                ctx.fillPath()
                ctx.addPath(diamond)
                ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.28).cgColor)
                ctx.setLineWidth(1.0)
                ctx.strokePath()
            }

            // 右上角舰桥 HUD 标尺刻线
            let hudY = b.height * 0.86
            ctx.setStrokeColor(NSColor(srgbRed: 0.55, green: 0.88, blue: 1.0, alpha: 0.24).cgColor)
            ctx.setLineWidth(1.0)
            ctx.move(to: CGPoint(x: b.width * 0.64, y: hudY))
            ctx.addLine(to: CGPoint(x: b.width * 0.94, y: hudY))
            ctx.strokePath()
            for t in 0...12 {
                let tx = b.width * 0.64 + CGFloat(t) * (b.width * 0.30 / 12.0)
                let tickH: CGFloat = (t % 4 == 0) ? 10 : 5
                ctx.move(to: CGPoint(x: tx, y: hudY))
                ctx.addLine(to: CGPoint(x: tx, y: hudY - tickH))
                ctx.strokePath()
            }
            ctx.restoreGState()

        case .builtin(.petitplanet):
            // 星布谷地：星夜山谷柔和丘陵弧线 + 暖金萤火微光 + 浮空小星球圆环
            ctx.saveGState()
            let hill1 = CGMutablePath()
            hill1.move(to: CGPoint(x: 0, y: 0))
            hill1.addLine(to: CGPoint(x: 0, y: b.height * 0.26))
            hill1.addQuadCurve(to: CGPoint(x: b.width * 0.62, y: b.height * 0.30),
                               control: CGPoint(x: b.width * 0.30, y: b.height * 0.42))
            hill1.addQuadCurve(to: CGPoint(x: b.width, y: b.height * 0.22),
                               control: CGPoint(x: b.width * 0.82, y: b.height * 0.20))
            hill1.addLine(to: CGPoint(x: b.width, y: 0))
            hill1.closeSubpath()
            ctx.addPath(hill1)
            ctx.setFillColor(NSColor(srgbRed: 0.16, green: 0.46, blue: 0.38, alpha: 0.18).cgColor)
            ctx.fillPath()

            let planetCenter = CGPoint(x: b.width * 0.77, y: b.height * 0.66)
            ctx.setFillColor(NSColor(srgbRed: 0.42, green: 0.90, blue: 0.74, alpha: 0.14).cgColor)
            ctx.fillEllipse(in: CGRect(x: planetCenter.x - 86, y: planetCenter.y - 86, width: 172, height: 172))
            ctx.setStrokeColor(NSColor(srgbRed: 1.0, green: 0.92, blue: 0.62, alpha: 0.28).cgColor)
            ctx.setLineWidth(1.6)
            ctx.strokeEllipse(in: CGRect(x: planetCenter.x - 148, y: planetCenter.y - 42, width: 296, height: 84))

            let fireflies: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
                (0.56, 0.78, 3.2, 0.72), (0.64, 0.54, 4.0, 0.65), (0.71, 0.82, 2.5, 0.68),
                (0.84, 0.78, 3.8, 0.75), (0.89, 0.62, 3.0, 0.60), (0.68, 0.44, 4.5, 0.55),
                (0.80, 0.48, 2.8, 0.62), (0.52, 0.64, 2.4, 0.52), (0.91, 0.44, 3.4, 0.58)
            ]
            for (fx, fy, r, a) in fireflies {
                let pt = CGPoint(x: b.width * fx, y: b.height * fy)
                ctx.setFillColor(NSColor(srgbRed: 1.0, green: 0.93, blue: 0.58, alpha: a * 0.30).cgColor)
                ctx.fillEllipse(in: CGRect(x: pt.x - r * 2.4, y: pt.y - r * 2.4, width: r * 4.8, height: r * 4.8))
                ctx.setFillColor(NSColor(srgbRed: 1.0, green: 0.96, blue: 0.76, alpha: a).cgColor)
                ctx.fillEllipse(in: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2))
            }
            ctx.restoreGState()

        case .custom(.aurora):
            // 预设 1：极光深海（流动极光丝带 + 极夜微星）
            ctx.saveGState()
            for (idx, dy) in [(0, 0.0), (1, 36.0), (2, 72.0)] {
                let ribbon = CGMutablePath()
                ribbon.move(to: CGPoint(x: b.width * 0.25, y: b.height * 0.46 + dy))
                ribbon.addCurve(
                    to: CGPoint(x: b.width * 1.04, y: b.height * 0.76 + dy * 0.6),
                    control1: CGPoint(x: b.width * 0.52, y: b.height * 0.82 + dy),
                    control2: CGPoint(x: b.width * 0.78, y: b.height * 0.34 + dy)
                )
                ctx.addPath(ribbon)
                let col = idx == 0
                    ? NSColor(srgbRed: 0.24, green: 0.98, blue: 0.78, alpha: 0.28)
                    : (idx == 1 ? NSColor(srgbRed: 0.34, green: 0.80, blue: 1.0, alpha: 0.20)
                                : NSColor(srgbRed: 0.62, green: 0.52, blue: 1.0, alpha: 0.14))
                ctx.setStrokeColor(col.cgColor)
                ctx.setLineWidth(idx == 0 ? 18 : (idx == 1 ? 11 : 6))
                ctx.setLineCap(.round)
                ctx.strokePath()
            }
            let auroraStars: [(CGFloat, CGFloat, CGFloat)] = [
                (0.46, 0.82, 2.2), (0.60, 0.75, 2.8), (0.72, 0.86, 2.0), (0.83, 0.68, 3.0),
                (0.90, 0.80, 2.4), (0.55, 0.56, 1.8), (0.76, 0.46, 2.2), (0.93, 0.52, 2.0)
            ]
            for (fx, fy, r) in auroraStars {
                ctx.setFillColor(NSColor.white.withAlphaComponent(0.58).cgColor)
                ctx.fillEllipse(in: CGRect(x: b.width * fx - r, y: b.height * fy - r, width: r * 2, height: r * 2))
            }
            ctx.restoreGState()

        case .custom(.cyber):
            // 预设 2：赛博霓虹（透视网格 + 霓虹双环太阳 + 激光斜线）
            ctx.saveGState()
            let sunCenter = CGPoint(x: b.width * 0.76, y: b.height * 0.64)
            ctx.setFillColor(NSColor(srgbRed: 1.0, green: 0.28, blue: 0.66, alpha: 0.18).cgColor)
            ctx.fillEllipse(in: CGRect(x: sunCenter.x - 110, y: sunCenter.y - 110, width: 220, height: 220))
            ctx.setStrokeColor(NSColor(srgbRed: 0.20, green: 0.94, blue: 1.0, alpha: 0.34).cgColor)
            ctx.setLineWidth(2.0)
            ctx.strokeEllipse(in: CGRect(x: sunCenter.x - 124, y: sunCenter.y - 124, width: 248, height: 248))
            // 底部透视水平线
            let horizonY = b.height * 0.34
            ctx.setStrokeColor(NSColor(srgbRed: 0.20, green: 0.90, blue: 1.0, alpha: 0.16).cgColor)
            ctx.setLineWidth(1.0)
            for row in 0..<7 {
                let y = horizonY - pow(CGFloat(row) / 6.0, 1.45) * horizonY
                ctx.move(to: CGPoint(x: 0, y: y))
                ctx.addLine(to: CGPoint(x: b.width, y: y))
                ctx.strokePath()
            }
            for col in -5...7 {
                let xTop = b.width * 0.62 + CGFloat(col) * 58
                let xBot = b.width * 0.62 + CGFloat(col) * 165
                ctx.move(to: CGPoint(x: xTop, y: horizonY))
                ctx.addLine(to: CGPoint(x: xBot, y: 0))
                ctx.strokePath()
            }
            ctx.restoreGState()

        case .custom(.sunset):
            // 预设 3：暖金暮光（落日层峦 + 柔金散景光斑）
            ctx.saveGState()
            let ridge = CGMutablePath()
            ridge.move(to: CGPoint(x: 0, y: 0))
            ridge.addLine(to: CGPoint(x: 0, y: b.height * 0.24))
            ridge.addQuadCurve(to: CGPoint(x: b.width * 0.50, y: b.height * 0.34),
                               control: CGPoint(x: b.width * 0.24, y: b.height * 0.40))
            ridge.addQuadCurve(to: CGPoint(x: b.width, y: b.height * 0.22),
                               control: CGPoint(x: b.width * 0.78, y: b.height * 0.28))
            ridge.addLine(to: CGPoint(x: b.width, y: 0))
            ridge.closeSubpath()
            ctx.addPath(ridge)
            ctx.setFillColor(NSColor(srgbRed: 0.12, green: 0.05, blue: 0.11, alpha: 0.42).cgColor)
            ctx.fillPath()

            let bokeh: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
                (0.76, 0.66, 78, 0.16), (0.64, 0.74, 42, 0.14), (0.86, 0.56, 52, 0.14),
                (0.56, 0.54, 28, 0.18), (0.82, 0.78, 22, 0.22), (0.70, 0.46, 34, 0.16)
            ]
            for (fx, fy, r, a) in bokeh {
                let c = CGPoint(x: b.width * fx, y: b.height * fy)
                ctx.setFillColor(NSColor(srgbRed: 1.0, green: 0.78, blue: 0.42, alpha: a).cgColor)
                ctx.fillEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            }
            ctx.restoreGState()
        }

        // 4. 底部 + 左侧电影级暗角压暗（确保按钮与浮卡高可读性，复刻 HoYoPlay 底部渐暗质感）
        if let bottomVignette = NSGradient(starting: NSColor(srgbRed: 0.035, green: 0.042, blue: 0.062, alpha: 0.88),
                                           ending: NSColor(srgbRed: 0.035, green: 0.042, blue: 0.062, alpha: 0.0)) {
            bottomVignette.draw(in: NSRect(x: 0, y: 0, width: b.width, height: b.height * 0.56), angle: 90)
        }
        if let leftVignette = NSGradient(starting: NSColor(srgbRed: 0.035, green: 0.042, blue: 0.062, alpha: 0.62),
                                         ending: NSColor(srgbRed: 0.035, green: 0.042, blue: 0.062, alpha: 0.0)) {
            leftVignette.draw(in: NSRect(x: 0, y: 0, width: b.width * 0.52, height: b.height), angle: 0)
        }
        ctx.restoreGState()
    }

    private func drawFourPointStar(ctx: CGContext, center: CGPoint, outerR: CGFloat, innerR: CGFloat) {
        let p = CGMutablePath()
        for i in 0..<8 {
            let angle = CGFloat(i) * .pi / 4.0
            let r = (i % 2 == 0) ? outerR : innerR
            let pt = CGPoint(x: center.x + cos(angle) * r, y: center.y + sin(angle) * r)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        ctx.addPath(p)
        ctx.fillPath()
    }
}

// MARK: - Core Reusable Components

private final class GlassCard: NSView {
    init(cornerRadius: CGFloat = 16, fill: NSColor = HoYoStyle.glassCard, border: NSColor = HoYoStyle.glassBorder) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = cornerRadius
        layer?.backgroundColor = fill.cgColor
        layer?.borderColor = border.cgColor
        layer?.borderWidth = 1
        layer?.shadowColor = NSColor.black.cgColor
        layer?.shadowOpacity = 0.32
        layer?.shadowRadius = 20
        layer?.shadowOffset = CGSize(width: 0, height: -6)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

private final class HoYoPill: NSView {
    private let label = NSTextField(labelWithString: "")

    init(fontSize: CGFloat = 11.5, weight: NSFont.Weight = .semibold) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 11
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = NSFont.systemFont(ofSize: fontSize, weight: weight)
        label.maximumNumberOfLines = 1
        label.lineBreakMode = .byTruncatingTail
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 11),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -11),
            label.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4)
        ])
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func set(text: String, fg: NSColor, bg: NSColor, border: NSColor = .clear) {
        label.stringValue = text
        label.textColor = fg
        layer?.backgroundColor = bg.cgColor
        layer?.borderColor = border.cgColor
        layer?.borderWidth = (border == .clear) ? 0 : 1
    }
}

private final class HoYoButton: NSButton {
    enum Style { case hoyoPrimary, glass, glassIcon, ghost, danger }

    var style: Style { didSet { refresh() } }
    var fontSize: CGFloat = 13 { didSet { refresh(); invalidateIntrinsicContentSize() } }
    var padX: CGFloat = 16 { didSet { invalidateIntrinsicContentSize() } }
    var radius: CGFloat = 12 { didSet { refresh() } }

    private var hovered = false
    private var pressed = false
    private var tracking: NSTrackingArea?

    init(title: String, style: Style = .glass, target: AnyObject?, action: Selector?) {
        self.style = style
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        self.title = title
        self.target = target
        self.action = action
        isBordered = false
        wantsLayer = true
        focusRingType = .none
        imageHugsTitle = true
        setContentHuggingPriority(.required, for: .horizontal)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override var isEnabled: Bool { didSet { refresh() } }
    override var title: String { didSet { refresh(); invalidateIntrinsicContentSize() } }

    override var intrinsicContentSize: NSSize {
        if style == .glassIcon { return NSSize(width: 52, height: 52) }
        let s = super.intrinsicContentSize
        return NSSize(width: ceil(s.width) + padX * 2, height: max(s.height, 30))
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) { hovered = true; refresh() }
    override func mouseExited(with event: NSEvent) { hovered = false; refresh() }
    override func highlight(_ flag: Bool) { pressed = flag; super.highlight(flag); refresh() }

    func refresh() {
        let em = hovered || pressed
        var bg: NSColor = NSColor.white.withAlphaComponent(0.10)
        var fg: NSColor = HoYoStyle.textPrimary
        var border: NSColor = HoYoStyle.glassBorder
        var bw: CGFloat = 1
        var weight: NSFont.Weight = .semibold

        switch style {
        case .hoyoPrimary:
            bg = pressed ? HoYoStyle.hoyoYellow.blended(withFraction: 0.14, of: .black) ?? HoYoStyle.hoyoYellow
                         : (hovered ? HoYoStyle.hoyoYellowHover : HoYoStyle.hoyoYellow)
            fg = HoYoStyle.hoyoYellowText
            border = .clear
            bw = 0
            weight = .bold
            layer?.shadowColor = HoYoStyle.hoyoYellow.cgColor
            layer?.shadowOpacity = em ? 0.42 : 0.26
            layer?.shadowRadius = em ? 18 : 12
            layer?.shadowOffset = CGSize(width: 0, height: -4)

        case .glass, .glassIcon:
            bg = NSColor(srgbRed: 0.10, green: 0.12, blue: 0.17, alpha: em ? 0.90 : 0.74)
            fg = .white
            border = NSColor.white.withAlphaComponent(em ? 0.30 : 0.16)
            layer?.shadowOpacity = 0

        case .ghost:
            bg = em ? NSColor.white.withAlphaComponent(0.12) : .clear
            fg = em ? .white : HoYoStyle.textSecondary
            border = .clear
            bw = 0
            weight = .medium
            layer?.shadowOpacity = 0

        case .danger:
            bg = HoYoStyle.danger.withAlphaComponent(em ? 0.30 : 0.18)
            fg = HoYoStyle.danger
            border = HoYoStyle.danger.withAlphaComponent(0.45)
            layer?.shadowOpacity = 0
        }

        if !isEnabled {
            bg = bg.withAlphaComponent(0.42)
            fg = fg.withAlphaComponent(0.55)
        }

        layer?.cornerRadius = radius
        layer?.backgroundColor = bg.cgColor
        layer?.borderColor = border.cgColor
        layer?.borderWidth = bw

        if style != .glassIcon {
            attributedTitle = NSAttributedString(string: title, attributes: [
                .font: NSFont.systemFont(ofSize: fontSize, weight: weight),
                .foregroundColor: fg
            ])
        } else {
            contentTintColor = fg
        }
    }
}

private final class HoYoInput: NSView {
    let field = NSTextField()

    init(placeholder: String) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 10
        layer?.borderWidth = 1
        layer?.backgroundColor = HoYoStyle.glassField.cgColor
        layer?.borderColor = HoYoStyle.glassBorder.cgColor

        field.translatesAutoresizingMaskIntoConstraints = false
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = NSFont.systemFont(ofSize: 12.5)
        field.textColor = HoYoStyle.textPrimary
        field.placeholderAttributedString = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: HoYoStyle.textMuted, .font: NSFont.systemFont(ofSize: 12.5)]
        )
        field.lineBreakMode = .byTruncatingMiddle
        addSubview(field)
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 36),
            field.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            field.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            field.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    var stringValue: String { get { field.stringValue } set { field.stringValue = newValue } }
}

// MARK: - HoYo Golden Controls (Switch, Checkbox, Segmented Control — Zero System Blue)

private final class HoYoYellowSwitch: NSControl {
    var state: NSControl.StateValue = .off {
        didSet {
            guard oldValue != state else { return }
            updateAppearance(animated: window != nil)
        }
    }
    override var isEnabled: Bool { didSet { updateAppearance(animated: false) } }

    private let track = NSView()
    private let thumb = NSView()
    private var thumbLeading: NSLayoutConstraint!
    private var hovered = false
    private var tracking: NSTrackingArea?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true

        track.translatesAutoresizingMaskIntoConstraints = false
        track.wantsLayer = true
        track.layer?.cornerRadius = 10
        track.layer?.borderWidth = 1

        thumb.translatesAutoresizingMaskIntoConstraints = false
        thumb.wantsLayer = true
        thumb.layer?.cornerRadius = 8
        thumb.layer?.shadowColor = NSColor.black.cgColor
        thumb.layer?.shadowOpacity = 0.35
        thumb.layer?.shadowRadius = 2
        thumb.layer?.shadowOffset = CGSize(width: 0, height: -1)

        addSubview(track)
        track.addSubview(thumb)
        thumbLeading = thumb.leadingAnchor.constraint(equalTo: track.leadingAnchor, constant: 2)
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 36),
            heightAnchor.constraint(equalToConstant: 20),
            track.leadingAnchor.constraint(equalTo: leadingAnchor),
            track.trailingAnchor.constraint(equalTo: trailingAnchor),
            track.topAnchor.constraint(equalTo: topAnchor),
            track.bottomAnchor.constraint(equalTo: bottomAnchor),
            thumbLeading,
            thumb.centerYAnchor.constraint(equalTo: track.centerYAnchor),
            thumb.widthAnchor.constraint(equalToConstant: 16),
            thumb.heightAnchor.constraint(equalToConstant: 16)
        ])
        updateAppearance(animated: false)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }

    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseEntered(with event: NSEvent) { hovered = true; updateAppearance(animated: false) }
    override func mouseExited(with event: NSEvent) { hovered = false; updateAppearance(animated: false) }
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) {
        guard isEnabled, bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
        state = (state == .on) ? .off : .on
        if let action { sendAction(action, to: target) }
    }

    private func updateAppearance(animated: Bool) {
        let on = (state == .on)
        let targetX: CGFloat = on ? 18 : 2
        let applyColors = {
            if on {
                self.track.layer?.backgroundColor = (self.hovered ? HoYoStyle.hoyoYellowHover : HoYoStyle.hoyoYellow).cgColor
                self.track.layer?.borderColor = HoYoStyle.hoyoYellow.withAlphaComponent(0.95).cgColor
                self.thumb.layer?.backgroundColor = NSColor(srgbRed: 0.11, green: 0.12, blue: 0.15, alpha: 1).cgColor
            } else {
                self.track.layer?.backgroundColor = NSColor.white.withAlphaComponent(self.hovered ? 0.20 : 0.13).cgColor
                self.track.layer?.borderColor = NSColor.white.withAlphaComponent(self.hovered ? 0.30 : 0.18).cgColor
                self.thumb.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.92).cgColor
            }
            self.alphaValue = self.isEnabled ? 1.0 : 0.42
        }
        if animated {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.16
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                self.thumbLeading.animator().constant = targetX
            }
            applyColors()
        } else {
            thumbLeading.constant = targetX
            applyColors()
        }
    }
}

private final class HoYoCheckBox: NSControl {
    var state: NSControl.StateValue = .off { didSet { needsDisplay = true; updateVisuals() } }
    override var isEnabled: Bool { didSet { updateVisuals() } }
    override var tag: Int { get { _tag } set { _tag = newValue } }
    private var _tag: Int = 0

    private let boxView = HoYoCheckGlyphView()
    private let label = NSTextField(labelWithString: "")
    private var hovered = false
    private var tracking: NSTrackingArea?

    override var font: NSFont? {
        get { label.font }
        set { if let f = newValue { label.font = f } }
    }

    init(title: String, target: AnyObject? = nil, action: Selector? = nil) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        self.target = target
        self.action = action

        label.translatesAutoresizingMaskIntoConstraints = false
        label.stringValue = title
        label.font = NSFont.systemFont(ofSize: 12.5, weight: .medium)
        label.textColor = HoYoStyle.textPrimary

        let row = hStack([boxView, label], spacing: 7, align: .centerY)
        addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor),
            row.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2)
        ])
        updateVisuals()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }

    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? {
        bounds.contains(convert(point, from: superview)) ? self : nil
    }
    override func mouseEntered(with event: NSEvent) { hovered = true; updateVisuals() }
    override func mouseExited(with event: NSEvent) { hovered = false; updateVisuals() }
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) {
        guard isEnabled, bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
        state = (state == .on) ? .off : .on
        if let action { sendAction(action, to: target) }
    }

    private func updateVisuals() {
        boxView.checked = (state == .on)
        boxView.hovered = hovered
        boxView.enabled = isEnabled
        boxView.needsDisplay = true
        label.textColor = isEnabled ? HoYoStyle.textPrimary : HoYoStyle.textMuted
        alphaValue = isEnabled ? 1.0 : 0.48
    }
}

private final class HoYoCheckGlyphView: NSView {
    var checked = false
    var hovered = false
    var enabled = true

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 16),
            heightAnchor.constraint(equalToConstant: 16)
        ])
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let r = bounds.insetBy(dx: 0.75, dy: 0.75)
        let path = NSBezierPath(roundedRect: r, xRadius: 4.5, yRadius: 4.5)
        if checked {
            (hovered ? HoYoStyle.hoyoYellowHover : HoYoStyle.hoyoYellow).setFill()
            path.fill()
            ctx.saveGState()
            ctx.setStrokeColor(HoYoStyle.hoyoYellowText.cgColor)
            ctx.setLineWidth(2.0)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            ctx.move(to: CGPoint(x: 4.2, y: 8.1))
            ctx.addLine(to: CGPoint(x: 6.9, y: 5.3))
            ctx.addLine(to: CGPoint(x: 11.8, y: 10.8))
            ctx.strokePath()
            ctx.restoreGState()
        } else {
            NSColor.white.withAlphaComponent(hovered ? 0.14 : 0.07).setFill()
            path.fill()
            NSColor.white.withAlphaComponent(hovered ? 0.45 : 0.28).setStroke()
            path.lineWidth = 1.1
            path.stroke()
        }
    }
}

private final class HoYoSegmentedControl: NSControl {
    var selectedSegment: Int = 0 { didSet { refresh() } }
    private var buttons: [NSButton] = []
    private var enabledFlags: [Bool] = []
    private let stack = NSStackView()
    private let compact: Bool

    init(labels: [String], compact: Bool = false, target: AnyObject? = nil, action: Selector? = nil) {
        self.compact = compact
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        self.target = target
        self.action = action

        layer?.cornerRadius = compact ? 8 : 9
        layer?.backgroundColor = NSColor(srgbRed: 0.055, green: 0.064, blue: 0.092, alpha: 0.88).cgColor
        layer?.borderWidth = 1
        layer?.borderColor = HoYoStyle.glassBorder.cgColor

        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.orientation = .horizontal
        stack.spacing = 2
        stack.alignment = .centerY
        addSubview(stack)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: compact ? 24 : 28),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 2),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -2)
        ])

        enabledFlags = Array(repeating: true, count: labels.count)
        for (idx, title) in labels.enumerated() {
            let b = NSButton(title: title, target: self, action: #selector(segmentClicked(_:)))
            b.translatesAutoresizingMaskIntoConstraints = false
            b.tag = idx
            b.isBordered = false
            b.wantsLayer = true
            b.focusRingType = .none
            b.layer?.cornerRadius = compact ? 6 : 7
            let padW: CGFloat = compact ? 18 : 22
            let estW = ceil((title as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: compact ? 11.5 : 12, weight: .semibold)]).width) + padW
            NSLayoutConstraint.activate([
                b.heightAnchor.constraint(equalToConstant: compact ? 20 : 24),
                b.widthAnchor.constraint(greaterThanOrEqualToConstant: estW)
            ])
            buttons.append(b)
            stack.addArrangedSubview(b)
        }
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setEnabled(_ flag: Bool, forSegment index: Int) {
        guard index >= 0, index < enabledFlags.count else { return }
        enabledFlags[index] = flag
        buttons[index].isEnabled = flag
        refresh()
    }

    @objc private func segmentClicked(_ sender: NSButton) {
        let idx = sender.tag
        guard idx >= 0, idx < enabledFlags.count, enabledFlags[idx] else { return }
        if selectedSegment != idx {
            selectedSegment = idx
            if let action { sendAction(action, to: target) }
        }
    }

    private func refresh() {
        let fontSize: CGFloat = compact ? 11.5 : 12
        for (idx, b) in buttons.enumerated() {
            let sel = (idx == selectedSegment)
            let en = enabledFlags[idx]
            if sel {
                b.layer?.backgroundColor = HoYoStyle.hoyoYellow.withAlphaComponent(en ? 1.0 : 0.45).cgColor
                b.attributedTitle = NSAttributedString(string: b.title, attributes: [
                    .font: NSFont.systemFont(ofSize: fontSize, weight: .bold),
                    .foregroundColor: HoYoStyle.hoyoYellowText
                ])
            } else {
                b.layer?.backgroundColor = NSColor.clear.cgColor
                b.attributedTitle = NSAttributedString(string: b.title, attributes: [
                    .font: NSFont.systemFont(ofSize: fontSize, weight: .medium),
                    .foregroundColor: en ? HoYoStyle.textSecondary : HoYoStyle.textMuted.withAlphaComponent(0.45)
                ])
            }
        }
    }
}

private final class SwitchRow: NSView {
    let toggle = HoYoYellowSwitch()
    let titleLabel: NSTextField
    let subLabel: NSTextField

    init(title: String, subtitle: String) {
        titleLabel = makeLabel(title, size: 12.5, weight: .semibold, color: HoYoStyle.textPrimary)
        subLabel = makeLabel(subtitle, size: 10.5, weight: .regular, color: HoYoStyle.textMuted)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        toggle.translatesAutoresizingMaskIntoConstraints = false

        let textCol = vStack([titleLabel, subLabel], spacing: 1)
        let sp = NSView()
        sp.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let row = hStack([textCol, sp, toggle], spacing: 10)
        addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor),
            row.topAnchor.constraint(equalTo: topAnchor, constant: 3),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -3)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

// MARK: - Bouncy Sparkle Logo (128px 缩略帧超低内存动图 + Q弹果冻点击 + 3连点隐藏设置)

private final class BouncySparkleLogoView: NSView {
    var onTriggerHiddenMenu: (() -> Void)?

    private let imageView = NSView()
    private var frames: [CGImage] = []
    private var frameDelays: [TimeInterval] = []
    private var frameIndex = 0
    private var animTimer: Timer?
    private var tapCount = 0
    private var lastTapTime: TimeInterval = 0
    private var isPaused = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.masksToBounds = false

        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.wantsLayer = true
        imageView.layer?.contentsGravity = .resizeAspect
        addSubview(imageView)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 56),
            heightAnchor.constraint(equalToConstant: 56),
            imageView.centerXAnchor.constraint(equalTo: centerXAnchor),
            imageView.centerYAnchor.constraint(equalTo: centerYAnchor),
            imageView.widthAnchor.constraint(equalToConstant: 52),
            imageView.heightAnchor.constraint(equalToConstant: 52)
        ])
        loadLogoFrames()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    deinit { animTimer?.invalidate() }

    private func loadLogoFrames() {
        frames.removeAll()
        frameDelays.removeAll()
        if let gifURL = Bundle.main.url(forResource: "rail-logo", withExtension: "gif"),
           let src = CGImageSourceCreateWithURL(gifURL as CFURL, nil) {
            let count = CGImageSourceGetCount(src)
            let opts: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 128
            ]
            for i in 0..<count {
                if let cg = CGImageSourceCreateThumbnailAtIndex(src, i, opts as CFDictionary) {
                    frames.append(cg)
                    var delay: TimeInterval = 0.12
                    if let props = CGImageSourceCopyPropertiesAtIndex(src, i, nil) as? [CFString: Any],
                       let gifDict = props[kCGImagePropertyGIFDictionary] as? [CFString: Any] {
                        if let unclamped = gifDict[kCGImagePropertyGIFUnclampedDelayTime] as? Double, unclamped >= 0.04 {
                            delay = unclamped
                        } else if let clamped = gifDict[kCGImagePropertyGIFDelayTime] as? Double, clamped >= 0.04 {
                            delay = clamped
                        }
                    }
                    frameDelays.append(delay)
                }
            }
        }
        if let first = frames.first {
            frameIndex = 0
            imageView.layer?.contents = first
            if !isPaused && frames.count > 1 {
                scheduleNextFrame()
            }
        } else if let iconURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
                  let img = decodeDownsampledImage(fileURL: iconURL, maxPixelSize: 128),
                  let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            imageView.layer?.cornerRadius = 11
            imageView.layer?.masksToBounds = true
            imageView.layer?.contents = cg
        }
    }

    private func scheduleNextFrame() {
        animTimer?.invalidate()
        guard !isPaused, frames.count > 1 else { return }
        let delay = frameIndex < frameDelays.count ? frameDelays[frameIndex] : 0.12
        animTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            guard let self, !self.isPaused, !self.frames.isEmpty else { return }
            self.frameIndex = (self.frameIndex + 1) % self.frames.count
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            self.imageView.layer?.contents = self.frames[self.frameIndex]
            CATransaction.commit()
            self.scheduleNextFrame()
        }
    }

    func pauseAndReleaseFrames() {
        isPaused = true
        animTimer?.invalidate()
        animTimer = nil
        frames.removeAll(keepingCapacity: false)
        frameDelays.removeAll(keepingCapacity: false)
        imageView.layer?.contents = nil
    }

    func resumeAnimation() {
        isPaused = false
        if frames.isEmpty {
            loadLogoFrames()
        } else {
            scheduleNextFrame()
        }
    }

    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? {
        bounds.contains(convert(point, from: superview)) ? self : nil
    }

    override func mouseDown(with event: NSEvent) {
        // 按下瞬间先轻微压扁蓄力（Q弹果冻手感）
        guard let ly = imageView.layer else { return }
        ensureCenteredAnchor(ly)
        let press = CABasicAnimation(keyPath: "transform")
        press.toValue = NSValue(caTransform3D: CATransform3DMakeScale(1.18, 0.80, 1.0))
        press.duration = 0.08
        press.fillMode = .forwards
        press.isRemovedOnCompletion = false
        ly.add(press, forKey: "qtanPress")
    }

    override func mouseUp(with event: NSEvent) {
        guard let ly = imageView.layer else { return }
        ly.removeAnimation(forKey: "qtanPress")
        guard bounds.contains(convert(event.locationInWindow, from: nil)) else { return }

        let now = Date.timeIntervalSinceReferenceDate
        if now - lastTapTime > 2.6 {
            tapCount = 0
        }
        lastTapTime = now
        tapCount += 1

        let isTrigger = (tapCount >= 3)
        playJellyBounce(intensity: isTrigger ? 1.38 : (tapCount == 2 ? 1.18 : 1.0))

        if isTrigger {
            tapCount = 0
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) { [weak self] in
                self?.onTriggerHiddenMenu?()
            }
        }
    }

    private func ensureCenteredAnchor(_ ly: CALayer) {
        guard ly.anchorPoint != CGPoint(x: 0.5, y: 0.5) else { return }
        let oldOrigin = ly.frame.origin
        ly.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        let newOrigin = ly.frame.origin
        ly.position = CGPoint(x: ly.position.x - (newOrigin.x - oldOrigin.x),
                              y: ly.position.y - (newOrigin.y - oldOrigin.y))
    }

    private func playJellyBounce(intensity: CGFloat) {
        guard let ly = imageView.layer else { return }
        ensureCenteredAnchor(ly)
        ly.removeAnimation(forKey: "qtanJelly")

        let a = intensity
        let sx = CAKeyframeAnimation(keyPath: "transform.scale.x")
        sx.values = [1.0, 1.0 + 0.32 * a, 1.0 - 0.22 * a, 1.0 + 0.16 * a, 1.0 - 0.08 * a, 1.0 + 0.04 * a, 1.0]
        sx.keyTimes = [0.0, 0.14, 0.34, 0.54, 0.72, 0.88, 1.0]

        let sy = CAKeyframeAnimation(keyPath: "transform.scale.y")
        sy.values = [1.0, 1.0 - 0.28 * a, 1.0 + 0.26 * a, 1.0 - 0.14 * a, 1.0 + 0.09 * a, 1.0 - 0.03 * a, 1.0]
        sy.keyTimes = [0.0, 0.14, 0.34, 0.54, 0.72, 0.88, 1.0]

        let rot = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        rot.values = [0.0, -0.09 * a, 0.08 * a, -0.04 * a, 0.02 * a, 0.0]
        rot.keyTimes = [0.0, 0.18, 0.42, 0.65, 0.84, 1.0]

        let group = CAAnimationGroup()
        group.animations = [sx, sy, rot]
        group.duration = 0.62
        group.timingFunction = CAMediaTimingFunction(name: .easeOut)
        ly.add(group, forKey: "qtanJelly")
    }
}

// MARK: - HoYoPlay-Style Draggable Left Icon Rail

private final class RailSlotItem: NSView {
    let slotKey: String
    var displayName: String
    var onSelect: (() -> Void)?
    var onDragBegan: ((RailSlotItem, NSPoint) -> Void)?
    var onDragMoved: ((RailSlotItem, NSPoint) -> Void)?
    var onDragEnded: ((RailSlotItem) -> Void)?

    private let indicator = NSView()
    private let frameBox = NSView()
    private let iconView = NSImageView()
    private let statusDot = NSView()
    private var selected = false
    private var hovered = false
    private var dragging = false
    private var dragStartWinPt: NSPoint = .zero
    private var tracking: NSTrackingArea?

    init(slotKey: String, displayName: String, icon: NSImage?) {
        self.slotKey = slotKey
        self.displayName = displayName
        super.init(frame: NSRect(x: 0, y: 0, width: 78, height: 58))
        wantsLayer = true
        toolTip = displayName

        indicator.translatesAutoresizingMaskIntoConstraints = false
        indicator.wantsLayer = true
        indicator.layer?.cornerRadius = 2
        indicator.layer?.backgroundColor = HoYoStyle.hoyoYellow.cgColor

        frameBox.translatesAutoresizingMaskIntoConstraints = false
        frameBox.wantsLayer = true
        frameBox.layer?.cornerRadius = 13
        frameBox.layer?.masksToBounds = false

        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.wantsLayer = true
        iconView.layer?.cornerRadius = 11
        iconView.layer?.masksToBounds = true
        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.image = icon

        statusDot.translatesAutoresizingMaskIntoConstraints = false
        statusDot.wantsLayer = true
        statusDot.layer?.cornerRadius = 5
        statusDot.layer?.borderWidth = 1.8
        statusDot.layer?.borderColor = NSColor(srgbRed: 0.06, green: 0.07, blue: 0.10, alpha: 1).cgColor

        frameBox.addSubview(iconView)
        addSubview(indicator)
        addSubview(frameBox)
        addSubview(statusDot)

        NSLayoutConstraint.activate([
            indicator.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            indicator.centerYAnchor.constraint(equalTo: centerYAnchor),
            indicator.widthAnchor.constraint(equalToConstant: 4),
            indicator.heightAnchor.constraint(equalToConstant: 26),

            frameBox.centerXAnchor.constraint(equalTo: centerXAnchor, constant: 2),
            frameBox.centerYAnchor.constraint(equalTo: centerYAnchor),
            frameBox.widthAnchor.constraint(equalToConstant: 48),
            frameBox.heightAnchor.constraint(equalToConstant: 48),

            iconView.leadingAnchor.constraint(equalTo: frameBox.leadingAnchor, constant: 2),
            iconView.trailingAnchor.constraint(equalTo: frameBox.trailingAnchor, constant: -2),
            iconView.topAnchor.constraint(equalTo: frameBox.topAnchor, constant: 2),
            iconView.bottomAnchor.constraint(equalTo: frameBox.bottomAnchor, constant: -2),

            statusDot.widthAnchor.constraint(equalToConstant: 10),
            statusDot.heightAnchor.constraint(equalToConstant: 10),
            statusDot.trailingAnchor.constraint(equalTo: frameBox.trailingAnchor, constant: 2),
            statusDot.bottomAnchor.constraint(equalTo: frameBox.bottomAnchor, constant: 2)
        ])
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func update(selected: Bool, statusColor: NSColor, tooltipSuffix: String, icon: NSImage? = nil) {
        self.selected = selected
        if let icon { iconView.image = icon }
        statusDot.layer?.backgroundColor = statusColor.cgColor
        toolTip = "\(displayName) · \(tooltipSuffix)"
        refresh()
    }

    func setDraggingVisual(_ active: Bool) {
        dragging = active
        if active {
            frameBox.layer?.borderWidth = 2.2
            frameBox.layer?.borderColor = HoYoStyle.hoyoYellow.cgColor
            frameBox.layer?.shadowColor = NSColor.black.cgColor
            frameBox.layer?.shadowOpacity = 0.65
            frameBox.layer?.shadowRadius = 14
            alphaValue = 0.96
        } else {
            alphaValue = 1.0
            refresh()
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }

    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? {
        bounds.contains(convert(point, from: superview)) ? self : nil
    }
    override func mouseEntered(with event: NSEvent) { hovered = true; refresh() }
    override func mouseExited(with event: NSEvent) { hovered = false; refresh() }

    override func mouseDown(with event: NSEvent) {
        dragStartWinPt = event.locationInWindow
        dragging = false
    }

    override func mouseDragged(with event: NSEvent) {
        let pt = event.locationInWindow
        if !dragging {
            if abs(pt.y - dragStartWinPt.y) >= 6 {
                dragging = true
                setDraggingVisual(true)
                onDragBegan?(self, pt)
            }
        }
        if dragging {
            onDragMoved?(self, pt)
        }
    }

    override func mouseUp(with event: NSEvent) {
        if dragging {
            setDraggingVisual(false)
            onDragEnded?(self)
            dragging = false
        } else if bounds.contains(convert(event.locationInWindow, from: nil)) {
            onSelect?()
        }
    }

    private func refresh() {
        guard !dragging else { return }
        indicator.isHidden = !selected
        if selected {
            frameBox.layer?.borderWidth = 2.2
            frameBox.layer?.borderColor = HoYoStyle.hoyoYellow.cgColor
            frameBox.layer?.shadowColor = HoYoStyle.hoyoYellow.cgColor
            frameBox.layer?.shadowOpacity = 0.45
            frameBox.layer?.shadowRadius = 10
            frameBox.layer?.shadowOffset = .zero
            iconView.alphaValue = 1.0
        } else {
            frameBox.layer?.borderWidth = hovered ? 1.5 : 1.0
            frameBox.layer?.borderColor = NSColor.white.withAlphaComponent(hovered ? 0.42 : 0.14).cgColor
            frameBox.layer?.shadowOpacity = 0
            iconView.alphaValue = hovered ? 0.96 : 0.74
        }
    }
}

private final class DraggableRailListView: NSView {
    override var isFlipped: Bool { true }

    var onOrderCommitted: (([String]) -> Void)?
    private(set) var items: [RailSlotItem] = []
    private let itemHeight: CGFloat = 58
    private let spacing: CGFloat = 6

    private weak var draggedItem: RailSlotItem?
    private var dragStartOriginY: CGFloat = 0
    private var dragStartMouseY: CGFloat = 0

    func setItems(_ newItems: [RailSlotItem]) {
        for old in items { old.removeFromSuperview() }
        items = newItems
        for item in items {
            item.onDragBegan = { [weak self] it, winPt in self?.handleDragBegan(it, winPt) }
            item.onDragMoved = { [weak self] it, winPt in self?.handleDragMoved(it, winPt) }
            item.onDragEnded = { [weak self] it in self?.handleDragEnded(it) }
            addSubview(item)
        }
        layoutItems(animated: false)
    }

    func item(forKey key: String) -> RailSlotItem? {
        items.first { $0.slotKey == key }
    }

    private func yForIndex(_ idx: Int) -> CGFloat {
        CGFloat(idx) * (itemHeight + spacing)
    }

    func layoutItems(animated: Bool) {
        let totalH = max(itemHeight, CGFloat(items.count) * (itemHeight + spacing) - spacing)
        frame.size = NSSize(width: 78, height: totalH)
        for (idx, item) in items.enumerated() {
            if item === draggedItem { continue }
            let target = NSRect(x: 0, y: yForIndex(idx), width: 78, height: itemHeight)
            if animated {
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.16
                    ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                    item.animator().frame = target
                }
            } else {
                item.frame = target
            }
        }
    }

    private func handleDragBegan(_ item: RailSlotItem, _ winPt: NSPoint) {
        draggedItem = item
        dragStartOriginY = item.frame.origin.y
        dragStartMouseY = convert(winPt, from: nil).y
        addSubview(item) // bring to top z-order
    }

    private func handleDragMoved(_ item: RailSlotItem, _ winPt: NSPoint) {
        guard draggedItem === item, let currentIdx = items.firstIndex(where: { $0 === item }) else { return }
        let curY = convert(winPt, from: nil).y
        let deltaY = curY - dragStartMouseY
        let maxY = max(0, yForIndex(max(0, items.count - 1)))
        let newY = min(max(0, dragStartOriginY + deltaY), maxY)
        item.frame.origin.y = newY

        let midY = newY + itemHeight * 0.5
        let targetIdx = max(0, min(items.count - 1, Int(midY / (itemHeight + spacing))))
        if targetIdx != currentIdx {
            let moved = items.remove(at: currentIdx)
            items.insert(moved, at: targetIdx)
            layoutItems(animated: true)
        }
    }

    private func handleDragEnded(_ item: RailSlotItem) {
        draggedItem = nil
        layoutItems(animated: true)
        onOrderCommitted?(items.map(\.slotKey))
    }
}

private final class RailToolIconButton: NSView {
    var onTap: (() -> Void)?
    private let box = NSView()
    private let icon = NSImageView()
    private let dot = NSView()
    private var selected = false
    private var hovered = false
    private var tracking: NSTrackingArea?

    init(symbol: String, tooltip: String) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        toolTip = tooltip

        box.translatesAutoresizingMaskIntoConstraints = false
        box.wantsLayer = true
        box.layer?.cornerRadius = 12

        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: tooltip)?
            .withSymbolConfiguration(.init(pointSize: 16, weight: .semibold))

        dot.translatesAutoresizingMaskIntoConstraints = false
        dot.wantsLayer = true
        dot.layer?.cornerRadius = 4
        dot.isHidden = true

        box.addSubview(icon)
        addSubview(box)
        addSubview(dot)
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 78),
            heightAnchor.constraint(equalToConstant: 44),
            box.centerXAnchor.constraint(equalTo: centerXAnchor),
            box.centerYAnchor.constraint(equalTo: centerYAnchor),
            box.widthAnchor.constraint(equalToConstant: 40),
            box.heightAnchor.constraint(equalToConstant: 40),
            icon.centerXAnchor.constraint(equalTo: box.centerXAnchor),
            icon.centerYAnchor.constraint(equalTo: box.centerYAnchor),
            dot.widthAnchor.constraint(equalToConstant: 8),
            dot.heightAnchor.constraint(equalToConstant: 8),
            dot.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -2),
            dot.topAnchor.constraint(equalTo: box.topAnchor, constant: 2)
        ])
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func update(selected: Bool, badgeColor: NSColor? = nil) {
        self.selected = selected
        if let c = badgeColor {
            dot.isHidden = false
            dot.layer?.backgroundColor = c.cgColor
        } else {
            dot.isHidden = true
        }
        refresh()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }

    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? {
        bounds.contains(convert(point, from: superview)) ? self : nil
    }
    override func mouseEntered(with event: NSEvent) { hovered = true; refresh() }
    override func mouseExited(with event: NSEvent) { hovered = false; refresh() }
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)) { onTap?() }
    }

    private func refresh() {
        if selected {
            box.layer?.backgroundColor = HoYoStyle.hoyoYellow.withAlphaComponent(0.18).cgColor
            box.layer?.borderWidth = 1.2
            box.layer?.borderColor = HoYoStyle.hoyoYellow.withAlphaComponent(0.55).cgColor
            icon.contentTintColor = HoYoStyle.hoyoYellow
        } else {
            box.layer?.backgroundColor = hovered ? NSColor.white.withAlphaComponent(0.11).cgColor : NSColor.clear.cgColor
            box.layer?.borderWidth = 0
            icon.contentTintColor = hovered ? .white : HoYoStyle.textSecondary
        }
    }
}

// MARK: - Top-Right HoYo-Style Starlight Bulb Help Button

private final class TopLightbulbButton: NSView {
    var onTap: (() -> Void)?
    private var hovered = false
    private var pressed = false
    private var tracking: NSTrackingArea?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        toolTip = "常见问题"
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 30),
            heightAnchor.constraint(equalToConstant: 30)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }

    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? {
        bounds.contains(convert(point, from: superview)) ? self : nil
    }
    override func mouseEntered(with event: NSEvent) { hovered = true; needsDisplay = true }
    override func mouseExited(with event: NSEvent) { hovered = false; pressed = false; needsDisplay = true }
    override func mouseDown(with event: NSEvent) { pressed = true; needsDisplay = true }
    override func mouseUp(with event: NSEvent) {
        let inside = bounds.contains(convert(event.locationInWindow, from: nil))
        pressed = false
        needsDisplay = true
        if inside { onTap?() }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let b = bounds
        let cx = b.midX
        let cy = b.midY

        ctx.saveGState()
        if pressed {
            ctx.translateBy(x: cx, y: cy)
            ctx.scaleBy(x: 0.92, y: 0.92)
            ctx.translateBy(x: -cx, y: -cy)
        }

        // 1. 米游黑金双环磨砂底徽（内圈细金丝 + 悬停暖金光晕）
        let outerRect = b.insetBy(dx: 1.5, dy: 1.5)
        let bgPath = NSBezierPath(ovalIn: outerRect)
        NSColor(srgbRed: 0.068, green: 0.078, blue: 0.115, alpha: hovered ? 0.90 : 0.78).setFill()
        bgPath.fill()

        // 悬停柔光晕
        let glowColor = HoYoStyle.hoyoYellow.withAlphaComponent(hovered ? 0.34 : 0.16)
        if let glow = NSGradient(starting: glowColor, ending: HoYoStyle.hoyoYellow.withAlphaComponent(0)) {
            glow.draw(fromCenter: CGPoint(x: cx, y: cy + 2), radius: 0, toCenter: CGPoint(x: cx, y: cy + 2), radius: 16, options: [])
        }

        // 外金环与内细金环（原神/星铁风格装饰圈）
        HoYoStyle.hoyoYellow.withAlphaComponent(hovered ? 0.88 : 0.48).setStroke()
        bgPath.lineWidth = hovered ? 1.5 : 1.1
        bgPath.stroke()

        let innerRing = NSBezierPath(ovalIn: b.insetBy(dx: 3.2, dy: 3.2))
        HoYoStyle.hoyoYellow.withAlphaComponent(hovered ? 0.32 : 0.16).setStroke()
        innerRing.lineWidth = 0.7
        innerRing.stroke()

        let iconScale = min(b.width, b.height) / 38.0
        ctx.translateBy(x: cx, y: cy)
        ctx.scaleBy(x: iconScale, y: iconScale)
        ctx.translateBy(x: -cx, y: -cy)

        // 2. 灯泡玻璃轮廓（经典圆润梨形）
        let goldMain = hovered ? HoYoStyle.hoyoYellowHover : HoYoStyle.hoyoYellow
        let goldSoft = NSColor(srgbRed: 1.0, green: 0.92, blue: 0.64, alpha: 1)

        let bulb = CGMutablePath()
        let bulbTopY = cy + 9.2
        let bulbCenterY = cy + 2.4
        let bulbR: CGFloat = 6.8
        bulb.addArc(center: CGPoint(x: cx, y: bulbCenterY), radius: bulbR, startAngle: -.pi * 0.24, endAngle: .pi * 1.24, clockwise: false)
        bulb.addCurve(to: CGPoint(x: cx - 3.3, y: cy - 6.0),
                      control1: CGPoint(x: cx - 5.2, y: cy - 3.2),
                      control2: CGPoint(x: cx - 3.5, y: cy - 4.4))
        bulb.addLine(to: CGPoint(x: cx + 3.3, y: cy - 6.0))
        bulb.addCurve(to: CGPoint(x: cx + cos(-.pi * 0.24) * bulbR, y: bulbCenterY + sin(-.pi * 0.24) * bulbR),
                      control1: CGPoint(x: cx + 3.5, y: cy - 4.4),
                      control2: CGPoint(x: cx + 5.2, y: cy - 3.2))
        bulb.closeSubpath()

        ctx.addPath(bulb)
        ctx.setFillColor(goldMain.withAlphaComponent(hovered ? 0.24 : 0.14).cgColor)
        ctx.fillPath()
        ctx.addPath(bulb)
        ctx.setStrokeColor(goldMain.cgColor)
        ctx.setLineWidth(1.55)
        ctx.setLineJoin(.round)
        ctx.strokePath()

        // 3. 灯泡内部：米游标志性四芒星灯丝（原石/星芒造型）
        func drawStar(center: CGPoint, outerR: CGFloat, innerR: CGFloat, color: NSColor) {
            let p = CGMutablePath()
            for i in 0..<8 {
                let a = CGFloat(i) * (.pi / 4.0) - (.pi / 2.0)
                let r = (i % 2 == 0) ? outerR : innerR
                let pt = CGPoint(x: center.x + cos(a) * r, y: center.y + sin(a) * r)
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.closeSubpath()
            ctx.addPath(p)
            ctx.setFillColor(color.cgColor)
            ctx.fillPath()
        }
        drawStar(center: CGPoint(x: cx, y: bulbCenterY + 0.3), outerR: 4.5, innerR: 1.35, color: goldSoft)

        // 4. 精致双道金底座
        ctx.setStrokeColor(goldMain.withAlphaComponent(0.92).cgColor)
        ctx.setLineWidth(1.45)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: cx - 3.1, y: cy - 8.2))
        ctx.addLine(to: CGPoint(x: cx + 3.1, y: cy - 8.2))
        ctx.move(to: CGPoint(x: cx - 2.0, y: cy - 10.4))
        ctx.addLine(to: CGPoint(x: cx + 2.0, y: cy - 10.4))
        ctx.strokePath()

        // 5. 右上角点缀一颗迷你四芒星芒
        drawStar(center: CGPoint(x: cx + 9.2, y: bulbTopY - 0.5), outerR: hovered ? 3.4 : 2.7, innerR: 0.75, color: goldSoft)

        ctx.restoreGState()
    }
}

// MARK: - Official HoYoPlay Feed Card (Banners + 活动 / 公告 / 资讯)

private final class FeedPostRowView: NSView {
    var onOpenLink: ((String) -> Void)?
    private var linkURL: String = ""
    private let titleLabel = makeLabel("", size: 11.5, weight: .regular, color: HoYoStyle.textPrimary)
    private let dateLabel = makeLabel("", size: 10.5, weight: .regular, color: HoYoStyle.textMuted)
    private var hovered = false
    private var tracking: NSTrackingArea?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 6

        dateLabel.setContentHuggingPriority(.required, for: .horizontal)
        dateLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let row = hStack([titleLabel, dateLabel], spacing: 8)
        addSubview(row)
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 24),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            row.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ post: HoYoFeedPost) {
        titleLabel.stringValue = post.title
        dateLabel.stringValue = post.date
        linkURL = post.linkURL
        toolTip = post.title
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }

    override var mouseDownCanMoveWindow: Bool { false }
    override func mouseEntered(with event: NSEvent) {
        hovered = true
        layer?.backgroundColor = NSColor.white.withAlphaComponent(0.10).cgColor
        titleLabel.textColor = HoYoStyle.hoyoYellow
    }
    override func mouseExited(with event: NSEvent) {
        hovered = false
        layer?.backgroundColor = NSColor.clear.cgColor
        titleLabel.textColor = HoYoStyle.textPrimary
    }
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) {
        if bounds.contains(convert(event.locationInWindow, from: nil)), !linkURL.isEmpty {
            onOpenLink?(linkURL)
        }
    }
}

private final class HoYoOfficialFeedCard: NSView {
    var onOpenURL: ((String) -> Void)?
    var onFetchMedia: ((String, @escaping (URL?) -> Void) -> Void)?
    var onCollapseChanged: ((Bool) -> Void)?

    private let expandedCard = GlassCard(cornerRadius: 14, fill: NSColor(srgbRed: 0.065, green: 0.075, blue: 0.110, alpha: 0.84))
    private let collapsedBtn = HoYoButton(title: "公告 ▴", style: .glass, target: nil, action: nil)

    private let bannerContainer = NSView()
    private let bannerImageView = NSImageView()
    private let bannerDotsStack = hStack([], spacing: 5)
    private let bannerPrevBtn = HoYoButton(title: "‹", style: .glass, target: nil, action: nil)
    private let bannerNextBtn = HoYoButton(title: "›", style: .glass, target: nil, action: nil)

    private var tabButtons: [HoYoFeedPostCategory: HoYoButton] = [:]
    private let collapseBtn = HoYoButton(title: "▾", style: .ghost, target: nil, action: nil)
    private let postsStack = vStack([], spacing: 2)
    private var postRows: [FeedPostRowView] = []

    private var currentFeed: HoYoGameOfficialFeed?
    private var selectedCategory: HoYoFeedPostCategory = .activity
    private var bannerIndex = 0
    private var activeBannerURLKey: String?
    private var activeBannerFileURL: URL?
    private var carouselTimer: Timer?
    private var isCollapsed = AppPrefs.officialFeedCollapsedValue
    private var isPaused = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        setupUI()
        applyCollapsedState()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit { carouselTimer?.invalidate() }

    private func setupUI() {
        // Banner container
        bannerContainer.translatesAutoresizingMaskIntoConstraints = false
        bannerContainer.wantsLayer = true
        bannerContainer.layer?.cornerRadius = 10
        bannerContainer.layer?.masksToBounds = true
        bannerContainer.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.32).cgColor

        bannerImageView.translatesAutoresizingMaskIntoConstraints = false
        bannerImageView.imageScaling = .scaleAxesIndependently
        bannerImageView.imageAlignment = .alignCenter
        bannerContainer.addSubview(bannerImageView)

        let click = NSClickGestureRecognizer(target: self, action: #selector(bannerClicked))
        bannerContainer.addGestureRecognizer(click)

        bannerPrevBtn.target = self; bannerPrevBtn.action = #selector(prevBannerTapped)
        bannerPrevBtn.fontSize = 14; bannerPrevBtn.padX = 6; bannerPrevBtn.radius = 11
        bannerNextBtn.target = self; bannerNextBtn.action = #selector(nextBannerTapped)
        bannerNextBtn.fontSize = 14; bannerNextBtn.padX = 6; bannerNextBtn.radius = 11

        bannerContainer.addSubview(bannerPrevBtn)
        bannerContainer.addSubview(bannerNextBtn)
        bannerContainer.addSubview(bannerDotsStack)

        NSLayoutConstraint.activate([
            bannerContainer.heightAnchor.constraint(equalToConstant: 96),
            bannerImageView.leadingAnchor.constraint(equalTo: bannerContainer.leadingAnchor),
            bannerImageView.trailingAnchor.constraint(equalTo: bannerContainer.trailingAnchor),
            bannerImageView.topAnchor.constraint(equalTo: bannerContainer.topAnchor),
            bannerImageView.bottomAnchor.constraint(equalTo: bannerContainer.bottomAnchor),

            bannerPrevBtn.leadingAnchor.constraint(equalTo: bannerContainer.leadingAnchor, constant: 6),
            bannerPrevBtn.centerYAnchor.constraint(equalTo: bannerContainer.centerYAnchor),
            bannerPrevBtn.widthAnchor.constraint(equalToConstant: 24),
            bannerPrevBtn.heightAnchor.constraint(equalToConstant: 24),

            bannerNextBtn.trailingAnchor.constraint(equalTo: bannerContainer.trailingAnchor, constant: -6),
            bannerNextBtn.centerYAnchor.constraint(equalTo: bannerContainer.centerYAnchor),
            bannerNextBtn.widthAnchor.constraint(equalToConstant: 24),
            bannerNextBtn.heightAnchor.constraint(equalToConstant: 24),

            bannerDotsStack.centerXAnchor.constraint(equalTo: bannerContainer.centerXAnchor),
            bannerDotsStack.bottomAnchor.constraint(equalTo: bannerContainer.bottomAnchor, constant: -7)
        ])

        // Category tabs + collapse button
        var tabViews: [NSView] = []
        for (idx, cat) in HoYoFeedPostCategory.allCases.enumerated() {
            let b = HoYoButton(title: cat.title, style: .ghost, target: self, action: #selector(tabTapped(_:)))
            b.tag = idx
            b.fontSize = 12; b.padX = 8; b.radius = 7
            b.heightAnchor.constraint(equalToConstant: 24).isActive = true
            tabButtons[cat] = b
            tabViews.append(b)
        }
        let sp = NSView(); sp.setContentHuggingPriority(.defaultLow, for: .horizontal)
        collapseBtn.target = self; collapseBtn.action = #selector(toggleCollapseTapped)
        collapseBtn.fontSize = 13; collapseBtn.padX = 6; collapseBtn.radius = 7
        collapseBtn.heightAnchor.constraint(equalToConstant: 24).isActive = true
        collapseBtn.toolTip = "收起"
        tabViews.append(sp)
        tabViews.append(collapseBtn)
        let tabRow = hStack(tabViews, spacing: 4)

        for _ in 0..<3 {
            let r = FeedPostRowView()
            r.onOpenLink = { [weak self] url in self?.onOpenURL?(url) }
            postRows.append(r)
            postsStack.addArrangedSubview(r)
            r.widthAnchor.constraint(equalTo: postsStack.widthAnchor).isActive = true
        }

        let col = vStack([bannerContainer, tabRow, postsStack], spacing: 8)
        expandedCard.addSubview(col)
        addSubview(expandedCard)

        collapsedBtn.target = self; collapsedBtn.action = #selector(toggleCollapseTapped)
        collapsedBtn.fontSize = 12; collapsedBtn.padX = 12; collapsedBtn.radius = 12
        collapsedBtn.heightAnchor.constraint(equalToConstant: 30).isActive = true
        addSubview(collapsedBtn)

        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 304),

            expandedCard.leadingAnchor.constraint(equalTo: leadingAnchor),
            expandedCard.trailingAnchor.constraint(equalTo: trailingAnchor),
            expandedCard.topAnchor.constraint(equalTo: topAnchor),
            expandedCard.bottomAnchor.constraint(equalTo: bottomAnchor),

            col.leadingAnchor.constraint(equalTo: expandedCard.leadingAnchor, constant: 10),
            col.trailingAnchor.constraint(equalTo: expandedCard.trailingAnchor, constant: -10),
            col.topAnchor.constraint(equalTo: expandedCard.topAnchor, constant: 10),
            col.bottomAnchor.constraint(equalTo: expandedCard.bottomAnchor, constant: -9),
            bannerContainer.widthAnchor.constraint(equalTo: col.widthAnchor),
            tabRow.widthAnchor.constraint(equalTo: col.widthAnchor),
            postsStack.widthAnchor.constraint(equalTo: col.widthAnchor),

            collapsedBtn.trailingAnchor.constraint(equalTo: trailingAnchor),
            collapsedBtn.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    func update(feed: HoYoGameOfficialFeed?) {
        let gameChanged = (currentFeed?.gameRawValue != feed?.gameRawValue)
        currentFeed = feed
        guard let feed, (!feed.banners.isEmpty || !feed.posts.isEmpty) else {
            isHidden = true
            pauseCarousel()
            return
        }
        isHidden = false
        if gameChanged {
            bannerIndex = 0
            // 优先选当前有内容的分类
            if !feed.posts.contains(where: { $0.category == selectedCategory }),
               let firstCat = feed.posts.first?.category {
                selectedCategory = firstCat
            }
        }
        bannerContainer.isHidden = feed.banners.isEmpty
        refreshTabsAndPosts()
        refreshBannerDisplay()
        restartCarouselTimerIfNeeded()
    }

    func pauseCarousel() {
        isPaused = true
        carouselTimer?.invalidate()
        carouselTimer = nil
    }

    func resumeCarousel() {
        isPaused = false
        restoreBannerMemoryIfNeeded()
        restartCarouselTimerIfNeeded()
    }

    func releaseImageMemory() {
        bannerImageView.image = nil
    }

    private func restoreBannerMemoryIfNeeded() {
        guard bannerImageView.image == nil, let file = activeBannerFileURL,
              FileManager.default.fileExists(atPath: file.path) else { return }
        bannerImageView.image = NSImage(contentsOf: file)
    }

    private func applyCollapsedState() {
        expandedCard.isHidden = isCollapsed
        collapsedBtn.isHidden = !isCollapsed
        if isCollapsed {
            carouselTimer?.invalidate()
            carouselTimer = nil
        } else {
            restoreBannerMemoryIfNeeded()
            restartCarouselTimerIfNeeded()
        }
    }

    @objc private func toggleCollapseTapped() {
        isCollapsed.toggle()
        AppPrefs.officialFeedCollapsedValue = isCollapsed
        applyCollapsedState()
        onCollapseChanged?(isCollapsed)
    }

    private func restartCarouselTimerIfNeeded() {
        carouselTimer?.invalidate()
        carouselTimer = nil
        guard !isHidden, !isCollapsed, !isPaused,
              let count = currentFeed?.banners.count, count > 1 else { return }
        carouselTimer = Timer.scheduledTimer(withTimeInterval: 6.5, repeats: true) { [weak self] _ in
            guard let self, !self.isHidden, !self.isCollapsed, !self.isPaused else { return }
            self.stepBanner(delta: 1)
        }
    }

    private func refreshTabsAndPosts() {
        let posts = currentFeed?.posts ?? []
        for cat in HoYoFeedPostCategory.allCases {
            guard let btn = tabButtons[cat] else { continue }
            let hasAny = posts.contains { $0.category == cat }
            btn.isHidden = !hasAny
            let isSel = (cat == selectedCategory)
            btn.layer?.backgroundColor = isSel ? HoYoStyle.hoyoYellow.withAlphaComponent(0.20).cgColor : NSColor.clear.cgColor
            btn.attributedTitle = NSAttributedString(string: cat.title, attributes: [
                .font: NSFont.systemFont(ofSize: 12, weight: isSel ? .bold : .medium),
                .foregroundColor: isSel ? HoYoStyle.hoyoYellow : HoYoStyle.textSecondary
            ])
        }
        let filtered = posts.filter { $0.category == selectedCategory }
        for (idx, row) in postRows.enumerated() {
            if idx < filtered.count {
                row.isHidden = false
                row.configure(filtered[idx])
            } else {
                row.isHidden = true
            }
        }
    }

    private func refreshBannerDisplay() {
        guard let banners = currentFeed?.banners, !banners.isEmpty else {
            bannerImageView.image = nil
            return
        }
        if bannerIndex >= banners.count { bannerIndex = 0 }
        let b = banners[bannerIndex]
        bannerPrevBtn.isHidden = banners.count <= 1
        bannerNextBtn.isHidden = banners.count <= 1

        // Rebuild dots
        for v in bannerDotsStack.arrangedSubviews {
            bannerDotsStack.removeArrangedSubview(v)
            v.removeFromSuperview()
        }
        if banners.count > 1 {
            for i in 0..<banners.count {
                let d = NSView()
                d.translatesAutoresizingMaskIntoConstraints = false
                d.wantsLayer = true
                d.layer?.cornerRadius = 3
                d.layer?.backgroundColor = (i == bannerIndex)
                    ? HoYoStyle.hoyoYellow.cgColor
                    : NSColor.white.withAlphaComponent(0.45).cgColor
                NSLayoutConstraint.activate([
                    d.widthAnchor.constraint(equalToConstant: i == bannerIndex ? 14 : 6),
                    d.heightAnchor.constraint(equalToConstant: 6)
                ])
                bannerDotsStack.addArrangedSubview(d)
            }
        }

        if activeBannerURLKey == b.imageURL, bannerImageView.image != nil { return }
        activeBannerURLKey = b.imageURL
        let expectedURL = b.imageURL
        onFetchMedia?(expectedURL) { [weak self] localFile in
            guard let self, self.activeBannerURLKey == expectedURL, let localFile else { return }
            self.activeBannerFileURL = localFile
            guard !self.isPaused, let img = NSImage(contentsOf: localFile) else { return }
            let fade = CATransition()
            fade.type = .fade
            fade.duration = 0.22
            self.bannerImageView.layer?.add(fade, forKey: "bannerFade")
            self.bannerImageView.image = img
        }
    }

    private func stepBanner(delta: Int) {
        guard let count = currentFeed?.banners.count, count > 1 else { return }
        bannerIndex = (bannerIndex + delta + count) % count
        refreshBannerDisplay()
    }

    @objc private func prevBannerTapped() { stepBanner(delta: -1); restartCarouselTimerIfNeeded() }
    @objc private func nextBannerTapped() { stepBanner(delta: 1); restartCarouselTimerIfNeeded() }

    @objc private func bannerClicked() {
        guard let banners = currentFeed?.banners, bannerIndex < banners.count else { return }
        let link = banners[bannerIndex].linkURL
        if !link.isEmpty { onOpenURL?(link) }
    }

    @objc private func tabTapped(_ sender: NSButton) {
        let cats = HoYoFeedPostCategory.allCases
        guard sender.tag >= 0, sender.tag < cats.count else { return }
        selectedCategory = cats[sender.tag]
        refreshTabsAndPosts()
    }
}

// MARK: - Built-In Keyword Q&A Knowledge Base

private struct HoYoQAEntry {
    let question: String
    let answer: String
    let keywords: [String]
}

private enum HoYoHelpQADatabase {
    static let hotTags = ["白屏", "鼠标", "画质", "卡顿", "下载慢", "星铁", "进不去", "更新", "隐藏设置"]

    static let entries: [HoYoQAEntry] = [
        HoYoQAEntry(
            question: "点击没反应 / 丢光标 / 视角乱飞",
            answer: "点一下游戏画面拿回焦点；刚切过窗口就 Command+Tab 切回来。触控板建议关掉系统「轻点来点按」。",
            keywords: ["鼠标", "光标", "点击", "没反应", "无效", "触控板", "焦点", "视角", "乱飞", "锁不住"]
        ),
        HoYoQAEntry(
            question: "点外部链接白屏（TapTap / 活动页）",
            answer: "已内置游戏浏览器渲染修复，Wine 模式下可直接正常显示并完成 TapTap 登录或验证码；如用 CrossOver 白屏，切回 Wine 即可。",
            keywords: ["白屏", "浏览器", "外链", "链接", "taptap", "活动", "公告", "网页", "zfgamebrowser", "黑屏"]
        ),
        HoYoQAEntry(
            question: "画面糊 / 3K 屏分辨率不对",
            answer: "左下角打开「Retina 高清」重进，再在游戏设置里重选高分辨率。",
            keywords: ["画质", "糊", "模糊", "分辨率", "3k", "4k", "retina", "清晰度", "锯齿"]
        ),
        HoYoQAEntry(
            question: "掉帧 / 刚进图卡顿",
            answer: "刚装或更新完前几分钟在编译着色器，跑一会就顺了。左下角开「多线程加速」，高分屏开「MetalFX 超分」。",
            keywords: ["卡顿", "掉帧", "帧率", "fps", "性能", "慢", "着色器", "metalfx", "流畅"]
        ),
        HoYoQAEntry(
            question: "在米哈游启动器点开始游戏报 initDriver Failed / 4,1114,0",
            answer: "启动器只用来下载更新。下好关掉它，回 HoYo Wine 左侧点「开始游戏」。",
            keywords: ["initdriver", "1114", "报错", "进不去", "闪退", "启动器", "反作弊", "星布谷地", "绝区零", "原神", "崩坏3"]
        ),
        HoYoQAEntry(
            question: "星穹铁道进不去 / 弹密码框",
            answer: "星铁走 Jadeite + 15 秒 hosts，首次启动输一次密码装辅助程序，以后不再弹。别在官方启动器里点星铁。",
            keywords: ["星铁", "星穹铁道", "jadeite", "hosts", "密码", "授权", "权限", "反作弊", "进不去"]
        ),
        HoYoQAEntry(
            question: "游戏进不去 / 闪退",
            answer: "从 HoYo Wine 左侧选对应游戏启动，别在官方启动器里直接点。没识别到就点右下角菜单「导入已有游戏…」。",
            keywords: ["星布谷地", "petitplanet", "进不去", "没反应", "闪退", "原神", "绝区零", "崩坏3", "打不开"]
        ),
        HoYoQAEntry(
            question: "下载慢 / 下着下着掉速",
            answer: "已内置 IPv4 优先补丁。中途掉速在启动器里暂停再继续，或重启一次启动器。",
            keywords: ["下载慢", "下载", "掉速", "速度", "网速", "ipv4", "ipv6", "sophon", "卡住"]
        ),
        HoYoQAEntry(
            question: "崩坏3 找不到游戏",
            answer: "直接在官方启动器里下载，下完自动识别；已有目录就点右下角菜单「导入已有游戏…」选含 BH3.exe 的文件夹。",
            keywords: ["崩坏3", "bh3", "部署", "找不到", "导入"]
        ),
        HoYoQAEntry(
            question: "绝区零卡死 / 闪退",
            answer: "已默认开超时修复。卡死就点右下角红色「停止」，再连点花火 3 下点「清缓存」。",
            keywords: ["绝区零", "zzz", "卡死", "闪退", "超时"]
        ),
        HoYoQAEntry(
            question: "Wine / CrossOver / 兼容怎么选",
            answer: "Wine 免费开箱即用；装了 CrossOver.app 就选 CrossOver 走 Metal 4；兼容模式只拿来排错。默认全局生效，连点花火 3 下可关掉改为按游戏单独选。",
            keywords: ["wine", "crossover", "兼容", "模式", "dxmt", "d3dmetal", "metal", "引擎"]
        ),
        HoYoQAEntry(
            question: "怎么开隐藏设置 / 加别的游戏",
            answer: "连点左上角花火 3 下。「参数」只对自定义游戏生效；「游戏」可把别的 .exe 加到星布谷地下方，任选直启 / Proton Steam / Jadeite。",
            keywords: ["隐藏设置", "隐藏菜单", "花火", "自定义", "别的二游", "鸣潮", "终末地", "winecfg", "regedit", "环境变量", "添加游戏"]
        ),
        HoYoQAEntry(
            question: "左侧图标怎么换位置",
            answer: "按住图标上下拖，松手自动存。",
            keywords: ["排序", "拖动", "图标", "顺序", "位置"]
        ),
        HoYoQAEntry(
            question: "有新版本或预下载怎么更新",
            answer: "点开始游戏旁的「更新」或「预下载」，打开官方启动器走增量更新，更完关掉回来进游戏。",
            keywords: ["更新", "新版本", "预下载", "版本", "升级", "补丁"]
        ),
        HoYoQAEntry(
            question: "进游戏后窗口不见了",
            answer: "进游戏会自动销毁视频背景、释放内存并隐藏窗口。需要时点程序坞图标唤回。",
            keywords: ["消失", "隐藏", "cpu", "内存", "占用", "后台", "窗口不见"]
        ),
        HoYoQAEntry(
            question: "怎么显示帧率",
            answer: "左下角打开「显示帧率」，重进游戏右上角出 FPS。",
            keywords: ["fps", "帧率", "hud", "监控", "显示帧率"]
        ),
        HoYoQAEntry(
            question: "游戏卡死关不掉",
            answer: "回 HoYo Wine 点右下角红色「停止」，等几秒就能全关干净。",
            keywords: ["关不掉", "强制退出", "停止", "卡死", "无响应", "进程"]
        ),
        HoYoQAEntry(
            question: "发给别人提示已损坏 / 无法打开",
            answer: "系统设置 → 隐私与安全性点「仍要打开」，或终端执行：xattr -cr \"HoYo Wine.app\"",
            keywords: ["打不开", "已损坏", "无法打开", "验证开发者", "拦截", "分享", "发给别人", "gatekeeper", "xattr"]
        ),
        HoYoQAEntry(
            question: "外置硬盘能装吗",
            answer: "能，盘格式必须是 APFS 或 HFS+，exFAT / NTFS 不行。整个文件夹拷过去也能直接用。",
            keywords: ["外置硬盘", "移动硬盘", "磁盘", "apfs", "exfat", "ntfs", "空间", "路径", "搬家"]
        ),
        HoYoQAEntry(
            question: "国际服为什么是灰的",
            answer: "目前只做国服，国际服先留着不能选。",
            keywords: ["国际服", "国服", "灰色", "区服", "外服"]
        ),
        HoYoQAEntry(
            question: "卸载会删游戏吗",
            answer: "不会，只清 Wine 环境和图标，下好的游戏保留。",
            keywords: ["卸载", "重装", "删掉", "保留", "清理"]
        ),
        HoYoQAEntry(
            question: "怎么关动态背景或离线用",
            answer: "断网自动用内置背景。不想联网或想省电，连点花火 3 下 → 参数，关掉「动态视频背景」或「官方海报与公告」。",
            keywords: ["离线", "断网", "海报", "公告", "联网", "背景", "视频", "动态"]
        ),
        HoYoQAEntry(
            question: "会封号吗",
            answer: "除星铁走开源 Jadeite 外其余游戏零改文件，但 Mac 上跑 Wine 仍属非官方方式，风险自负。",
            keywords: ["封号", "风险", "安全", "反作弊", "账号"]
        )
    ]

    static func search(_ rawQuery: String) -> [HoYoQAEntry] {
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if trimmed.isEmpty { return [] }
        let tokens = trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
        var scored: [(Int, HoYoQAEntry)] = []
        for entry in entries {
            let q = entry.question.lowercased()
            let a = entry.answer.lowercased()
            let kw = entry.keywords.joined(separator: " ").lowercased()
            var score = 0
            var matchedAll = true
            for t in tokens {
                if q.contains(t) { score += 5 }
                else if kw.contains(t) { score += 4 }
                else if a.contains(t) { score += 1 }
                else { matchedAll = false; break }
            }
            if matchedAll { scored.append((score, entry)) }
        }
        return scored.sorted { $0.0 > $1.0 }.map(\.1)
    }
}

// MARK: - Helpers

private final class FlippedQAView: NSView {
    override var isFlipped: Bool { true }
}

private final class HoYoQACardView: NSView {
    let entry: HoYoQAEntry
    var onSelect: ((HoYoQACardView) -> Void)?

    private let headerRow: NSStackView
    private let questionLabel: NSTextField
    private let chevronLabel: NSTextField
    private let answerLabel: NSTextField
    private var isExpanded = false
    private var hovered = false
    private var tracking: NSTrackingArea?

    init(entry: HoYoQAEntry) {
        self.entry = entry
        questionLabel = makeWrapLabel(entry.question, size: 13, weight: .semibold, color: HoYoStyle.hoyoYellow)
        chevronLabel = makeLabel("›", size: 15, weight: .semibold, color: HoYoStyle.textMuted)
        chevronLabel.setContentHuggingPriority(.required, for: .horizontal)
        chevronLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        answerLabel = makeWrapLabel("", size: 12, weight: .regular, color: HoYoStyle.textPrimary)
        answerLabel.isSelectable = true
        answerLabel.isHidden = true
        headerRow = hStack([questionLabel, chevronLabel], spacing: 8, align: .centerY)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 12
        layer?.backgroundColor = HoYoStyle.glassField.cgColor
        layer?.borderColor = HoYoStyle.glassBorder.cgColor
        layer?.borderWidth = 1

        let box = vStack([headerRow, answerLabel], spacing: 6)
        addSubview(box)
        NSLayoutConstraint.activate([
            box.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            box.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            box.topAnchor.constraint(equalTo: topAnchor, constant: 11),
            box.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -11),
            headerRow.widthAnchor.constraint(equalTo: box.widthAnchor),
            answerLabel.widthAnchor.constraint(equalTo: box.widthAnchor)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setExpanded(_ expanded: Bool, answerText: String = "") {
        isExpanded = expanded
        chevronLabel.stringValue = expanded ? "⌄" : "›"
        chevronLabel.textColor = expanded ? HoYoStyle.hoyoYellow : HoYoStyle.textMuted
        answerLabel.stringValue = expanded ? answerText : ""
        answerLabel.isHidden = !expanded
        updateBorder()
        invalidateIntrinsicContentSize()
        superview?.needsLayout = true
    }

    func setAnswerText(_ text: String) {
        answerLabel.stringValue = text
        invalidateIntrinsicContentSize()
        superview?.needsLayout = true
    }

    private func updateBorder() {
        if isExpanded || hovered {
            layer?.borderColor = HoYoStyle.hoyoYellow.withAlphaComponent(isExpanded ? 0.65 : 0.48).cgColor
        } else {
            layer?.borderColor = HoYoStyle.glassBorder.cgColor
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = tracking { removeTrackingArea(t) }
        tracking = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(tracking!)
    }

    override func mouseEntered(with event: NSEvent) {
        hovered = true
        updateBorder()
        NSCursor.pointingHand.push()
    }

    override func mouseExited(with event: NSEvent) {
        hovered = false
        updateBorder()
        NSCursor.pop()
    }

    override func mouseUp(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        if isExpanded && !answerLabel.isHidden {
            let answerFrame = answerLabel.convert(answerLabel.bounds, to: self)
            if answerFrame.contains(pt) && !answerLabel.stringValue.hasSuffix("▍") {
                super.mouseUp(with: event)
                return
            }
        }
        onSelect?(self)
    }
}

private func makeLabel(_ text: String, size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor) -> NSTextField {
    let tf = NSTextField(labelWithString: text)
    tf.translatesAutoresizingMaskIntoConstraints = false
    tf.font = NSFont.systemFont(ofSize: size, weight: weight)
    tf.textColor = color
    tf.lineBreakMode = .byTruncatingTail
    return tf
}

private func makeWrapLabel(_ text: String, size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor) -> NSTextField {
    let tf = NSTextField(wrappingLabelWithString: text)
    tf.translatesAutoresizingMaskIntoConstraints = false
    tf.font = NSFont.systemFont(ofSize: size, weight: weight)
    tf.textColor = color
    tf.maximumNumberOfLines = 0
    return tf
}

private func hStack(_ views: [NSView], spacing: CGFloat = 8, align: NSLayoutConstraint.Attribute = .centerY) -> NSStackView {
    let s = NSStackView(views: views)
    s.translatesAutoresizingMaskIntoConstraints = false
    s.orientation = .horizontal
    s.alignment = align
    s.spacing = spacing
    return s
}

private func vStack(_ views: [NSView], spacing: CGFloat = 8, align: NSLayoutConstraint.Attribute = .leading) -> NSStackView {
    let s = NSStackView(views: views)
    s.translatesAutoresizingMaskIntoConstraints = false
    s.orientation = .vertical
    s.alignment = align
    s.spacing = spacing
    return s
}

// MARK: - Main Window Controller

final class MainWindowController: NSWindowController, NSWindowDelegate, NSTextFieldDelegate {
    private let model: HoYoAppModel
    private var cancellables = Set<AnyCancellable>()
    private var currentNav: HubNavItem

    // Backdrop & Shell
    private let backdropView = HoYoStageBackdropView()
    private var appLogoView: BouncySparkleLogoView!
    private let railScrollView = NSScrollView()
    private let railListView = DraggableRailListView()
    private var lastRailSignature: [String] = []
    private var railDeployBtn: RailToolIconButton!
    private var railConsoleBtn: RailToolIconButton!
    private var railRefreshBtn: RailToolIconButton!

    private var lastStageNav: HubNavItem
    private(set) var isInLowPowerMode = false
    private var logsDirty = false

    // Content Pages
    private var pageGame = NSView()
    private var pageDeploy = NSView()
    private var pageConsole = NSView()

    // Page 1: HoYoPlay Full-Stage Game View
    private var topHelpBtn: TopLightbulbButton!
    private var stageIconView: NSImageView!
    private var stageEnglishPill: HoYoPill!
    private var stageStatusPill: HoYoPill!
    private var stageVersionPill: HoYoPill!
    private var stageRiskPill: HoYoPill!
    private var stageTitleLabel: NSTextField!
    private var stageTaglineLabel: NSTextField!
    private var stageEventBtn: HoYoButton!
    private var activeFeatureLinkURL: String?
    private var officialFeedCard: HoYoOfficialFeedCard!
    private var stageUpdateBtn: HoYoButton!
    private var stagePlayBtn: HoYoButton!
    private var stageStopBtn: HoYoButton!
    private var stageMoreBtn: HoYoButton!
    private var stageProgressSpinner: NSProgressIndicator!

    private var perfRegionSeg: HoYoSegmentedControl!
    private var stageEngineRow: NSStackView!
    private var stageEngineSeg: HoYoSegmentedControl!
    private var swMSync: SwitchRow!
    private var swRetina: SwitchRow!
    private var swMetalHUD: SwitchRow!
    private var swMetalFX: SwitchRow!
    private var quickEnvSummary: NSTextField!
    private var quickSavedHint: NSTextField!

    // Page 2: Deploy & Settings Overlay Card
    private var deployPhaseLabel: NSTextField!
    private var deploySpinner: NSProgressIndicator!
    private var deployActionBtn: HoYoButton!
    private var deployRootInput: HoYoInput!
    private var deployDiskBadge: HoYoPill!
    private var deployExeInput: HoYoInput!
    private var deployExeStatus: NSTextField!
    private var deployDesktopSwitch: SwitchRow!
    private var deployGameChecks: [HoYoGameID: HoYoCheckBox] = [:]
    private var deployEngineSeg: HoYoSegmentedControl!
    private var deployEngineHint: NSTextField!
    private var deployConsolePreview: NSTextField!

    // Page 3: Console & Diagnostics Overlay Card
    private var consoleCheckBtn: HoYoButton!
    private var consoleDiagBtn: HoYoButton!
    private var consoleUninstallBtn: HoYoButton!
    private var consoleCopyBtn: HoYoButton!
    private var consoleClearBtn: HoYoButton!
    private var consoleTextView: NSTextView!

    // Modal Sheet Overlay
    private var overlayScrim: NSView?
    private var overlayCard: NSView?
    private var overlayKeyMonitor: Any?
    private var uninstallPurgeCheck: HoYoCheckBox?
    private var overlayRuntimeInput: HoYoInput?
    private var overlayWineInput: HoYoInput?
    private var overlayDXMTInput: HoYoInput?

    // Hidden Geek & Custom Game Sheet Controls
    private var geekTabSeg: HoYoSegmentedControl?
    private var geekTabParamsView: NSView?
    private var geekTabCustomView: NSView?
    private var geekMsyncInput: HoYoInput?
    private var geekFpsInput: HoYoInput?
    private var geekDebugInput: HoYoInput?
    private var geekGlobalEngineCheck: HoYoCheckBox?
    private var geekZfSwCheck: HoYoCheckBox?
    private var geekFeedCheck: HoYoCheckBox?
    private var geekVideoCheck: HoYoCheckBox?
    private var geekGlobalArgsInput: HoYoInput?
    private var geekEnvTextView: NSTextView?

    // Help Q&A Sheet Controls
    private var qaSearchInput: HoYoInput?
    private var qaResultsScroll: NSScrollView?
    private var qaResultsStack: NSStackView?
    private var qaCountLabel: NSTextField?
    private var qaTypewriterTimer: Timer?
    private var qaActiveCard: HoYoQACardView?
    private var qaActiveAnswerChars: [Character] = []
    private var qaActiveTypedIndex: Int = 0

    private var geekCustomPopup: NSPopUpButton?
    private var geekCustomEditingId: String?
    private var geekCustomNameInput: HoYoInput?
    private var geekCustomEnInput: HoYoInput?
    private var geekCustomTagInput: HoYoInput?
    private var geekCustomExeInput: HoYoInput?
    private var geekCustomIconInput: HoYoInput?
    private var geekCustomBgSeg: HoYoSegmentedControl?
    private var geekCustomCompatSeg: HoYoSegmentedControl?
    private var geekCustomSkinCheck: HoYoCheckBox?
    private var geekCustomTimeoutCheck: HoYoCheckBox?
    private var geekCustomArgsInput: HoYoInput?
    private var geekCustomDeleteBtn: HoYoButton?

    init(model: HoYoAppModel) {
        self.model = model
        self.currentNav = .game(model.selectedGame)
        self.lastStageNav = .game(model.selectedGame)

        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1120, height: 680),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.title = "HoYo Wine"
        win.titlebarAppearsTransparent = true
        win.titleVisibility = .hidden
        win.isMovableByWindowBackground = true
        win.minSize = NSSize(width: 980, height: 620)
        win.appearance = NSAppearance(named: .darkAqua)
        win.center()

        super.init(window: win)
        win.delegate = self

        buildLayout(in: win)
        selectNav(currentNav)
        subscribe()
        refreshUI()
        renderLogs(model.logs)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    // MARK: - Build Layout

    private func buildLayout(in win: NSWindow) {
        backdropView.translatesAutoresizingMaskIntoConstraints = false
        backdropView.setGame(model.selectedGame)
        win.contentView = backdropView

        // 1. Left 78px HoYoPlay-style Icon Rail
        let rail = NSView()
        rail.translatesAutoresizingMaskIntoConstraints = false
        rail.wantsLayer = true
        rail.layer?.backgroundColor = HoYoStyle.railBg.cgColor

        let railDivider = NSView()
        railDivider.translatesAutoresizingMaskIntoConstraints = false
        railDivider.wantsLayer = true
        railDivider.layer?.backgroundColor = HoYoStyle.glassBorderSoft.cgColor

        let appLogo = BouncySparkleLogoView()
        appLogoView = appLogo
        appLogo.toolTip = "HoYo Wine \(model.version)"
        appLogo.onTriggerHiddenMenu = { [weak self] in
            self?.showHiddenGeekSheet(initialTab: 0)
        }

        let logoDivider = NSView()
        logoDivider.translatesAutoresizingMaskIntoConstraints = false
        logoDivider.wantsLayer = true
        logoDivider.layer?.backgroundColor = HoYoStyle.glassBorderSoft.cgColor

        railScrollView.translatesAutoresizingMaskIntoConstraints = false
        railScrollView.drawsBackground = false
        railScrollView.borderType = .noBorder
        railScrollView.hasVerticalScroller = false
        railScrollView.hasHorizontalScroller = false
        railScrollView.documentView = railListView
        railListView.onOrderCommitted = { [weak self] keys in
            self?.model.saveRailOrder(keys)
        }

        railDeployBtn = RailToolIconButton(symbol: "gearshape.fill", tooltip: "设置")
        railDeployBtn.onTap = { [weak self] in self?.toggleOverlayNav(.deploy) }
        railConsoleBtn = RailToolIconButton(symbol: "doc.text.magnifyingglass", tooltip: "日志")
        railConsoleBtn.onTap = { [weak self] in self?.toggleOverlayNav(.console) }
        railRefreshBtn = RailToolIconButton(symbol: "arrow.clockwise", tooltip: "刷新")
        railRefreshBtn.onTap = { [weak self] in self?.refreshTapped() }
        let toolsStack = vStack([railDeployBtn, railConsoleBtn, railRefreshBtn], spacing: 4, align: .centerX)

        rail.addSubview(appLogo)
        rail.addSubview(logoDivider)
        rail.addSubview(railScrollView)
        rail.addSubview(toolsStack)

        NSLayoutConstraint.activate([
            appLogo.topAnchor.constraint(equalTo: rail.topAnchor, constant: 40),
            appLogo.centerXAnchor.constraint(equalTo: rail.centerXAnchor),

            logoDivider.topAnchor.constraint(equalTo: appLogo.bottomAnchor, constant: 10),
            logoDivider.centerXAnchor.constraint(equalTo: rail.centerXAnchor),
            logoDivider.widthAnchor.constraint(equalToConstant: 36),
            logoDivider.heightAnchor.constraint(equalToConstant: 1),

            railScrollView.topAnchor.constraint(equalTo: logoDivider.bottomAnchor, constant: 14),
            railScrollView.bottomAnchor.constraint(equalTo: toolsStack.topAnchor, constant: -10),
            railScrollView.leadingAnchor.constraint(equalTo: rail.leadingAnchor),
            railScrollView.trailingAnchor.constraint(equalTo: rail.trailingAnchor),

            toolsStack.bottomAnchor.constraint(equalTo: rail.bottomAnchor, constant: -16),
            toolsStack.centerXAnchor.constraint(equalTo: rail.centerXAnchor)
        ])
        rebuildRailItemsIfNeeded(force: true)

        // 2. Main Stage Host
        let contentHost = NSView()
        contentHost.translatesAutoresizingMaskIntoConstraints = false

        backdropView.addSubview(rail)
        backdropView.addSubview(railDivider)
        backdropView.addSubview(contentHost)

        NSLayoutConstraint.activate([
            rail.leadingAnchor.constraint(equalTo: backdropView.leadingAnchor),
            rail.topAnchor.constraint(equalTo: backdropView.topAnchor),
            rail.bottomAnchor.constraint(equalTo: backdropView.bottomAnchor),
            rail.widthAnchor.constraint(equalToConstant: 78),

            railDivider.leadingAnchor.constraint(equalTo: rail.trailingAnchor),
            railDivider.topAnchor.constraint(equalTo: backdropView.topAnchor),
            railDivider.bottomAnchor.constraint(equalTo: backdropView.bottomAnchor),
            railDivider.widthAnchor.constraint(equalToConstant: 1),

            contentHost.leadingAnchor.constraint(equalTo: railDivider.trailingAnchor),
            contentHost.trailingAnchor.constraint(equalTo: backdropView.trailingAnchor),
            contentHost.topAnchor.constraint(equalTo: backdropView.topAnchor),
            contentHost.bottomAnchor.constraint(equalTo: backdropView.bottomAnchor)
        ])

        buildGamePage()
        buildDeployPage()
        buildConsolePage()

        for page in [pageGame, pageDeploy, pageConsole] {
            page.translatesAutoresizingMaskIntoConstraints = false
            contentHost.addSubview(page)
            NSLayoutConstraint.activate([
                page.leadingAnchor.constraint(equalTo: contentHost.leadingAnchor),
                page.trailingAnchor.constraint(equalTo: contentHost.trailingAnchor),
                page.topAnchor.constraint(equalTo: contentHost.topAnchor),
                page.bottomAnchor.constraint(equalTo: contentHost.bottomAnchor)
            ])
        }
    }

    // MARK: - Page 1: HoYoPlay Full-Bleed Game Stage

    private func buildGamePage() {
        // Top minimal brand header (left: clean dual-weight wordmark + version, right: 测试版)
        let brandTitle = NSTextField(labelWithString: "")
        brandTitle.translatesAutoresizingMaskIntoConstraints = false
        let brandAttr = NSMutableAttributedString(string: "HoYo", attributes: [
            .font: NSFont.systemFont(ofSize: 16.5, weight: .bold),
            .kern: 0.2,
            .foregroundColor: HoYoStyle.textPrimary
        ])
        brandAttr.append(NSAttributedString(string: " Wine", attributes: [
            .font: NSFont.systemFont(ofSize: 16.5, weight: .light),
            .kern: 0.4,
            .foregroundColor: NSColor(srgbRed: 0.94, green: 0.90, blue: 0.78, alpha: 0.92)
        ]))
        brandTitle.attributedStringValue = brandAttr
        let verPill = HoYoPill(fontSize: 10.5, weight: .bold)
        verPill.set(text: model.version, fg: HoYoStyle.hoyoYellow, bg: HoYoStyle.hoyoYellow.withAlphaComponent(0.14), border: HoYoStyle.hoyoYellow.withAlphaComponent(0.32))
        let topBar = hStack([brandTitle, verPill], spacing: 10)

        topHelpBtn = TopLightbulbButton()
        topHelpBtn.onTap = { [weak self] in self?.showHelpQASheet() }

        // Hero Game Title Block (Mid-Left, breathing room over full stage)
        stageIconView = NSImageView()
        stageIconView.translatesAutoresizingMaskIntoConstraints = false
        stageIconView.wantsLayer = true
        stageIconView.layer?.cornerRadius = 16
        stageIconView.layer?.masksToBounds = true
        stageIconView.layer?.borderWidth = 1.5
        stageIconView.layer?.borderColor = NSColor.white.withAlphaComponent(0.24).cgColor
        stageIconView.imageScaling = .scaleProportionallyUpOrDown
        NSLayoutConstraint.activate([
            stageIconView.widthAnchor.constraint(equalToConstant: 64),
            stageIconView.heightAnchor.constraint(equalToConstant: 64)
        ])

        stageEnglishPill = HoYoPill(fontSize: 10.5, weight: .bold)
        stageStatusPill = HoYoPill(fontSize: 11, weight: .semibold)
        stageVersionPill = HoYoPill(fontSize: 11, weight: .semibold)
        stageVersionPill.isHidden = true
        stageRiskPill = HoYoPill(fontSize: 11, weight: .semibold)
        stageRiskPill.set(
            text: "⚠ 反作弊风险自负",
            fg: NSColor(srgbRed: 1.00, green: 0.72, blue: 0.74, alpha: 1),
            bg: HoYoStyle.danger.withAlphaComponent(0.22),
            border: HoYoStyle.danger.withAlphaComponent(0.68)
        )
        let pillsRow = hStack([stageEnglishPill, stageVersionPill, stageStatusPill, stageRiskPill], spacing: 8)
        stageTitleLabel = makeLabel("", size: 38, weight: .bold, color: .white)
        stageTaglineLabel = makeLabel("", size: 14, weight: .medium, color: NSColor.white.withAlphaComponent(0.88))

        stageEventBtn = HoYoButton(title: "版本热点 ↗", style: .glass, target: self, action: #selector(stageFeatureLinkTapped))
        stageEventBtn.fontSize = 11.5; stageEventBtn.padX = 10; stageEventBtn.radius = 9
        stageEventBtn.heightAnchor.constraint(equalToConstant: 24).isActive = true
        stageEventBtn.isHidden = true
        let taglineRow = hStack([stageTaglineLabel, stageEventBtn], spacing: 10, align: .centerY)

        let titleTexts = vStack([pillsRow, stageTitleLabel, taglineRow], spacing: 6)
        let heroHeader = hStack([stageIconView, titleTexts], spacing: 18, align: .centerY)

        // Bottom-Left Floating Frosted Quick Settings Card (HoYoPlay bottom-left floating card feel)
        let quickCard = GlassCard(cornerRadius: 16)

        perfRegionSeg = HoYoSegmentedControl(labels: ["国服", "国际服"], compact: true, target: self, action: #selector(perfControlChanged))
        perfRegionSeg.selectedSegment = 0
        perfRegionSeg.setEnabled(false, forSegment: 1)

        quickSavedHint = makeLabel("自动保存", size: 10.5, weight: .medium, color: HoYoStyle.textMuted)
        let quickTopSp = NSView(); quickTopSp.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let quickTopRow = hStack([
            makeLabel("区服", size: 11.5, weight: .semibold, color: HoYoStyle.textSecondary),
            perfRegionSeg,
            quickTopSp,
            quickSavedHint
        ], spacing: 8)

        stageEngineSeg = HoYoSegmentedControl(labels: ["Wine", "CrossOver", "兼容"], compact: true, target: self, action: #selector(stageEngineSegChanged))
        stageEngineRow = hStack([
            makeLabel("引擎", size: 11.5, weight: .semibold, color: HoYoStyle.textSecondary),
            stageEngineSeg
        ], spacing: 8)
        stageEngineRow.isHidden = AppPrefs.globalEngineSyncValue

        let cardDiv = NSView()
        cardDiv.translatesAutoresizingMaskIntoConstraints = false
        cardDiv.wantsLayer = true
        cardDiv.layer?.backgroundColor = HoYoStyle.glassBorderSoft.cgColor
        cardDiv.heightAnchor.constraint(equalToConstant: 1).isActive = true

        swMSync = SwitchRow(title: "多线程加速", subtitle: "减少卡顿")
        swMSync.toggle.target = self; swMSync.toggle.action = #selector(perfControlChanged)
        swRetina = SwitchRow(title: "Retina 高清", subtitle: "原生清晰度，解决发糊")
        swRetina.toggle.target = self; swRetina.toggle.action = #selector(perfControlChanged)
        swMetalHUD = SwitchRow(title: "显示帧率", subtitle: "右上角显示 FPS")
        swMetalHUD.toggle.target = self; swMetalHUD.toggle.action = #selector(perfControlChanged)
        swMetalFX = SwitchRow(title: "MetalFX 超分", subtitle: "高分屏提帧")
        swMetalFX.toggle.target = self; swMetalFX.toggle.action = #selector(perfControlChanged)

        quickEnvSummary = makeLabel("", size: 11, weight: .regular, color: HoYoStyle.textMuted)
        let quickSettingsLink = HoYoButton(title: "设置 →", style: .ghost, target: self, action: #selector(goDeployTapped))
        quickSettingsLink.fontSize = 11.5; quickSettingsLink.padX = 8
        let envSp = NSView(); envSp.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let envFooter = hStack([quickEnvSummary, envSp, quickSettingsLink], spacing: 6)

        let quickCol = vStack([quickTopRow, stageEngineRow, cardDiv, swMSync, swRetina, swMetalHUD, swMetalFX, envFooter], spacing: 7)
        quickCard.addSubview(quickCol)
        NSLayoutConstraint.activate([
            quickCol.leadingAnchor.constraint(equalTo: quickCard.leadingAnchor, constant: 18),
            quickCol.trailingAnchor.constraint(equalTo: quickCard.trailingAnchor, constant: -18),
            quickCol.topAnchor.constraint(equalTo: quickCard.topAnchor, constant: 14),
            quickCol.bottomAnchor.constraint(equalTo: quickCard.bottomAnchor, constant: -12),
            quickTopRow.widthAnchor.constraint(equalTo: quickCol.widthAnchor),
            stageEngineRow.widthAnchor.constraint(equalTo: quickCol.widthAnchor),
            cardDiv.widthAnchor.constraint(equalTo: quickCol.widthAnchor),
            swMSync.widthAnchor.constraint(equalTo: quickCol.widthAnchor),
            swRetina.widthAnchor.constraint(equalTo: quickCol.widthAnchor),
            swMetalHUD.widthAnchor.constraint(equalTo: quickCol.widthAnchor),
            swMetalFX.widthAnchor.constraint(equalTo: quickCol.widthAnchor),
            envFooter.widthAnchor.constraint(equalTo: quickCol.widthAnchor),
            quickCard.widthAnchor.constraint(equalToConstant: 408)
        ])

        // Official Feed Card (Right side above Play action bar)
        officialFeedCard = HoYoOfficialFeedCard()
        officialFeedCard.isHidden = true
        officialFeedCard.onOpenURL = { urlStr in
            if let url = URL(string: urlStr), url.scheme == "https" || url.scheme == "http" {
                NSWorkspace.shared.open(url)
            }
        }
        officialFeedCard.onFetchMedia = { [weak self] urlStr, done in
            self?.model.fetchOfficialMedia(urlString: urlStr, completion: done)
        }

        // Bottom-Right Signature HoYoPlay Yellow Action Bar
        stageStopBtn = HoYoButton(title: "停止", style: .danger, target: self, action: #selector(stageStopTapped))
        stageStopBtn.fontSize = 14; stageStopBtn.padX = 16; stageStopBtn.radius = 14
        stageStopBtn.heightAnchor.constraint(equalToConstant: 52).isActive = true
        stageStopBtn.isHidden = true

        stageUpdateBtn = HoYoButton(title: "更新", style: .glass, target: self, action: #selector(stageLauncherTapped))
        stageUpdateBtn.fontSize = 14; stageUpdateBtn.padX = 16; stageUpdateBtn.radius = 14
        stageUpdateBtn.heightAnchor.constraint(equalToConstant: 52).isActive = true
        stageUpdateBtn.isHidden = true

        stagePlayBtn = HoYoButton(title: "开始游戏", style: .hoyoPrimary, target: self, action: #selector(stageSmartPrimaryTapped))
        stagePlayBtn.fontSize = 16; stagePlayBtn.padX = 24; stagePlayBtn.radius = 14
        stagePlayBtn.heightAnchor.constraint(equalToConstant: 52).isActive = true
        stagePlayBtn.widthAnchor.constraint(greaterThanOrEqualToConstant: 176).isActive = true
        stagePlayBtn.widthAnchor.constraint(lessThanOrEqualToConstant: 214).isActive = true

        stageMoreBtn = HoYoButton(title: "", style: .glassIcon, target: self, action: #selector(stageMoreMenuTapped(_:)))
        stageMoreBtn.image = NSImage(systemSymbolName: "line.3.horizontal", accessibilityDescription: "更多操作")?
            .withSymbolConfiguration(.init(pointSize: 17, weight: .semibold))
        stageMoreBtn.radius = 14
        stageMoreBtn.toolTip = "更多操作"

        stageProgressSpinner = NSProgressIndicator()
        stageProgressSpinner.translatesAutoresizingMaskIntoConstraints = false
        stageProgressSpinner.style = .spinning
        stageProgressSpinner.controlSize = .small
        stageProgressSpinner.isDisplayedWhenStopped = false

        let actionRow = hStack([stageProgressSpinner, stageStopBtn, stageUpdateBtn, stagePlayBtn, stageMoreBtn], spacing: 10, align: .centerY)

        pageGame.addSubview(topBar)
        pageGame.addSubview(topHelpBtn)
        pageGame.addSubview(heroHeader)
        pageGame.addSubview(quickCard)
        pageGame.addSubview(officialFeedCard)
        pageGame.addSubview(actionRow)

        NSLayoutConstraint.activate([
            topBar.leadingAnchor.constraint(equalTo: pageGame.leadingAnchor, constant: 34),
            topBar.topAnchor.constraint(equalTo: pageGame.topAnchor, constant: 24),

            topHelpBtn.trailingAnchor.constraint(equalTo: pageGame.trailingAnchor, constant: -18),
            topHelpBtn.centerYAnchor.constraint(equalTo: topBar.centerYAnchor),

            heroHeader.leadingAnchor.constraint(equalTo: pageGame.leadingAnchor, constant: 34),
            heroHeader.trailingAnchor.constraint(lessThanOrEqualTo: pageGame.trailingAnchor, constant: -34),
            heroHeader.topAnchor.constraint(equalTo: topBar.bottomAnchor, constant: 60),

            quickCard.leadingAnchor.constraint(equalTo: pageGame.leadingAnchor, constant: 34),
            quickCard.bottomAnchor.constraint(equalTo: pageGame.bottomAnchor, constant: -30),

            officialFeedCard.trailingAnchor.constraint(equalTo: pageGame.trailingAnchor, constant: -34),
            officialFeedCard.bottomAnchor.constraint(equalTo: actionRow.topAnchor, constant: -14),

            actionRow.trailingAnchor.constraint(equalTo: pageGame.trailingAnchor, constant: -34),
            actionRow.bottomAnchor.constraint(equalTo: pageGame.bottomAnchor, constant: -30)
        ])
    }

    // MARK: - Page 2: HoYoPlay Frosted Overlay Settings Panel

    private func buildDeployPage() {
        let panel = GlassCard(cornerRadius: 20, fill: HoYoStyle.glassPanel)

        let title = makeLabel("设置", size: 22, weight: .bold, color: HoYoStyle.textPrimary)
        deployPhaseLabel = makeLabel("就绪", size: 12.5, weight: .semibold, color: HoYoStyle.hoyoYellow)
        deploySpinner = NSProgressIndicator()
        deploySpinner.translatesAutoresizingMaskIntoConstraints = false
        deploySpinner.style = .spinning
        deploySpinner.controlSize = .small
        deploySpinner.isDisplayedWhenStopped = false

        let closeBtn = HoYoButton(title: "返回", style: .glass, target: self, action: #selector(backToGameTapped))
        closeBtn.fontSize = 12.5; closeBtn.padX = 14; closeBtn.radius = 10
        closeBtn.heightAnchor.constraint(equalToConstant: 32).isActive = true

        let headerSp = NSView(); headerSp.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let header = hStack([title, deploySpinner, deployPhaseLabel, headerSp, closeBtn], spacing: 10)

        let div = NSView()
        div.translatesAutoresizingMaskIntoConstraints = false
        div.wantsLayer = true
        div.layer?.backgroundColor = HoYoStyle.glassBorderSoft.cgColor
        div.heightAnchor.constraint(equalToConstant: 1).isActive = true

        // 1. Install Path
        deployDiskBadge = HoYoPill(fontSize: 11, weight: .semibold)
        let pathSp = NSView(); pathSp.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let pathHead = hStack([makeLabel("存放位置", size: 13, weight: .semibold, color: HoYoStyle.textPrimary), pathSp, deployDiskBadge])

        deployRootInput = HoYoInput(placeholder: "默认放在当前文件夹")
        let pickRootBtn = HoYoButton(title: "更改…", style: .glass, target: self, action: #selector(pickRootTapped))
        pickRootBtn.heightAnchor.constraint(equalToConstant: 36).isActive = true
        let pathRow = hStack([deployRootInput, pickRootBtn], spacing: 10)

        // 2. Unified Engine + Graphics Mode Selection
        let engTitle = makeLabel("运行模式", size: 13, weight: .semibold, color: HoYoStyle.textPrimary)
        deployEngineSeg = HoYoSegmentedControl(labels: ["Wine", "CrossOver", "兼容"], target: self, action: #selector(deployEngineSegChanged))
        deployEngineHint = makeLabel("", size: 11.5, color: HoYoStyle.textMuted)
        let engRow = hStack([engTitle, deployEngineSeg, deployEngineHint], spacing: 14)

        // 3. Official Launcher EXE
        let exeTitle = makeLabel("官方启动器", size: 13, weight: .semibold, color: HoYoStyle.textPrimary)
        deployExeInput = HoYoInput(placeholder: "已内置，留空即可")
        let pickExeBtn = HoYoButton(title: "选择…", style: .glass, target: self, action: #selector(pickExeTapped))
        pickExeBtn.heightAnchor.constraint(equalToConstant: 36).isActive = true
        let exeRow = hStack([deployExeInput, pickExeBtn], spacing: 10)
        deployExeStatus = makeWrapLabel("", size: 11.5, color: HoYoStyle.textSecondary)

        // 4. Enabled Games + Desktop Shortcut
        var checks: [NSView] = [makeLabel("启用游戏", size: 13, weight: .semibold, color: HoYoStyle.textPrimary)]
        for (idx, g) in HoYoGameID.allCases.enumerated() {
            let cb = HoYoCheckBox(title: g.displayName, target: self, action: #selector(deployGameCheckChanged(_:)))
            cb.font = NSFont.systemFont(ofSize: 12.5, weight: .medium)
            cb.tag = idx
            deployGameChecks[g] = cb
            checks.append(cb)
        }
        let gamesRow = hStack(checks, spacing: 16)

        deployDesktopSwitch = SwitchRow(title: "生成桌面图标", subtitle: "方便直接双击启动")
        deployDesktopSwitch.toggle.target = self
        deployDesktopSwitch.toggle.action = #selector(deployDesktopToggleChanged)

        // Footer Actions
        let advBtn = HoYoButton(title: "自定义包…", style: .ghost, target: self, action: #selector(showAdvancedSheet))
        advBtn.fontSize = 12; advBtn.padX = 10
        let openLogBtn = HoYoButton(title: "日志", style: .ghost, target: self, action: #selector(goConsoleTapped))
        openLogBtn.fontSize = 12; openLogBtn.padX = 10

        deployConsolePreview = makeLabel("组件已内置，点安装即可。", size: 11.5, color: HoYoStyle.textMuted)
        deployActionBtn = HoYoButton(title: "开始安装", style: .hoyoPrimary, target: self, action: #selector(startInstallTapped))
        deployActionBtn.fontSize = 14.5; deployActionBtn.padX = 24; deployActionBtn.radius = 12
        deployActionBtn.heightAnchor.constraint(equalToConstant: 42).isActive = true

        let footSp = NSView(); footSp.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let footer = hStack([advBtn, openLogBtn, footSp, deployActionBtn], spacing: 10)

        let col = vStack([
            header, div,
            pathHead, pathRow,
            engRow,
            exeTitle, exeRow, deployExeStatus,
            gamesRow,
            deployDesktopSwitch,
            deployConsolePreview,
            footer
        ], spacing: 12)

        panel.addSubview(col)
        pageDeploy.addSubview(panel)

        NSLayoutConstraint.activate([
            panel.centerXAnchor.constraint(equalTo: pageDeploy.centerXAnchor),
            panel.centerYAnchor.constraint(equalTo: pageDeploy.centerYAnchor),
            panel.widthAnchor.constraint(equalToConstant: 780),

            col.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 28),
            col.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -28),
            col.topAnchor.constraint(equalTo: panel.topAnchor, constant: 24),
            col.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -24)
        ])
        let fullWidthViews: [NSView] = [header, div, pathHead, pathRow, exeRow, deployExeStatus, deployDesktopSwitch, deployConsolePreview, footer]
        for v in fullWidthViews {
            v.widthAnchor.constraint(equalTo: col.widthAnchor).isActive = true
        }
    }

    // MARK: - Page 3: HoYoPlay Frosted Overlay Console & Diagnostics

    private func buildConsolePage() {
        let panel = GlassCard(cornerRadius: 20, fill: HoYoStyle.glassPanel)

        let title = makeLabel("日志", size: 22, weight: .bold, color: HoYoStyle.textPrimary)
        consoleCheckBtn = HoYoButton(title: "检查", style: .hoyoPrimary, target: self, action: #selector(runCheckTapped))
        consoleCheckBtn.heightAnchor.constraint(equalToConstant: 32).isActive = true; consoleCheckBtn.fontSize = 12.5; consoleCheckBtn.padX = 14; consoleCheckBtn.radius = 10
        consoleDiagBtn = HoYoButton(title: "导出诊断", style: .glass, target: self, action: #selector(runDiagnoseTapped))
        consoleDiagBtn.heightAnchor.constraint(equalToConstant: 32).isActive = true; consoleDiagBtn.fontSize = 12.5; consoleDiagBtn.padX = 14; consoleDiagBtn.radius = 10
        consoleUninstallBtn = HoYoButton(title: "卸载", style: .danger, target: self, action: #selector(showUninstallSheet))
        consoleUninstallBtn.heightAnchor.constraint(equalToConstant: 32).isActive = true; consoleUninstallBtn.fontSize = 12.5; consoleUninstallBtn.padX = 14; consoleUninstallBtn.radius = 10
        let closeBtn = HoYoButton(title: "返回", style: .glass, target: self, action: #selector(backToGameTapped))
        closeBtn.heightAnchor.constraint(equalToConstant: 32).isActive = true; closeBtn.fontSize = 12.5; closeBtn.padX = 14; closeBtn.radius = 10

        let sp = NSView(); sp.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let header = hStack([title, sp, consoleCheckBtn, consoleDiagBtn, consoleUninstallBtn, closeBtn], spacing: 8)

        let scroll = NSScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.hasVerticalScroller = true
        scroll.borderType = .noBorder
        scroll.drawsBackground = true
        scroll.backgroundColor = HoYoStyle.terminalBg
        scroll.wantsLayer = true
        scroll.layer?.cornerRadius = 12
        scroll.layer?.borderWidth = 1
        scroll.layer?.borderColor = HoYoStyle.glassBorderSoft.cgColor

        let tv = NSTextView()
        tv.isEditable = false
        tv.isSelectable = true
        tv.drawsBackground = false
        tv.textContainerInset = NSSize(width: 14, height: 12)
        tv.font = NSFont.monospacedSystemFont(ofSize: 11.5, weight: .regular)
        tv.isVerticallyResizable = true
        tv.isHorizontallyResizable = false
        tv.autoresizingMask = [.width]
        tv.textContainer?.widthTracksTextView = true
        scroll.documentView = tv
        consoleTextView = tv

        let safeNote = makeLabel("导出诊断包会自动隐藏隐私信息", size: 11.5, color: HoYoStyle.textMuted)
        consoleCopyBtn = HoYoButton(title: "复制", style: .ghost, target: self, action: #selector(copyLogsTapped))
        consoleCopyBtn.fontSize = 12; consoleCopyBtn.padX = 10
        consoleClearBtn = HoYoButton(title: "清空", style: .ghost, target: self, action: #selector(clearLogsTapped))
        consoleClearBtn.fontSize = 12; consoleClearBtn.padX = 10
        let openLogsBtn = HoYoButton(title: "日志目录", style: .ghost, target: self, action: #selector(openLogsTapped))
        openLogsBtn.fontSize = 12; openLogsBtn.padX = 10

        let footSp = NSView(); footSp.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let footer = hStack([safeNote, footSp, openLogsBtn, consoleCopyBtn, consoleClearBtn], spacing: 8)

        let col = vStack([header, scroll, footer], spacing: 14)
        panel.addSubview(col)
        pageConsole.addSubview(panel)

        NSLayoutConstraint.activate([
            panel.leadingAnchor.constraint(equalTo: pageConsole.leadingAnchor, constant: 32),
            panel.trailingAnchor.constraint(equalTo: pageConsole.trailingAnchor, constant: -32),
            panel.topAnchor.constraint(equalTo: pageConsole.topAnchor, constant: 28),
            panel.bottomAnchor.constraint(equalTo: pageConsole.bottomAnchor, constant: -28),

            col.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 24),
            col.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -24),
            col.topAnchor.constraint(equalTo: panel.topAnchor, constant: 22),
            col.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -20),

            header.widthAnchor.constraint(equalTo: col.widthAnchor),
            scroll.widthAnchor.constraint(equalTo: col.widthAnchor),
            scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 360),
            footer.widthAnchor.constraint(equalTo: col.widthAnchor)
        ])
    }

    // MARK: - Rail & Navigation & Low-Power Mode

    private func loadCustomIcon(for item: CustomGameConfig) -> NSImage? {
        let p = expandUserPath(item.iconPath)
        if !p.isEmpty, FileManager.default.fileExists(atPath: p), let img = NSImage(contentsOfFile: p) {
            return img
        }
        let size = NSSize(width: 96, height: 96)
        let img = NSImage(size: size)
        img.lockFocus()
        let rect = NSRect(origin: .zero, size: size)
        let gradColors: [NSColor]
        switch item.backdrop {
        case .aurora:
            gradColors = [NSColor(srgbRed: 0.08, green: 0.34, blue: 0.44, alpha: 1),
                          NSColor(srgbRed: 0.14, green: 0.68, blue: 0.62, alpha: 1)]
        case .cyber:
            gradColors = [NSColor(srgbRed: 0.24, green: 0.09, blue: 0.40, alpha: 1),
                          NSColor(srgbRed: 0.85, green: 0.24, blue: 0.62, alpha: 1)]
        case .sunset:
            gradColors = [NSColor(srgbRed: 0.36, green: 0.14, blue: 0.18, alpha: 1),
                          NSColor(srgbRed: 0.94, green: 0.56, blue: 0.24, alpha: 1)]
        }
        NSGradient(colors: gradColors)?.draw(in: rect, angle: -45)
        if let sym = NSImage(systemSymbolName: "gamecontroller.fill", accessibilityDescription: item.name)?
            .withSymbolConfiguration(.init(pointSize: 38, weight: .semibold)) {
            let tinted = NSImage(size: sym.size)
            tinted.lockFocus()
            NSColor.white.withAlphaComponent(0.94).set()
            let sr = NSRect(origin: .zero, size: sym.size)
            sym.draw(in: sr)
            sr.fill(using: .sourceAtop)
            tinted.unlockFocus()
            let drawRect = NSRect(x: (size.width - sym.size.width) * 0.5,
                                  y: (size.height - sym.size.height) * 0.5,
                                  width: sym.size.width, height: sym.size.height)
            tinted.draw(in: drawRect)
        }
        img.unlockFocus()
        return img
    }

    private func rebuildRailItemsIfNeeded(force: Bool = false) {
        let keys = model.orderedRailKeys()
        let customMap = Dictionary(uniqueKeysWithValues: model.customGames.map { ("custom:\($0.id)", $0) })
        let sig = keys.map { k -> String in
            if let c = customMap[k] {
                return "\(k)|\(c.name)|\(c.iconPath)|\(c.backdrop.rawValue)"
            }
            return k
        }
        guard force || sig != lastRailSignature else { return }
        lastRailSignature = sig

        var built: [RailSlotItem] = []
        for k in keys {
            if let g = HoYoGameID(rawValue: k) {
                let item = RailSlotItem(slotKey: k, displayName: g.displayName, icon: g.loadOfficialIcon())
                item.onSelect = { [weak self] in self?.selectNav(.game(g)) }
                built.append(item)
            } else if let c = customMap[k] {
                let item = RailSlotItem(slotKey: k, displayName: c.name, icon: loadCustomIcon(for: c))
                item.onSelect = { [weak self] in self?.selectNav(.customGame(c.id)) }
                built.append(item)
            }
        }
        railListView.setItems(built)
    }

    private func activeCustomGame() -> CustomGameConfig? {
        if case let .customGame(id) = currentNav {
            return model.customGames.first { $0.id == id }
        }
        return nil
    }

    private func activeWineGameKey() -> String {
        switch lastStageNav {
        case .customGame(let id):
            if model.customGames.contains(where: { $0.id == id }) {
                return "custom-\(id)"
            }
            return model.selectedGame.rawValue
        case .game(let g):
            return g.rawValue
        default:
            return model.selectedGame.rawValue
        }
    }

    func selectNav(_ item: HubNavItem) {
        if case let .game(g) = item, !g.isSupported { return }
        if case let .customGame(id) = item, !model.customGames.contains(where: { $0.id == id }) {
            selectNav(.game(model.selectedGame))
            return
        }
        currentNav = item
        switch item {
        case .game(let g):
            lastStageNav = .game(g)
            model.selectGame(g)
            backdropView.setGame(g)
        case .customGame(let id):
            lastStageNav = .customGame(id)
            if let c = model.customGames.first(where: { $0.id == id }) {
                backdropView.setCustomPreset(c.backdrop)
            }
        case .deploy, .console:
            break
        }
        let isStage: Bool
        switch item {
        case .game, .customGame: isStage = true
        case .deploy, .console:  isStage = false
        }
        pageGame.isHidden = !isStage
        pageDeploy.isHidden = (item != .deploy)
        pageConsole.isHidden = (item != .console)
        if !isStage {
            officialFeedCard?.pauseCarousel()
            backdropView.clearOfficialVideo()
        } else if !isInLowPowerMode {
            officialFeedCard?.resumeCarousel()
        }
        if item == .console && logsDirty {
            renderLogs(model.logs)
        }
        refreshUI()
    }

    private func toggleOverlayNav(_ target: HubNavItem) {
        if currentNav == target {
            selectNav(lastStageNav)
        } else {
            selectNav(target)
        }
    }

    func refreshAll() {
        model.refreshEnvironmentAsync()
        model.refreshOfficialFeeds(force: true)
    }

    private func subscribe() {
        model.stateDidChange.receive(on: DispatchQueue.main).sink { [weak self] in self?.refreshUI() }.store(in: &cancellables)
        model.officialFeedsDidChange.receive(on: DispatchQueue.main).sink { [weak self] in self?.refreshUI() }.store(in: &cancellables)
        model.logsDidChange.receive(on: DispatchQueue.main).sink { [weak self] logs in self?.renderLogs(logs) }.store(in: &cancellables)
        model.alertDidEmit.receive(on: DispatchQueue.main).sink { [weak self] info in self?.showInfoSheet(title: info.title, message: info.message) }.store(in: &cancellables)
        NotificationCenter.default.publisher(for: NSApplication.didHideNotification)
            .sink { [weak self] _ in self?.enterBackgroundLowPowerMode(hideWindow: false) }.store(in: &cancellables)
        NotificationCenter.default.publisher(for: NSApplication.didUnhideNotification)
            .sink { [weak self] _ in self?.exitBackgroundLowPowerMode() }.store(in: &cancellables)
        NotificationCenter.default.publisher(for: NSNotification.Name("HoYoGameDidLaunch"))
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                    self?.enterBackgroundLowPowerMode(hideWindow: true)
                }
            }.store(in: &cancellables)
    }

    func enterBackgroundLowPowerMode(hideWindow: Bool) {
        isInLowPowerMode = true
        stopQATypewriter()
        appLogoView?.pauseAndReleaseFrames()
        officialFeedCard?.pauseCarousel()
        officialFeedCard?.releaseImageMemory()
        // 进游戏或隐藏窗口时彻底销毁 WebKit 视频进程并释放静态海报位图，把内存全部让给游戏
        backdropView.destroyVideoAndReleasePosterMemory()
        model.setBackgroundPollingPaused(true)
        if consoleTextView?.textStorage?.length ?? 0 > 0 {
            consoleTextView?.textStorage?.setAttributedString(NSAttributedString())
            logsDirty = true
        }
        URLCache.shared.removeAllCachedResponses()
        if hideWindow {
            window?.orderOut(nil)
            NSApp.hide(nil)
        }
        // 主动向系统内核归还已释放的堆内存页
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            guard self?.isInLowPowerMode == true else { return }
            Darwin.malloc_zone_pressure_relief(nil, 0)
        }
    }

    func exitBackgroundLowPowerMode() {
        let wasLowPower = isInLowPowerMode
        isInLowPowerMode = false
        appLogoView?.resumeAnimation()
        let allowVideo = !pageGame.isHidden && activeCustomGame() == nil && AppPrefs.officialFeedEnabledValue && AppPrefs.officialVideoEnabledValue
        backdropView.restoreMediaIfNeeded(videoEnabled: allowVideo)
        if !pageGame.isHidden {
            officialFeedCard?.resumeCarousel()
        }
        model.setBackgroundPollingPaused(false)
        if wasLowPower {
            model.refreshOfficialFeeds(force: false)
            if currentNav == .console && logsDirty {
                renderLogs(model.logs)
            }
            refreshUI()
        }
    }

    func restoreFromLowPowerMode() {
        exitBackgroundLowPowerMode()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowDidMiniaturize(_ notification: Notification) { enterBackgroundLowPowerMode(hideWindow: false) }
    func windowDidDeminiaturize(_ notification: Notification) { exitBackgroundLowPowerMode() }

    private func syncOfficialPoster(for game: HoYoGameID, feed: HoYoGameOfficialFeed?) {
        guard AppPrefs.officialFeedEnabledValue else {
            backdropView.clearOfficialMedia()
            return
        }
        if let urlStr = feed?.backgroundURL, !urlStr.isEmpty {
            if let local = model.cachedOfficialMediaURL(urlString: urlStr) {
                if !isInLowPowerMode {
                    backdropView.setOfficialPoster(urlKey: urlStr, fileURL: local)
                }
            } else {
                let targetGame = game
                model.fetchOfficialMedia(urlString: urlStr) { [weak self] fileURL in
                    guard let self, !self.isInLowPowerMode,
                          self.activeCustomGame() == nil,
                          self.model.selectedGame == targetGame,
                          AppPrefs.officialFeedEnabledValue,
                          let fileURL else { return }
                    self.backdropView.setOfficialPoster(urlKey: urlStr, fileURL: fileURL)
                }
            }
        } else {
            backdropView.clearOfficialPoster()
        }

        // 动态视频背景：仅当前台停在内置游戏主舞台且未开启低功耗模式时按需加载播放
        guard AppPrefs.officialVideoEnabledValue,
              !isInLowPowerMode,
              !pageGame.isHidden,
              let vidStr = feed?.videoURL, !vidStr.isEmpty else {
            backdropView.clearOfficialVideo()
            return
        }
        if let localVid = model.cachedOfficialVideoURL(urlString: vidStr) {
            backdropView.setOfficialVideo(urlKey: vidStr, fileURL: localVid)
            return
        }
        let targetGame = game
        model.fetchOfficialVideo(urlString: vidStr) { [weak self] fileURL in
            guard let self, !self.isInLowPowerMode,
                  !self.pageGame.isHidden,
                  self.activeCustomGame() == nil,
                  self.model.selectedGame == targetGame,
                  AppPrefs.officialFeedEnabledValue,
                  AppPrefs.officialVideoEnabledValue,
                  let fileURL else { return }
            self.backdropView.setOfficialVideo(urlKey: vidStr, fileURL: fileURL)
        }
    }

    private func refreshUI() {
        rebuildRailItemsIfNeeded()

        // 如果当前停在已删除的自定义游戏，退回默认游戏
        if case let .customGame(cid) = currentNav, !model.customGames.contains(where: { $0.id == cid }) {
            selectNav(.game(model.selectedGame))
            return
        }

        let g = model.selectedGame
        let info = model.selectedGameInfo
        let cfg = info.profile
        let customMap = Dictionary(uniqueKeysWithValues: model.customGames.map { ("custom:\($0.id)", $0) })

        // Sync Left Rail Icons
        for slot in railListView.items {
            if let gid = HoYoGameID(rawValue: slot.slotKey) {
                let gInfo = model.games[gid]
                let hasUpdate = AppPrefs.officialFeedEnabledValue && (model.updateAvailableVersion(for: gid) != nil)
                let color: NSColor
                let tip: String
                if hasUpdate {
                    color = HoYoStyle.warning
                    tip = "有新版本"
                } else if gInfo?.executablePath != nil {
                    color = HoYoStyle.success
                    tip = "已就绪"
                } else if gInfo?.prefixReady == true {
                    color = HoYoStyle.hoyoYellow
                    tip = "待下载游戏"
                } else {
                    color = HoYoStyle.textMuted
                    tip = "未安装"
                }
                slot.update(selected: currentNav == .game(gid), statusColor: color, tooltipSuffix: tip)
            } else if let c = customMap[slot.slotKey] {
                let exists = FileManager.default.fileExists(atPath: expandUserPath(c.exePath))
                let color = exists ? HoYoStyle.success : HoYoStyle.hoyoYellow
                let tip = exists ? "\(c.compatMode.title) · 已就绪" : "未找到程序"
                slot.update(selected: currentNav == .customGame(c.id), statusColor: color, tooltipSuffix: tip)
            }
        }
        railDeployBtn.update(selected: currentNav == .deploy, badgeColor: model.isRunning ? HoYoStyle.warning : nil)
        railConsoleBtn.update(selected: currentNav == .console, badgeColor: model.wineBusy ? HoYoStyle.warning : nil)

        // Page 1: Game Stage (Built-in OR Custom Game)
        let isGlobalEngine = AppPrefs.globalEngineSyncValue
        let activeKey = activeCustomGame().map { "custom-\($0.id)" } ?? g.rawValue
        let effectiveBackend: GraphicsBackend
        let useCrossover: Bool
        if isGlobalEngine {
            useCrossover = (AppPrefs.runtimeSourceValue == .crossover && model.crossoverAvailable)
            if useCrossover {
                effectiveBackend = model.crossoverD3DMetalAvailable ? .d3dmetal : .dxmt
            } else {
                effectiveBackend = (AppPrefs.defaultBackendValue == .wined3d) ? .wined3d : .dxmt
            }
            stageEngineRow.isHidden = true
            deployEngineHint.stringValue = ""
            deployEngineHint.isHidden = true
        } else {
            let perBackend = model.readBackendForGameKey(activeKey)
            effectiveBackend = perBackend
            useCrossover = (perBackend == .d3dmetal && model.crossoverAvailable)
            stageEngineRow.isHidden = false
            switch perBackend {
            case .d3dmetal where model.crossoverAvailable: stageEngineSeg.selectedSegment = 1
            case .wined3d: stageEngineSeg.selectedSegment = 2
            default: stageEngineSeg.selectedSegment = 0
            }
            stageEngineSeg.setEnabled(!model.isRunning, forSegment: 0)
            stageEngineSeg.setEnabled(model.crossoverAvailable && !model.isRunning, forSegment: 1)
            stageEngineSeg.setEnabled(!model.isRunning, forSegment: 2)
            deployEngineHint.stringValue = "当前为单游戏模式，此处仅设默认"
            deployEngineHint.isHidden = false
        }
        let shortRoot = model.installRootPath.replacingOccurrences(of: NSHomeDirectory(), with: "~")
        let engShort: String = {
            if useCrossover {
                return model.crossoverVersion.map { "CrossOver \($0)" } ?? "CrossOver"
            }
            if effectiveBackend == .wined3d { return "兼容" }
            return model.runtimeSummary.isEmpty ? "Wine" : model.runtimeSummary
        }()

        if let custom = activeCustomGame() {
            backdropView.setCustomPreset(custom.backdrop)
            officialFeedCard.update(feed: nil)
            if let cVer = model.detectLocalGameVersion(exePath: expandUserPath(custom.exePath)), !cVer.isEmpty {
                stageVersionPill.isHidden = false
                stageVersionPill.set(text: "v\(cVer)", fg: HoYoStyle.textPrimary, bg: NSColor.white.withAlphaComponent(0.14), border: NSColor.white.withAlphaComponent(0.20))
            } else {
                stageVersionPill.isHidden = true
            }
            stageEventBtn.isHidden = true
            activeFeatureLinkURL = nil
            stageUpdateBtn.isHidden = true

            stageIconView.image = loadCustomIcon(for: custom)
            let enText = custom.englishTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            stageEnglishPill.set(text: enText.isEmpty ? "CUSTOM GAME" : enText.uppercased(),
                                 fg: .white,
                                 bg: NSColor.white.withAlphaComponent(0.14),
                                 border: NSColor.white.withAlphaComponent(0.18))
            let exeExists = FileManager.default.fileExists(atPath: expandUserPath(custom.exePath))
            if exeExists {
                stageStatusPill.set(text: "● 已就绪", fg: .white, bg: HoYoStyle.success.withAlphaComponent(0.82))
            } else {
                stageStatusPill.set(text: "○ 找不到 .exe", fg: HoYoStyle.hoyoYellowText, bg: HoYoStyle.hoyoYellow.withAlphaComponent(0.90))
            }
            stageRiskPill.set(
                text: custom.compatMode.title,
                fg: NSColor(srgbRed: 0.78, green: 0.90, blue: 1.00, alpha: 1),
                bg: HoYoStyle.accentBlue.withAlphaComponent(0.22),
                border: HoYoStyle.accentBlue.withAlphaComponent(0.58)
            )
            stageTitleLabel.stringValue = custom.name
            stageTaglineLabel.stringValue = custom.tagline

            if model.isRunning {
                switch model.activeOperation {
                case .launch:  stagePlayBtn.title = "运行中"
                case .install: stagePlayBtn.title = "安装中…"
                default:       stagePlayBtn.title = "处理中…"
                }
                stageProgressSpinner.startAnimation(nil)
            } else {
                stageProgressSpinner.stopAnimation(nil)
                stagePlayBtn.title = (model.status != .ready) ? "先安装环境" : "开始游戏"
            }
            quickEnvSummary.stringValue = "\(custom.compatMode.title) · \(engShort)"
        } else {
            let feed = AppPrefs.officialFeedEnabledValue ? model.officialFeeds[g] : nil
            backdropView.setGame(g)
            syncOfficialPoster(for: g, feed: feed)
            officialFeedCard.update(feed: feed)

            stageIconView.image = g.loadOfficialIcon()
            stageEnglishPill.set(text: g.englishTitle, fg: .white, bg: NSColor.white.withAlphaComponent(0.14), border: NSColor.white.withAlphaComponent(0.18))
            if info.executablePath != nil {
                stageStatusPill.set(text: "● 已就绪", fg: .white, bg: HoYoStyle.success.withAlphaComponent(0.82))
            } else if info.prefixReady {
                stageStatusPill.set(text: "○ 待下载游戏", fg: HoYoStyle.hoyoYellowText, bg: HoYoStyle.hoyoYellow.withAlphaComponent(0.90))
            } else {
                stageStatusPill.set(text: "○ 未安装", fg: .white, bg: NSColor.white.withAlphaComponent(0.18))
            }

            // 官方版本检测 & 预下载徽章 + 一键调起官方启动器更新按钮
            let updateVer = AppPrefs.officialFeedEnabledValue ? model.updateAvailableVersion(for: g) : nil
            let preVer = AppPrefs.officialFeedEnabledValue ? model.preDownloadVersion(for: g) : nil
            if let updateVer {
                stageVersionPill.isHidden = false
                stageVersionPill.set(text: "新版本 \(updateVer)", fg: HoYoStyle.hoyoYellowText, bg: HoYoStyle.warning)
                stageUpdateBtn.title = "更新 \(updateVer)"
                stageUpdateBtn.isHidden = model.isRunning
                stageUpdateBtn.isEnabled = !model.isRunning
            } else if let preVer {
                stageVersionPill.isHidden = false
                stageVersionPill.set(text: "预下载 \(preVer)", fg: .white, bg: HoYoStyle.accentBlue.withAlphaComponent(0.85))
                stageUpdateBtn.title = "预下载 \(preVer)"
                stageUpdateBtn.isHidden = model.isRunning
                stageUpdateBtn.isEnabled = !model.isRunning
            } else if let ver = info.localGameVersion ?? feed?.latestVersion, !ver.isEmpty {
                stageVersionPill.isHidden = false
                stageVersionPill.set(text: "v\(ver)", fg: HoYoStyle.textPrimary, bg: NSColor.white.withAlphaComponent(0.14), border: NSColor.white.withAlphaComponent(0.20))
                stageUpdateBtn.isHidden = true
            } else {
                stageVersionPill.isHidden = true
                stageUpdateBtn.isHidden = true
            }

            if let link = feed?.featureLinkURL, !link.isEmpty {
                activeFeatureLinkURL = link
                stageEventBtn.isHidden = false
            } else {
                activeFeatureLinkURL = nil
                stageEventBtn.isHidden = true
            }

            stageRiskPill.set(
                text: "⚠ 反作弊风险自负",
                fg: NSColor(srgbRed: 1.00, green: 0.72, blue: 0.74, alpha: 1),
                bg: HoYoStyle.danger.withAlphaComponent(0.22),
                border: HoYoStyle.danger.withAlphaComponent(0.68)
            )
            stageTitleLabel.stringValue = g.displayName
            stageTaglineLabel.stringValue = g.tagline

            if model.isRunning {
                switch model.activeOperation {
                case .launch:  stagePlayBtn.title = "运行中"
                case .install: stagePlayBtn.title = "安装中…"
                default:       stagePlayBtn.title = "处理中…"
                }
                stageProgressSpinner.startAnimation(nil)
            } else {
                stageProgressSpinner.stopAnimation(nil)
                if model.status != .ready || !info.prefixReady {
                    stagePlayBtn.title = "安装并启动"
                } else if info.executablePath != nil {
                    stagePlayBtn.title = "开始游戏"
                } else {
                    stagePlayBtn.title = "打开启动器"
                }
            }
            quickEnvSummary.stringValue = "位置：\(shortRoot) · \(engShort)"
        }

        stagePlayBtn.isEnabled = !model.isRunning
        stageStopBtn.isHidden = !(model.wineBusy || model.activeOperation == .launch)
        stageMoreBtn.isEnabled = !model.isRunning

        perfRegionSeg.selectedSegment = 0
        perfRegionSeg.setEnabled(false, forSegment: 1)
        swMSync.toggle.state = cfg.msync ? .on : .off
        swRetina.toggle.state = cfg.retina ? .on : .off
        swMetalHUD.toggle.state = cfg.metalHUD ? .on : .off
        swMetalFX.toggle.state = cfg.metalFX ? .on : .off
        swMetalFX.toggle.isEnabled = (effectiveBackend != .wined3d)

        // Page 2: Deploy & Settings
        deployPhaseLabel.stringValue = model.phase
        if model.isRunning { deploySpinner.startAnimation(nil) } else { deploySpinner.stopAnimation(nil) }
        deployActionBtn.title = (model.status == .ready) ? "修复 / 更新" : "开始安装"
        deployActionBtn.isEnabled = !model.isRunning

        if window?.firstResponder != deployRootInput.field.currentEditor() {
            deployRootInput.stringValue = AppPrefs.installRootValue
        }
        let diskOK = (model.diskFormat == "APFS" || model.diskFormat == "HFS")
        deployDiskBadge.set(
            text: diskOK ? "✓ \(model.diskFormat)" : "⚠ 不支持 \(model.diskFormat)",
            fg: diskOK ? HoYoStyle.success : HoYoStyle.warning,
            bg: diskOK ? HoYoStyle.successSoft : HoYoStyle.warningSoft
        )

        if window?.firstResponder != deployExeInput.field.currentEditor() {
            deployExeInput.stringValue = AppPrefs.installerExePathValue
        }
        if model.hoyoPlayExe != nil {
            deployExeStatus.stringValue = "✓ 启动器已就绪"
        } else if !AppPrefs.installerExePathValue.isEmpty {
            deployExeStatus.stringValue = "✓ 已识别安装包，安装时自动解包"
        } else {
            deployExeStatus.stringValue = "默认使用内置启动器，也可手动选 .exe"
        }

        deployDesktopSwitch.toggle.state = AppPrefs.createDesktopShortcutsValue ? .on : .off
        let enabledSet = AppPrefs.enabledGamesValue
        for item in HoYoGameID.allCases {
            deployGameChecks[item]?.state = enabledSet.contains(item) ? .on : .off
            deployGameChecks[item]?.isEnabled = !model.isRunning && item.isSupported
        }

        let src = AppPrefs.runtimeSourceValue
        if src == .crossover && model.crossoverAvailable {
            deployEngineSeg.selectedSegment = 1
        } else if AppPrefs.defaultBackendValue == .wined3d {
            deployEngineSeg.selectedSegment = 2
        } else {
            deployEngineSeg.selectedSegment = 0
        }
        deployEngineSeg.setEnabled(!model.isRunning, forSegment: 0)
        deployEngineSeg.setEnabled(model.crossoverAvailable && !model.isRunning, forSegment: 1)
        deployEngineSeg.setEnabled(!model.isRunning, forSegment: 2)

        // Page 3: Console
        consoleCheckBtn.isEnabled = !model.isRunning && model.status != .notInstalled
        consoleDiagBtn.isEnabled = !model.isRunning && model.status != .notInstalled
        consoleUninstallBtn.isEnabled = !model.isRunning && model.status != .notInstalled
    }

    private func renderLogs(_ entries: [LogEntry]) {
        guard !isInLowPowerMode else {
            logsDirty = true
            return
        }
        if let last = entries.last?.text {
            deployConsolePreview.stringValue = String(last.prefix(96))
        }
        guard currentNav == .console else {
            logsDirty = true
            return
        }
        logsDirty = false
        let attr = NSMutableAttributedString()
        let font = NSFont.monospacedSystemFont(ofSize: 11.5, weight: .regular)
        for e in entries {
            let line = e.text
            let color: NSColor
            if line.hasPrefix("✓") { color = HoYoStyle.success }
            else if line.hasPrefix("✗") || line.contains("安装失败阶段：") { color = HoYoStyle.danger }
            else if line.hasPrefix("⚠") || line.hasPrefix("清理提醒：") { color = HoYoStyle.warning }
            else if line.hasPrefix("▸") || line.hasPrefix("━━") { color = HoYoStyle.hoyoYellow }
            else { color = HoYoStyle.textPrimary }
            attr.append(NSAttributedString(string: line + "\n", attributes: [.font: font, .foregroundColor: color]))
        }
        consoleTextView.textStorage?.setAttributedString(attr)
        consoleTextView.scrollToEndOfDocument(nil)
    }

    // MARK: - Actions

    @objc private func refreshTapped() {
        model.refreshEnvironmentAsync()
        model.refreshOfficialFeeds(force: true)
    }

    @objc private func stageFeatureLinkTapped() {
        if let str = activeFeatureLinkURL, let url = URL(string: str),
           url.scheme == "https" || url.scheme == "http" {
            NSWorkspace.shared.open(url)
        }
    }
    @objc private func backToGameTapped() { selectNav(lastStageNav) }
    @objc private func goDeployTapped() { selectNav(.deploy) }
    @objc private func goConsoleTapped() { selectNav(.console) }
    @objc private func openRootTapped() { model.openInstallRoot() }
    @objc private func openPrefixTapped() {
        if let custom = activeCustomGame() {
            let p = model.installRootPath + "/State/custom-\(custom.id)/prefix"
            if FileManager.default.fileExists(atPath: p) {
                NSWorkspace.shared.open(URL(fileURLWithPath: p))
            } else {
                showInfoSheet(title: "还没容器", message: "启动一次就自动建好了。")
            }
            return
        }
        model.openPrefixFolder(model.selectedGame)
    }
    @objc private func openLogsTapped() { model.openLogFolder() }
    @objc private func stageOpenDirTapped() {
        if let custom = activeCustomGame() {
            let p = expandUserPath(custom.exePath)
            let dir = (p as NSString).deletingLastPathComponent
            if !dir.isEmpty, FileManager.default.fileExists(atPath: dir) {
                NSWorkspace.shared.open(URL(fileURLWithPath: dir))
            } else {
                showInfoSheet(title: "找不到目录", message: "先重新选一下 .exe 路径。")
            }
            return
        }
        model.openGameFolder(model.selectedGame)
    }

    @objc private func stageStopTapped() {
        model.stopAllWineProcesses()
    }

    @objc private func stageSmartPrimaryTapped() {
        if let custom = activeCustomGame() {
            if model.status != .ready {
                selectNav(.console)
                model.installOrUpdate()
                return
            }
            let exe = expandUserPath(custom.exePath)
            guard !exe.isEmpty, FileManager.default.fileExists(atPath: exe) else {
                showHiddenGeekSheet(initialTab: 1, editingCustomId: custom.id)
                return
            }
            model.launchCustomGame(custom)
            return
        }
        model.smartPrimaryAction(for: model.selectedGame)
        if model.status != .ready || !model.selectedGameInfo.prefixReady {
            selectNav(.console)
        }
    }

    @objc private func stageMoreMenuTapped(_ sender: NSButton) {
        let menu = NSMenu()
        if activeCustomGame() != nil {
            let items: [(String, Selector)] = [
                ("编辑…", #selector(editActiveCustomGameTapped)),
                ("游戏目录", #selector(stageOpenDirTapped)),
                ("容器目录", #selector(openPrefixTapped)),
                ("隐藏设置…", #selector(openHiddenMenuFromMoreTapped)),
                ("检查环境", #selector(runCheckTapped))
            ]
            for (idx, item) in items.enumerated() {
                if idx == 3 { menu.addItem(NSMenuItem.separator()) }
                let mi = NSMenuItem(title: item.0, action: item.1, keyEquivalent: "")
                mi.target = self
                menu.addItem(mi)
            }
        } else {
            let items: [(String, Selector)] = [
                ("打开启动器", #selector(stageLauncherTapped)),
                ("导入已有游戏…", #selector(stageLinkGameTapped)),
                ("生成桌面图标", #selector(createShortcutsTapped)),
                ("游戏目录", #selector(stageOpenDirTapped)),
                ("Wine 容器目录", #selector(openPrefixTapped)),
                ("安装目录", #selector(openRootTapped)),
                ("检查环境", #selector(runCheckTapped))
            ]
            for (idx, item) in items.enumerated() {
                if idx == 3 || idx == 6 { menu.addItem(NSMenuItem.separator()) }
                let mi = NSMenuItem(title: item.0, action: item.1, keyEquivalent: "")
                mi.target = self
                menu.addItem(mi)
            }
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 6), in: sender)
    }

    @objc private func editActiveCustomGameTapped() {
        if let custom = activeCustomGame() {
            showHiddenGeekSheet(initialTab: 1, editingCustomId: custom.id)
        }
    }

    @objc private func openHiddenMenuFromMoreTapped() {
        showHiddenGeekSheet(initialTab: 0)
    }

    @objc private func stageLauncherTapped() {
        model.launchMode("Launcher")
    }

    @objc private func stageLinkGameTapped() {
        let g = model.selectedGame
        let panel = NSOpenPanel()
        panel.canChooseFiles = false; panel.canChooseDirectories = true
        panel.prompt = "选择"
        panel.message = "选择《\(g.displayName)》的游戏目录（含主程序 .exe）"
        if panel.runModal() == .OK, let u = panel.url {
            model.linkExistingGameFolder(u, for: g)
        }
    }

    @objc private func createShortcutsTapped() {
        let warns = model.createDesktopShortcuts()
        if warns.isEmpty {
            showInfoSheet(title: "已生成桌面图标", message: "快捷图标已放到桌面。")
        } else {
            showInfoSheet(title: "部分图标未生成", message: warns.joined(separator: "\n"))
        }
    }

    @objc private func stageEngineSegChanged() {
        let targetBackend: GraphicsBackend
        switch stageEngineSeg.selectedSegment {
        case 1 where model.crossoverAvailable: targetBackend = .d3dmetal
        case 2: targetBackend = .wined3d
        default: targetBackend = .dxmt
        }
        if let custom = activeCustomGame() {
            model.saveSingleGameBackend(gameKey: "custom-\(custom.id)", displayName: custom.name, backend: targetBackend)
        } else {
            let g = model.selectedGame
            model.saveSingleGameBackend(gameKey: g.rawValue, displayName: g.displayName, backend: targetBackend)
        }
        quickSavedHint.stringValue = "✓ 已保存"
        quickSavedHint.textColor = HoYoStyle.success
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4, execute: { [weak self] in
            self?.quickSavedHint?.stringValue = "自动保存"
            self?.quickSavedHint?.textColor = HoYoStyle.textMuted
        })
        refreshUI()
    }

    @objc private func perfControlChanged() {
        guard activeCustomGame() == nil else { return }
        var cfg = model.selectedGameInfo.profile
        cfg.region = .cn
        if AppPrefs.globalEngineSyncValue {
            let useCrossover = (AppPrefs.runtimeSourceValue == .crossover && model.crossoverAvailable)
            cfg.backend = useCrossover
                ? (model.crossoverD3DMetalAvailable ? .d3dmetal : .dxmt)
                : (AppPrefs.defaultBackendValue == .wined3d ? .wined3d : .dxmt)
        }
        cfg.msync = (swMSync.toggle.state == .on)
        cfg.retina = (swRetina.toggle.state == .on)
        cfg.metalHUD = (swMetalHUD.toggle.state == .on)
        cfg.metalFX = (swMetalFX.toggle.state == .on)
        model.saveGameProfile(cfg)
        quickSavedHint.stringValue = "✓ 已保存"
        quickSavedHint.textColor = HoYoStyle.success
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4, execute: { [weak self] in
            self?.quickSavedHint?.stringValue = "自动保存"
            self?.quickSavedHint?.textColor = HoYoStyle.textMuted
        })
        refreshUI()
    }

    @objc private func deployDesktopToggleChanged() {
        AppPrefs.createDesktopShortcutsValue = (deployDesktopSwitch.toggle.state == .on)
    }

    @objc private func pickRootTapped() {
        let p = NSOpenPanel()
        p.canChooseFiles = false; p.canChooseDirectories = true; p.canCreateDirectories = true
        p.prompt = "选择"
        p.message = "选择存放目录（需 APFS 或 HFS+ 磁盘）"
        if FileManager.default.fileExists(atPath: model.installRootPath) { p.directoryURL = URL(fileURLWithPath: model.installRootPath) }
        if p.runModal() == .OK, let u = p.url {
            AppPrefs.installRootValue = u.path
            model.refreshEnvironmentAsync()
            refreshUI()
        }
    }

    @objc private func pickExeTapped() {
        let p = NSOpenPanel()
        p.canChooseFiles = true; p.canChooseDirectories = false
        p.prompt = "选择"
        p.message = "选择官方启动器安装包 (.exe)"
        if p.runModal() == .OK, let u = p.url {
            guard u.pathExtension.lowercased() == "exe" else {
                showInfoSheet(title: "格式不对", message: "请选择 .exe 安装包。")
                return
            }
            AppPrefs.installerExePathValue = u.path
            refreshUI()
        }
    }

    @objc private func deployGameCheckChanged(_ sender: HoYoCheckBox) {
        var set = AppPrefs.enabledGamesValue
        let g = HoYoGameID.allCases[max(0, min(sender.tag, HoYoGameID.allCases.count - 1))]
        if sender.state == .on { set.insert(g) }
        else if set.count > 1 { set.remove(g) }
        else { sender.state = .on }
        AppPrefs.enabledGamesValue = set
        refreshUI()
    }

    @objc private func deployEngineSegChanged() {
        switch deployEngineSeg.selectedSegment {
        case 1 where model.crossoverAvailable:
            model.applyRuntimeSourceSelection(.crossover)
        case 2:
            model.applyRuntimeSourceSelection(.opensource, backendOverride: .wined3d)
        default:
            model.applyRuntimeSourceSelection(.opensource, backendOverride: .dxmt)
        }
        refreshUI()
    }

    @objc private func startInstallTapped() {
        AppPrefs.installRootValue = deployRootInput.stringValue
        AppPrefs.installerExePathValue = deployExeInput.stringValue
        selectNav(.console)
        model.installOrUpdate()
    }

    @objc private func runCheckTapped() { selectNav(.console); model.runCheck() }
    @objc private func runDiagnoseTapped() { selectNav(.console); model.runDiagnose() }

    @objc private func copyLogsTapped() {
        let t = model.logTextForCopy
        guard !t.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(t, forType: .string)
        consoleCopyBtn.title = "已复制"
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4, execute: { [weak self] in
            self?.consoleCopyBtn?.title = "复制"
        })
    }

    @objc private func clearLogsTapped() { model.clearLogs() }

    // MARK: - Modal Overlay Sheets

    private func presentSheet(content: NSView, width: CGFloat) {
        dismissSheet()
        guard let host = window?.contentView else { return }
        let scrim = NSView()
        scrim.translatesAutoresizingMaskIntoConstraints = false
        scrim.wantsLayer = true
        scrim.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.58).cgColor
        host.addSubview(scrim)

        let card = GlassCard(cornerRadius: 18, fill: HoYoStyle.glassPanel)
        card.addSubview(content)
        host.addSubview(card)
        NSLayoutConstraint.activate([
            scrim.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            scrim.trailingAnchor.constraint(equalTo: host.trailingAnchor),
            scrim.topAnchor.constraint(equalTo: host.topAnchor),
            scrim.bottomAnchor.constraint(equalTo: host.bottomAnchor),

            card.widthAnchor.constraint(equalToConstant: width),
            card.centerXAnchor.constraint(equalTo: host.centerXAnchor),
            card.centerYAnchor.constraint(equalTo: host.centerYAnchor),
            content.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 24),
            content.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -24),
            content.topAnchor.constraint(equalTo: card.topAnchor, constant: 22),
            content.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -22)
        ])
        overlayScrim = scrim; overlayCard = card
        overlayKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] ev in
            if ev.keyCode == 53 { self?.dismissSheet(); return nil }
            return ev
        }
    }

    @objc private func dismissSheet() {
        if let m = overlayKeyMonitor { NSEvent.removeMonitor(m) }
        overlayKeyMonitor = nil
        stopQATypewriter()
        qaActiveCard = nil
        qaActiveAnswerChars = []
        qaSearchInput = nil
        qaResultsScroll = nil
        qaResultsStack = nil
        qaCountLabel = nil
        overlayScrim?.removeFromSuperview(); overlayScrim = nil
        overlayCard?.removeFromSuperview(); overlayCard = nil
    }

    // MARK: - Top-Right Lightbulb Keyword Q&A Sheet

    private func showHelpQASheet() {
        let sheetWidth: CGFloat = 620
        let innerWidth: CGFloat = sheetWidth - 48

        let icon = NSImageView()
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.image = NSImage(systemSymbolName: "lightbulb.fill", accessibilityDescription: "常见问题")?
            .withSymbolConfiguration(.init(pointSize: 16, weight: .semibold))
        icon.contentTintColor = HoYoStyle.hoyoYellow

        let title = makeLabel("常见问题", size: 17, weight: .bold, color: HoYoStyle.textPrimary)
        let countLbl = makeLabel("", size: 11.5, weight: .medium, color: HoYoStyle.textMuted)

        let closeBtn = HoYoButton(title: "关闭", style: .ghost, target: self, action: #selector(dismissSheet))
        closeBtn.fontSize = 12; closeBtn.padX = 10
        let headSp = NSView(); headSp.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let header = hStack([icon, title, countLbl, headSp, closeBtn], spacing: 8)

        let search = HoYoInput(placeholder: "输入关键字，如 白屏 / 鼠标 / 星铁 / 画质 / 下载慢")
        search.field.delegate = self
        search.field.target = self
        search.field.action = #selector(qaSearchSubmitted)

        // Quick hot-keyword strip
        var tagBtns: [NSView] = []
        for (idx, tag) in HoYoHelpQADatabase.hotTags.enumerated() {
            let b = HoYoButton(title: tag, style: .glass, target: self, action: #selector(qaHotTagTapped(_:)))
            b.tag = idx
            b.fontSize = 11.5; b.padX = 9; b.radius = 8
            b.heightAnchor.constraint(equalToConstant: 24).isActive = true
            tagBtns.append(b)
        }
        let tagRow1 = hStack(Array(tagBtns.prefix(5)), spacing: 6)
        let tagRow2 = hStack(Array(tagBtns.dropFirst(5)), spacing: 6)
        let tagsWrap = vStack([tagRow1, tagRow2], spacing: 6)

        let scroll = NSScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.hasVerticalScroller = true
        scroll.borderType = .noBorder
        scroll.drawsBackground = false
        scroll.isHidden = true
        scroll.heightAnchor.constraint(equalToConstant: 360).isActive = true

        let docView = FlippedQAView()
        docView.translatesAutoresizingMaskIntoConstraints = false

        let resultsStack = vStack([], spacing: 9)
        docView.addSubview(resultsStack)
        scroll.documentView = docView

        NSLayoutConstraint.activate([
            docView.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor),
            resultsStack.leadingAnchor.constraint(equalTo: docView.leadingAnchor),
            resultsStack.trailingAnchor.constraint(equalTo: docView.trailingAnchor, constant: -6),
            resultsStack.topAnchor.constraint(equalTo: docView.topAnchor, constant: 2),
            resultsStack.bottomAnchor.constraint(equalTo: docView.bottomAnchor, constant: -6)
        ])

        let col = vStack([header, search, tagsWrap, scroll], spacing: 11)
        for v in [header, search, tagsWrap, scroll] {
            v.widthAnchor.constraint(equalToConstant: innerWidth).isActive = true
        }

        // 必须先 presentSheet（内部会 dismissSheet 清理旧引用），再绑定新控件引用！
        presentSheet(content: col, width: sheetWidth)
        qaCountLabel = countLbl
        qaSearchInput = search
        qaResultsScroll = scroll
        qaResultsStack = resultsStack
        refreshQAResults(query: "")
        DispatchQueue.main.async { [weak self] in
            self?.window?.makeFirstResponder(search.field)
        }
    }

    @objc private func qaSearchSubmitted() {
        refreshQAResults(query: qaSearchInput?.stringValue ?? "")
    }

    private func stopQATypewriter(completeCurrent: Bool = false) {
        qaTypewriterTimer?.invalidate()
        qaTypewriterTimer = nil
        if completeCurrent, let card = qaActiveCard, !qaActiveAnswerChars.isEmpty {
            card.setAnswerText(String(qaActiveAnswerChars))
            qaActiveTypedIndex = qaActiveAnswerChars.count
            card.enclosingScrollView?.documentView?.layoutSubtreeIfNeeded()
        }
    }

    private func handleQACardTapped(_ card: HoYoQACardView) {
        if qaActiveCard === card {
            if qaTypewriterTimer != nil {
                stopQATypewriter(completeCurrent: true)
            } else {
                card.setExpanded(false)
                qaActiveCard = nil
                qaActiveAnswerChars = []
                qaActiveTypedIndex = 0
                card.enclosingScrollView?.documentView?.layoutSubtreeIfNeeded()
            }
            return
        }
        stopQATypewriter()
        qaActiveCard?.setExpanded(false)
        qaActiveCard = card
        qaActiveAnswerChars = Array(card.entry.answer)
        qaActiveTypedIndex = 0
        card.setExpanded(true, answerText: "▍")
        card.enclosingScrollView?.documentView?.layoutSubtreeIfNeeded()

        let step = qaActiveAnswerChars.count > 90 ? 2 : 1
        let timer = Timer(timeInterval: 0.016, repeats: true) { [weak self] t in
            guard let self, let active = self.qaActiveCard else {
                t.invalidate()
                return
            }
            let nextIdx = min(self.qaActiveTypedIndex + step, self.qaActiveAnswerChars.count)
            self.qaActiveTypedIndex = nextIdx
            if nextIdx >= self.qaActiveAnswerChars.count {
                active.setAnswerText(String(self.qaActiveAnswerChars))
                self.stopQATypewriter()
            } else {
                let slice = String(self.qaActiveAnswerChars[0..<nextIdx])
                active.setAnswerText(slice + "▍")
            }
            active.enclosingScrollView?.documentView?.layoutSubtreeIfNeeded()
        }
        qaTypewriterTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func refreshQAResults(query: String) {
        guard let stack = qaResultsStack else { return }
        stopQATypewriter()
        qaActiveCard = nil
        qaActiveAnswerChars = []
        qaActiveTypedIndex = 0
        for v in stack.arrangedSubviews {
            stack.removeArrangedSubview(v)
            v.removeFromSuperview()
        }
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            qaCountLabel?.stringValue = ""
            qaResultsScroll?.isHidden = true
            return
        }
        qaResultsScroll?.isHidden = false

        let matches = HoYoHelpQADatabase.search(trimmed)
        qaCountLabel?.stringValue = matches.isEmpty ? "0 条" : "找到 \(matches.count) 条"

        if matches.isEmpty {
            let emptyCard = GlassCard(cornerRadius: 12, fill: HoYoStyle.glassField)
            let lbl = makeWrapLabel("没搜到相关条目，换个短词试试，比如：白屏、鼠标、闪退、星铁、下载慢、更新。", size: 12.5, color: HoYoStyle.textSecondary)
            emptyCard.addSubview(lbl)
            NSLayoutConstraint.activate([
                lbl.leadingAnchor.constraint(equalTo: emptyCard.leadingAnchor, constant: 14),
                lbl.trailingAnchor.constraint(equalTo: emptyCard.trailingAnchor, constant: -14),
                lbl.topAnchor.constraint(equalTo: emptyCard.topAnchor, constant: 14),
                lbl.bottomAnchor.constraint(equalTo: emptyCard.bottomAnchor, constant: -14)
            ])
            stack.addArrangedSubview(emptyCard)
            emptyCard.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
            return
        }

        for item in matches {
            let card = HoYoQACardView(entry: item)
            card.onSelect = { [weak self] tapped in
                self?.handleQACardTapped(tapped)
            }
            stack.addArrangedSubview(card)
            card.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
    }

    @objc private func qaHotTagTapped(_ sender: NSButton) {
        let tags = HoYoHelpQADatabase.hotTags
        guard sender.tag >= 0, sender.tag < tags.count else { return }
        let tag = tags[sender.tag]
        qaSearchInput?.stringValue = tag
        refreshQAResults(query: tag)
    }

    func controlTextDidChange(_ obj: Notification) {
        guard let tf = obj.object as? NSTextField, tf === qaSearchInput?.field else { return }
        refreshQAResults(query: tf.stringValue)
    }

    private func showInfoSheet(title: String, message: String) {
        let t = makeLabel(title, size: 17, weight: .bold, color: HoYoStyle.textPrimary)
        let msg = makeWrapLabel(message, size: 12.5, color: HoYoStyle.textSecondary)
        msg.widthAnchor.constraint(equalToConstant: 420).isActive = true
        let ok = HoYoButton(title: "知道了", style: .hoyoPrimary, target: self, action: #selector(dismissSheet))
        ok.heightAnchor.constraint(equalToConstant: 34).isActive = true; ok.radius = 10
        let sp = NSView(); sp.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let row = hStack([sp, ok])
        let col = vStack([t, msg, row], spacing: 14)
        row.widthAnchor.constraint(equalTo: msg.widthAnchor).isActive = true
        presentSheet(content: col, width: 468)
    }

    @objc private func showUninstallSheet() {
        let t = makeLabel("卸载环境？", size: 17, weight: .bold, color: HoYoStyle.textPrimary)
        let msg = makeWrapLabel("只移除运行环境和图标，已下载的游戏和启动器会保留。", size: 12.5, color: HoYoStyle.textSecondary)
        msg.widthAnchor.constraint(equalToConstant: 430).isActive = true
        let purge = HoYoCheckBox(title: "同时清空配置和缓存")
        uninstallPurgeCheck = purge
        let cancel = HoYoButton(title: "取消", style: .glass, target: self, action: #selector(dismissSheet))
        cancel.heightAnchor.constraint(equalToConstant: 34).isActive = true; cancel.radius = 10
        let confirm = HoYoButton(title: "卸载", style: .danger, target: self, action: #selector(confirmUninstallTapped))
        confirm.heightAnchor.constraint(equalToConstant: 34).isActive = true; confirm.radius = 10
        let sp = NSView(); sp.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let row = hStack([sp, cancel, confirm], spacing: 10)
        let col = vStack([t, msg, purge, row], spacing: 12)
        row.widthAnchor.constraint(equalTo: msg.widthAnchor).isActive = true
        presentSheet(content: col, width: 478)
    }

    @objc private func confirmUninstallTapped() {
        let purge = (uninstallPurgeCheck?.state == .on)
        dismissSheet()
        selectNav(.console)
        model.runUninstall(purgeState: purge)
    }

    @objc private func showAdvancedSheet() {
        let t = makeLabel("自定义组件包", size: 17, weight: .bold, color: HoYoStyle.textPrimary)
        let hint = makeWrapLabel("留空使用内置运行库，仅换版本测试时填写。", size: 12, color: HoYoStyle.textSecondary)
        hint.widthAnchor.constraint(equalToConstant: 460).isActive = true

        let f1 = HoYoInput(placeholder: "完整运行库包 (.tar.xz)")
        f1.stringValue = AppPrefs.offlineRuntimeArchiveValue
        let f2 = HoYoInput(placeholder: "Wine 包 (.tar.xz)")
        f2.stringValue = AppPrefs.offlineWineArchiveValue
        let f3 = HoYoInput(placeholder: "DXMT 包 (.tar.gz)")
        f3.stringValue = AppPrefs.offlineDXMTArchiveValue
        overlayRuntimeInput = f1; overlayWineInput = f2; overlayDXMTInput = f3

        let cancel = HoYoButton(title: "取消", style: .glass, target: self, action: #selector(dismissSheet))
        cancel.heightAnchor.constraint(equalToConstant: 34).isActive = true; cancel.radius = 10
        let save = HoYoButton(title: "保存", style: .hoyoPrimary, target: self, action: #selector(saveAdvancedTapped))
        save.heightAnchor.constraint(equalToConstant: 34).isActive = true; save.radius = 10
        let sp = NSView(); sp.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let row = hStack([sp, cancel, save], spacing: 10)
        let col = vStack([t, hint, f1, f2, f3, row], spacing: 10)
        for v in [f1, f2, f3, row] { v.widthAnchor.constraint(equalTo: hint.widthAnchor).isActive = true }
        presentSheet(content: col, width: 508)
    }

    @objc private func saveAdvancedTapped() {
        AppPrefs.offlineRuntimeArchiveValue = overlayRuntimeInput?.stringValue ?? ""
        AppPrefs.offlineWineArchiveValue = overlayWineInput?.stringValue ?? ""
        AppPrefs.offlineDXMTArchiveValue = overlayDXMTInput?.stringValue ?? ""
        dismissSheet()
        model.refreshEnvironmentAsync()
    }

    // MARK: - Hidden Geek Menu (Sparkle 3-Tap Easter Egg)

    private func showHiddenGeekSheet(initialTab: Int = 0, editingCustomId: String? = nil) {
        let sheetWidth: CGFloat = 576
        let innerWidth: CGFloat = sheetWidth - 48

        let title = makeLabel("隐藏设置", size: 17, weight: .bold, color: HoYoStyle.hoyoYellow)
        let tabSeg = HoYoSegmentedControl(labels: ["参数", "游戏"], target: self, action: #selector(geekTabChanged))
        tabSeg.selectedSegment = initialTab
        geekTabSeg = tabSeg

        let closeX = HoYoButton(title: "关闭", style: .ghost, target: self, action: #selector(dismissSheet))
        closeX.fontSize = 12; closeX.padX = 10
        let headSp = NSView(); headSp.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let header = hStack([title, headSp, tabSeg, closeX], spacing: 10)

        let div = NSView()
        div.translatesAutoresizingMaskIntoConstraints = false
        div.wantsLayer = true
        div.layer?.backgroundColor = HoYoStyle.glassBorderSoft.cgColor
        div.heightAnchor.constraint(equalToConstant: 1).isActive = true

        // --- Tab 0: Parameters & Wine Tools ---
        let scopeNote = makeLabel("运行参数仅对自定义游戏生效", size: 11.5, weight: .medium, color: HoYoStyle.textMuted)
        let cfg = model.hiddenGeekConfig
        let msyncInput = HoYoInput(placeholder: "256")
        msyncInput.stringValue = String(cfg.msyncQLimit)
        let fpsInput = HoYoInput(placeholder: "120")
        fpsInput.stringValue = String(cfg.dxmtMaxFPS)
        let dbgInput = HoYoInput(placeholder: "-all")
        dbgInput.stringValue = cfg.wineDebugChannel

        let msyncCol = vStack([makeLabel("MSync 队列", size: 11.5, weight: .semibold, color: HoYoStyle.textSecondary), msyncInput], spacing: 4)
        let fpsCol = vStack([makeLabel("帧率上限", size: 11.5, weight: .semibold, color: HoYoStyle.textSecondary), fpsInput], spacing: 4)
        let dbgCol = vStack([makeLabel("WINEDEBUG", size: 11.5, weight: .semibold, color: HoYoStyle.textSecondary), dbgInput], spacing: 4)
        let rowNums = hStack([msyncCol, fpsCol, dbgCol], spacing: 10, align: .top)
        rowNums.distribution = .fillEqually

        let globalEngCheck = HoYoCheckBox(title: "全局同步引擎")
        globalEngCheck.font = NSFont.systemFont(ofSize: 12.5, weight: .medium)
        globalEngCheck.state = AppPrefs.globalEngineSyncValue ? .on : .off

        let zfCheck = HoYoCheckBox(title: "内置浏览器用软渲染")
        zfCheck.font = NSFont.systemFont(ofSize: 12.5, weight: .medium)
        zfCheck.state = cfg.zfBrowserSoftware ? .on : .off

        let feedCheck = HoYoCheckBox(title: "官方海报与公告")
        feedCheck.font = NSFont.systemFont(ofSize: 12.5, weight: .medium)
        feedCheck.state = AppPrefs.officialFeedEnabledValue ? .on : .off

        let videoCheck = HoYoCheckBox(title: "动态视频背景")
        videoCheck.font = NSFont.systemFont(ofSize: 12.5, weight: .medium)
        videoCheck.state = AppPrefs.officialVideoEnabledValue ? .on : .off
        globalEngCheck.widthAnchor.constraint(greaterThanOrEqualToConstant: 148).isActive = true
        feedCheck.widthAnchor.constraint(greaterThanOrEqualToConstant: 148).isActive = true
        let spRow1 = NSView(); spRow1.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let spRow2 = NSView(); spRow2.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let checksRow1 = hStack([globalEngCheck, zfCheck, spRow1], spacing: 18)
        let checksRow2 = hStack([feedCheck, videoCheck, spRow2], spacing: 18)
        let checksCol = vStack([checksRow1, checksRow2], spacing: 8)
        checksRow1.widthAnchor.constraint(equalToConstant: innerWidth).isActive = true
        checksRow2.widthAnchor.constraint(equalToConstant: innerWidth).isActive = true

        let gArgsInput = HoYoInput(placeholder: "自定义游戏通用启动参数")
        gArgsInput.stringValue = cfg.globalExtraArgs

        let envLabel = makeLabel("环境变量（每行 KEY=VALUE）", size: 11.5, weight: .semibold, color: HoYoStyle.textSecondary)
        let envScroll = NSScrollView()
        envScroll.translatesAutoresizingMaskIntoConstraints = false
        envScroll.hasVerticalScroller = true
        envScroll.borderType = .noBorder
        envScroll.drawsBackground = true
        envScroll.backgroundColor = HoYoStyle.glassField
        envScroll.wantsLayer = true
        envScroll.layer?.cornerRadius = 10
        envScroll.layer?.borderWidth = 1
        envScroll.layer?.borderColor = HoYoStyle.glassBorder.cgColor
        envScroll.heightAnchor.constraint(equalToConstant: 82).isActive = true

        let envTV = NSTextView()
        envTV.isEditable = true
        envTV.isSelectable = true
        envTV.isRichText = false
        envTV.drawsBackground = false
        envTV.textContainerInset = NSSize(width: 8, height: 6)
        envTV.font = NSFont.monospacedSystemFont(ofSize: 11.5, weight: .regular)
        envTV.textColor = HoYoStyle.textPrimary
        envTV.insertionPointColor = HoYoStyle.hoyoYellow
        envTV.isVerticallyResizable = true
        envTV.isHorizontallyResizable = false
        envTV.autoresizingMask = [.width]
        envTV.textContainer?.widthTracksTextView = true
        envTV.string = cfg.customEnvText
        envScroll.documentView = envTV

        let toolWinecfg = HoYoButton(title: "winecfg", style: .glass, target: self, action: #selector(geekRunWinecfgTapped))
        let toolRegedit = HoYoButton(title: "regedit", style: .glass, target: self, action: #selector(geekRunRegeditTapped))
        let toolTerm = HoYoButton(title: "Wine 终端", style: .glass, target: self, action: #selector(geekOpenTerminalTapped))
        let toolClear = HoYoButton(title: "清缓存", style: .glass, target: self, action: #selector(geekClearCacheTapped))
        for b in [toolWinecfg, toolRegedit, toolTerm, toolClear] {
            b.heightAnchor.constraint(equalToConstant: 32).isActive = true
            b.fontSize = 12; b.padX = 11; b.radius = 9
        }
        let toolsRow = hStack([makeLabel("工具", size: 11.5, weight: .semibold, color: HoYoStyle.textSecondary), toolWinecfg, toolRegedit, toolTerm, toolClear], spacing: 8)

        let resetBtn = HoYoButton(title: "重置", style: .ghost, target: self, action: #selector(geekResetParamsTapped))
        resetBtn.fontSize = 12; resetBtn.padX = 8
        let pCancel = HoYoButton(title: "取消", style: .glass, target: self, action: #selector(dismissSheet))
        pCancel.heightAnchor.constraint(equalToConstant: 34).isActive = true; pCancel.radius = 10
        let pSave = HoYoButton(title: "保存", style: .hoyoPrimary, target: self, action: #selector(geekSaveParamsTapped))
        pSave.heightAnchor.constraint(equalToConstant: 34).isActive = true; pSave.radius = 10
        let pSp = NSView(); pSp.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let pFooter = hStack([resetBtn, pSp, pCancel, pSave], spacing: 10)

        let paramsCol = vStack([scopeNote, rowNums, checksCol, gArgsInput, envLabel, envScroll, toolsRow, pFooter], spacing: 10)
        for v in [rowNums, gArgsInput, envScroll, toolsRow, pFooter] {
            v.widthAnchor.constraint(equalToConstant: innerWidth).isActive = true
        }
        msyncInput.widthAnchor.constraint(equalTo: msyncCol.widthAnchor).isActive = true
        fpsInput.widthAnchor.constraint(equalTo: fpsCol.widthAnchor).isActive = true
        dbgInput.widthAnchor.constraint(equalTo: dbgCol.widthAnchor).isActive = true

        geekMsyncInput = msyncInput
        geekFpsInput = fpsInput
        geekDebugInput = dbgInput
        geekGlobalEngineCheck = globalEngCheck
        geekZfSwCheck = zfCheck
        geekFeedCheck = feedCheck
        geekVideoCheck = videoCheck
        geekGlobalArgsInput = gArgsInput
        geekEnvTextView = envTV
        geekTabParamsView = paramsCol

        // --- Tab 1: Custom Games (placed below 星布谷地) ---
        let popup = NSPopUpButton(frame: .zero, pullsDown: false)
        popup.translatesAutoresizingMaskIntoConstraints = false
        popup.target = self
        popup.action = #selector(geekCustomSelectionChanged)
        let newBtn = HoYoButton(title: "+ 新建", style: .glass, target: self, action: #selector(geekCustomNewTapped))
        newBtn.heightAnchor.constraint(equalToConstant: 30).isActive = true; newBtn.fontSize = 12; newBtn.padX = 12; newBtn.radius = 9
        let pickRow = hStack([makeLabel("项目", size: 12, weight: .semibold, color: HoYoStyle.textSecondary), popup, newBtn], spacing: 8)

        let nameInput = HoYoInput(placeholder: "名称")
        let enInput = HoYoInput(placeholder: "英文名")
        let nameRow = hStack([nameInput, enInput], spacing: 10)
        nameRow.distribution = .fillEqually

        let tagInput = HoYoInput(placeholder: "简介")

        let exeInput = HoYoInput(placeholder: ".exe 路径")
        let pickExeBtn = HoYoButton(title: "选择…", style: .glass, target: self, action: #selector(geekPickCustomExeTapped))
        pickExeBtn.heightAnchor.constraint(equalToConstant: 34).isActive = true; pickExeBtn.fontSize = 12; pickExeBtn.padX = 12; pickExeBtn.radius = 9
        let exeRow = hStack([exeInput, pickExeBtn], spacing: 8)

        let iconInput = HoYoInput(placeholder: "图标路径")
        let pickIconBtn = HoYoButton(title: "选择…", style: .glass, target: self, action: #selector(geekPickCustomIconTapped))
        pickIconBtn.heightAnchor.constraint(equalToConstant: 34).isActive = true; pickIconBtn.fontSize = 12; pickIconBtn.padX = 12; pickIconBtn.radius = 9
        let iconRow = hStack([iconInput, pickIconBtn], spacing: 8)

        let bgSeg = HoYoSegmentedControl(labels: CustomBackdropPreset.allCases.map(\.title))
        bgSeg.selectedSegment = 0
        let bgRow = hStack([makeLabel("背景", size: 12, weight: .semibold, color: HoYoStyle.textSecondary), bgSeg], spacing: 12)

        let compatSeg = HoYoSegmentedControl(labels: CustomCompatMode.allCases.map(\.title))
        compatSeg.selectedSegment = 1
        let compatRow = hStack([makeLabel("兼容", size: 12, weight: .semibold, color: HoYoStyle.textSecondary), compatSeg], spacing: 12)

        let skinCheck = HoYoCheckBox(title: "禁用 GPU 蒙皮")
        skinCheck.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        let timeoutCheck = HoYoCheckBox(title: "超时修复")
        timeoutCheck.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        let flagsRow = hStack([skinCheck, timeoutCheck], spacing: 16)

        let cArgsInput = HoYoInput(placeholder: "启动参数")

        let delBtn = HoYoButton(title: "删除", style: .danger, target: self, action: #selector(geekDeleteCustomTapped))
        delBtn.heightAnchor.constraint(equalToConstant: 34).isActive = true; delBtn.radius = 10
        let cCancel = HoYoButton(title: "取消", style: .glass, target: self, action: #selector(dismissSheet))
        cCancel.heightAnchor.constraint(equalToConstant: 34).isActive = true; cCancel.radius = 10
        let cSave = HoYoButton(title: "保存", style: .hoyoPrimary, target: self, action: #selector(geekSaveCustomTapped))
        cSave.heightAnchor.constraint(equalToConstant: 34).isActive = true; cSave.radius = 10
        let cSp = NSView(); cSp.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let cFooter = hStack([delBtn, cSp, cCancel, cSave], spacing: 10)

        let customCol = vStack([pickRow, nameRow, tagInput, exeRow, iconRow, bgRow, compatRow, flagsRow, cArgsInput, cFooter], spacing: 10)
        for v in [pickRow, nameRow, tagInput, exeRow, iconRow, cArgsInput, cFooter] {
            v.widthAnchor.constraint(equalToConstant: innerWidth).isActive = true
        }

        geekCustomPopup = popup
        geekCustomNameInput = nameInput
        geekCustomEnInput = enInput
        geekCustomTagInput = tagInput
        geekCustomExeInput = exeInput
        geekCustomIconInput = iconInput
        geekCustomBgSeg = bgSeg
        geekCustomCompatSeg = compatSeg
        geekCustomSkinCheck = skinCheck
        geekCustomTimeoutCheck = timeoutCheck
        geekCustomArgsInput = cArgsInput
        geekCustomDeleteBtn = delBtn
        geekTabCustomView = customCol

        let bodyHost = NSView()
        bodyHost.translatesAutoresizingMaskIntoConstraints = false
        bodyHost.addSubview(paramsCol)
        bodyHost.addSubview(customCol)
        NSLayoutConstraint.activate([
            paramsCol.leadingAnchor.constraint(equalTo: bodyHost.leadingAnchor),
            paramsCol.trailingAnchor.constraint(equalTo: bodyHost.trailingAnchor),
            paramsCol.topAnchor.constraint(equalTo: bodyHost.topAnchor),
            paramsCol.bottomAnchor.constraint(lessThanOrEqualTo: bodyHost.bottomAnchor),

            customCol.leadingAnchor.constraint(equalTo: bodyHost.leadingAnchor),
            customCol.trailingAnchor.constraint(equalTo: bodyHost.trailingAnchor),
            customCol.topAnchor.constraint(equalTo: bodyHost.topAnchor),
            customCol.bottomAnchor.constraint(lessThanOrEqualTo: bodyHost.bottomAnchor)
        ])

        let rootCol = vStack([header, div, bodyHost], spacing: 12)
        header.widthAnchor.constraint(equalToConstant: innerWidth).isActive = true
        div.widthAnchor.constraint(equalToConstant: innerWidth).isActive = true
        bodyHost.widthAnchor.constraint(equalToConstant: innerWidth).isActive = true

        reloadGeekCustomPopup(selectingId: editingCustomId)
        updateGeekTabVisibility()
        presentSheet(content: rootCol, width: sheetWidth)
    }

    private func updateGeekTabVisibility() {
        let idx = geekTabSeg?.selectedSegment ?? 0
        geekTabParamsView?.isHidden = (idx != 0)
        geekTabCustomView?.isHidden = (idx != 1)
    }

    private func reloadGeekCustomPopup(selectingId: String?) {
        guard let popup = geekCustomPopup else { return }
        popup.removeAllItems()
        popup.addItem(withTitle: "+ 新建")
        let list = model.customGames
        for item in list {
            popup.addItem(withTitle: item.name)
        }
        if let sid = selectingId, let idx = list.firstIndex(where: { $0.id == sid }) {
            popup.selectItem(at: idx + 1)
            fillCustomForm(list[idx])
        } else if selectingId == nil, let first = list.first {
            popup.selectItem(at: 1)
            fillCustomForm(first)
        } else {
            popup.selectItem(at: 0)
            fillCustomForm(nil)
        }
    }

    private func fillCustomForm(_ item: CustomGameConfig?) {
        geekCustomEditingId = item?.id
        geekCustomNameInput?.stringValue = item?.name ?? ""
        geekCustomEnInput?.stringValue = item?.englishTitle ?? ""
        geekCustomTagInput?.stringValue = item?.tagline ?? ""
        geekCustomExeInput?.stringValue = item?.exePath ?? ""
        geekCustomIconInput?.stringValue = item?.iconPath ?? ""
        if let bg = item?.backdrop, let idx = CustomBackdropPreset.allCases.firstIndex(of: bg) {
            geekCustomBgSeg?.selectedSegment = idx
        } else {
            geekCustomBgSeg?.selectedSegment = 0
        }
        if let cm = item?.compatMode, let idx = CustomCompatMode.allCases.firstIndex(of: cm) {
            geekCustomCompatSeg?.selectedSegment = idx
        } else {
            geekCustomCompatSeg?.selectedSegment = 1
        }
        geekCustomSkinCheck?.state = (item?.disableGpuSkinning == true) ? .on : .off
        geekCustomTimeoutCheck?.state = (item?.timeoutFix == true) ? .on : .off
        geekCustomArgsInput?.stringValue = item?.extraArgs ?? ""
        geekCustomDeleteBtn?.isHidden = (item == nil)
    }

    @objc private func geekTabChanged() { updateGeekTabVisibility() }

    @objc private func geekCustomSelectionChanged() {
        let idx = geekCustomPopup?.indexOfSelectedItem ?? 0
        if idx <= 0 {
            fillCustomForm(nil)
        } else {
            let list = model.customGames
            if idx - 1 < list.count { fillCustomForm(list[idx - 1]) }
        }
    }

    @objc private func geekCustomNewTapped() {
        geekCustomPopup?.selectItem(at: 0)
        fillCustomForm(nil)
    }

    @objc private func geekPickCustomExeTapped() {
        let p = NSOpenPanel()
        p.canChooseFiles = true; p.canChooseDirectories = false
        p.prompt = "选择"
        p.message = "选一个 .exe"
        if p.runModal() == .OK, let u = p.url {
            geekCustomExeInput?.stringValue = u.path
            let detected = model.autoDetectCustomGameInfo(exeURL: u)
            if (geekCustomNameInput?.stringValue.trimmingCharacters(in: .whitespacesAndNewlines) ?? "").isEmpty {
                geekCustomNameInput?.stringValue = detected.name
            }
            if (geekCustomIconInput?.stringValue.trimmingCharacters(in: .whitespacesAndNewlines) ?? "").isEmpty,
               let icon = detected.iconPath {
                geekCustomIconInput?.stringValue = icon
            }
            if detected.isUnity {
                geekCustomSkinCheck?.state = .on
            }
        }
    }

    @objc private func geekPickCustomIconTapped() {
        let p = NSOpenPanel()
        p.canChooseFiles = true; p.canChooseDirectories = false
        p.prompt = "选择"
        p.message = "选一张图标"
        if p.runModal() == .OK, let u = p.url {
            geekCustomIconInput?.stringValue = u.path
        }
    }

    @objc private func geekSaveParamsTapped() {
        var cfg = HiddenGeekConfig()
        cfg.msyncQLimit = Int(geekMsyncInput?.stringValue.trimmingCharacters(in: .whitespacesAndNewlines) ?? "") ?? 256
        cfg.dxmtMaxFPS = Int(geekFpsInput?.stringValue.trimmingCharacters(in: .whitespacesAndNewlines) ?? "") ?? 120
        let dbg = geekDebugInput?.stringValue.trimmingCharacters(in: .whitespacesAndNewlines) ?? "-all"
        cfg.wineDebugChannel = dbg.isEmpty ? "-all" : dbg
        cfg.zfBrowserSoftware = (geekZfSwCheck?.state == .on)
        cfg.globalExtraArgs = geekGlobalArgsInput?.stringValue.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        cfg.customEnvText = geekEnvTextView?.string ?? ""
        let prevGlobalEngine = AppPrefs.globalEngineSyncValue
        let nextGlobalEngine = (geekGlobalEngineCheck?.state == .on)
        AppPrefs.globalEngineSyncValue = nextGlobalEngine
        let prevFeedEnabled = AppPrefs.officialFeedEnabledValue
        let nextFeedEnabled = (geekFeedCheck?.state == .on)
        let nextVideoEnabled = (geekVideoCheck?.state == .on)
        AppPrefs.officialFeedEnabledValue = nextFeedEnabled
        AppPrefs.officialVideoEnabledValue = nextVideoEnabled
        model.saveHiddenGeekConfig(cfg)
        if !prevGlobalEngine && nextGlobalEngine {
            let override: GraphicsBackend? = (AppPrefs.runtimeSourceValue == .crossover) ? nil : AppPrefs.defaultBackendValue
            model.applyRuntimeSourceSelection(AppPrefs.runtimeSourceValue, backendOverride: override, forceSyncAll: true)
        }
        dismissSheet()
        if nextFeedEnabled && !prevFeedEnabled {
            model.refreshOfficialFeeds(force: true)
        } else if !nextFeedEnabled {
            backdropView.clearOfficialMedia()
            officialFeedCard.update(feed: nil)
        } else if !nextVideoEnabled {
            backdropView.clearOfficialVideo()
        }
        refreshUI()
    }

    @objc private func geekResetParamsTapped() {
        let def = HiddenGeekConfig()
        geekMsyncInput?.stringValue = String(def.msyncQLimit)
        geekFpsInput?.stringValue = String(def.dxmtMaxFPS)
        geekDebugInput?.stringValue = def.wineDebugChannel
        geekGlobalEngineCheck?.state = .on
        geekZfSwCheck?.state = def.zfBrowserSoftware ? .on : .off
        geekFeedCheck?.state = .on
        geekVideoCheck?.state = .on
        geekGlobalArgsInput?.stringValue = def.globalExtraArgs
        geekEnvTextView?.string = def.customEnvText
    }

    @objc private func geekRunWinecfgTapped() {
        let key = activeWineGameKey()
        dismissSheet()
        model.launchWineTool("winecfg", gameKey: key)
    }

    @objc private func geekRunRegeditTapped() {
        let key = activeWineGameKey()
        dismissSheet()
        model.launchWineTool("regedit", gameKey: key)
    }

    @objc private func geekOpenTerminalTapped() {
        let key = activeWineGameKey()
        dismissSheet()
        model.openWineTerminal(gameKey: key)
    }

    @objc private func geekClearCacheTapped() {
        dismissSheet()
        model.clearDXMTShaderCache()
    }

    @objc private func geekSaveCustomTapped() {
        let name = (geekCustomNameInput?.stringValue ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let exe = (geekCustomExeInput?.stringValue ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !exe.isEmpty else {
            showInfoSheet(title: "还没填完", message: "名字和 .exe 都要填。")
            return
        }
        let id = geekCustomEditingId ?? String(UUID().uuidString.prefix(8)).lowercased()
        let bgIdx = max(0, min(geekCustomBgSeg?.selectedSegment ?? 0, CustomBackdropPreset.allCases.count - 1))
        let cmIdx = max(0, min(geekCustomCompatSeg?.selectedSegment ?? 1, CustomCompatMode.allCases.count - 1))
        let item = CustomGameConfig(
            id: id,
            name: name,
            englishTitle: (geekCustomEnInput?.stringValue ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            tagline: (geekCustomTagInput?.stringValue ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            exePath: exe,
            iconPath: (geekCustomIconInput?.stringValue ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
            backdrop: CustomBackdropPreset.allCases[bgIdx],
            compatMode: CustomCompatMode.allCases[cmIdx],
            timeoutFix: geekCustomTimeoutCheck?.state == .on,
            disableGpuSkinning: geekCustomSkinCheck?.state == .on,
            extraArgs: (geekCustomArgsInput?.stringValue ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        )
        model.addOrUpdateCustomGame(item)
        dismissSheet()
        rebuildRailItemsIfNeeded(force: true)
        selectNav(.customGame(item.id))
    }

    @objc private func geekDeleteCustomTapped() {
        guard let id = geekCustomEditingId else { return }
        model.deleteCustomGame(id: id)
        dismissSheet()
        rebuildRailItemsIfNeeded(force: true)
        if currentNav == .customGame(id) {
            selectNav(.game(model.selectedGame))
        } else {
            refreshUI()
        }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool { !model.isRunning }
}

// MARK: - App Delegate & Unified Entrypoint

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var windowController: MainWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let iconURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let icon = NSImage(contentsOf: iconURL) {
            NSApp.applicationIconImage = icon
        }
        setupMenu()
        let model = HoYoAppModel()
        let controller = MainWindowController(model: model)
        windowController = controller
        controller.showWindow(nil)
        controller.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        windowController?.restoreFromLowPowerMode()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !(windowController?.isInLowPowerMode ?? false)
    }

    @objc private func selectGenshin() { windowController?.selectNav(.game(.genshin)) }
    @objc private func selectStarRail() { windowController?.selectNav(.game(.starrail)) }
    @objc private func selectZZZ() { windowController?.selectNav(.game(.zzz)) }
    @objc private func selectBH3() { windowController?.selectNav(.game(.bh3)) }
    @objc private func selectPetitPlanet() { windowController?.selectNav(.game(.petitplanet)) }
    @objc private func selectDeploy() { windowController?.selectNav(.deploy) }
    @objc private func selectConsole() { windowController?.selectNav(.console) }
    @objc private func refreshMenu() { windowController?.refreshAll() }

    private func setupMenu() {
        let mainMenu = NSMenu()
        let appItem = NSMenuItem(); mainMenu.addItem(appItem)
        let appMenu = NSMenu(); appItem.submenu = appMenu
        appMenu.addItem(NSMenuItem(title: "隐藏 HoYo Wine", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h"))
        appMenu.addItem(NSMenuItem(title: "退出 HoYo Wine", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        let editItem = NSMenuItem(); mainMenu.addItem(editItem)
        let editMenu = NSMenu(title: "编辑"); editItem.submenu = editMenu
        editMenu.addItem(NSMenuItem(title: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        editMenu.addItem(NSMenuItem(title: "复制", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        editMenu.addItem(NSMenuItem(title: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        editMenu.addItem(NSMenuItem(title: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))

        let viewItem = NSMenuItem(); mainMenu.addItem(viewItem)
        let viewMenu = NSMenu(title: "导航"); viewItem.submenu = viewMenu
        let items: [(String, Selector, String)] = [
            ("原神", #selector(selectGenshin), "1"),
            ("崩坏：星穹铁道", #selector(selectStarRail), "2"),
            ("绝区零", #selector(selectZZZ), "3"),
            ("崩坏3", #selector(selectBH3), "4"),
            ("星布谷地", #selector(selectPetitPlanet), "5"),
            ("设置", #selector(selectDeploy), "6"),
            ("日志", #selector(selectConsole), "7")
        ]
        for (title, sel, key) in items {
            let m = NSMenuItem(title: title, action: sel, keyEquivalent: key)
            m.target = self
            viewMenu.addItem(m)
        }
        viewMenu.addItem(NSMenuItem.separator())
        let rf = NSMenuItem(title: "刷新", action: #selector(refreshMenu), keyEquivalent: "r"); rf.target = self
        viewMenu.addItem(rf)
        NSApp.mainMenu = mainMenu
    }
}

@main
enum HoYoCompatMain {
    static func main() {
        let firstArg = CommandLine.arguments.dropFirst().first
        if firstArg == "--with-lock" {
            exit(runWithLockCLI(CommandLine.arguments))
        }
        if firstArg == "--activate-starrail-hosts" {
            exit(runActivateStarRailHostsCLI(CommandLine.arguments))
        }
        if let mode = Bundle.main.object(forInfoDictionaryKey: "LaunchMode") as? String {
            runShortcutMode(mode)
        }
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        app.run()
    }
}
