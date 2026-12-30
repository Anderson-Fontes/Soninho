import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'data.dart';

const navy = Color(0xFF202D5B);
const cream = Color(0xFFF4E5C8);
const charcoal = Color(0xFF414044);
const mist = Color(0xFF7B88A7);
const canvas = Color(0xFFF5F5F7);
const palette = [
  0xFF202D5B, 0xFFF4E5C8, 0xFF414044, 0xFF7B88A7,
  0xFFB8C7E0, 0xFF9BBFA8, 0xFFD9A6A6, 0xFFE5B96F,
  0xFFB7A1D8, 0xFF7FB9C5, 0xFFDB8FBA, 0xFF8DAD6F,
  0xFFDF8065, 0xFF6F91C7, 0xFFB8A99A, 0xFF78909C,
];
final ValueNotifier<ThemeMode> soninhoThemeMode = ValueNotifier(ThemeMode.light);
DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);
String fmt(DateTime d, String p) => DateFormat(p, 'pt_BR').format(d);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');
  await initData();
  runApp(ValueListenableBuilder<ThemeMode>(
    valueListenable: soninhoThemeMode,
    builder: (context, mode, _) => MaterialApp(
    title: 'Soninho',
    debugShowCheckedModeBanner: false,
    locale: const Locale('pt', 'BR'),
    supportedLocales: const [Locale('pt', 'BR')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    themeMode: mode,
    darkTheme: ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF101522),
      colorScheme: ColorScheme.fromSeed(seedColor: navy, brightness: Brightness.dark, surface: const Color(0xFF1B2233)),
      appBarTheme: const AppBarTheme(backgroundColor: Color(0xFF101522), foregroundColor: cream, elevation: 0),
      cardTheme: CardThemeData(color: const Color(0xFF1B2233), elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        margin: const EdgeInsets.symmetric(vertical: 6)),
      navigationBarTheme: NavigationBarThemeData(backgroundColor: const Color(0xFF1B2233), indicatorColor: navy.withAlpha(190),
        labelTextStyle: WidgetStateProperty.all(const TextStyle(fontWeight: FontWeight.w600))),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(backgroundColor: cream, foregroundColor: navy),
      inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: const Color(0xFF101522),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
    ),
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: canvas,
      colorScheme: ColorScheme.fromSeed(seedColor: navy, primary: navy, surface: Colors.white),
      appBarTheme: const AppBarTheme(backgroundColor: canvas, foregroundColor: navy, elevation: 0),
      cardTheme: CardThemeData(
        color: Colors.white, elevation: 2, shadowColor: navy.withAlpha(18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        margin: const EdgeInsets.symmetric(vertical: 6),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white, indicatorColor: cream.withAlpha(180),
        labelTextStyle: WidgetStateProperty.all(const TextStyle(fontWeight: FontWeight.w600)),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(backgroundColor: navy, foregroundColor: cream),
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: canvas,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      ),
    ),
    home: const Home(),
  )));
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
  int walkFrame = 1;
  Timer? walkTimer;

  bool get isDark => Theme.of(context).brightness == Brightness.dark;
  Color get surfaceTone => isDark ? const Color(0xFF252D40) : Colors.white;
  Color get foregroundTone => isDark ? const Color(0xFFECEFF7) : navy;
  Color get mutedTone => isDark ? const Color(0xFFAAB4CC) : mist;
  Color get canvasTone => isDark ? const Color(0xFF101522) : canvas;

  @override
  void initState() {
    super.initState();

    // Alterna os 8 PNGs para animar o Soninho caminhando.
    walkTimer = Timer.periodic(const Duration(milliseconds: 140), (_) {
      if (!mounted || mood != null) return;
      setState(() => walkFrame = walkFrame % 8 + 1);
    });

    reload().then((_) async {
      for (final e in events.where(repeats)) {
        await remind(e.id, e.data);
      }
    });
    notif.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
  }

  @override
  void dispose() {
    walkTimer?.cancel();
    super.dispose();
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
    final (img, text) = h >= 5 && h < 11
        ? ('yawn', 'Bom dia! Vamos começar com calma?')
        : h >= 11 && h < 14
            ? ('eat', 'Pausa para recarregar as energias!')
            : h >= 14 && h < 22
                ? ('sleep', 'Um passo de cada vez. Você consegue!')
                : ('lying', 'Está na hora de desacelerar. Zzz...');
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [navy, Color(0xFF354578)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: navy.withAlpha(35), blurRadius: 18, offset: const Offset(0, 7))],
      ),
      child: Row(children: [
        GestureDetector(
          onTap: () => react('happy', 'Amo você! 💙'),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 110),
            transitionBuilder: (child, animation) =>
                FadeTransition(opacity: animation, child: child),
            child: Image.asset(
              mood == null
                  ? 'assets/walk_${walkFrame.toString().padLeft(2, '0')}.png'
                  : 'assets/$mood.png',
              key: ValueKey(mood ?? 'walk_$walkFrame'),
              width: 82,
              height: 82,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => const Icon(
                Icons.pets_rounded,
                color: cream,
                size: 58,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('SONINHO • SEU COMPANHEIRO', style: TextStyle(color: cream, fontSize: 10, letterSpacing: 1.1, fontWeight: FontWeight.bold)),
          const SizedBox(height: 5),
          Text(speech ?? text, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
        ])),
        IconButton(tooltip: isDark ? 'Ativar modo claro' : 'Ativar modo escuro',
          icon: Icon(isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, color: cream),
          onPressed: () => soninhoThemeMode.value = isDark ? ThemeMode.light : ThemeMode.dark),
        IconButton(tooltip: 'Dar um lanche', icon: const Icon(Icons.restaurant, color: cream),
          onPressed: () => react('eat', 'Nhac! Que delícia, obrigado!')),
      ]),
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
      await save('event', e.id, e.data);
      await remind(await save('event', null, copy), copy);
    }
    if (all) await save('event', e.id, e.data);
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
      final selected = dayOf(d) == dayOf(day);
      final items = on(d);
      return Expanded(child: DragTarget<Item>(
        onAcceptWithDetails: (details) => move(details.data, dayOf(d)),
        builder: (_, over, __) => InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => day = dayOf(d)),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 48, margin: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: over.isNotEmpty ? cream : selected ? navy : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: selected ? Border.all(color: mist.withAlpha(90), width: 1.2) : null,
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('${d.day}', style: TextStyle(fontSize: 13, fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                color: selected && over.isEmpty ? Colors.white : d.month == day.month ? foregroundTone : mutedTone.withAlpha(130))),
              const SizedBox(height: 3),
              Wrap(spacing: 2, alignment: WrapAlignment.center, children: [
                for (final e in items.take(4)) Container(width: 4, height: 4,
                  decoration: BoxDecoration(color: selected && over.isEmpty ? cream : colorOf(e), shape: BoxShape.circle)),
              ]),
            ]),
          ),
        ),
      ));
    }
    Widget arrow(int k, IconData i) => IconButton(
      style: IconButton.styleFrom(backgroundColor: canvasTone, foregroundColor: foregroundTone),
      icon: Icon(i), onPressed: () => setState(() => day = DateTime(day.year, day.month + k, 1)));
    return Card(
      child: Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 14), child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          arrow(-1, Icons.chevron_left_rounded),
          Column(children: [
            Text(fmt(day, 'MMMM'), style: const TextStyle(fontSize: 19, color: navy, fontWeight: FontWeight.w800)),
            Text('${day.year}', style: const TextStyle(color: mist, fontSize: 12, fontWeight: FontWeight.w600)),
          ]),
          arrow(1, Icons.chevron_right_rounded),
        ]),
        const SizedBox(height: 8),
        Row(children: [for (final w in ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'])
          Expanded(child: Center(child: Text(w, style: const TextStyle(color: mist, fontSize: 11, fontWeight: FontWeight.bold))))]),
        const SizedBox(height: 5),
        for (var w = 0; w < 6; w++) Row(children: [for (var i = 0; i < 7; i++) cell(w * 7 + i)]),
        if (holiday(day) != null) Padding(padding: const EdgeInsets.only(top: 8),
          child: Text('✦ ${holiday(day)}', style: const TextStyle(color: charcoal, fontWeight: FontWeight.w600))),
      ])),
    );
  }

  Future<void> deleteEventCard(Item e) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apagar cartão?'),
        content: Text('Deseja excluir “${e.data['t']}”?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    final allOccurrences = repeats(e) ? await askAll('Excluir qual ocorrência?') : true;
    if (allOccurrences == null || !mounted) return;

    try {
      if (allOccurrences) {
        await cancelReminders(e.id);
        await remove(e.id);
      } else {
        final occurrence = startOn(e.data, day);
        if (occurrence == null) return;
        e.data['x'] = [...(e.data['x'] ?? []), dayOf(occurrence).toIso8601String()];
        await save('event', e.id, e.data);
        await remind(e.id, e.data);
      }
      await reload();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(allOccurrences
              ? 'Cartão excluído com sucesso.'
              : 'Esta ocorrência foi excluída.')),
        );
        react('happy', 'Prontinho! 💙');
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível excluir: $error')),
        );
      }
    }
  }

  Widget eventCard(Item e, {double height = 58}) {
    final from = startOn(e.data, day)!;
    final duration = DateTime.parse(e.data['e']).difference(DateTime.parse(e.data['s']));
    final to = from.add(duration);
    final accent = colorOf(e);

    // O botão de apagar fica fora da área clicável de edição.
    // Assim, o gesto do cartão não captura o toque da lixeira.
    final card = Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: surfaceTone,
        borderRadius: BorderRadius.circular(15),
        border: Border(left: BorderSide(color: accent, width: 5)),
        boxShadow: [
          BoxShadow(
            color: navy.withAlpha(isDark ? 45 : 12),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accent.withAlpha(38),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.drag_indicator_rounded, color: accent, size: 20),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => editEvent(e),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${e.data['t']}${repeats(e) ? '  ↻' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: foregroundTone,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    if (height >= 52)
                      Text(
                        '${fmt(from, 'HH:mm')}–${fmt(to, 'HH:mm')}  •  ${e.data['d']}',
                        maxLines: height >= 72 ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: mutedTone, fontSize: 11),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 3),
          SizedBox(
            width: 40,
            height: 40,
            child: IconButton(
              tooltip: 'Apagar cartão',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 40, height: 40),
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: Colors.redAccent,
                size: 22,
              ),
              onPressed: () => deleteEventCard(e),
            ),
          ),
        ],
      ),
    );

    return LongPressDraggable<Item>(
      data: e,
      hapticFeedbackOnStart: true,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      childWhenDragging: const SizedBox.shrink(),
      feedback: Material(
        color: Colors.transparent,
        child: SizedBox(
          width: 290,
          child: Opacity(opacity: .92, child: card),
        ),
      ),
      child: card,
    );
  }

  Future<void> moveToHour(Item e, DateTime targetDay, int hour) async {
    final occurrence = startOn(e.data, day);
    if (occurrence == null) return;
    final all = repeats(e) ? await askAll('Mover qual ocorrência?') : true;
    if (all == null) return;
    final originalStart = DateTime.parse(e.data['s']);
    final duration = DateTime.parse(e.data['e']).difference(originalStart);
    final dayDelta = dayOf(targetDay).difference(dayOf(occurrence)).inDays;
    final shiftedStart = originalStart.add(Duration(days: dayDelta));
    final newStart = DateTime(shiftedStart.year, shiftedStart.month, shiftedStart.day, hour, originalStart.minute);
    if (all) {
      
      e.data['s'] = newStart.toIso8601String();
      e.data['e'] = newStart.add(duration).toIso8601String();
      if (repeats(e) && (e.data['f'] ?? '') == 'w') {
        e.data['w'] = [for (final w in (e.data['w'] ?? []) as List) ((w - 1 + dayDelta) % 7 + 7) % 7 + 1];
      }
      e.data['x'] = [];
      await save('event', e.id, e.data);
      await remind(e.id, e.data);
    } else {
      final copy = {...e.data, 's': newStart.toIso8601String(), 'e': newStart.add(duration).toIso8601String(),
        'f': '', 'w': [], 'x': []};
      e.data['x'] = [...(e.data['x'] ?? []), dayOf(occurrence).toIso8601String()];
      await save('event', e.id, e.data);
      await remind(e.id, e.data);
      await remind(await save('event', null, copy), copy);
    }
    day = dayOf(targetDay);
    await reload();
    react('happy', 'Horário atualizado! 💙');
  }

  Widget dailyTimeline() {
    final selectedEvents = on(day);
    const firstHour = 6;
    const lastHour = 24;
    const hourHeight = 66.0;
    const timelineHeight = (lastHour - firstHour) * hourHeight;
    return Card(child: Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 12), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.today_rounded, color: foregroundTone),
          const SizedBox(width: 9),
          Expanded(child: Text(fmt(day, "EEEE, d 'de' MMMM"), style: TextStyle(color: foregroundTone, fontSize: 16, fontWeight: FontWeight.w800))),
          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: cream, borderRadius: BorderRadius.circular(20)),
            child: Text('${selectedEvents.length} ${selectedEvents.length == 1 ? 'evento' : 'eventos'}',
              style: const TextStyle(color: navy, fontWeight: FontWeight.bold, fontSize: 12))),
        ]),
        const SizedBox(height: 8),
        Text('SEGURE O CARTÃO E ARRASTE PARA AJUSTAR', style: TextStyle(color: mutedTone, fontSize: 9, letterSpacing: .5, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        SizedBox(height: timelineHeight, child: Stack(children: [
          for (var hour = firstHour; hour < lastHour; hour++)
            Positioned(top: (hour - firstHour) * hourHeight, left: 0, right: 0, height: hourHeight,
              child: DragTarget<Item>(
                onAcceptWithDetails: (details) => moveToHour(details.data, day, hour),
                builder: (context, candidates, rejected) => Container(
                  decoration: BoxDecoration(color: candidates.isNotEmpty ? cream.withAlpha(isDark ? 45 : 140) : Colors.transparent,
                    borderRadius: BorderRadius.circular(10)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(width: 48, child: Padding(padding: const EdgeInsets.only(top: 3),
                      child: Text('${hour.toString().padLeft(2, '0')}:00', style: TextStyle(color: mutedTone, fontSize: 11, fontWeight: FontWeight.w700)))),
                    Expanded(child: Container(margin: const EdgeInsets.only(top: 9), height: 1,
                      color: mutedTone.withAlpha(candidates.isNotEmpty ? 100 : 30))),
                    if (candidates.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 6, top: 2),
                      child: Text('Solte', style: TextStyle(color: foregroundTone, fontSize: 10, fontWeight: FontWeight.bold))),
                  ]),
                ),
              )),
          for (final e in selectedEvents)
            Builder(builder: (context) {
              final start = startOn(e.data, day)!;
              final eventEnd = start.add(DateTime.parse(e.data['e']).difference(DateTime.parse(e.data['s'])));
              final startMinutes = (start.hour - firstHour) * 60 + start.minute;
              final endMinutes = (eventEnd.hour - firstHour) * 60 + eventEnd.minute;
              final top = (startMinutes / 60 * hourHeight).clamp(0.0, timelineHeight - 36).toDouble();
              final height = ((endMinutes - startMinutes) / 60 * hourHeight).clamp(42.0, timelineHeight - top).toDouble();
              return Positioned(left: 53, right: 4, top: top, height: height, child: eventCard(e, height: height));
            }),
        ])),
        if (selectedEvents.isEmpty) Padding(padding: const EdgeInsets.all(8),
          child: Text('Dia livre — toque no + para criar seu primeiro evento.', textAlign: TextAlign.center, style: TextStyle(color: mutedTone))),
      ])));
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
        DropdownButtonFormField<String>(initialValue: f, decoration: const InputDecoration(labelText: 'Repetir'),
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
        DropdownButtonFormField<int>(initialValue: r, decoration: const InputDecoration(labelText: 'Avisar'),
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
    body: SafeArea(child: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 100), children: [
      mascot(),
      if (tab == 0) ...[
        Padding(padding: const EdgeInsets.only(left: 4, bottom: 8), child: Row(children: [
          const Expanded(child: Text('Seu calendário', style: TextStyle(color: navy, fontSize: 22, fontWeight: FontWeight.w800))),
          Text('Toque ou arraste', style: TextStyle(color: mutedTone, fontSize: 11)),
        ])),
        calendar(),
        const SizedBox(height: 8),
        dailyTimeline(),
      ] else ...[
        Padding(padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: const Text('Suas anotações', style: TextStyle(color: navy, fontSize: 22, fontWeight: FontWeight.w800))),
        for (final n in notes.reversed) Card(color: cream, child: ListTile(
          leading: const Icon(Icons.sticky_note_2_rounded, color: navy),
          title: Text(n.data['t'].isEmpty ? 'Sem título' : n.data['t'], style: const TextStyle(fontWeight: FontWeight.bold, color: navy)),
          subtitle: Text(n.data['b'], maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: charcoal)),
          onTap: () => editNote(n))),
        if (notes.isEmpty) const Center(child: Text('Nenhuma anotação ainda.', style: TextStyle(color: mist))),
      ],
    ])),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => tab == 0 ? editEvent() : editNote(),
      icon: const Icon(Icons.add_rounded), label: Text(tab == 0 ? 'Novo evento' : 'Nova anotação'),
    ),
    bottomNavigationBar: NavigationBar(selectedIndex: tab,
      onDestinationSelected: (i) => setState(() => tab = i),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.calendar_month_rounded), selectedIcon: Icon(Icons.calendar_month), label: 'Agenda'),
        NavigationDestination(icon: Icon(Icons.edit_note_rounded), selectedIcon: Icon(Icons.edit_note), label: 'Anotações'),
      ]),
  );
}
