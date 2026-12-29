import 'package:flutter/widgets.dart';

import '../domain/job_data.dart';

/// Every word a person sees, in Spanish and English, following the phone.
class S {
  const S._(this._es);

  factory S.of(BuildContext context) => S._(Localizations.localeOf(context).languageCode == 'es');

  final bool _es;

  String _(String es, String en) => _es ? es : en;

  // Today
  String visitsToday(int n) => switch (n) {
    0 => _('Hoy', 'Today'),
    1 => _('1 visita hoy', '1 visit today'),
    _ => _('$n visitas hoy', '$n visits today'),
  };
  String get noVisits => _('Aún no hay visitas.', 'No visits yet.');
  String get startVisit => _('Iniciar visita', 'Start visit');
  String get continueVisit => _('Continuar visita', 'Continue visit');
  String get callNote => _('Nota de una llamada', 'Note from a call');
  String get sent => _('Enviado', 'Sent');
  String get inProgress => _('En curso', 'In progress');
  String get toReview => _('Falta revisar y enviar', 'Review and send');
  String get toSend => _('Falta enviar', 'Not sent yet');
  String get settings => _('Ajustes y proyectos', 'Settings and projects');
  String leftOpen(String project, String time) => _(
    'La visita a $project quedó abierta desde las $time.',
    'The visit to $project was left open since $time.',
  );
  String closeAt(String time) => _('Cerrarla a las $time', 'Close it at $time');
  String get keepGoing => _('Seguir en ella', 'Keep going');

  // Start
  String get back => _('Volver', 'Back');
  String get looking => _('Buscando dónde estás', 'Finding where you are');
  String get hereQuestion => _('¿Estás aquí?', 'Are you here?');
  String get whereQuestion => _('¿Dónde estás?', 'Where are you?');
  String away(int meters) => _('A $meters metros.', '$meters meters away.');
  String get yesStart => _('Sí, empezar', 'Yes, start');
  String get otherProject => _('Otro proyecto', 'Another project');
  String get chooseLater => _('Elegir después', 'Choose later');
  String get newProject => _('Nuevo proyecto', 'New project');
  String get noProject => _('Sin proyecto', 'No project');

  // Capture
  String point(int n) => _('Punto $n', 'Point $n');
  String get closeVisit => _('Cerrar visita', 'Close visit');
  String get photo => _('Foto', 'Photo');
  String get talk => _('Hablar', 'Talk');
  String get stop => _('Terminar', 'Stop');
  String get nextPoint => _('Siguiente punto', 'Next point');
  String get write => _('Escribir', 'Write');
  String get recording =>
      _('Grabando tu voz. Después la escribes.', 'Recording your voice. You can write it down later.');
  String get listening => _('Te escucho', 'Listening');
  String captured(int photos, bool note) {
    if (photos == 0) return _('1 nota', '1 note');
    final shots = photos == 1 ? _('1 foto', '1 photo') : _('$photos fotos', '$photos photos');
    return note ? _('$shots y nota', '$shots and a note') : shots;
  }

  String get noCamera => _(
    'La cámara no está disponible. Permítela en los ajustes del teléfono. Mientras tanto puedes hablar o escribir.',
    'The camera is not available. Allow it in the phone settings. Meanwhile you can talk or write.',
  );
  String get noMicrophone => _(
    'El micrófono no está disponible. Permítelo en los ajustes del teléfono o escribe la nota.',
    'The microphone is not available. Allow it in the phone settings, or write the note.',
  );
  String get notSaved => _(
    'No se pudo guardar. Revisa el espacio libre del teléfono e inténtalo otra vez.',
    'It could not be saved. Check the free space on the phone and try again.',
  );

  // Review
  String get projectMissing => _('Falta el proyecto', 'The project is missing');
  String get audioMissing => _('Falta escribir un audio', 'An audio is not written down');
  String get nothingYet => _('La visita está vacía', 'The visit is empty');
  String notesMissing(int n) =>
      n == 1 ? _('Falta una nota', 'A note is missing') : _('Faltan $n notas', '$n notes are missing');
  String get readyToApprove => _('Revisa y aprueba', 'Review and approve');
  String get whatDidYouSee => _('¿Qué viste aquí?', 'What did you see here?');
  String get chooseProject => _('Elegir proyecto', 'Choose project');
  String get approve => _('Aprobar reporte', 'Approve report');
  String approveWithout(int n) => n == 1
      ? _('Aprobar sin esa nota', 'Approve without it')
      : _('Aprobar sin esas notas', 'Approve without them');
  String get writeAudioFirst =>
      _('Escucha el audio, escríbelo y toca Listo.', 'Listen to the audio, write it down and tap Done.');
  String get addSomething => _('Agrega al menos una foto o una nota.', 'Add at least one photo or a note.');
  String get makingPdf => _('Creando el PDF', 'Making the PDF');
  String pending(String action) => _('Pendiente: $action', 'Pending: $action');
  String get noteLabel => _('Qué viste', 'What you saw');
  String get pendingLabel => _('Qué queda pendiente', 'What is still pending');
  String get assignedLabel => _('Quién lo hace', 'Who does it');
  String get done => _('Listo', 'Done');
  String get cancel => _('Cancelar', 'Cancel');
  String get addPhotos => _('Agregar fotos', 'Add photos');
  String get movePhoto => _('Mover la foto a', 'Move the photo to');
  String get listen => _('Escuchar', 'Listen');
  String get whoCalled => _('Quién llamó', 'Who called');
  String get call => _('Llamada', 'Call');

  String jobData(JobKind kind) => switch (kind) {
    JobKind.measure => _('Medida', 'Measurement'),
    JobKind.material => _('Material', 'Material'),
    JobKind.labor => _('Personal', 'Labor'),
  };
  String jobDataMissing(JobKind kind, String words) => switch (kind) {
    JobKind.measure => _('$words: ¿en pies o pulgadas?', '$words: in feet or inches?'),
    _ => _('$words: ¿de qué?', '$words: of what?'),
  };

  // English report
  String get reportInEnglish => _('Reporte en inglés', 'Report in English');
  String get checkEnglish => _('Revisa el inglés', 'Check the English');
  String get translating => _('Traduciendo', 'Translating');
  String get notTranslated => _(
    'No se pudo traducir. La primera vez hace falta internet para bajar el idioma. '
        'También puedes volver y apagar "Reporte en inglés".',
    'It could not be translated. The first time needs internet to download the language. '
        'You can also go back and turn off "Report in English".',
  );
  String get tryAgain => _('Intentar otra vez', 'Try again');
  String get checkFigures => _('Revisa las cifras: no coinciden.', 'Check the figures: they do not match.');
  String get englishMissing => _('Falta un texto en inglés.', 'An English text is missing.');

  // Send
  String get reportReady => _('Tu reporte está listo', 'Your report is ready');
  String get openMail => _('Abrir el correo', 'Open the email');
  String get sendLater => _('Enviar más tarde', 'Send later');
  String get to => _('Para', 'To');
  String get goesToProcore => _('Se sube solo a este proyecto', 'Uploads by itself to this project');
  String get emailOnly => _('No, solo por correo', 'No, email only');
  String get didYouSend => _('¿Enviaste el correo?', 'Did you send the email?');
  String get yesSent => _('Sí, lo envié', 'Yes, I sent it');
  String get notYet => _('Todavía no', 'Not yet');
  String get sharePdf => _('Compartir PDF', 'Share PDF');
  String get fix => _('Corregir', 'Correct it');
  String get noMail => _(
    'Este teléfono no tiene una cuenta en la app Mail. Agrégala en los ajustes, o comparte el PDF. '
        'El asunto ya está copiado: pégalo tal cual en el correo.',
    'This phone has no account in the Mail app. Add one in the settings, or share the PDF. '
        'The subject is already copied: paste it as it is in the email.',
  );

  // Settings and projects
  String get yourName => _('Tu nombre, como sale en el reporte', 'Your name, as the report shows it');
  String get reportEmail => _('A qué correo van los reportes', 'Which email gets the reports');
  String get spokenLanguage => _('En qué idioma hablas', 'Which language you speak');
  String get language => _('Idioma', 'Language');
  String get spanish => _('Español', 'Spanish');
  String get english => _('Inglés', 'English');
  String get ownWords => _('Palabras que debe reconocer', 'Words it should recognize');
  String get ownWordsHelp => _(
    'Nombres y palabras que el dictado escribe mal, separadas por comas. Ejemplo: main office, estimating',
    'Names and words the dictation gets wrong, separated by commas. Example: main office, estimating',
  );
  String get projects => _('Proyectos', 'Projects');
  String get projectName => _('Nombre o dirección', 'Name or address');
  String get fullAddress => _('Dirección completa', 'Full address');
  String get useThisPlace => _('Guardar que está donde estoy ahora', 'Save that it is where I am now');
  String get placeSaved => _('Ubicación guardada', 'Location saved');
  String get noPlace => _('No se pudo leer la ubicación', 'The location could not be read');
  String get procoreCompany => _('Número de la compañía en Procore', 'Procore company number');
  String get procoreProject => _('Número del proyecto en Procore', 'Procore project number');
  String get bothProcore =>
      _('Pon los dos números de Procore, o ninguno.', 'Enter both Procore numbers, or neither.');
  String get nameNeeded => _('Escribe el nombre del proyecto.', 'Enter the project name.');
  String get save => _('Guardar', 'Save');
  String get archive => _('Archivar proyecto', 'Archive project');
  String get welcome => _('Antes de empezar', 'Before you start');
}
