import 'dart:convert';
import 'dart:math';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:timezone/data/latest.dart' as tzd;
import 'package:timezone/timezone.dart' as tz;

class Item {
  Item(this.id, this.data);
  int id;
  Map<String, dynamic> data;
}

late Database db;
final notif = FlutterLocalNotificationsPlugin();

Future<void> initData() async {
  db = await openDatabase(join(await getDatabasesPath(), 'soninho.db'),
      version: 1, onCreate: (d, _) async {
    await d.execute('CREATE TABLE items(id INTEGER PRIMARY KEY AUTOINCREMENT, kind TEXT, data TEXT)');
    for (final c in [('Amor', 0xFFD98C9F), ('Trabalho', 0xFF6F7FA3), ('Estudos', 0xFF9B8EC4), ('Saúde', 0xFF7FB09A)]) {
      await d.insert('items', {'kind': 'cat', 'data': jsonEncode({'n': c.$1, 'v': c.$2})});
    }
  });
  tzd.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation(await FlutterTimezone.getLocalTimezone()));
  await notif.initialize(const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
}

Future<List<Item>> load(String kind) async =>
    (await db.query('items', where: 'kind = ?', whereArgs: [kind], orderBy: 'id'))
        .map((r) => Item(r['id'] as int, jsonDecode(r['data'] as String)))
        .toList();

Future<int> save(String kind, int? id, Map<String, dynamic> data) async {
  final row = {'kind': kind, 'data': jsonEncode(data)};
  if (id == null) return db.insert('items', row);
  await db.update('items', row, where: 'id = ?', whereArgs: [id]);
  return id;
}

Future<void> remove(int id) => db.delete('items', where: 'id = ?', whereArgs: [id]);

/// Uma ocorrência do evento começa no dia d?
bool startsOn(Map<String, dynamic> e, DateTime d) {
  final s = DateTime.parse(e['s']), first = DateTime(s.year, s.month, s.day);
  if (d.isBefore(first) || ((e['x'] ?? []) as List).contains(d.toIso8601String())) return false;
  final clamped = min(s.day, DateTime(d.year, d.month + 1, 0).day); // dia 31 em mês curto
  return switch (e['f'] ?? '') {
    'd' => true,
    'w' => ((e['w'] ?? [s.weekday]) as List).contains(d.weekday),
    'm' => d.day == clamped,
    'y' => d.month == s.month && d.day == clamped,
    _ => d == first,
  };
}

/// Início da ocorrência que cobre o dia d (ou null).
DateTime? startOn(Map<String, dynamic> e, DateTime d) {
  final s = DateTime.parse(e['s']), end = DateTime.parse(e['e']);
  final span = DateTime(end.year, end.month, end.day).difference(DateTime(s.year, s.month, s.day)).inDays;
  for (var k = 0; k <= span; k++) {
    final c = DateTime(d.year, d.month, d.day - k);
    if (startsOn(e, c)) return DateTime(c.year, c.month, c.day, s.hour, s.minute);
  }
  return null;
}

Future<void> cancelReminders(int id) async {
  for (var i = 0; i < 30; i++) {
    await notif.cancel(id * 100 + i);
  }
}

/// Agenda os próximos 30 avisos; é renovado sempre que o app abre.
Future<void> remind(int id, Map<String, dynamic> e) async {
  await cancelReminders(id);
  if (e['r'] < 0) return;
  final s = DateTime.parse(e['s']), now = DateTime.now();
  final starts = <DateTime>[if ((e['f'] ?? '') == '') s];
  if ((e['f'] ?? '') != '') {
    final from = s.isAfter(now) ? s : now;
    for (var k = 0; k < 3700 && starts.length < 30; k++) {
      final d = DateTime(from.year, from.month, from.day + k);
      final o = DateTime(d.year, d.month, d.day, s.hour, s.minute);
      if (startsOn(e, d) && o.subtract(Duration(minutes: e['r'])).isAfter(now)) starts.add(o);
    }
  }
  for (var i = 0; i < starts.length; i++) {
    final when = starts[i].subtract(Duration(minutes: e['r']));
    if (!when.isAfter(now)) continue;
    await notif.zonedSchedule(
      id * 100 + i, 'Soninho lembrou 💙', e['t'], tz.TZDateTime.from(when, tz.local),
      const NotificationDetails(android: AndroidNotificationDetails('agenda', 'Lembretes', importance: Importance.max, priority: Priority.high)),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
    );
  }
}

/// Feriados nacionais, estaduais (SP/RJ) e municipais, calculados para qualquer ano.
String? holiday(DateTime d) {
  final y = d.year, a = y % 19, b = y ~/ 100, c = y % 100;
  final h = (19 * a + b - b ~/ 4 - (b - (b + 8) ~/ 25 + 1) ~/ 3 + 15) % 30;
  final l = (32 + 2 * (b % 4) + 2 * (c ~/ 4) - h - c % 4) % 7;
  final m = (a + 11 * h + 22 * l) ~/ 451, n = h + l - 7 * m + 114;
  DateTime easter(int off) => DateTime(y, n ~/ 31, n % 31 + 1 + off);
  final moving = {easter(-47): 'Carnaval', easter(-2): 'Sexta-feira Santa', easter(0): 'Páscoa', easter(60): 'Corpus Christi'};
  const fixed = {'1/1': 'Ano Novo', '21/4': 'Tiradentes', '1/5': 'Dia do Trabalho', '7/9': 'Independência', '12/10': 'N. Sra. Aparecida', '2/11': 'Finados', '15/11': 'Proclamação da República', '20/11': 'Consciência Negra', '25/12': 'Natal',
    '19/3': 'São José (São José dos Campos)', '27/7': 'Aniversário de São José dos Campos',
    '3/4': 'Aniversário de Jacareí',
    '13/6': 'Santo Antônio (Volta Redonda)', '17/7': 'Aniversário de Volta Redonda',
    '9/7': 'Revolução Constitucionalista (SP)', '23/4': 'São Jorge (RJ)'};
  final found = [fixed['${d.day}/${d.month}'], moving[DateTime(y, d.month, d.day)]].whereType<String>();
  return found.isEmpty ? null : found.join(' · ');
}
