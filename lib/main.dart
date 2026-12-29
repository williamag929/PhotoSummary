import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'app/app.dart';
import 'data/app_database.dart';
import 'data/media_files.dart';
import 'data/project_store.dart';
import 'data/visit_store.dart';
import 'services/phone.dart';
import 'services/phone_dictation.dart';
import 'services/services.dart';
import 'services/settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final db = await openAppDatabase();
  runApp(
    ServiceVisitsApp(
      services: AppServices(
        projects: ProjectStore(db),
        visits: VisitStore(db),
        files: MediaFiles(await getApplicationSupportDirectory()),
        settings: Settings(await SharedPreferences.getInstance()),
        locator: PhoneLocator(),
        dictation: Platform.isIOS ? IPhoneDictation() : PhoneDictation(),
        recorder: PhoneRecorder(),
        camera: PhoneCamera(),
        mail: PhoneMail(),
        translator: PhoneTranslator(),
        newId: const Uuid().v4,
      ),
    ),
  );
}
