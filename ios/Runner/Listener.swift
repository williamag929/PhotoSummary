import AVFoundation
import Flutter
import Speech
import UIKit

/// The iPhone's speech recognition with our own vocabulary, keeping the voice in a file at the same time.
/// The microphone stays open while recognition starts again after a pause, so nothing said is lost.
final class Listener {
  private static let regions = [
    "es": ["es-US", "es-MX", "es-CO", "es-419", "es-ES"],
    "en": ["en-US"],
  ]

  private let channel: FlutterMethodChannel
  private var observers: [NSObjectProtocol] = []

  private var recognizer: SFSpeechRecognizer?
  private var task: SFSpeechRecognitionTask?
  private var engine: AVAudioEngine?
  private var vocabulary: [String] = []

  // Shared with the audio thread.
  private let lock = NSLock()
  private var request: SFSpeechAudioBufferRecognitionRequest?
  private var voice: AVAudioFile?
  private var voiceURL: URL?
  private var voiceSeconds = 0.0

  private var done = ""
  private var now = ""
  private var utteranceEnded = false
  private var wanted = false
  private var onlyOnPhone = false
  private var failures = 0
  private var whenOver: (() -> Void)?

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "service_visits/listener", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "start":
        guard let self, let options = call.arguments as? [String: Any] else { return result(false) }
        self.askPermission { allowed in result(allowed && self.start(options)) }
      case "stop":
        guard let self else { return result(nil) }
        self.stop(result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    let center = NotificationCenter.default
    let resume: (Notification) -> Void = { [weak self] _ in self?.reopenMicrophone() }
    observers = [
      center.addObserver(
        forName: .AVAudioEngineConfigurationChange, object: nil, queue: .main, using: resume),
      center.addObserver(
        forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main, using: resume),
      center.addObserver(
        forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
      ) { note in
        let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
        if type == AVAudioSession.InterruptionType.ended.rawValue { resume(note) }
      },
    ]
  }

  private func askPermission(_ then: @escaping (Bool) -> Void) {
    SFSpeechRecognizer.requestAuthorization { status in
      guard status == .authorized else { return DispatchQueue.main.async { then(false) } }
      AVAudioSession.sharedInstance().requestRecordPermission { allowed in
        DispatchQueue.main.async { then(allowed) }
      }
    }
  }

  private func start(_ options: [String: Any]) -> Bool {
    guard !wanted, whenOver == nil else { return false }
    let language = options["language"] as? String ?? "es"
    let supported = SFSpeechRecognizer.supportedLocales().map {
      $0.identifier.replacingOccurrences(of: "_", with: "-")
    }
    guard let region = Listener.regions[language]?.first(where: supported.contains),
      let recognizer = SFSpeechRecognizer(locale: Locale(identifier: region)), recognizer.isAvailable
    else { return false }
    self.recognizer = recognizer
    vocabulary = options["words"] as? [String] ?? []
    done = ""
    now = ""
    utteranceEnded = false
    onlyOnPhone = false
    failures = 0
    lock.lock()
    voice = nil
    voiceSeconds = 0
    voiceURL = (options["voice"] as? String).map { URL(fileURLWithPath: $0) }
    lock.unlock()
    wanted = true
    listen(after: 0)
    if openMicrophone() { return true }
    wanted = false
    task?.cancel()
    task = nil
    setRequest(nil)
    return false
  }

  private func openMicrophone() -> Bool {
    do {
      let session = AVAudioSession.sharedInstance()
      // The camera is open too: this leaves its picture alone.
      try session.setCategory(
        .playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth, .mixWithOthers])
      try session.setActive(true, options: .notifyOthersOnDeactivation)
      try? session.setAllowHapticsAndSystemSoundsDuringRecording(true)
      // A new engine each time: an old one remembers the format of another microphone and crashes.
      let engine = AVAudioEngine()
      let input = engine.inputNode
      let format = input.inputFormat(forBus: 0)
      guard format.channelCount > 0, format.sampleRate > 0 else { return false }
      input.installTap(onBus: 0, bufferSize: 2048, format: nil) { [weak self] buffer, _ in
        self?.hear(buffer)
      }
      engine.prepare()
      try engine.start()
      self.engine = engine
      return true
    } catch {
      return false
    }
  }

  private func closeMicrophone() {
    engine?.inputNode.removeTap(onBus: 0)
    engine?.stop()
    engine = nil
  }

  /// After a call, another microphone or coming back to the app.
  private func reopenMicrophone() {
    guard wanted, engine?.isRunning != true else { return }
    closeMicrophone()
    _ = openMicrophone()
  }

  /// On the audio thread.
  private func hear(_ buffer: AVAudioPCMBuffer) {
    lock.lock()
    defer { lock.unlock() }
    request?.append(buffer)
    if voice == nil, voiceSeconds == 0, let url = voiceURL {
      voice = try? AVAudioFile(
        forWriting: url,
        settings: [
          AVFormatIDKey: kAudioFormatMPEG4AAC,
          AVSampleRateKey: buffer.format.sampleRate,
          AVNumberOfChannelsKey: buffer.format.channelCount,
          AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue,
        ],
        commonFormat: buffer.format.commonFormat,
        interleaved: buffer.format.isInterleaved)
      if voice == nil { voiceURL = nil }
    }
    // Another microphone may come with another format, which this file can't take.
    if let voice, voice.processingFormat == buffer.format, (try? voice.write(from: buffer)) != nil {
      voiceSeconds += Double(buffer.frameLength) / buffer.format.sampleRate
    }
  }

  private func setRequest(_ next: SFSpeechAudioBufferRecognitionRequest?) {
    lock.lock()
    request = next
    lock.unlock()
  }

  private func listen(after seconds: Double) {
    let next = SFSpeechAudioBufferRecognitionRequest()
    next.shouldReportPartialResults = true
    next.taskHint = .dictation
    next.contextualStrings = vocabulary
    next.requiresOnDeviceRecognition = onlyOnPhone
    if #available(iOS 16.0, *) { next.addsPunctuation = true }
    // It keeps what is said from now on, even before recognition begins.
    setRequest(next)
    DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
      guard let self, self.request === next else { return }
      self.task = self.recognizer?.recognitionTask(with: next) { [weak self] result, error in
        DispatchQueue.main.async { self?.heard(result, error, by: next) }
      }
    }
  }

  private func heard(
    _ result: SFSpeechRecognitionResult?, _ error: Error?, by source: SFSpeechAudioBufferRecognitionRequest
  ) {
    guard source === request else { return }
    if let result {
      let text = result.bestTranscription.formattedString
      if !text.isEmpty {
        failures = 0
        if utteranceEnded, startsAgain(text) { closePiece() }
        if #available(iOS 14.0, *) { utteranceEnded = result.speechRecognitionMetadata != nil }
        now = text
        channel.invokeMethod("heard", arguments: whole)
      }
    }
    guard error != nil || result?.isFinal == true else { return }
    closePiece()
    task = nil
    if !wanted {
      setRequest(nil)
      whenOver?()
      return
    }
    if error != nil {
      failures += 1
      // Without signal Apple's servers fail; the phone itself may know the language.
      if failures == 2, recognizer?.supportsOnDeviceRecognition == true { onlyOnPhone = true }
    }
    // The voice is still being kept, so it can be written down later.
    if failures > 20 { return setRequest(nil) }
    listen(after: error == nil ? 0 : 0.3)
  }

  /// After a pause the recognizer may forget what it had and begin with the new words alone.
  private func startsAgain(_ text: String) -> Bool {
    text.count * 2 < now.count || text.prefix(6).lowercased() != now.prefix(6).lowercased()
  }

  private var whole: String {
    [done, now].filter { !$0.isEmpty }.joined(separator: " ")
  }

  private func closePiece() {
    done = whole
    now = ""
    utteranceEnded = false
  }

  private func stop(_ result: @escaping FlutterResult) {
    guard wanted else { return result(["text": whole, "seconds": 0.0]) }
    wanted = false
    closeMicrophone()
    var answered = false
    let answer = { [weak self] in
      guard let self, !answered else { return }
      answered = true
      self.whenOver = nil
      self.closePiece()
      self.task?.cancel()
      self.task = nil
      self.lock.lock()
      self.request = nil
      // Letting go of the file is what finishes it.
      self.voice = nil
      let seconds = self.voiceSeconds
      self.lock.unlock()
      try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
      result(["text": self.done, "seconds": seconds])
    }
    whenOver = answer
    if let task, task.state != .completed {
      request?.endAudio()
      // The last words arrive a moment after the end.
      DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: answer)
    } else {
      answer()
    }
  }
}
