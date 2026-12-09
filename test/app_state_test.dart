import 'dart:convert';

import 'package:aniwave/data/catalog.dart';
import 'package:aniwave/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _newState() async {
  SharedPreferences.setMockInitialValues({});
  return AppState(await SharedPreferences.getInstance());
}

void main() {
  test('il catalogo ha id unici e almeno un episodio per serie', () {
    final ids = Catalog.all.map((s) => s.id).toSet();
    expect(ids.length, Catalog.all.length);
    for (final s in Catalog.all) {
      expect(s.episodes, isNotEmpty);
    }
  });

  test('la ricerca ignora maiuscole e accenti', () {
    expect(Catalog.search('NEO KYOTO').first.id, 'stelle-neo-kyoto');
    expect(Catalog.search('tasogare').first.id, 'lama-crepuscolo');
    expect(Catalog.search('xyz-nessun-titolo'), isEmpty);
  });

  test('lista: aggiungi e rimuovi', () async {
    final state = await _newState();
    state.toggleWatchlist('club-te');
    expect(state.inWatchlist('club-te'), isTrue);
    state.toggleWatchlist('club-te');
    expect(state.inWatchlist('club-te'), isFalse);
  });

  test('continua a guardare propone l\'episodio successivo', () async {
    final state = await _newState();
    final series = Catalog.byId('ultimo-set');
    final first = series.episodes[0];

    state.saveProgress(first, const Duration(minutes: 2));
    expect(state.continueWatching.single.id, first.id);
    expect(state.upNext(series).id, first.id);

    state.markWatched(first, true);
    expect(state.continueWatching.single.id, series.episodes[1].id);
    expect(state.upNext(series).id, series.episodes[1].id);
  });

  test(
    'gli episodi premium sono bloccati finché non si attiva Premium',
    () async {
      final state = await _newState();
      final locked = Catalog.byId('lama-crepuscolo').episodes.last;
      expect(locked.premium, isTrue);
      expect(state.isLocked(locked), isTrue);
      state.premium = true;
      expect(state.isLocked(locked), isFalse);
    },
  );

  test('lo stato viene salvato e ricaricato', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final a = AppState(prefs)
      ..toggleWatchlist('detective-kagerou')
      ..profileName = 'Roberto';
    final ep = Catalog.byId('detective-kagerou').episodes.first;
    a.saveProgress(ep, const Duration(minutes: 3));

    final b = AppState(prefs);
    expect(b.inWatchlist('detective-kagerou'), isTrue);
    expect(b.profileName, 'Roberto');
    expect(b.progressOf(ep), const Duration(minutes: 3));
  });

  test('anime reali: da vedere, in corso, visto ed episodi', () async {
    final state = await _newState();
    state.toggleRealList(1, 'Test Blade', null,
        genres: ['Action'], totalEpisodes: 12);
    expect(state.animeStatusOf(1), AnimeWatchStatus.planToWatch);
    expect(state.planToWatchList.single.id, 1);

    state.setEpisodesWatched(1, 'Test Blade', null, 5,
        genres: ['Action'], totalEpisodes: 12);
    expect(state.animeStatusOf(1), AnimeWatchStatus.watching);
    expect(state.savedAnime(1)!.episodesWatched, 5);

    state.setAnimeStatus(1, 'Test Blade', null, AnimeWatchStatus.completed,
        genres: ['Action'], totalEpisodes: 12);
    expect(state.completedList.single.id, 1);
    expect(state.savedAnime(1)!.episodesWatched, 12);

    // Il segnalibro non deve cancellare un anime già visto.
    state.toggleRealList(1, 'Test Blade', null);
    expect(state.animeStatusOf(1), AnimeWatchStatus.completed);

    state.setEpisodesWatched(1, 'Test Blade', null, 0, totalEpisodes: 12);
    expect(state.animeStatusOf(1), AnimeWatchStatus.planToWatch);
    expect(state.completedList, isEmpty);
  });

  test('anime reali: stato e generi sopravvivono al ricaricamento', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    AppState(prefs).setAnimeStatus(
      7,
      'Test Garden',
      'cover.png',
      AnimeWatchStatus.completed,
      genres: ['Fantasy', 'Action'],
      totalEpisodes: 24,
    );

    final reloaded = AppState(prefs);
    expect(reloaded.completedList.single.title, 'Test Garden');
    expect(reloaded.savedAnime(7)!.episodesWatched, 24);
    expect(reloaded.favoriteGenres, containsAll(['Fantasy', 'Action']));
    expect(reloaded.knownRealIds, {7});
  });

  test('dati vecchi senza stato valgono come da vedere', () async {
    SharedPreferences.setMockInitialValues({
      'aniwave_state_v1': jsonEncode({
        'realList': [
          {'id': 3, 'title': 'Vecchio anime', 'cover': null},
        ],
      }),
    });
    final state = AppState(await SharedPreferences.getInstance());
    expect(state.animeStatusOf(3), AnimeWatchStatus.planToWatch);
    expect(state.savedAnime(3)!.episodesWatched, 0);
    expect(state.savedAnime(3)!.genres, isEmpty);
  });
}
