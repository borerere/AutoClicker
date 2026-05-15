import SwiftUI
import AppKit
import Carbon
import Carbon.HIToolbox

// MARK: - Global HotKey Manager (Carbon)
// Carbon の RegisterEventHotKey を使うと、他アプリにフォーカスがあっても
// グローバルにキーを受け取れる。Accessibility 権限は不要。
final class HotKeyManager {
    static let shared = HotKeyManager()
    private var handlers: [UInt32: () -> Void] = [:]
    private var refs: [EventHotKeyRef?] = []
    private var nextID: UInt32 = 1
    private var eventHandler: EventHandlerRef?

    private init() {
        installHandler()
    }

    private func installHandler() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                 eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { (_, eventRef, _) -> OSStatus in
            var hkID = EventHotKeyID()
            let err = GetEventParameter(eventRef,
                                        EventParamName(kEventParamDirectObject),
                                        EventParamType(typeEventHotKeyID),
                                        nil,
                                        MemoryLayout<EventHotKeyID>.size,
                                        nil,
                                        &hkID)
            if err == noErr {
                DispatchQueue.main.async {
                    HotKeyManager.shared.fire(id: hkID.id)
                }
            }
            return noErr
        }, 1, &spec, nil, &eventHandler)
    }

    func register(keyCode: UInt32, modifiers: UInt32 = 0, handler: @escaping () -> Void) {
        let id = nextID
        nextID += 1
        let hkID = EventHotKeyID(signature: OSType(0x41434C4B) /* 'ACLK' */, id: id)
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(keyCode, modifiers, hkID,
                                         GetApplicationEventTarget(), 0, &ref)
        if status == noErr {
            refs.append(ref)
            handlers[id] = handler
        } else {
            NSLog("RegisterEventHotKey failed: \(status)")
        }
    }

    private func fire(id: UInt32) {
        handlers[id]?()
    }
}

// MARK: - Model
final class ClickerModel: ObservableObject {
    @Published var targetX: Double = 0
    @Published var targetY: Double = 0
    @Published var hasTarget: Bool = false
    @Published var intervalMsText: String = "100"
    @Published var maxClicksText: String = "0"
    @Published var doubleClick: Bool = false
    @Published var isRunning: Bool = false
    @Published var clickCount: Int = 0
    @Published var statusMessage: String = "位置を取得してください"

    private var timer: Timer?
    private var countdownTimer: Timer?

    var intervalMs: Double {
        max(1, Double(intervalMsText) ?? 100)
    }
    var maxClicks: Int {
        max(0, Int(maxClicksText) ?? 0)
    }

    // 現在のマウス位置をすぐに取得
    func captureNow() {
        applyMouseLocation()
    }

    // n秒後にマウス位置を取得 (アプリ外にマウスを移動する余裕を与える)
    func captureWithDelay(seconds: Int) {
        countdownTimer?.invalidate()
        var remaining = seconds
        statusMessage = "\(remaining)秒後に位置取得..."
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] t in
            guard let self = self else { return }
            remaining -= 1
            if remaining <= 0 {
                t.invalidate()
                self.applyMouseLocation()
            } else {
                self.statusMessage = "\(remaining)秒後に位置取得..."
            }
        }
    }

    private func applyMouseLocation() {
        let loc = NSEvent.mouseLocation
        // NSEvent.mouseLocation: 原点は「メインスクリーンの左下」
        // CGEvent / CGPoint: 原点は「メインスクリーンの左上」
        // 変換には「メインスクリーン (=screens[0]) の高さ」を使う
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        targetX = loc.x
        targetY = primaryHeight - loc.y
        hasTarget = true
        statusMessage = "ターゲット: (\(Int(targetX)), \(Int(targetY)))"
    }

    func start() {
        guard hasTarget else {
            statusMessage = "先に位置を取得してください"
            return
        }
        if isRunning { return }
        isRunning = true
        clickCount = 0
        statusMessage = "クリック中..."
        let interval = max(0.001, intervalMs / 1000.0)
        let t = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            self?.tick()
        }
        // .common モードに追加して、ユーザー操作中も止まらないようにする
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        countdownTimer?.invalidate()
        countdownTimer = nil
        if isRunning {
            isRunning = false
            statusMessage = "停止 (合計 \(clickCount) 回)"
        }
    }

    func toggle() {
        if isRunning { stop() } else { start() }
    }

    private func tick() {
        let point = CGPoint(x: targetX, y: targetY)
        let source = CGEventSource(stateID: .hidSystemState)
        postClick(at: point, source: source, clickCount: 1)
        if doubleClick {
            // ダブルクリック: 同じ位置でもう一度、clickCount=2 を指定する
            postClick(at: point, source: source, clickCount: 2)
        }
        clickCount += 1
        statusMessage = "クリック中... (\(clickCount)回)"
        let limit = maxClicks
        if limit > 0 && clickCount >= limit {
            stop()
        }
    }

    private func postClick(at point: CGPoint, source: CGEventSource?, clickCount: Int) {
        if let down = CGEvent(mouseEventSource: source,
                              mouseType: .leftMouseDown,
                              mouseCursorPosition: point,
                              mouseButton: .left) {
            down.setIntegerValueField(.mouseEventClickState, value: Int64(clickCount))
            down.post(tap: .cghidEventTap)
        }
        if let up = CGEvent(mouseEventSource: source,
                            mouseType: .leftMouseUp,
                            mouseCursorPosition: point,
                            mouseButton: .left) {
            up.setIntegerValueField(.mouseEventClickState, value: Int64(clickCount))
            up.post(tap: .cghidEventTap)
        }
    }
}

// MARK: - View
struct ContentView: View {
    @EnvironmentObject var model: ClickerModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("AutoClicker")
                    .font(.title2).bold()
                Spacer()
                Circle()
                    .fill(model.isRunning ? Color.red : Color.gray)
                    .frame(width: 10, height: 10)
                Text(model.isRunning ? "実行中" : "停止中")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            GroupBox(label: Text("クリック位置")) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("X: \(Int(model.targetX))")
                            .frame(width: 90, alignment: .leading)
                            .font(.system(.body, design: .monospaced))
                        Text("Y: \(Int(model.targetY))")
                            .frame(width: 90, alignment: .leading)
                            .font(.system(.body, design: .monospaced))
                        Spacer()
                        if !model.hasTarget {
                            Text("未設定")
                                .foregroundColor(.secondary)
                                .font(.caption)
                        }
                    }
                    HStack {
                        Button("いますぐ取得") { model.captureNow() }
                        Button("3秒後に取得") { model.captureWithDelay(seconds: 3) }
                        Button("5秒後に取得") { model.captureWithDelay(seconds: 5) }
                    }
                }
                .padding(8)
            }

            GroupBox(label: Text("設定")) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("間隔 (ms):")
                            .frame(width: 110, alignment: .leading)
                        TextField("100", text: $model.intervalMsText)
                            .frame(width: 100)
                            .textFieldStyle(.roundedBorder)
                        Text("最小1")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    HStack {
                        Text("クリック回数:")
                            .frame(width: 110, alignment: .leading)
                        TextField("0", text: $model.maxClicksText)
                            .frame(width: 100)
                            .textFieldStyle(.roundedBorder)
                        Text("0 = 無限")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Toggle("ダブルクリックにする", isOn: $model.doubleClick)
                }
                .padding(8)
            }

            HStack {
                Button(action: { model.toggle() }) {
                    Text(model.isRunning ? "停止" : "開始")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.return, modifiers: [])
            }

            Text(model.statusMessage)
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(2)

            Divider()
            VStack(alignment: .leading, spacing: 2) {
                Text("ホットキー").font(.caption).bold()
                Text("• F6 : 開始 / 停止 のトグル")
                    .font(.caption2).foregroundColor(.secondary)
                Text("• ESC: 停止")
                    .font(.caption2).foregroundColor(.secondary)
                Text("※ 初回起動時に「アクセシビリティ」と「入力監視」の許可が必要です")
                    .font(.caption2).foregroundColor(.secondary)
            }
        }
        .padding()
        .frame(width: 380)
    }
}

// MARK: - App entry
@main
struct AutoClickerApp: App {
    @StateObject private var model = ClickerModel()

    var body: some Scene {
        WindowGroup("AutoClicker") {
            ContentView()
                .environmentObject(model)
                .onAppear {
                    // F6: 開始/停止のトグル
                    HotKeyManager.shared.register(keyCode: UInt32(kVK_F6)) { [weak model] in
                        model?.toggle()
                    }
                    // ESC: 停止
                    HotKeyManager.shared.register(keyCode: UInt32(kVK_Escape)) { [weak model] in
                        model?.stop()
                    }
                }
        }
        .windowResizability(.contentSize)
    }
}
