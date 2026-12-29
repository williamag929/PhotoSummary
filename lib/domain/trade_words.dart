/// The words of the trade, as they are said on a roof in New York: Spanish with English inside.
const _trade = [
  'roof', 'rufo', 'leak', 'leaks', 'liqueo', 'flashing', 'counter flashing', 'base flashing', 'coping',
  'parapet', 'parapeto', 'membrana', 'TPO', 'EPDM', 'PVC', 'SBS', 'torch', 'patch', 'seam', 'blister',
  'ponding', 'drain', 'roof drain', 'drenaje', 'scupper', 'gutter', 'leader', 'downspout', 'skylight',
  'bulkhead', 'curb', 'pitch pocket', 'insulation', 'ISO board', 'plywood', 'deck', 'sheetrock', 'ceiling',
  'sellador', 'sealant', 'caulking', 'silicone', 'mastic', 'primer', 'shingles', 'bitumen', 'gotera',
  'crew', 'labors', 'foreman', 'superintendent', 'main office', 'field office', 'estimating', 'job site',
  'change order', 'punch list', 'work order', 'daily log', 'Procore', 'scaffold', 'boom lift', 'hoist',
  'dumpster', 'permit', 'cajas de tornillos', 'rollos de membrana', 'cubetas', 'galones', 'pies cuadrados',
  'pies lineales', 'pulgadas', 'squares', //
];

/// What the dictation should expect. The person's own words go first: Apple reads at most a hundred.
List<String> wordsToExpect({required String own, required Iterable<String> projects}) => {
  ...own.split(RegExp(r'[,;\n]')).map((word) => word.trim()).where((word) => word.isNotEmpty),
  ...projects.take(20),
  ..._trade,
}.take(100).toList();

const _roofingEnglish = {
  'rufo': 'roof', 'rufos': 'roofs', 'rufero': 'roofer', 'ruferos': 'roofers', 'liqueo': 'leak',
  'liqueos': 'leaks', 'liqueando': 'leaking', 'flachin': 'flashing', 'flashin': 'flashing',
  'parapeto': 'parapet', 'parapetos': 'parapets', 'sellador': 'sealant', 'labors': 'workers',
  'chiroc': 'sheetrock', 'shirock': 'sheetrock', //
};

final _words = RegExp(r'\p{L}+', unicode: true);

/// A general translator does not know these. "Techo" stays: from inside it is the ceiling.
String withRoofingEnglish(String spanish) =>
    spanish.replaceAllMapped(_words, (m) => _roofingEnglish[m[0]!.toLowerCase()] ?? m[0]!);
