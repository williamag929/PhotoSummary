import 'package:flutter_test/flutter_test.dart';
import 'package:service_visits/domain/visit.dart';
import 'package:service_visits/features/capture/visit_session.dart';

import '../domain/fixtures.dart';
import 'fakes.dart';

void main() {
  late FakePhone phone;
  late VisitSession session;

  setUp(() async {
    phone = await FakePhone.create();
    session = VisitSession(phone.services, visit());
  });
  tearDown(() => phone.folder.deleteSync(recursive: true));

  Visit onPhone() => phone.visits.saved['v1']!;
  Future<void> shoot() async => session.addPhoto(await phone.camera.take());

  test('five photos while talking stay with the note, and the note is whole', () async {
    await session.startTalking();
    for (var i = 1; i <= 5; i++) {
      phone.dictation.say('palabra ' * i);
      await shoot();
    }
    phone.dictation.say('La membrana está levantada junto al drenaje.');
    await session.stopTalking();

    expect(onPhone().points, hasLength(1));
    expect(onPhone().points.single.media, hasLength(5));
    expect(onPhone().points.single.text, 'La membrana está levantada junto al drenaje.');
  });

  test('next point while talking keeps the note where it was said', () async {
    await session.startTalking();
    phone.dictation.say('Primero');
    await session.goToNextPoint();
    await shoot();

    expect(session.talking, Talking.no);
    expect(onPhone().points[0].text, 'Primero');
    expect(onPhone().points[0].media, isEmpty);
    expect(onPhone().points[1].media, hasLength(1));
  });

  test('talking twice in a point adds to the note', () async {
    for (final words in ['Uno.', 'Dos.']) {
      await session.startTalking();
      phone.dictation.say(words);
      await session.stopTalking();
    }
    expect(onPhone().points.single.text, 'Uno. Dos.');
  });

  test('what was said so far is saved without waiting for the end', () async {
    await session.startTalking();
    phone.dictation.say('Si el teléfono muere ahora');
    await Future<void>.delayed(const Duration(milliseconds: 2200));
    expect(onPhone().points.single.text, 'Si el teléfono muere ahora');
  });

  test('without dictation the voice is recorded and waits to be written', () async {
    phone.dictation.works = false;
    expect(await session.startTalking(), isTrue);
    expect(session.talking, Talking.recording);
    await session.stopTalking();

    final audio = onPhone().points.single.media.single;
    expect(audio.kind, MediaKind.audio);
    expect(audio.needsWriting, isTrue);
    expect(phone.files.fileOf('v1', audio.fileName).existsSync(), isTrue);
  });

  test('with no microphone at all it says so and photos still work', () async {
    phone.dictation.works = false;
    phone.recorder.works = false;
    expect(await session.startTalking(), isFalse);
    expect(session.talking, Talking.no);
    await shoot();
    expect(onPhone().points.single.media, hasLength(1));
  });

  test('a photo kept just before the app died comes back', () async {
    await phone.files.keep(visitId: 'v1', mediaId: 'lost', from: await phone.camera.take());
    await session.recover();
    expect(onPhone().points.single.media.single.id, 'lost');
    await session.recover();
    expect(onPhone().points.single.media, hasLength(1));
  });

  test('closing a forgotten visit uses the time given and says it is estimated', () async {
    await shoot();
    final last = start.add(const Duration(minutes: 20));
    await session.close(at: last);
    expect(onPhone().endedAt, last);
    expect(onPhone().endEstimated, isTrue);
    expect(onPhone().status, VisitStatus.review);
  });

  test('the voice stays with the note, and the dictation expects the trade and the own words', () async {
    phone.settings.ownWords = 'estimating desk, Rosa';
    phone.dictation.keepsVoice = true;
    await session.startTalking();
    phone.dictation.say('No hay leaks');
    await session.goToNextPoint();

    final voice = onPhone().points.first.media.single;
    expect(voice.kind, MediaKind.audio);
    expect(voice.needsWriting, isFalse);
    expect(phone.files.fileOf('v1', voice.fileName).existsSync(), isTrue);
    expect(phone.dictation.expected.take(3), ['estimating desk', 'Rosa', varick.name]);
    expect(phone.dictation.expected, contains('leaks'));
    expect(phone.dictation.expected.length, lessThanOrEqualTo(100));
  });

  test('a voice that nobody understood waits to be written', () async {
    phone.dictation.keepsVoice = true;
    await session.startTalking();
    await session.stopTalking();
    expect(onPhone().points.single.media.single.needsWriting, isTrue);
  });
}
