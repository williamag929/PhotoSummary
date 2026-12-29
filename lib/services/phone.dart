import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_email_sender/flutter_email_sender.dart';
import 'package:geolocator/geolocator.dart';
import 'package:record/record.dart';
import 'package:share_plus/share_plus.dart';

import 'services.dart';

class PhoneLocator implements Locator {
  @override
  Future<Fix?> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var allowed = await Geolocator.checkPermission();
      if (allowed == LocationPermission.denied) allowed = await Geolocator.requestPermission();
      if (allowed == LocationPermission.denied || allowed == LocationPermission.deniedForever) return null;
      final found = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(timeLimit: Duration(seconds: 10)),
      );
      return (latitude: found.latitude, longitude: found.longitude, accuracyMeters: found.accuracy);
    } on Exception {
      return null;
    }
  }
}

class PhoneRecorder implements VoiceRecorder {
  final _recorder = AudioRecorder();

  @override
  Future<bool> start(File to) async {
    try {
      if (!await _recorder.hasPermission()) return false;
      await _recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc, numChannels: 1), path: to.path);
      return true;
    } on Exception {
      return false;
    }
  }

  @override
  Future<void> stop() => _recorder.stop();
}

class PhoneCamera implements PhotoCamera {
  CameraController? _controller;

  @override
  Future<bool> open() async {
    await close();
    try {
      final cameras = await availableCameras();
      final back = cameras.where((c) => c.lensDirection == CameraLensDirection.back).firstOrNull;
      if (back == null) return false;
      // No audio: the microphone belongs to the dictation.
      final controller = CameraController(back, ResolutionPreset.veryHigh, enableAudio: false);
      await controller.initialize();
      _controller = controller;
      return true;
    } on CameraException {
      return false;
    }
  }

  @override
  Widget preview() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return const SizedBox.expand();
    final size = controller.value.previewSize!;
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(width: size.shortestSide, height: size.longestSide, child: CameraPreview(controller)),
      ),
    );
  }

  @override
  Future<File> take() async => File((await _controller!.takePicture()).path);

  @override
  Future<void> close() async {
    final controller = _controller;
    _controller = null;
    await controller?.dispose();
  }
}

class PhoneMail implements MailComposer {
  @override
  Future<bool> open({
    required String to,
    required String subject,
    required String body,
    required File attachment,
  }) async {
    try {
      await FlutterEmailSender.send(
        Email(recipients: [to], subject: subject, body: body, attachmentPaths: [attachment.path]),
      );
      return true;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<void> share({required File file, required String subject}) =>
      SharePlus.instance.share(ShareParams(files: [XFile(file.path)], subject: subject));
}

/// The iPhone's own translator (iOS 18 or later). It works without signal once the languages are on the phone.
class PhoneTranslator implements Translator {
  static const _channel = MethodChannel('service_visits/translator');

  @override
  Future<bool> available() async {
    try {
      return await _channel.invokeMethod<bool>('available') ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<List<String>> toEnglish(List<String> texts) async {
    final translated = await _channel.invokeListMethod<String>('toEnglish', texts);
    if (translated == null || translated.length != texts.length) throw PlatformException(code: 'incomplete');
    return translated;
  }
}
