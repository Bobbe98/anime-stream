import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/catalog.dart';

/// Stato dell'utente: lista, progressi, cronologia e impostazioni.
/// Tutto viene salvato in locale con SharedPreferences.
class AppState extends ChangeNotifier {
  AppState(this._prefs) {
    _load();
  }

  static const _key = 'aniwave_state_v1';
  static const watchedThreshold = 0.9;
  static const _maxHistory = 100;

  final SharedPreferences _prefs;

  final Set<String> _watchlist = {};

  /// Anime reali salvati (id AniList -> titolo e copertina).
  final Map<int, SavedAnime> _realList = {};
  final Map<String, int> _progress = {};
  final List<String> _history = [];
  bool _premium = false;
  bool _autoplay = true;
  String _profileName = 'Otaku';
  int _avatar = 0;
  String _subtitleLanguage = 'it';
  double _subtitleScale = 1.0;

  bool get premium => _premium;
  bool get autoplay => _autoplay;
  String get profileName => _profileName;
  int get avatar => _avatar;

  /// Codice lingua dei sottotitoli, oppure `Subtitles.off`.
  String get subtitleLanguage => _subtitleLanguage;
  double get subtitleScale => _subtitleScale;

  List<Series> get watchlist =>
      Catalog.all.where((s) => _watchlist.contains(s.id)).toList();

  List<Episode> get history =>
      _history.map(Catalog.episodeById).whereType<Episode>().toList();

  bool inWatchlist(String seriesId) => _watchlist.contains(seriesId);

  /// Tutti gli anime reali seguiti, dal più recente.
  List<SavedAnime> get realList => _realList.values.toList().reversed.toList();

  List<SavedAnime> realListByStatus(AnimeWatchStatus status) =>
      realList.where((a) => a.status == status).toList();

  List<SavedAnime> get planToWatchList =>
      realListByStatus(AnimeWatchStatus.planToWatch);

  List<SavedAnime> get watchingList =>
      realListByStatus(AnimeWatchStatus.watching);

  /// Tutti gli anime reali segnati come visti, dal più recente.
  List<SavedAnime> get completedList =>
      realListByStatus(AnimeWatchStatus.completed);

  bool inRealList(int id) => _realList.containsKey(id);

  SavedAnime? savedAnime(int id) => _realList[id];

  AnimeWatchStatus? animeStatusOf(int id) => _realList[id]?.status;

  /// Id di tutti gli anime già seguiti (da escludere dai suggerimenti).
  Set<int> get knownRealIds => _realList.keys.toSet();

  /// Generi più frequenti tra visti e salvati (i visti pesano doppio):
  /// servono a proporre qualcosa di nuovo in linea con i gusti dell'utente.
  List<String> get favoriteGenres {
    final counts = <String, int>{};
    for (final a in _realList.values) {
      final weight = a.status == AnimeWatchStatus.completed ? 2 : 1;
      for (final g in a.genres) {
        counts[g] = (counts[g] ?? 0) + weight;
      }
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : a.key.compareTo(b.key);
      });
    return [for (final e in sorted.take(3)) e.key];
  }

  /// Segnalibro "da vedere": aggiunge se assente, rimuove se era da vedere.
  /// Non tocca anime in corso o visti, per non perdere il progresso.
  void toggleRealList(
    int id,
    String title,
    String? cover, {
    List<String> genres = const [],
    int? totalEpisodes,
  }) {
    final existing = _realList[id];
    if (existing == null) {
      _realList[id] = SavedAnime(
        id,
        title,
        cover,
        genres: genres,
        totalEpisodes: totalEpisodes,
      );
    } else if (existing.status == AnimeWatchStatus.planToWatch) {
      _realList.remove(id);
    } else {
      return;
    }
    _commit();
  }

  /// Imposta lo stato di un anime reale, creandolo se non era seguito.
  /// Segnarlo come visto porta gli episodi visti al totale, se noto.
  void setAnimeStatus(
    int id,
    String title,
    String? cover,
    AnimeWatchStatus status, {
    List<String> genres = const [],
    int? totalEpisodes,
  }) {
    final existing = _realList.remove(id);
    final total = totalEpisodes ?? existing?.totalEpisodes;
    var watched = existing?.episodesWatched ?? 0;
    if (status == AnimeWatchStatus.completed && total != null) {
      watched = total;
    } else if (status == AnimeWatchStatus.planToWatch) {
      watched = 0;
    }
    _realList[id] = SavedAnime(
      id,
      title,
      cover ?? existing?.cover,
      status: status,
      episodesWatched: watched,
      totalEpisodes: total,
      genres: genres.isNotEmpty ? genres : (existing?.genres ?? const []),
    );
    _commit();
  }

  /// Aggiorna gli episodi visti; lo stato segue di conseguenza
  /// (0 = da vedere, tutti = visto, altrimenti in corso).
  void setEpisodesWatched(
    int id,
    String title,
    String? cover,
    int episodesWatched, {
    List<String> genres = const [],
    int? totalEpisodes,
  }) {
    final existing = _realList.remove(id);
    final total = totalEpisodes ?? existing?.totalEpisodes;
    var watched = episodesWatched < 0 ? 0 : episodesWatched;
    if (total != null && watched > total) watched = total;
    final status = watched == 0
        ? AnimeWatchStatus.planToWatch
        : (total != null && watched >= total)
        ? AnimeWatchStatus.completed
        : AnimeWatchStatus.watching;
    _realList[id] = SavedAnime(
      id,
      title,
      cover ?? existing?.cover,
      status: status,
      episodesWatched: watched,
      totalEpisodes: total,
      genres: genres.isNotEmpty ? genres : (existing?.genres ?? const []),
    );
    _commit();
  }

  void removeRealAnime(int id) {
    if (_realList.remove(id) != null) _commit();
  }

  void toggleWatchlist(String seriesId) {
    if (!_watchlist.remove(seriesId)) _watchlist.add(seriesId);
    _commit();
  }

  bool isLocked(Episode e) => e.premium && !_premium;

  Duration progressOf(Episode e) => Duration(seconds: _progress[e.id] ?? 0);

  double fractionOf(Episode e) {
    final total = e.duration.inSeconds;
    if (total == 0) return 0;
    return ((_progress[e.id] ?? 0) / total).clamp(0.0, 1.0);
  }

  bool isWatched(Episode e) => fractionOf(e) >= watchedThreshold;

  /// Punto da cui riprendere la riproduzione (zero se già visto).
  Duration resumePositionOf(Episode e) =>
      isWatched(e) ? Duration.zero : progressOf(e);

  /// [deferNotify] serve quando si salva da un `dispose`, dove non si
  /// possono ricostruire altri widget in modo sincrono.
  void saveProgress(
    Episode e,
    Duration position, {
    Duration? total,
    bool deferNotify = false,
  }) {
    var seconds = position.inSeconds;
    // Se il video reale dura diversamente da quanto indicato a catalogo,
    // riportiamo la posizione sulla durata di catalogo.
    if (total != null && total.inSeconds > 0) {
      seconds = (position.inSeconds / total.inSeconds * e.duration.inSeconds)
          .round();
    }
    _progress[e.id] = seconds;
    _history
      ..remove(e.id)
      ..insert(0, e.id);
    if (_history.length > _maxHistory) {
      _history.removeRange(_maxHistory, _history.length);
    }
    _commit(deferNotify: deferNotify);
  }

  void markWatched(Episode e, bool watched) {
    if (watched) {
      _progress[e.id] = e.duration.inSeconds;
      _history
        ..remove(e.id)
        ..insert(0, e.id);
    } else {
      _progress.remove(e.id);
    }
    _commit();
  }

  void clearHistory() {
    _history.clear();
    _progress.clear();
    _commit();
  }

  Episode? episodeAfter(Episode e) {
    final eps = Catalog.byId(e.seriesId).episodes;
    final i = eps.indexWhere((x) => x.id == e.id);
    return (i >= 0 && i + 1 < eps.length) ? eps[i + 1] : null;
  }

  /// L'episodio da proporre per una serie: quello in corso, il successivo
  /// all'ultimo visto, oppure il primo.
  Episode upNext(Series s) {
    for (final id in _history) {
      final e = Catalog.episodeById(id);
      if (e == null || e.seriesId != s.id) continue;
      if (!isWatched(e)) return e;
      return episodeAfter(e) ?? e;
    }
    return s.episodes.first;
  }

  bool hasStarted(Series s) =>
      _history.any((id) => Catalog.episodeById(id)?.seriesId == s.id);

  /// Una voce per serie, ordinate dalla più recente.
  List<Episode> get continueWatching {
    final seen = <String>{};
    final result = <Episode>[];
    for (final id in _history) {
      final e = Catalog.episodeById(id);
      if (e == null || !seen.add(e.seriesId)) continue;
      if (!isWatched(e)) {
        result.add(e);
      } else {
        final next = episodeAfter(e);
        if (next != null && !isWatched(next)) result.add(next);
      }
    }
    return result;
  }

  set premium(bool value) {
    _premium = value;
    _commit();
  }

  set autoplay(bool value) {
    _autoplay = value;
    _commit();
  }

  set profileName(String value) {
    final v = value.trim();
    if (v.isEmpty) return;
    _profileName = v;
    _commit();
  }

  set subtitleLanguage(String value) {
    _subtitleLanguage = value;
    _commit();
  }

  set subtitleScale(double value) {
    _subtitleScale = value.clamp(0.75, 1.5);
    _commit();
  }

  set avatar(int value) {
    _avatar = value;
    _commit();
  }

  void _commit({bool deferNotify = false}) {
    if (deferNotify) {
      Future.microtask(notifyListeners);
    } else {
      notifyListeners();
    }
    _prefs.setString(
      _key,
      jsonEncode({
        'watchlist': _watchlist.toList(),
        'realList': [
          for (final a in _realList.values)
            {
              'id': a.id,
              'title': a.title,
              'cover': a.cover,
              'status': a.status.name,
              'episodesWatched': a.episodesWatched,
              'totalEpisodes': a.totalEpisodes,
              'genres': a.genres,
            },
        ],
        'progress': _progress,
        'history': _history,
        'premium': _premium,
        'autoplay': _autoplay,
        'profileName': _profileName,
        'avatar': _avatar,
        'subtitleLanguage': _subtitleLanguage,
        'subtitleScale': _subtitleScale,
      }),
    );
  }

  void _load() {
    final raw = _prefs.getString(_key);
    if (raw == null) return;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      _watchlist.addAll((data['watchlist'] as List? ?? []).cast<String>());
      for (final a in (data['realList'] as List? ?? [])) {
        final m = a as Map<String, dynamic>;
        // I dati salvati dalle versioni precedenti hanno solo
        // id/titolo/copertina: valgono come "da vedere".
        _realList[m['id'] as int] = SavedAnime(
          m['id'] as int,
          m['title'] as String,
          m['cover'] as String?,
          status: AnimeWatchStatus.values.firstWhere(
            (s) => s.name == m['status'],
            orElse: () => AnimeWatchStatus.planToWatch,
          ),
          episodesWatched: (m['episodesWatched'] as num?)?.toInt() ?? 0,
          totalEpisodes: (m['totalEpisodes'] as num?)?.toInt(),
          genres: [
            for (final g in (m['genres'] as List? ?? const [])) g as String,
          ],
        );
      }
      _progress.addAll(
        (data['progress'] as Map? ?? {}).map(
          (k, v) => MapEntry(k as String, (v as num).toInt()),
        ),
      );
      _history.addAll((data['history'] as List? ?? []).cast<String>());
      _premium = data['premium'] as bool? ?? false;
      _autoplay = data['autoplay'] as bool? ?? true;
      _profileName = data['profileName'] as String? ?? 'Otaku';
      _avatar = data['avatar'] as int? ?? 0;
      _subtitleLanguage = data['subtitleLanguage'] as String? ?? 'it';
      _subtitleScale = (data['subtitleScale'] as num?)?.toDouble() ?? 1.0;
    } catch (e) {
      debugPrint('AniWave: stato salvato non valido, lo ignoro ($e)');
    }
  }
}

/// Stato di visione di un anime reale.
enum AnimeWatchStatus {
  planToWatch('Da vedere'),
  watching('In corso'),
  completed('Visto');

  const AnimeWatchStatus(this.label);
  final String label;
}

class SavedAnime {
  const SavedAnime(
    this.id,
    this.title,
    this.cover, {
    this.status = AnimeWatchStatus.planToWatch,
    this.episodesWatched = 0,
    this.totalEpisodes,
    this.genres = const [],
  });
  final int id;
  final String title;
  final String? cover;
  final AnimeWatchStatus status;
  final int episodesWatched;
  final int? totalEpisodes;
  final List<String> genres;
}
