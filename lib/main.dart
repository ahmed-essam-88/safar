import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const owner = 'احمد عصام محمد توفيق حسن';
const gateway = 'https://ahmed-essam-portfolio-tau.vercel.app/api/ai';
const kStore = 'safar_v1';
const kLang = 'safar_lang';

class Item {
  String id;
  String name;
  String group;
  bool done;
  Item({required this.id, required this.name, required this.group, this.done = false});
  Map<String, dynamic> toJson() => {'id': id, 'n': name, 'g': group, 'd': done};
  static Item fromJson(Map<String, dynamic> m) =>
      Item(id: m['id'] ?? '', name: m['n'] ?? '', group: m['g'] ?? 'other', done: m['d'] == true);
}

const groups = <String, List<String>>{
  'clothes': ['ملابس', 'Clothes'],
  'docs': ['مستندات', 'Documents'],
  'tech': ['إلكترونيات', 'Tech'],
  'toilet': ['عناية شخصية', 'Toiletries'],
  'health': ['صحة', 'Health'],
  'other': ['أخرى', 'Other'],
};

const templates = <String, List<List<String>>>{
  'weekend': [
    ['ملابس', 'Clothes', 'clothes'],
    ['تيشيرت ×3', '3 t-shirts', 'clothes'],
    ['بنطلون ×2', '2 trousers', 'clothes'],
    ['حذاء مريح', 'Comfortable shoes', 'clothes'],
    ['بطاقة رقم قومي', 'ID card', 'docs'],
    ['شاحن الموبايل', 'Phone charger', 'tech'],
    ['فرشاة ومعجون', 'Toothbrush + paste', 'toilet'],
  ],
  'beach': [
    ['مايوه', 'Swimsuit', 'clothes'],
    ['شورت', 'Shorts', 'clothes'],
    ['كريم شمس', 'Sunscreen', 'toilet'],
    ['نظارة شمس', 'Sunglasses', 'clothes'],
    ['منشفة', 'Towel', 'toilet'],
    ['بطاقة رقم قومي', 'ID card', 'docs'],
  ],
  'work': [
    ['قميص رسمي', 'Formal shirt', 'clothes'],
    ['لابتوب وشاحن', 'Laptop + charger', 'tech'],
    ['أوراق العمل', 'Work documents', 'docs'],
    ['كارت الشركة', 'Company card', 'docs'],
    ['حذاء رسمي', 'Formal shoes', 'clothes'],
  ],
};

class L {
  final bool ar;
  L(this.ar);
  String t(String a, String e) => ar ? a : e;
}

String groupName(String g, bool ar) {
  final v = groups[g] ?? groups['other']!;
  return ar ? v[0] : v[1];
}

void main() => runApp(const App());

class App extends StatefulWidget {
  const App({super.key});
  @override
  State<App> createState() => AppState();
}

class AppState extends State<App> {
  bool ar = true;
  bool ready = false;
  List<Item> items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final sp = await SharedPreferences.getInstance();
    ar = sp.getBool(kLang) ?? true;
    final raw = sp.getString(kStore);
    if (raw != null) {
      try {
        items = (jsonDecode(raw) as List).map((e) => Item.fromJson(Map<String, dynamic>.from(e))).toList();
      } catch (_) {}
    }
    setState(() => ready = true);
  }

  Future<void> _save() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(kStore, jsonEncode(items.map((i) => i.toJson()).toList()));
  }

  Future<void> setLang(bool v) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(kLang, v);
    setState(() => ar = v);
  }

  void add(String name, String group) {
    setState(() => items = [...items, Item(id: DateTime.now().microsecondsSinceEpoch.toString(), name: name, group: group)]);
    _save();
  }

  void addMany(List<Item> list) {
    setState(() => items = [...items, ...list]);
    _save();
  }

  void toggle(String id) {
    setState(() {
      final i = items.indexWhere((x) => x.id == id);
      if (i >= 0) items[i].done = !items[i].done;
    });
    _save();
  }

  void remove(String id) {
    setState(() => items = items.where((x) => x.id != id).toList());
    _save();
  }

  void clearDone() {
    setState(() => items = items.where((x) => !x.done).toList());
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final l = L(ar);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'SAFAR',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFFF8A5B), brightness: Brightness.dark),
        scaffoldBackgroundColor: const Color(0xFF0B0D12),
      ),
      builder: (c, child) => Directionality(textDirection: ar ? TextDirection.rtl : TextDirection.ltr, child: child!),
      home: ready ? Home(state: this, l: l) : const Scaffold(body: Center(child: CircularProgressIndicator())),
    );
  }
}

class Home extends StatefulWidget {
  final AppState state;
  final L l;
  Home({super.key, required this.state, required this.l});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final ctl = TextEditingController();
  String group = 'clothes';
  String? aiNote;
  bool busy = false;

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  Future<void> aiSuggest() async {
    final l = widget.l;
    setState(() {
      busy = true;
      aiNote = null;
    });
    try {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 25);
      final req = await client.postUrl(Uri.parse(gateway));
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({
        'prompt': 'List 6 things people forget to pack for a short trip. Answer in ${l.ar ? "Arabic" : "English"}, '
            'one item per line, no numbering, no extra text.',
        'system': 'Plain lines only.',
      }));
      final res = await req.close().timeout(const Duration(seconds: 30));
      final txt = (jsonDecode(await res.transform(utf8.decoder).join()) as Map<String, dynamic>)['text'].toString();
      final lines = txt
          .split('\n')
          .map((s) => s.replaceAll(RegExp(r'^[\-\*\d\.\)\s]+'), '').trim())
          .where((s) => s.isNotEmpty && s.length < 60)
          .take(6)
          .toList();
      if (lines.isEmpty) {
        setState(() {
          busy = false;
          aiNote = l.t('مفيش اقتراحات رجعت. جرب تاني.', 'No suggestions came back. Try again.');
        });
        return;
      }
      widget.state.addMany(lines
          .map((s) => Item(id: '${DateTime.now().microsecondsSinceEpoch}-${s.hashCode}', name: s, group: 'other'))
          .toList());
      setState(() {
        busy = false;
        aiNote = l.t('ضفت ${lines.length} اقتراحات تحت "أخرى".', 'Added ${lines.length} suggestions under "Other".');
      });
    } catch (_) {
      setState(() {
        busy = false;
        aiNote = l.t('الاقتراحات محتاجة إنترنت.', 'AI suggestions need internet.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final l = widget.l;
    final done = state.items.where((i) => i.done).length;
    final pct = state.items.isEmpty ? 0.0 : done / state.items.length;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B0D12),
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('SAFAR · سفر', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          Text(owner, style: const TextStyle(fontSize: 11, color: Colors.white54)),
        ]),
        actions: [
          IconButton(onPressed: state.items.any((i) => i.done) ? state.clearDone : null, icon: const Icon(Icons.cleaning_services_outlined)),
          TextButton(onPressed: () => state.setLang(!state.ar), child: Text(state.ar ? 'EN' : 'ع', style: const TextStyle(fontWeight: FontWeight.bold))),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFFD9562B), Color(0xFFFF8A5B)]),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.t('شنطة السفر', 'Packing'), style: const TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(height: 6),
              Text('$done / ${state.items.length}', style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(value: pct, minHeight: 8, backgroundColor: Colors.white24, valueColor: const AlwaysStoppedAnimation(Colors.white)),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          Wrap(spacing: 8, runSpacing: 8, children: templates.entries.map((e) {
            final label = e.key == 'weekend' ? l.t('ويك إند', 'Weekend') : e.key == 'beach' ? l.t('بحر', 'Beach') : l.t('شغل', 'Work trip');
            return ActionChip(
              label: Text(label),
              avatar: const Icon(Icons.playlist_add, size: 16),
              onPressed: () {
                final base = DateTime.now().microsecondsSinceEpoch;
                state.addMany(e.value.asMap().entries.map((x) => Item(
                      id: '$base-${x.key}',
                      name: state.ar ? x.value[0] : x.value[1],
                      group: x.value[2],
                    )).toList());
              },
            );
          }).toList()),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: TextField(
                controller: ctl,
                decoration: InputDecoration(labelText: l.t('أضف حاجة', 'Add an item'), border: const OutlineInputBorder(), isDense: true),
                onSubmitted: (v) {
                  if (v.trim().isNotEmpty) {
                    state.add(v.trim(), group);
                    ctl.clear();
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              onPressed: () {
                if (ctl.text.trim().isNotEmpty) {
                  state.add(ctl.text.trim(), group);
                  ctl.clear();
                }
              },
              icon: const Icon(Icons.add),
            ),
          ]),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: groups.keys.map((g) {
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(label: Text(groupName(g, state.ar)), selected: g == group, onSelected: (_) => setState(() => group = g)),
              );
            }).toList()),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: busy ? null : aiSuggest,
            icon: busy
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.auto_awesome, size: 18),
            label: Text(busy ? l.t('بيفكر...', 'Thinking...') : l.t('اقترح حاجات بالذكاء', 'Suggest items with AI')),
          ),
          if (aiNote != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(aiNote!, style: const TextStyle(fontSize: 12, color: Colors.white54))),
          const SizedBox(height: 16),
          ...groups.keys.where((g) => state.items.any((i) => i.group == g)).map((g) {
            final list = state.items.where((i) => i.group == g).toList();
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(groupName(g, state.ar), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFFFF8A5B))),
              ),
              ...list.map((it) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(color: const Color(0xFF14171F), borderRadius: BorderRadius.circular(12)),
                    child: ListTile(
                      dense: true,
                      leading: Checkbox(value: it.done, onChanged: (_) => state.toggle(it.id)),
                      title: Text(it.name, style: TextStyle(fontSize: 14, decoration: it.done ? TextDecoration.lineThrough : null, color: it.done ? Colors.white38 : Colors.white)),
                      trailing: IconButton(icon: const Icon(Icons.close, size: 16), onPressed: () => state.remove(it.id)),
                    ),
                  )),
            ]);
          }),
          if (state.items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Column(children: [
                const Icon(Icons.luggage_outlined, size: 56, color: Colors.white24),
                const SizedBox(height: 12),
                Text(l.t('ابدأ بقالب جاهز فوق، أو ضيف حاجة بنفسك.', 'Start with a template above, or add your own item.'), textAlign: TextAlign.center),
              ]),
            ),
        ],
      ),
    );
  }
}
