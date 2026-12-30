import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'data.dart';

const navy = Color(0xFF1F2C5C), cream = Color(0xFFF8E9D2), mist = Color(0xFF6F7FA3);
const palette = [0xFFD98C9F, 0xFF6F7FA3, 0xFF9B8EC4, 0xFF7FB09A, 0xFFE0A96D, 0xFF5FA8B5, 0xFF1F2C5C, 0xFFC97B63];
DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);
String fmt(DateTime d, String p) => DateFormat(p, 'pt_BR').format(d);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');
  await initData();
  runApp(MaterialApp(
    title: 'Soninho',
    debugShowCheckedModeBanner: false,
    locale: const Locale('pt', 'BR'),
    supportedLocales: const [Locale('pt', 'BR')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: navy, primary: navy, surface: const Color(0xFFF6F5FA))),
    home: const Home(),
  ));
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  var tab = 0, day = dayOf(DateTime.now());
  List<Item> events = [], notes = [], cats = [];
  String? mood, speech;
  var taps = 0;

  @override
  void initState() {
    super.initState();
    reload().then((_) async {
      for (final e in events.where(repeats)) {
        await remind(e.id, e.data);
      }
    });
    notif.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
  }

  Future<void> reload() async {
    final e = await load('event'), n = await load('note'), c = await load('cat');
    e.sort((a, b) => (a.data['s'] as String).compareTo(b.data['s']));
    if (mounted) setState(() { events = e; notes = n; cats = c; });
  }

  Future<void> react(String img, String text) async {
    final n = ++taps;
    setState(() { mood = img; speech = text; });
    await Future.delayed(const Duration(seconds: 3));
    if (mounted && n == taps) setState(() => mood = speech = null);
  }

  Widget mascot() {
    final h = DateTime.now().hour;
    final (img, text) = h >= 5 && h < 11 ? ('yawn', 'Bom dia... só mais cinco minutinhos?')
        : h >= 11 && h < 14 ? ('eat', 'Hora do almoço! Já comeu?')
        : h >= 14 && h < 22 ? ('sleep', 'Tudo tranquilo. Estou aqui com você.')
        : ('lying', 'Zzz... boa noite, descanse bem.');
    return Card(
      color: Colors.white,
      child: ListTile(
        leading: GestureDetector(
          onTap: () => react('happy', 'Abraço! Gosto muito de você 💙'),
          child: AnimatedSwitcher(duration: const Duration(milliseconds: 400),
              child: Image.asset('assets/${mood ?? img}.png', key: ValueKey(mood ?? img), width: 76, height: 76)),
        ),
        title: Text(speech ?? text, style: const TextStyle(color: navy, fontSize: 14)),
        trailing: IconButton(tooltip: 'Dar um lanche', icon: const Icon(Icons.lunch_dining, color: mist),
            onPressed: () => react('eat', 'Nhac! Que delícia, obrigado!')),
      ),
    );
  }

  Color colorOf(Item e) => Color(cats.where((c) => c.id == e.data['c']).firstOrNull?.data['v'] ?? 0xFF6F7FA3);
  List<Item> on(DateTime d) => events.where((e) => startOn(e.data, d) != null).toList();
  bool repeats(Item e) => (e.data['f'] ?? '') != '';

  /// false = só este dia, true = todos, null = cancelar
  Future<bool?> askAll(String title) => showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        title: Text(title),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Só este')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Todos')),
        ],
      ));

  Future<void> move(Item e, DateTime to) async {
    final occ = startOn(e.data, day);
    if (occ == null || dayOf(occ) == to) return;
    final all = repeats(e) ? await askAll('Mover qual?') : true;
    if (all == null) return;
    final s = DateTime.parse(e.data['s']), len = DateTime.parse(e.data['e']).difference(s);
    DateTime at(DateTime d) => DateTime(d.year, d.month, d.day, s.hour, s.minute);
    if (all) {
      final delta = to.difference(dayOf(occ)).inDays;
      DateTime shift(DateTime d) => DateTime(d.year, d.month, d.day + delta);
      final ns = at(switch (e.data['f'] ?? '') {
        'm' => DateTime(s.year, s.month, to.day),
        'y' => DateTime(s.year, to.month, to.day),
        _ => shift(s),
      });
      e.data['s'] = ns.toIso8601String();
      e.data['e'] = ns.add(len).toIso8601String();
      e.data['w'] = [for (final w in (e.data['w'] ?? []) as List) (w - 1 + delta) % 7 + 1];
      e.data['x'] = [];
    } else {
      final copy = {...e.data, 's': at(to).toIso8601String(), 'e': at(to).add(len).toIso8601String(), 'f': '', 'w': [], 'x': []};
      e.data['x'] = [...(e.data['x'] ?? []), dayOf(occ).toIso8601String()];
      await remind(await save('event', null, copy), copy);
    }
    await save('event', e.id, e.data);
    await remind(e.id, e.data);
    day = to;
    await reload();
    react('happy', 'Prontinho, mudei para ${fmt(to, "d 'de' MMMM")}!');
  }

  Widget calendar() {
    final first = DateTime(day.year, day.month);
    final start = DateTime(day.year, day.month, 1 - first.weekday % 7);
    Widget cell(int i) {
      final d = DateTime(start.year, start.month, start.day + i);
      return Expanded(
        child: DragTarget<Item>(
          onAcceptWithDetails: (x) => move(x.data, d),
          builder: (_, over, __) => InkWell(
            onTap: () => setState(() => day = d),
            child: Container(
              height: 42,
              margin: const EdgeInsets.all(1),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12),
                  color: over.isNotEmpty ? cream : d == day ? navy : null),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('${d.day}', style: TextStyle(color: d == day && over.isEmpty ? Colors.white
                    : holiday(d) != null ? const Color(0xFFC0566B) : d.month == day.month ? navy : Colors.black26)),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (final e in on(d).take(3)) Icon(Icons.circle, size: 6, color: colorOf(e)),
                ]),
              ]),
            ),
          ),
        ),
      );
    }

    Widget arrow(int k, IconData i) => IconButton(icon: Icon(i), onPressed: () => setState(() => day = DateTime(day.year, day.month + k)));
    return Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        arrow(-1, Icons.chevron_left),
        Text(fmt(day, 'MMMM yyyy'), style: const TextStyle(fontSize: 18, color: navy)),
        arrow(1, Icons.chevron_right),
      ]),
      Row(children: [for (final w in ['D', 'S', 'T', 'Q', 'Q', 'S', 'S']) Expanded(child: Center(child: Text(w)))]),
      for (var w = 0; w < 6; w++) Row(children: [for (var i = 0; i < 7; i++) cell(w * 7 + i)]),
      if (holiday(day) != null) Text('🎉 ${holiday(day)}'),
    ]);
  }

  Widget eventCard(Item e) {
    final from = startOn(e.data, day)!;
    final to = from.add(DateTime.parse(e.data['e']).difference(DateTime.parse(e.data['s'])));
    final card = Card(
      color: Color.alphaBlend(colorOf(e).withAlpha(60), Colors.white),
      child: ListTile(
        leading: Icon(Icons.drag_indicator, color: colorOf(e)),
        title: Text('${e.data['t']}${repeats(e) ? ' 🔁' : ''}'),
        subtitle: Text('${fmt(from, 'dd/MM HH:mm')} até ${fmt(to, 'dd/MM HH:mm')}\n${e.data['d']}'),
        onTap: () => editEvent(e),
      ),
    );
    return LongPressDraggable<Item>(data: e, childWhenDragging: Opacity(opacity: .3, child: card),
        feedback: SizedBox(width: 280, child: card), child: card);
  }

  Future<void> editCat([Item? c]) async {
    final name = TextEditingController(text: c?.data['n']);
    int color = c?.data['v'] ?? palette.first;
    await showDialog(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, set) => AlertDialog(
      title: const Text('Tema'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Nome')),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final v in palette) GestureDetector(
          onTap: () => set(() => color = v),
          child: CircleAvatar(backgroundColor: Color(v), child: v == color ? const Icon(Icons.check, color: Colors.white) : null))]),
      ]),
      actions: [
        if (c != null) TextButton(onPressed: () async { await remove(c.id); if (ctx.mounted) Navigator.pop(ctx); }, child: const Text('Excluir')),
        FilledButton(onPressed: () async {
          if (name.text.trim().isEmpty) return;
          await save('cat', c?.id, {'n': name.text.trim(), 'v': color});
          if (ctx.mounted) Navigator.pop(ctx);
        }, child: const Text('Salvar')),
      ],
    )));
    await reload();
  }

  Future<void> editEvent([Item? e]) async {
    final title = TextEditingController(text: e?.data['t']), desc = TextEditingController(text: e?.data['d']);
    var s = e == null ? DateTime(day.year, day.month, day.day, 9) : DateTime.parse(e.data['s']);
    var end = e == null ? s.add(const Duration(hours: 1)) : DateTime.parse(e.data['e']);
    int? cat = e?.data['c'] ?? cats.firstOrNull?.id;
    int r = e?.data['r'] ?? 10;
    String f = e?.data['f'] ?? '';
    final week = <int>{...?(e?.data['w'] as List?)?.cast<int>()};

    Future<DateTime?> pick(BuildContext ctx, DateTime v) async {
      final d = await showDatePicker(context: ctx, initialDate: v, firstDate: DateTime(2020), lastDate: DateTime(2100));
      if (d == null || !ctx.mounted) return null;
      final t = await showTimePicker(context: ctx, initialTime: TimeOfDay.fromDateTime(v));
      return t == null ? null : DateTime(d.year, d.month, d.day, t.hour, t.minute);
    }

    final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => StatefulBuilder(builder: (ctx, set) => Scaffold(
      appBar: AppBar(title: Text(e == null ? 'Novo cartão' : 'Editar cartão'), actions: [
        if (e != null) IconButton(icon: const Icon(Icons.delete_outline), onPressed: () async {
          final all = repeats(e) ? await askAll('Excluir qual?') : true;
          if (all == null) return;
          if (all) {
            await cancelReminders(e.id);
            await remove(e.id);
          } else {
            e.data['x'] = [...(e.data['x'] ?? []), dayOf(startOn(e.data, day)!).toIso8601String()];
            await save('event', e.id, e.data);
            await remind(e.id, e.data);
          }
          if (ctx.mounted) Navigator.pop(ctx, false);
        }),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: title, decoration: const InputDecoration(labelText: 'Título')),
        TextField(controller: desc, decoration: const InputDecoration(labelText: 'Detalhes'), maxLines: null),
        ListTile(title: const Text('Começa'), trailing: Text(fmt(s, 'dd/MM/yy HH:mm')), onTap: () async {
          final v = await pick(ctx, s);
          if (v != null) set(() { final len = end.difference(s); s = v; end = v.add(len); });
        }),
        ListTile(title: const Text('Termina'), trailing: Text(fmt(end, 'dd/MM/yy HH:mm')), onTap: () async {
          final v = await pick(ctx, end);
          if (v != null) set(() => end = v.isBefore(s) ? s : v);
        }),
        DropdownButtonFormField<String>(value: f, decoration: const InputDecoration(labelText: 'Repetir'),
          items: const [('', 'Não repetir'), ('d', 'Todo dia'), ('w', 'Toda semana'), ('m', 'Todo mês'), ('y', 'Todo ano')]
              .map((o) => DropdownMenuItem(value: o.$1, child: Text(o.$2))).toList(),
          onChanged: (v) => set(() { f = v!; if (f == 'w' && week.isEmpty) week.add(s.weekday); })),
        if (f == 'w') Wrap(spacing: 6, children: [
          for (final (i, n) in ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'].indexed)
            FilterChip(label: Text(n), selected: week.contains(i + 1),
                onSelected: (on) => set(() { if (on) { week.add(i + 1); } else if (week.length > 1) { week.remove(i + 1); } })),
        ]),
        if (e != null && repeats(e)) const Text('As alterações valem para todas as repetições.'),
        const Text('Tema (segure para editar)'),
        Wrap(spacing: 8, children: [
          for (final c in cats) GestureDetector(
            onLongPress: () async { await editCat(c); set(() {}); },
            child: ChoiceChip(label: Text(c.data['n']), selected: cat == c.id,
                avatar: CircleAvatar(backgroundColor: Color(c.data['v'])), onSelected: (_) => set(() => cat = c.id))),
          ActionChip(label: const Text('+ Novo'), onPressed: () async { await editCat(); set(() {}); }),
        ]),
        DropdownButtonFormField<int>(value: r, decoration: const InputDecoration(labelText: 'Avisar'),
          items: const [(-1, 'Sem aviso'), (0, 'Na hora'), (10, '10 minutos antes'), (60, '1 hora antes'), (1440, '1 dia antes')]
              .map((o) => DropdownMenuItem(value: o.$1, child: Text(o.$2))).toList(),
          onChanged: (v) => r = v!),
        const SizedBox(height: 20),
        FilledButton(onPressed: () { if (title.text.trim().isNotEmpty) Navigator.pop(ctx, true); }, child: const Text('Salvar')),
      ]),
    ))));
    if (ok == true) {
      final data = {'t': title.text.trim(), 'd': desc.text, 's': s.toIso8601String(), 'e': end.toIso8601String(), 'c': cat, 'r': r, 'f': f, 'w': week.toList(),
          'x': e != null && f == (e.data['f'] ?? '') && s.toIso8601String() == e.data['s'] ? e.data['x'] ?? [] : []};
      final id = await save('event', e?.id, data);
      day = dayOf(s);
      react('happy', 'Anotado! Deixa comigo.');
      try { await remind(id, data); } catch (_) { react('yawn', 'Salvei, mas não consegui criar o aviso.'); }
    }
    await reload();
  }

  Future<void> editNote([Item? n]) async {
    final t = TextEditingController(text: n?.data['t']), b = TextEditingController(text: n?.data['b']);
    var deleted = false;
    await Navigator.push(context, MaterialPageRoute(builder: (ctx) => Scaffold(
      appBar: AppBar(title: const Text('Anotação'), actions: [
        IconButton(icon: const Icon(Icons.delete_outline), onPressed: () { deleted = true; Navigator.pop(ctx); }),
      ]),
      body: Padding(padding: const EdgeInsets.all(16), child: Column(children: [
        TextField(controller: t, decoration: const InputDecoration(hintText: 'Título'), style: const TextStyle(fontSize: 22)),
        Expanded(child: TextField(controller: b, expands: true, maxLines: null, textAlignVertical: TextAlignVertical.top,
            decoration: const InputDecoration(hintText: 'Escreva aqui...', border: InputBorder.none))),
      ])),
    )));
    if (deleted) {
      if (n != null) await remove(n.id);
    } else if ('${t.text}${b.text}'.trim().isNotEmpty) {
      await save('note', n?.id, {'t': t.text, 'b': b.text});
    }
    await reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 90), children: [
      mascot(),
      if (tab == 0) ...[
        calendar(),
        for (final e in on(day)) eventCard(e),
        if (on(day).isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Dia livre. Toque em + para criar um cartão.', textAlign: TextAlign.center)),
      ] else ...[
        for (final n in notes.reversed) Card(color: cream, child: ListTile(
          title: Text(n.data['t'].isEmpty ? 'Sem título' : n.data['t']),
          subtitle: Text(n.data['b'], maxLines: 3, overflow: TextOverflow.ellipsis),
          onTap: () => editNote(n))),
        if (notes.isEmpty) const Center(child: Text('Nenhuma anotação ainda.')),
      ],
    ])),
    floatingActionButton: FloatingActionButton(backgroundColor: navy, foregroundColor: cream,
        onPressed: () => tab == 0 ? editEvent() : editNote(), child: const Icon(Icons.add)),
    bottomNavigationBar: NavigationBar(selectedIndex: tab, onDestinationSelected: (i) => setState(() => tab = i), destinations: const [
      NavigationDestination(icon: Icon(Icons.calendar_month), label: 'Agenda'),
      NavigationDestination(icon: Icon(Icons.edit_note), label: 'Anotações'),
    ]),
  );
}
