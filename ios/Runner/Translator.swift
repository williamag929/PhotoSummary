import Flutter
import SwiftUI
import Translation
import UIKit

/// Apple only gives its translator to a SwiftUI view, so an invisible one is on screen while it works.
final class Translator {
  private let channel: FlutterMethodChannel
  private weak var screen: UIViewController?
  private var host: UIViewController?
  private var answer: FlutterResult?

  init(screen: FlutterViewController) {
    self.screen = screen
    channel = FlutterMethodChannel(
      name: "service_visits/translator", binaryMessenger: screen.binaryMessenger)
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "available":
        if #available(iOS 18.0, *) { result(true) } else { result(false) }
      case "toEnglish":
        guard #available(iOS 18.0, *), let self, let texts = call.arguments as? [String] else {
          result(FlutterError(code: "unavailable", message: nil, details: nil))
          return
        }
        self.translate(texts, result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  @available(iOS 18.0, *)
  private func translate(_ texts: [String], _ result: @escaping FlutterResult) {
    // The person went back and asked again: the first request is over.
    finish(FlutterError(code: "replaced", message: nil, details: nil))
    guard let screen else {
      result(FlutterError(code: "unavailable", message: nil, details: nil))
      return
    }
    answer = result
    weak var mine: UIViewController?
    let view = TranslatingView(texts: texts) { [weak self] outcome in
      guard let self, self.host === mine else { return }
      switch outcome {
      case .success(let translated):
        self.finish(translated)
      case .failure(let error):
        self.finish(
          FlutterError(code: "failed", message: String(describing: error), details: nil))
      }
    }
    let host = UIHostingController(rootView: view)
    mine = host
    self.host = host
    host.view.backgroundColor = .clear
    host.view.isUserInteractionEnabled = false
    host.view.frame = CGRect(x: 0, y: 0, width: 1, height: 1)
    screen.addChild(host)
    screen.view.addSubview(host.view)
    host.didMove(toParent: screen)
  }

  private func finish(_ value: Any) {
    host?.willMove(toParent: nil)
    host?.view.removeFromSuperview()
    host?.removeFromParent()
    host = nil
    let waiting = answer
    answer = nil
    waiting?(value)
  }
}

@available(iOS 18.0, *)
private struct TranslatingView: View {
  let texts: [String]
  let done: @MainActor (Result<[String], Error>) -> Void

  var body: some View {
    Color.clear.translationTask(
      source: Locale.Language(identifier: "es"), target: Locale.Language(identifier: "en")
    ) { session in
      do {
        let requests = texts.enumerated().map {
          TranslationSession.Request(sourceText: $0.element, clientIdentifier: String($0.offset))
        }
        var translated = [String?](repeating: nil, count: texts.count)
        for response in try await session.translations(from: requests) {
          if let id = response.clientIdentifier, let index = Int(id) {
            translated[index] = response.targetText
          }
        }
        let whole = translated.compactMap { $0 }
        await done(.success(whole))
      } catch {
        await done(.failure(error))
      }
    }
  }
}
