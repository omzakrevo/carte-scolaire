// Calcul des calendriers : grilles de mois, jours fériés (Burkina Faso par défaut).

const monthNamesFr = [
  'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
  'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre',
];

const dayNamesFr = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'];
const dayShortFr = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
const dayLetterFr = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];

int daysInMonth(int year, int month) => DateTime.utc(year, month + 1, 0).day;

/// Grille d'un mois : semaines de 7 cases, 0 pour une case vide.
/// [mondayFirst] : la semaine commence le lundi (habitude en Afrique francophone).
List<List<int>> monthGrid(int year, int month, {bool mondayFirst = true}) {
  final first = DateTime.utc(year, month, 1).weekday; // 1 = lundi … 7 = dimanche
  final offset = mondayFirst ? first - 1 : first % 7;
  final n = daysInMonth(year, month);
  final cells = <int>[for (var i = 0; i < offset; i++) 0, for (var d = 1; d <= n; d++) d];
  while (cells.length % 7 != 0) {
    cells.add(0);
  }
  return [for (var i = 0; i < cells.length; i += 7) cells.sublist(i, i + 7)];
}

/// Dimanche de Pâques (algorithme de Meeus/Jones/Butcher, calendrier grégorien).
DateTime easterSunday(int year) {
  final a = year % 19;
  final b = year ~/ 100;
  final c = year % 100;
  final d = b ~/ 4;
  final e = b % 4;
  final f = (b + 8) ~/ 25;
  final g = (b - f + 1) ~/ 3;
  final h = (19 * a + b - d - g + 15) % 30;
  final i = c ~/ 4;
  final k = c % 4;
  final l = (32 + 2 * e + 2 * i - h - k) % 7;
  final m = (a + 11 * h + 22 * l) ~/ 451;
  final month = (h + l - 7 * m + 114) ~/ 31;
  final day = ((h + l - 7 * m + 114) % 31) + 1;
  return DateTime.utc(year, month, day);
}

String _dm(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

/// Jours fériés du Burkina Faso pour une année (texte modifiable, un par ligne).
/// Les fêtes musulmanes (Ramadan, Tabaski, Maouloud) dépendent de la lune :
/// à ajouter chaque année une fois les dates annoncées.
String defaultHolidaysBF(int year) {
  final easter = easterSunday(year);
  final lines = <(DateTime, String)>[
    (DateTime.utc(year, 1, 1), 'Jour de l\'an'),
    (DateTime.utc(year, 1, 3), 'Soulèvement populaire'),
    (DateTime.utc(year, 3, 8), 'Journée de la femme'),
    (easter.add(const Duration(days: 1)), 'Lundi de Pâques'),
    (DateTime.utc(year, 5, 1), 'Fête du travail'),
    (easter.add(const Duration(days: 39)), 'Ascension'),
    (DateTime.utc(year, 8, 5), 'Indépendance'),
    (DateTime.utc(year, 8, 15), 'Assomption'),
    (DateTime.utc(year, 10, 31), 'Insurrection populaire'),
    (DateTime.utc(year, 11, 1), 'Toussaint'),
    (DateTime.utc(year, 12, 11), 'Proclamation de la République'),
    (DateTime.utc(year, 12, 25), 'Noël'),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return lines.map((e) => '${_dm(e.$1)} ${e.$2}').join('\n');
}

/// Lit le texte des jours fériés : clé (mois, jour) → libellé.
Map<(int, int), String> parseHolidays(String text) {
  final out = <(int, int), String>{};
  final re = RegExp(r'^\s*(\d{1,2})\s*[/.-]\s*(\d{1,2})\s*(.*)$');
  for (final line in text.split('\n')) {
    final m = re.firstMatch(line);
    if (m == null) continue;
    final d = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    if (mo < 1 || mo > 12 || d < 1 || d > 31) continue;
    out[(mo, d)] = m.group(3)!.trim();
  }
  return out;
}

/// Années de l'hégire couvertes par une année grégorienne (ex. 2026 → « 1447-1448 »).
/// Calcul approché, juste à l'année près.
String hijriYears(int year) {
  final h = ((year - 622) * 33 / 32).floor();
  return '$h-${h + 1}';
}
