import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';

const hosts = [
  'https://api.audius.co/v1',
  'https://discoveryprovider.audius.co/v1',
];
const appName = 'Zound';
String base = hosts[0];

class Track {
  final String id, title, artist, art;
  final int duration;
  Track(this.id, this.title, this.artist, this.art, this.duration);
  factory Track.fromJson(Map j) {
    final a = j['artwork'];
    return Track(
      j['id'].toString(),
      (j['title'] ?? '').toString(),
      ((j['user'] ?? {})['name'] ?? '').toString(),
      a is Map ? (a['480x480'] ?? a['150x150'] ?? '').toString() : '',
      (j['duration'] ?? 0) as int,
    );
  }
  String get streamUrl => '$base/tracks/$id/stream?app_name=$appName';
}

Future<List<Track>> fetchTracks(String path,
    [Map<String, String> q = const {}]) async {
  for (final h in hosts) {
    try {
      final uri = Uri.parse('$h$path')
          .replace(queryParameters: {...q, 'app_name': appName});
      final r = await http.get(uri).timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) continue;
      base = h;
      final data = jsonDecode(utf8.decode(r.bodyBytes))['data'] as List;
      return data.map((e) => Track.fromJson(e as Map)).toList();
    } catch (_) {}
  }
  throw Exception('load failed');
}

class Player extends ChangeNotifier {
  final ap = AudioPlayer();
  List<Track> queue = [];
  int index = -1;
  final liked = <String, Track>{};
  Track? get current =>
      index >= 0 && index < queue.length ? queue[index] : null;

  Player() {
    ap.playerStateStream.listen((s) {
      if (s.processingState == ProcessingState.completed) next();
      notifyListeners();
    });
  }

  Future<void> playList(List<Track> l, int i) async {
    queue = l;
    index = i;
    notifyListeners();
    try {
      await ap.setUrl(current!.streamUrl);
      ap.play();
    } catch (_) {}
  }

  void next() {
    if (index + 1 < queue.length) playList(queue, index + 1);
  }

  void prev() {
    if (index > 0) playList(queue, index - 1);
  }

  void toggle() => ap.playing ? ap.pause() : ap.play();

  void like(Track t) {
    liked.containsKey(t.id) ? liked.remove(t.id) : liked[t.id] = t;
    notifyListeners();
  }
}

final player = Player();

void main() => runApp(const ZoundApp());

class ZoundApp extends StatelessWidget {
  const ZoundApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Zound',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          colorSchemeSeed: const Color(0xFF6C4DFF),
          scaffoldBackgroundColor: const Color(0xFF0B0B14),
        ),
        home: const Shell(),
      );
}

class Art extends StatelessWidget {
  final String url;
  final double size;
  const Art(this.url, this.size, {super.key});
  @override
  Widget build(BuildContext context) {
    final ph = Container(
      width: size,
      height: size,
      color: const Color(0xFF2A2650),
      child: const Icon(Icons.music_note, color: Colors.white54),
    );
    if (url.isEmpty) return ph;
    return Image.network(url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => ph);
  }
}

class TrackTile extends StatelessWidget {
  final List<Track> list;
  final int i;
  const TrackTile(this.list, this.i, {super.key});
  @override
  Widget build(BuildContext context) {
    final t = list[i];
    return ListenableBuilder(
      listenable: player,
      builder: (_, __) {
        final liked = player.liked.containsKey(t.id);
        final playing = player.current?.id == t.id;
        return ListTile(
          leading: ClipRRect(
              borderRadius: BorderRadius.circular(10), child: Art(t.art, 52)),
          title: Text(t.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: playing ? const Color(0xFFB39DFF) : null)),
          subtitle: Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: IconButton(
            icon: Icon(liked ? Icons.favorite : Icons.favorite_border,
                color: liked ? Colors.pinkAccent : null),
            onPressed: () => player.like(t),
          ),
          onTap: () => player.playList(list, i),
        );
      },
    );
  }
}

class TrackList extends StatelessWidget {
  final Future<List<Track>> future;
  const TrackList(this.future, {super.key});
  @override
  Widget build(BuildContext context) => FutureBuilder<List<Track>>(
        future: future,
        builder: (_, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (s.hasError || s.data == null) {
            return const Center(child: Text('Не удалось загрузить'));
          }
          final l = s.data!;
          if (l.isEmpty) return const Center(child: Text('Ничего не найдено'));
          return ListView.builder(
            itemCount: l.length,
            itemBuilder: (_, i) => TrackTile(l, i),
          );
        },
      );
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext context) => SafeArea(
        child: Column(children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Популярное',
                    style:
                        TextStyle(fontSize: 28, fontWeight: FontWeight.bold))),
          ),
          Expanded(child: TrackList(fetchTracks('/tracks/trending'))),
        ]),
      );
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  Future<List<Track>>? f;
  @override
  Widget build(BuildContext context) => SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Треки, артисты',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none),
              ),
              onSubmitted: (v) {
                if (v.trim().isEmpty) return;
                setState(() => f = fetchTracks('/tracks/search', {'query': v}));
              },
            ),
          ),
          Expanded(
              child: f == null
                  ? const Center(child: Text('Введи запрос'))
                  : TrackList(f!)),
        ]),
      );
}

class LibraryPage extends StatelessWidget {
  const LibraryPage({super.key});
  @override
  Widget build(BuildContext context) => SafeArea(
        child: ListenableBuilder(
          listenable: player,
          builder: (_, __) {
            final l = player.liked.values.toList();
            return Column(children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Библиотека',
                        style: TextStyle(
                            fontSize: 28, fontWeight: FontWeight.bold))),
              ),
              Expanded(
                child: l.isEmpty
                    ? const Center(child: Text('Лайкни трек, он появится тут'))
                    : ListView.builder(
                        itemCount: l.length,
                        itemBuilder: (_, i) => TrackTile(l, i)),
              ),
            ]);
          },
        ),
      );
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});
  @override
  Widget build(BuildContext context) => const Center(
      child: Text('Профиль скоро', style: TextStyle(fontSize: 22)));
}

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: player,
        builder: (_, __) {
          final t = player.current;
          if (t == null) return const SizedBox();
          return InkWell(
            onTap: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: const Color(0xFF14122B),
              builder: (_) => const NowPlaying(),
            ),
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0x33FFFFFF),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(children: [
                ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Art(t.art, 44)),
                const SizedBox(width: 10),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(t.title,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(t.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12, color: Colors.white60)),
                    ])),
                IconButton(
                  icon: Icon(player.ap.playing ? Icons.pause : Icons.play_arrow),
                  onPressed: player.toggle,
                ),
                IconButton(
                    icon: const Icon(Icons.skip_next), onPressed: player.next),
              ]),
            ),
          );
        },
      );
}

class NowPlaying extends StatelessWidget {
  const NowPlaying({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: player,
        builder: (_, __) {
          final t = player.current;
          if (t == null) return const SizedBox();
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Art(t.art, 300)),
              const SizedBox(height: 20),
              Text(t.title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.bold)),
              Text(t.artist, style: const TextStyle(color: Colors.white60)),
              StreamBuilder<Duration>(
                stream: player.ap.positionStream,
                builder: (_, s) {
                  final pos = s.data ?? Duration.zero;
                  final total =
                      player.ap.duration ?? Duration(seconds: t.duration);
                  final m = total.inMilliseconds < 1
                      ? 1.0
                      : total.inMilliseconds.toDouble();
                  return Slider(
                    value: pos.inMilliseconds.toDouble().clamp(0.0, m).toDouble(),
                    max: m,
                    onChanged: (v) =>
                        player.ap.seek(Duration(milliseconds: v.toInt())),
                  );
                },
              ),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                IconButton(
                    iconSize: 40,
                    icon: const Icon(Icons.skip_previous),
                    onPressed: player.prev),
                IconButton(
                    iconSize: 64,
                    icon: Icon(player.ap.playing
                        ? Icons.pause_circle_filled
                        : Icons.play_circle_filled),
                    onPressed: player.toggle),
                IconButton(
                    iconSize: 40,
                    icon: const Icon(Icons.skip_next),
                    onPressed: player.next),
              ]),
              const SizedBox(height: 12),
            ]),
          );
        },
      );
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int i = 0;
  @override
  Widget build(BuildContext context) {
    final bar = NavigationBar(
      selectedIndex: i,
      onDestinationSelected: (v) => setState(() => i = v),
      backgroundColor: Platform.isIOS ? const Color(0x14FFFFFF) : null,
      destinations: const [
        NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Главная'),
        NavigationDestination(icon: Icon(Icons.search), label: 'Поиск'),
        NavigationDestination(
            icon: Icon(Icons.library_music_outlined), label: 'Библиотека'),
        NavigationDestination(
            icon: Icon(Icons.person_outline), label: 'Профиль'),
      ],
    );
    final bottom = Column(mainAxisSize: MainAxisSize.min, children: [
      const MiniPlayer(),
      bar,
    ]);
    return Scaffold(
      body: IndexedStack(index: i, children: const [
        HomePage(),
        SearchPage(),
        LibraryPage(),
        ProfilePage(),
      ]),
      bottomNavigationBar: Platform.isIOS
          ? ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
                child: bottom,
              ),
            )
          : bottom,
    );
  }
}
