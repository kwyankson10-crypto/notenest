import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const NoteNestApp());

const _amber = Color(0xFFD97706);
const _cream = Color(0xFFFFF8EE);
const _brown = Color(0xFF3F2A14);

class NoteNestApp extends StatelessWidget {
  const NoteNestApp({super.key, this.skipSplash = false});
  final bool skipSplash;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NoteNest',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: _amber, surface: _cream),
        scaffoldBackgroundColor: _cream,
        appBarTheme: const AppBarTheme(
            backgroundColor: _cream, foregroundColor: _brown),
      ),
      home: skipSplash ? const HomeScreen() : const SplashScreen(),
    );
  }
}

// ---------------------------------------------------------------- Splash

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1700), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, a, _) =>
            FadeTransition(opacity: a, child: const HomeScreen()),
      ));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _amber,
      body: Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 1100),
          curve: Curves.elasticOut,
          builder: (_, v, child) =>
              Transform.rotate(angle: (1 - v) * -0.4, child: child),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 100,
              height: 110,
              decoration: BoxDecoration(
                color: _cream,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(14),
                  topRight: Radius.circular(36),
                  bottomLeft: Radius.circular(14),
                  bottomRight: Radius.circular(14),
                ),
                boxShadow: const [
                  BoxShadow(color: Colors.black26, blurRadius: 24)
                ],
              ),
              child: const Icon(Icons.edit_note_rounded,
                  size: 64, color: _amber),
            ),
            const SizedBox(height: 22),
            const Text('NoteNest',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 36,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('A cosy home for your thoughts',
                style: TextStyle(color: Colors.white70)),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Model

const noteColors = [
  Color(0xFFFFFFFF),
  Color(0xFFFFF1C2),
  Color(0xFFFFD9C7),
  Color(0xFFD7F5E3),
  Color(0xFFD6E9FF),
  Color(0xFFEADCFF),
];

const defaultFolders = ['Personal', 'Work', 'Ideas', 'Study'];

class Note {
  Note({
    required this.id,
    this.title = '',
    this.body = '',
    this.folder = 'Personal',
    this.colorIndex = 0,
    this.pinned = false,
    required this.updatedAt,
  });
  final String id;
  String title;
  String body;
  String folder;
  int colorIndex;
  bool pinned;
  DateTime updatedAt;

  bool get isBlank => title.trim().isEmpty && body.trim().isEmpty;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'folder': folder,
        'color': colorIndex,
        'pinned': pinned,
        'updated': updatedAt.toIso8601String(),
      };

  factory Note.fromJson(Map<String, dynamic> j) => Note(
        id: j['id'] as String,
        title: j['title'] as String,
        body: j['body'] as String,
        folder: j['folder'] as String,
        colorIndex: j['color'] as int,
        pinned: j['pinned'] as bool,
        updatedAt: DateTime.parse(j['updated'] as String),
      );
}

class Store {
  static Future<SharedPreferences> get _p => SharedPreferences.getInstance();

  static Future<List<Note>> notes() async {
    final raw = (await _p).getString('notenest.notes');
    if (raw == null) return [];
    return (jsonDecode(raw) as List)
        .map((e) => Note.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static Future<void> saveNotes(List<Note> n) async => (await _p)
      .setString('notenest.notes', jsonEncode(n.map((e) => e.toJson()).toList()));

  static Future<List<String>> folders() async =>
      (await _p).getStringList('notenest.folders') ?? [...defaultFolders];

  static Future<void> saveFolders(List<String> f) async =>
      (await _p).setStringList('notenest.folders', f);
}

String relativeTime(DateTime d) {
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inHours < 1) return '${diff.inMinutes}m ago';
  if (diff.inDays < 1) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  return '${d.day}/${d.month}/${d.year}';
}

// ---------------------------------------------------------------- Home

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Note> _notes = [];
  List<String> _folders = [];
  String? _folder; // null = all
  String _query = '';
  bool _searching = false;
  bool _loading = true;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    Future.wait([Store.notes(), Store.folders()]).then((r) {
      if (!mounted) return;
      setState(() {
        _notes = r[0] as List<Note>;
        _folders = r[1] as List<String>;
        _loading = false;
      });
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Note> get _visible {
    final q = _query.toLowerCase();
    final list = _notes.where((n) {
      if (_folder != null && n.folder != _folder) return false;
      if (q.isEmpty) return true;
      return n.title.toLowerCase().contains(q) ||
          n.body.toLowerCase().contains(q);
    }).toList();
    list.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return list;
  }

  Future<void> _open([Note? note]) async {
    final draft = note ??
        Note(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          folder: _folder ?? _folders.first,
          updatedAt: DateTime.now(),
        );
    final result = await Navigator.of(context).push<NoteResult>(
      MaterialPageRoute(
          builder: (_) => NoteEditor(note: draft, folders: _folders)),
    );
    if (result == null) return;
    setState(() {
      _notes.removeWhere((n) => n.id == draft.id);
      if (!result.deleted && !result.note.isBlank) _notes.add(result.note);
    });
    Store.saveNotes(_notes);
    if (result.deleted && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        content: const Text('Note deleted'),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () {
            setState(() => _notes.add(result.note));
            Store.saveNotes(_notes);
          },
        ),
      ));
    }
  }

  Future<void> _addFolder() async {
    final c = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New folder'),
        content: TextField(
          controller: c,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Folder name'),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, c.text),
              child: const Text('Create')),
        ],
      ),
    );
    final n = name?.trim() ?? '';
    if (n.isEmpty || _folders.contains(n)) return;
    setState(() {
      _folders.add(n);
      _folder = n;
    });
    Store.saveFolders(_folders);
  }

  @override
  Widget build(BuildContext context) {
    final notes = _visible;
    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                controller: _search,
                autofocus: true,
                decoration: const InputDecoration(
                    hintText: 'Search notes…', border: InputBorder.none),
                onChanged: (v) => setState(() => _query = v),
              )
            : const Text('NoteNest',
                style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: _searching ? 'Close search' : 'Search',
            icon: Icon(_searching ? Icons.close : Icons.search),
            onPressed: () => setState(() {
              _searching = !_searching;
              if (!_searching) {
                _search.clear();
                _query = '';
              }
            }),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(children: [
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    _folderChip('All', null),
                    ..._folders.map((f) => _folderChip(f, f)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ActionChip(
                        avatar: const Icon(Icons.create_new_folder_outlined,
                            size: 18),
                        label: const Text('Folder'),
                        onPressed: _addFolder,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: notes.isEmpty
                      ? _EmptyState(
                          key: ValueKey('empty$_query$_folder'),
                          searching: _query.isNotEmpty)
                      : _NotesGrid(
                          key: ValueKey('grid$_folder'),
                          notes: notes,
                          onOpen: _open,
                          onPin: (n) {
                            setState(() => n.pinned = !n.pinned);
                            Store.saveNotes(_notes);
                          },
                        ),
                ),
              ),
            ]),
      floatingActionButton: FloatingActionButton(
        tooltip: 'New note',
        backgroundColor: _amber,
        foregroundColor: Colors.white,
        onPressed: () => _open(),
        child: const Icon(Icons.edit_rounded),
      ),
    );
  }

  Widget _folderChip(String label, String? value) {
    final count = value == null
        ? _notes.length
        : _notes.where((n) => n.folder == value).length;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ChoiceChip(
        label: Text('$label  $count'),
        selected: _folder == value,
        onSelected: (_) => setState(() => _folder = value),
      ),
    );
  }
}

class _NotesGrid extends StatelessWidget {
  const _NotesGrid(
      {super.key,
      required this.notes,
      required this.onOpen,
      required this.onPin});
  final List<Note> notes;
  final ValueChanged<Note> onOpen;
  final ValueChanged<Note> onPin;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth > 600 ? 3 : 2;
      // Simple masonry: distribute notes into columns round-robin.
      final columns = List.generate(cols, (_) => <Note>[]);
      for (var i = 0; i < notes.length; i++) {
        columns[i % cols].add(notes[i]);
      }
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: columns
              .map((col) => Expanded(
                    child: Column(
                      children: col
                          .map((n) => _NoteCard(
                              note: n,
                              onTap: () => onOpen(n),
                              onPin: () => onPin(n)))
                          .toList(),
                    ),
                  ))
              .toList(),
        ),
      );
    });
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard(
      {required this.note, required this.onTap, required this.onPin});
  final Note note;
  final VoidCallback onTap;
  final VoidCallback onPin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Material(
        color: noteColors[note.colorIndex],
        borderRadius: BorderRadius.circular(18),
        elevation: 0.5,
        shadowColor: Colors.black26,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          onLongPress: onPin,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: Text(
                      note.title.isEmpty ? 'Untitled' : note.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: _brown),
                    ),
                  ),
                  if (note.pinned)
                    const Icon(Icons.push_pin, size: 16, color: _amber),
                ]),
                if (note.body.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(note.body,
                      maxLines: 8,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: _brown.withValues(alpha: 0.75), height: 1.35)),
                ],
                const SizedBox(height: 10),
                Row(children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                          color: _brown.withValues(alpha: 0.07),
                          borderRadius: BorderRadius.circular(10)),
                      child: Text(note.folder,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, color: _brown)),
                    ),
                  ),
                  const Spacer(),
                  Text(relativeTime(note.updatedAt),
                      style: TextStyle(
                          fontSize: 11,
                          color: _brown.withValues(alpha: 0.5))),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({super.key, required this.searching});
  final bool searching;
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(searching ? Icons.search_off_rounded : Icons.egg_alt_outlined,
              size: 72, color: _amber.withValues(alpha: 0.5)),
          const SizedBox(height: 14),
          Text(searching ? 'No matching notes' : 'Your nest is empty',
              style: const TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w800, color: _brown)),
          const SizedBox(height: 6),
          Text(
            searching
                ? 'Try a different word.'
                : 'Tap the pencil to jot down your first note.\nLong-press a note to pin it.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _brown.withValues(alpha: 0.6)),
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- Editor

class NoteResult {
  NoteResult(this.note, {this.deleted = false});
  final Note note;
  final bool deleted;
}

class NoteEditor extends StatefulWidget {
  const NoteEditor({super.key, required this.note, required this.folders});
  final Note note;
  final List<String> folders;
  @override
  State<NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<NoteEditor> {
  late final _title = TextEditingController(text: widget.note.title);
  late final _body = TextEditingController(text: widget.note.body);
  late String _folder = widget.note.folder;
  late int _color = widget.note.colorIndex;
  late bool _pinned = widget.note.pinned;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Note _build() {
    final changed = _title.text != widget.note.title ||
        _body.text != widget.note.body ||
        _folder != widget.note.folder ||
        _color != widget.note.colorIndex ||
        _pinned != widget.note.pinned;
    return Note(
      id: widget.note.id,
      title: _title.text.trim(),
      body: _body.text.trimRight(),
      folder: _folder,
      colorIndex: _color,
      pinned: _pinned,
      updatedAt: changed ? DateTime.now() : widget.note.updatedAt,
    );
  }

  @override
  Widget build(BuildContext context) {
    final words = _body.text.trim().isEmpty
        ? 0
        : _body.text.trim().split(RegExp(r'\s+')).length;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(NoteResult(_build()));
      },
      child: Scaffold(
        backgroundColor: noteColors[_color] == Colors.white
            ? _cream
            : noteColors[_color],
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          actions: [
            IconButton(
              tooltip: _pinned ? 'Unpin' : 'Pin',
              icon: Icon(_pinned ? Icons.push_pin : Icons.push_pin_outlined),
              onPressed: () => setState(() => _pinned = !_pinned),
            ),
            IconButton(
              tooltip: 'Delete note',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => Navigator.of(context)
                  .pop(NoteResult(_build(), deleted: true)),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          children: [
            TextField(
              key: const Key('noteTitle'),
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              style: const TextStyle(
                  fontSize: 26, fontWeight: FontWeight.w800, color: _brown),
              decoration: const InputDecoration(
                  hintText: 'Title', border: InputBorder.none),
            ),
            TextField(
              key: const Key('noteBody'),
              controller: _body,
              maxLines: null,
              minLines: 12,
              autofocus: widget.note.isBlank,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              style: const TextStyle(fontSize: 16, height: 1.5, color: _brown),
              decoration: const InputDecoration(
                  hintText: 'Start writing…', border: InputBorder.none),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.6),
              border: Border(
                  top: BorderSide(color: _brown.withValues(alpha: 0.08))),
            ),
            child: Row(children: [
              ...List.generate(noteColors.length, (i) {
                return GestureDetector(
                  onTap: () => setState(() => _color = i),
                  child: Container(
                    margin: const EdgeInsets.only(right: 6),
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: noteColors[i],
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: i == _color ? _amber : Colors.black12,
                          width: i == _color ? 2.5 : 1),
                    ),
                  ),
                );
              }),
              const Spacer(),
              DropdownButton<String>(
                value: _folder,
                underline: const SizedBox(),
                icon: const Icon(Icons.folder_outlined, size: 18),
                items: widget.folders
                    .map((f) => DropdownMenuItem(value: f, child: Text(f)))
                    .toList(),
                onChanged: (v) => setState(() => _folder = v ?? _folder),
              ),
              const SizedBox(width: 8),
              Text('$words w',
                  style: TextStyle(color: _brown.withValues(alpha: 0.5))),
            ]),
          ),
        ),
      ),
    );
  }
}
