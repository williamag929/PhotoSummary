import 'dart:math';

const _letters = '23456789ABCDEFGHJKMNPQRSTVWXYZ';

/// P is for PhotoSummary. Loqzen starts its codes with L, so one Zap can serve both.
String newVisitCode(Random random) =>
    'P${List.generate(5, (_) => _letters[random.nextInt(_letters.length)]).join()}';
