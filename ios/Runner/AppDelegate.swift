import AVFoundation
import Flutter
import HealthKit
import Network
import Speech
import UIKit
import UserNotifications
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    if let shortcutItem = launchOptions?[.shortcutItem] as? UIApplicationShortcutItem {
      _ = PawsitiveNativeCoordinator.shared.handleShortcutItem(shortcutItem)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    PawsitiveNativeCoordinator.shared.registerChannels(
      messenger: engineBridge.applicationRegistrar.messenger()
    )
  }
}

// MARK: - Native Coordinator (7 MethodChannels with 1:1 Android parity)

final class PawsitiveNativeCoordinator: NSObject {
  static let shared = PawsitiveNativeCoordinator()

  private let pathMonitor = NWPathMonitor()
  private let pathMonitorQueue = DispatchQueue(label: "com.enzomtp.pawsitive.network")
  private var isNetworkSatisfied = true

  private var secureFlagEnabled = false
  private var isAppInactive = false
  private var captureObserver: NSObjectProtocol?
  private weak var privacyOverlayView: UIView?

  private var pendingShortcutAction: String?
  private var widgetsChannel: FlutterMethodChannel?

  private lazy var healthKitBridge = HealthKitBridge()
  private lazy var audioBridge = AudioMemoBridge()
  private lazy var fileExportBridge = FileExportBridge()

  private override init() {
    super.init()
    pathMonitor.pathUpdateHandler = { [weak self] path in
      self?.isNetworkSatisfied = (path.status == .satisfied)
    }
    pathMonitor.start(queue: pathMonitorQueue)

    captureObserver = NotificationCenter.default.addObserver(
      forName: UIScreen.capturedDidChangeNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      self?.refreshPrivacyOverlay()
    }
  }

  func registerChannels(messenger: FlutterBinaryMessenger) {
    // 1. Security, Network & External Browser
    let securityChannel = FlutterMethodChannel(
      name: "com.enzomtp.pawsitive/security",
      binaryMessenger: messenger
    )
    securityChannel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(false)
        return
      }
      switch call.method {
      case "setSecureFlag":
        let args = call.arguments as? [String: Any]
        let enabled = args?["enabled"] as? Bool ?? false
        DispatchQueue.main.async {
          self.secureFlagEnabled = enabled
          self.refreshPrivacyOverlay()
          result(true)
        }
      case "isNetworkAvailable":
        result(self.isNetworkSatisfied)
      case "openBrowserUrl":
        let args = call.arguments as? [String: Any]
        guard let rawUrl = args?["url"] as? String,
              let url = URL(string: rawUrl),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http" else {
          result(false)
          return
        }
        DispatchQueue.main.async {
          UIApplication.shared.open(url, options: [:]) { opened in
            result(opened)
          }
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    // 2. Confined File Sharing & Document Export
    let filesChannel = FlutterMethodChannel(
      name: "com.enzomtp.pawsitive/files",
      binaryMessenger: messenger
    )
    filesChannel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(false)
        return
      }
      switch call.method {
      case "shareFile":
        let args = call.arguments as? [String: Any]
        let path = args?["path"] as? String ?? ""
        let title = args?["title"] as? String ?? "Share File"
        self.fileExportBridge.shareFile(path: path, title: title, result: result)
      case "saveFileSaf":
        let args = call.arguments as? [String: Any]
        let fileName = args?["fileName"] as? String ?? "pawsitive_export.json"
        let content = args?["content"] as? String ?? ""
        self.fileExportBridge.saveFile(fileName: fileName, content: content, result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    // 3. BLE Permissions & Background Streaming Lifecycle
    let bleChannel = FlutterMethodChannel(
      name: "com.enzomtp.pawsitive/ble",
      binaryMessenger: messenger
    )
    bleChannel.setMethodCallHandler { call, result in
      switch call.method {
      case "requestBlePermissions",
           "startForegroundService",
           "updateForegroundNotification",
           "stopForegroundService":
        // iOS CoreBluetooth prompts automatically on scan and uses UIBackgroundModes bluetooth-central.
        result(true)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    // 4. Apple HealthKit (1:1 contract with Android Health Connect)
    let healthChannel = FlutterMethodChannel(
      name: "com.enzomtp.pawsitive/health_connect",
      binaryMessenger: messenger
    )
    healthChannel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      self.healthKitBridge.handle(call: call, result: result)
    }

    // 5. Audio Recording, Playback & On-Device Dictation
    let audioChannel = FlutterMethodChannel(
      name: "com.enzomtp.pawsitive/audio",
      binaryMessenger: messenger
    )
    audioBridge.attach(channel: audioChannel)
    audioChannel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      self.audioBridge.handle(call: call, result: result)
    }

    // 6. Home Screen Quick Actions & Widget State Sync
    let widgetChannel = FlutterMethodChannel(
      name: "com.enzomtp.pawsitive/widgets",
      binaryMessenger: messenger
    )
    self.widgetsChannel = widgetChannel
    widgetChannel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      switch call.method {
      case "updateWidgetState":
        let args = call.arguments as? [String: Any] ?? [:]
        let defaults = UserDefaults(suiteName: "group.com.enzomtp.pawsitive") ?? .standard
        if let jsonData = try? JSONSerialization.data(withJSONObject: args),
           let jsonStr = String(data: jsonData, encoding: .utf8) {
          defaults.set(jsonStr, forKey: "pawsitive_widget_state")
        }
        WidgetCenter.shared.reloadAllTimelines()
        result(true)
      case "drainPendingWidgetMoods":
        let defaults = UserDefaults(suiteName: "group.com.enzomtp.pawsitive") ?? .standard
        let pending = defaults.array(forKey: "pawsitive_pending_widget_moods") as? [[String: Any]] ?? []
        if !pending.isEmpty {
          defaults.removeObject(forKey: "pawsitive_pending_widget_moods")
        }
        result(pending)
      case "consumeInitialShortcut":
        let action = self.pendingShortcutAction
        self.pendingShortcutAction = nil
        result(action)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    // 7. Wear OS Companion (Android-only Bluetooth Data Layer; safe no-op on iOS)
    let wearChannel = FlutterMethodChannel(
      name: "com.enzomtp.pawsitive/wear",
      binaryMessenger: messenger
    )
    wearChannel.setMethodCallHandler { call, result in
      switch call.method {
      case "getConnectedNodes",
           "drainPendingMoodCheckins",
           "drainPendingTelemetryRelays":
        result([])
      case "sendTelemetryRelayAck":
        result(false)
      case "pushConfigToWatch":
        result([
          "ok": false,
          "connected_nodes": 0,
          "error": "Wear OS Bluetooth sync is Android-only; use the 6-digit pairing code instead."
        ])
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  // MARK: - Scene Lifecycle & Quick Actions

  func setAppInactive(_ inactive: Bool) {
    isAppInactive = inactive
    refreshPrivacyOverlay()
  }

  @discardableResult
  func handleShortcutItem(_ item: UIApplicationShortcutItem) -> Bool {
    let mapped: String?
    switch item.type {
    case "com.enzomtp.pawsitive.SHORTCUT_LOG_MOOD":
      mapped = "log_mood"
    case "com.enzomtp.pawsitive.SHORTCUT_VOICE_MEMO":
      mapped = "voice_memo"
    case "com.enzomtp.pawsitive.SHORTCUT_LIVE_HR":
      mapped = "live_hr"
    default:
      mapped = nil
    }
    guard let action = mapped else { return false }
    if let channel = widgetsChannel {
      DispatchQueue.main.async {
        channel.invokeMethod("onShortcutLaunched", arguments: action)
      }
    } else {
      pendingShortcutAction = action
    }
    return true
  }

  private func activeKeyWindow() -> UIWindow? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    for scene in scenes {
      if let key = scene.windows.first(where: { $0.isKeyWindow }) {
        return key
      }
    }
    return scenes.first?.windows.first
  }

  func refreshPrivacyOverlay() {
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      let isCaptured = UIScreen.main.isCaptured
      let shouldHide = self.secureFlagEnabled && (self.isAppInactive || isCaptured)

      if shouldHide {
        guard self.privacyOverlayView == nil, let window = self.activeKeyWindow() else { return }
        let blurEffect = UIBlurEffect(style: .systemChromeMaterial)
        let overlay = UIVisualEffectView(effect: blurEffect)
        overlay.frame = window.bounds
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.tag = 994210

        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false

        let iconView = UIImageView(image: UIImage(systemName: "lock.shield.fill"))
        iconView.tintColor = .label
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
          iconView.widthAnchor.constraint(equalToConstant: 44),
          iconView.heightAnchor.constraint(equalToConstant: 44)
        ])

        let label = UILabel()
        label.text = isCaptured ? "Screen Capture Protected" : "Pawsitive Protected"
        label.font = .preferredFont(forTextStyle: .headline)
        label.textColor = .label

        stack.addArrangedSubview(iconView)
        stack.addArrangedSubview(label)
        overlay.contentView.addSubview(stack)
        NSLayoutConstraint.activate([
          stack.centerXAnchor.constraint(equalTo: overlay.contentView.centerXAnchor),
          stack.centerYAnchor.constraint(equalTo: overlay.contentView.centerYAnchor)
        ])

        window.addSubview(overlay)
        self.privacyOverlayView = overlay
      } else {
        self.privacyOverlayView?.removeFromSuperview()
        self.privacyOverlayView = nil
      }
    }
  }
}

// MARK: - Sandbox Path Confinement Helper

private func isPathConfinedToSandbox(_ rawPath: String) -> URL? {
  guard !rawPath.isEmpty else { return nil }
  let candidate = URL(fileURLWithPath: rawPath).resolvingSymlinksInPath().standardizedFileURL
  let homeDir = URL(fileURLWithPath: NSHomeDirectory()).resolvingSymlinksInPath().standardizedFileURL
  let tempDir = URL(fileURLWithPath: NSTemporaryDirectory()).resolvingSymlinksInPath().standardizedFileURL

  let pathStr = candidate.path
  let homePrefix = homeDir.path.hasSuffix("/") ? homeDir.path : homeDir.path + "/"
  let tempPrefix = tempDir.path.hasSuffix("/") ? tempDir.path : tempDir.path + "/"

  if pathStr.hasPrefix(homePrefix) || pathStr.hasPrefix(tempPrefix) {
    return candidate
  }
  return nil
}

// MARK: - File Sharing & Document Export Bridge

private final class FileExportBridge: NSObject, UIDocumentPickerDelegate {
  private var pendingExportResult: FlutterResult?
  private var pendingTempFileURL: URL?

  private func topViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    guard let root = scenes.first(where: { $0.activationState == .foregroundActive })?.windows.first(where: { $0.isKeyWindow })?.rootViewController
            ?? scenes.first?.windows.first?.rootViewController else {
      return nil
    }
    var current = root
    while let presented = current.presentedViewController {
      current = presented
    }
    return current
  }

  func shareFile(path: String, title: String, result: @escaping FlutterResult) {
    guard let sourceURL = isPathConfinedToSandbox(path),
          FileManager.default.fileExists(atPath: sourceURL.path) else {
      result(false)
      return
    }
    DispatchQueue.main.async {
      guard let presenter = self.topViewController() else {
        result(false)
        return
      }
      do {
        let exportDir = URL(fileURLWithPath: NSTemporaryDirectory())
          .appendingPathComponent("exports", isDirectory: true)
        try FileManager.default.createDirectory(at: exportDir, withIntermediateDirectories: true)
        let destURL = exportDir.appendingPathComponent(sourceURL.lastPathComponent)
        if FileManager.default.fileExists(atPath: destURL.path) {
          try FileManager.default.removeItem(at: destURL)
        }
        try FileManager.default.copyItem(at: sourceURL, to: destURL)

        let activityVC = UIActivityViewController(activityItems: [destURL], applicationActivities: nil)
        activityVC.setValue(title, forKey: "subject")
        if let popover = activityVC.popoverPresentationController {
          popover.sourceView = presenter.view
          popover.sourceRect = CGRect(
            x: presenter.view.bounds.midX,
            y: presenter.view.bounds.midY,
            width: 0,
            height: 0
          )
          popover.permittedArrowDirections = []
        }
        presenter.present(activityVC, animated: true) {
          result(true)
        }
      } catch {
        result(false)
      }
    }
  }

  func saveFile(fileName: String, content: String, result: @escaping FlutterResult) {
    DispatchQueue.main.async {
      guard self.pendingExportResult == nil else {
        result(FlutterError(code: "BUSY", message: "Another export dialog is already open.", details: nil))
        return
      }
      guard let presenter = self.topViewController() else {
        result(false)
        return
      }
      let safeName = URL(fileURLWithPath: fileName).lastPathComponent
      let cleanName = safeName.isEmpty ? "pawsitive_export.json" : safeName
      do {
        let exportDir = URL(fileURLWithPath: NSTemporaryDirectory())
          .appendingPathComponent("exports", isDirectory: true)
        try FileManager.default.createDirectory(at: exportDir, withIntermediateDirectories: true)
        let tempURL = exportDir.appendingPathComponent(cleanName)
        try content.write(to: tempURL, atomically: true, encoding: .utf8)

        self.pendingExportResult = result
        self.pendingTempFileURL = tempURL

        let picker = UIDocumentPickerViewController(forExporting: [tempURL], asCopy: true)
        picker.delegate = self
        presenter.present(picker, animated: true)
      } catch {
        result(false)
      }
    }
  }

  private func finishExport(success: Bool) {
    let callback = pendingExportResult
    pendingExportResult = nil
    if let tempURL = pendingTempFileURL {
      pendingTempFileURL = nil
      try? FileManager.default.removeItem(at: tempURL)
    }
    callback?(success)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    finishExport(success: !urls.isEmpty)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    finishExport(success: false)
  }
}

// MARK: - Apple HealthKit Bridge

private final class HealthKitBridge {
  private lazy var healthStore = HKHealthStore()
  private let mergeQueue = DispatchQueue(label: "com.enzomtp.pawsitive.healthkit.merge")

  private var readTypes: Set<HKObjectType> {
    var types = Set<HKObjectType>()
    if let sleep = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) {
      types.insert(sleep)
    }
    if let steps = HKObjectType.quantityType(forIdentifier: .stepCount) {
      types.insert(steps)
    }
    if let energy = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned) {
      types.insert(energy)
    }
    if let restingHr = HKObjectType.quantityType(forIdentifier: .restingHeartRate) {
      types.insert(restingHr)
    }
    if let hrv = HKObjectType.quantityType(forIdentifier: .heartRateVariabilitySDNN) {
      types.insert(hrv)
    }
    return types
  }

  func handle(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "isAvailable":
      result(HKHealthStore.isHealthDataAvailable() ? "available" : "unavailable")
    case "hasPermissions":
      guard HKHealthStore.isHealthDataAvailable() else {
        result(false)
        return
      }
      healthStore.getRequestStatusForAuthorization(toShare: [], read: readTypes) { status, error in
        DispatchQueue.main.async {
          result(error == nil && status == .unnecessary)
        }
      }
    case "requestPermissions":
      guard HKHealthStore.isHealthDataAvailable() else {
        result(false)
        return
      }
      healthStore.requestAuthorization(toShare: [], read: readTypes) { success, error in
        DispatchQueue.main.async {
          result(success && error == nil)
        }
      }
    case "readDailySummary":
      let args = call.arguments as? [String: Any]
      let rawDays = args?["days"] as? Int ?? 7
      let days = min(max(rawDays, 1), 30)
      readDailySummary(days: days, result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func readDailySummary(days: Int, result: @escaping FlutterResult) {
    guard HKHealthStore.isHealthDataAvailable() else {
      result([String: [String: Double]]())
      return
    }

    let calendar = Calendar.current
    let now = Date()
    let todayStart = calendar.startOfDay(for: now)
    guard let startDate = calendar.date(byAdding: .day, value: -(days - 1), to: todayStart) else {
      result([String: [String: Double]]())
      return
    }

    let formatter = DateFormatter()
    formatter.calendar = calendar
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd"

    var byDate: [String: [String: Double]] = [:]
    let group = DispatchGroup()

    // 1. Sleep Analysis
    if let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) {
      group.enter()
      let predicate = HKQuery.predicateForSamples(withStart: startDate, end: now, options: .strictEndDate)
      let query = HKSampleQuery(
        sampleType: sleepType,
        predicate: predicate,
        limit: HKObjectQueryNoLimit,
        sortDescriptors: nil
      ) { [weak self] _, samples, _ in
        defer { group.leave() }
        guard let self = self, let categorySamples = samples as? [HKCategorySample] else { return }

        var totalMinByDay: [String: Double] = [:]
        var deepMinByDay: [String: Double] = [:]
        var remMinByDay: [String: Double] = [:]

        for sample in categorySamples {
          let minutes = sample.endDate.timeIntervalSince(sample.startDate) / 60.0
          guard minutes > 0 else { continue }
          let dayKey = formatter.string(from: sample.endDate)

          if #available(iOS 16.0, *) {
            switch sample.value {
            case HKCategoryValueSleepAnalysis.asleepDeep.rawValue:
              totalMinByDay[dayKey, default: 0] += minutes
              deepMinByDay[dayKey, default: 0] += minutes
            case HKCategoryValueSleepAnalysis.asleepREM.rawValue:
              totalMinByDay[dayKey, default: 0] += minutes
              remMinByDay[dayKey, default: 0] += minutes
            case HKCategoryValueSleepAnalysis.asleepCore.rawValue,
                 HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue:
              totalMinByDay[dayKey, default: 0] += minutes
            default:
              break
            }
          } else {
            if sample.value == HKCategoryValueSleepAnalysis.asleep.rawValue {
              totalMinByDay[dayKey, default: 0] += minutes
            }
          }
        }

        self.mergeQueue.sync {
          for (dayKey, total) in totalMinByDay where total > 0 {
            var map = byDate[dayKey] ?? [:]
            map["sleep_minutes"] = (total * 10.0).rounded() / 10.0
            if let deep = deepMinByDay[dayKey], deep > 0 {
              map["deep_sleep_min"] = (deep * 10.0).rounded() / 10.0
            }
            if let rem = remMinByDay[dayKey], rem > 0 {
              map["rem_sleep_min"] = (rem * 10.0).rounded() / 10.0
            }
            byDate[dayKey] = map
          }
        }
      }
      healthStore.execute(query)
    }

    // 2. Daily Cumulative & Discrete Quantity Queries
    func runDailyStatsQuery(
      identifier: HKQuantityTypeIdentifier,
      options: HKStatisticsOptions,
      unit: HKUnit,
      metricKey: String,
      isInteger: Bool
    ) {
      guard let quantityType = HKObjectType.quantityType(forIdentifier: identifier) else { return }
      group.enter()
      let predicate = HKQuery.predicateForSamples(withStart: startDate, end: now, options: .strictStartDate)
      let interval = DateComponents(day: 1)
      let query = HKStatisticsCollectionQuery(
        quantityType: quantityType,
        quantitySamplePredicate: predicate,
        options: options,
        anchorDate: todayStart,
        intervalComponents: interval
      )
      query.initialResultsHandler = { [weak self] _, collection, _ in
        defer { group.leave() }
        guard let self = self, let collection = collection else { return }
        var valuesByDay: [String: Double] = [:]
        collection.enumerateStatistics(from: startDate, to: now) { stats, _ in
          let qty = options.contains(.cumulativeSum) ? stats.sumQuantity() : stats.averageQuantity()
          guard let value = qty?.doubleValue(for: unit), value.isFinite, value > 0 else { return }
          let dayKey = formatter.string(from: stats.startDate)
          valuesByDay[dayKey] = isInteger ? value.rounded() : (value * 10.0).rounded() / 10.0
        }
        self.mergeQueue.sync {
          for (dayKey, val) in valuesByDay {
            var map = byDate[dayKey] ?? [:]
            map[metricKey] = val
            byDate[dayKey] = map
          }
        }
      }
      healthStore.execute(query)
    }

    runDailyStatsQuery(
      identifier: .stepCount,
      options: .cumulativeSum,
      unit: .count(),
      metricKey: "steps",
      isInteger: true
    )
    runDailyStatsQuery(
      identifier: .activeEnergyBurned,
      options: .cumulativeSum,
      unit: .kilocalorie(),
      metricKey: "active_kcal",
      isInteger: false
    )
    runDailyStatsQuery(
      identifier: .restingHeartRate,
      options: .discreteAverage,
      unit: HKUnit.count().unitDivided(by: .minute()),
      metricKey: "resting_hr",
      isInteger: false
    )
    runDailyStatsQuery(
      identifier: .heartRateVariabilitySDNN,
      options: .discreteAverage,
      unit: HKUnit.secondUnit(with: .milli),
      metricKey: "hrv_rmssd_ms",
      isInteger: false
    )

    group.notify(queue: .main) {
      self.mergeQueue.sync {
        result(byDate)
      }
    }
  }
}

// MARK: - Audio Memo & On-Device Dictation Bridge

private final class AudioMemoBridge: NSObject, AVAudioPlayerDelegate {
  private weak var channel: FlutterMethodChannel?

  private var audioRecorder: AVAudioRecorder?
  private var recordingPath: String?
  private var recordingStartTime: TimeInterval = 0

  private var audioPlayer: AVAudioPlayer?

  private let audioEngine = AVAudioEngine()
  private var speechRecognizer: SFSpeechRecognizer?
  private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
  private var recognitionTask: SFSpeechRecognitionTask?
  private var hasInputTap = false

  func attach(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  func handle(call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "requestAudioPermission":
      AVAudioSession.sharedInstance().requestRecordPermission { granted in
        DispatchQueue.main.async {
          result(granted)
        }
      }
    case "startRecording":
      let args = call.arguments as? [String: Any]
      let outputPath = args?["outputPath"] as? String ?? ""
      startRecording(outputPath: outputPath, result: result)
    case "stopRecording":
      stopRecording(result: result)
    case "playAudio":
      let args = call.arguments as? [String: Any]
      let path = args?["path"] as? String ?? ""
      playAudio(path: path, result: result)
    case "stopPlayback":
      stopPlayback()
      result(true)
    case "isSpeechAvailable":
      let available = SFSpeechRecognizer(locale: Locale.current)?.isAvailable ?? false
      result(available)
    case "startSpeechToText":
      startSpeechToText(result: result)
    case "stopSpeechToText":
      stopSpeechToText()
      result(true)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func startRecording(outputPath: String, result: @escaping FlutterResult) {
    guard let fileURL = isPathConfinedToSandbox(outputPath) else {
      result(false)
      return
    }
    stopPlayback()
    stopSpeechToText()

    do {
      try FileManager.default.createDirectory(
        at: fileURL.deletingLastPathComponent(),
        withIntermediateDirectories: true
      )
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
      try session.setActive(true)

      let settings: [String: Any] = [
        AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
        AVSampleRateKey: 44100.0,
        AVNumberOfChannelsKey: 1,
        AVEncoderBitRateKey: 64000,
        AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
      ]

      let recorder = try AVAudioRecorder(url: fileURL, settings: settings)
      recorder.prepareToRecord()
      guard recorder.record() else {
        result(false)
        return
      }
      audioRecorder = recorder
      recordingPath = fileURL.path
      recordingStartTime = CACurrentMediaTime()
      result(true)
    } catch {
      audioRecorder = nil
      recordingPath = nil
      result(false)
    }
  }

  private func stopRecording(result: @escaping FlutterResult) {
    guard let recorder = audioRecorder, let path = recordingPath else {
      result(nil)
      return
    }
    recorder.stop()
    let elapsedMs = max(0, Int((CACurrentMediaTime() - recordingStartTime) * 1000.0))
    audioRecorder = nil
    recordingPath = nil
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    result([
      "path": path,
      "durationMs": elapsedMs
    ])
  }

  private func playAudio(path: String, result: @escaping FlutterResult) {
    guard let fileURL = isPathConfinedToSandbox(path),
          FileManager.default.fileExists(atPath: fileURL.path) else {
      result(false)
      return
    }
    stopPlayback()
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.playback, mode: .default)
      try session.setActive(true)

      let player = try AVAudioPlayer(contentsOf: fileURL)
      player.delegate = self
      player.prepareToPlay()
      guard player.play() else {
        result(false)
        return
      }
      audioPlayer = player
      result(true)
    } catch {
      audioPlayer = nil
      result(false)
    }
  }

  private func stopPlayback() {
    audioPlayer?.stop()
    audioPlayer = nil
  }

  func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
    audioPlayer = nil
    DispatchQueue.main.async { [weak self] in
      self?.channel?.invokeMethod("onPlaybackCompleted", arguments: nil)
    }
  }

  func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
    audioPlayer = nil
    DispatchQueue.main.async { [weak self] in
      self?.channel?.invokeMethod("onPlaybackCompleted", arguments: nil)
    }
  }

  private func startSpeechToText(result: @escaping FlutterResult) {
    SFSpeechRecognizer.requestAuthorization { [weak self] status in
      DispatchQueue.main.async {
        guard let self = self else {
          result(false)
          return
        }
        guard status == .authorized else {
          result(false)
          return
        }
        self.beginSpeechEngine(result: result)
      }
    }
  }

  private func beginSpeechEngine(result: @escaping FlutterResult) {
    stopSpeechToText()
    stopPlayback()

    guard let recognizer = SFSpeechRecognizer(locale: Locale.current), recognizer.isAvailable else {
      result(false)
      return
    }
    speechRecognizer = recognizer

    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.record, mode: .measurement, options: .duckOthers)
      try session.setActive(true, options: .notifyOthersOnDeactivation)

      let request = SFSpeechAudioBufferRecognitionRequest()
      request.shouldReportPartialResults = true
      if recognizer.supportsOnDeviceRecognition {
        request.requiresOnDeviceRecognition = true
      }
      recognitionRequest = request

      let inputNode = audioEngine.inputNode
      let recordingFormat = inputNode.outputFormat(forBus: 0)
      inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
        request.append(buffer)
      }
      hasInputTap = true

      audioEngine.prepare()
      try audioEngine.start()

      recognitionTask = recognizer.recognitionTask(with: request) { [weak self] speechResult, error in
        guard let self = self else { return }
        if let speechResult = speechResult {
          let transcript = speechResult.bestTranscription.formattedString
          let isFinal = speechResult.isFinal
          DispatchQueue.main.async {
            self.channel?.invokeMethod("onSpeechResult", arguments: [
              "text": transcript,
              "isFinal": isFinal
            ])
          }
          if isFinal {
            self.stopSpeechToText()
          }
        }
        if let err = error as NSError? {
          self.stopSpeechToText()
          DispatchQueue.main.async {
            self.channel?.invokeMethod("onSpeechError", arguments: err.code)
          }
        }
      }
      result(true)
    } catch {
      stopSpeechToText()
      result(false)
    }
  }

  private func stopSpeechToText() {
    if audioEngine.isRunning {
      audioEngine.stop()
    }
    if hasInputTap {
      audioEngine.inputNode.removeTap(onBus: 0)
      hasInputTap = false
    }
    recognitionRequest?.endAudio()
    recognitionRequest = nil
    recognitionTask?.cancel()
    recognitionTask = nil
  }
}
