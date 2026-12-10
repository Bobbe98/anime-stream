import 'dart:convert';

import 'package:aniwave/data/anilist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/fake_anilist.dart';

void main() {
  test('legge una pagina del catalogo', () async {
    final page = await fakeAniList().browse(category: AnimeCategory.trending);
    expect(page.items.map((a) => a.title), ['Test Blade', 'Test Garden']);
    expect(page.items.first.score, 81);
    expect(page.items.first.nextEpisode, 4);
    expect(page.hasNextPage, isFalse);
  });

  test('categoria Tutti: solo anime già usciti', () async {
    expect(AnimeCategory.all.label, 'Tutti');
    expect(
      AnimeCategory.all.statuses,
      ['FINISHED', 'RELEASING', 'HIATUS'],
    );
    final page = await fakeAniList().browse(category: AnimeCategory.all);
    expect(page.items, isNotEmpty);
  });

  test('scheda: solo i link STREAMING, trailer e testo pulito', () async {
    final d = await fakeAniList().detail(1);
    expect(d.streaming.map((l) => l.site), ['Crunchyroll']);
    expect(d.trailerUrl, 'https://www.youtube.com/watch?v=abc123');
    expect(d.description, 'A made-up story.\n\nSecond line.');
    expect(d.studios, ['Studio Test']);
    expect(d.officialEpisodes.single.url, 'https://example.com/ep1');
  });

  test('calendario delle uscite', () async {
    final now = DateTime.now();
    final items = await fakeAniList().schedule(
      now,
      now.add(const Duration(days: 7)),
    );
    expect(items.single.episode, 4);
    expect(items.single.anime.title, 'Test Blade');
  });

  test('errore 429 diventa un messaggio chiaro', () async {
    expect(
      () => fakeAniList(status: 429).browse(category: AnimeCategory.trending),
      throwsA(isA<AniListException>()),
    );
  });

  test('stagione corrente, etichette e conto alla rovescia', () {
    expect(currentSeason(DateTime(2026, 10, 10)), ('FALL', 2026));
    expect(currentSeason(DateTime(2026, 2, 1)), ('WINTER', 2026));
    expect(seasonLabel('FALL', 2026), 'Autunno 2026');
    final now = DateTime(2026, 1, 1, 12);
    expect(countdown(DateTime(2026, 1, 3, 16), now: now), 'tra 2 g 4 h');
    expect(countdown(DateTime(2026, 1, 1, 12, 35), now: now), 'tra 35 min');
    expect(countdown(DateTime(2026, 1, 1, 11), now: now), 'uscito');
  });

  test('suggerimenti per generi, esclusi gli anime già seguiti', () async {
    final items = await fakeAniList().suggestions(
      genres: ['Action'],
      excludeIds: {1},
    );
    expect(items.map((a) => a.title), ['Test Garden']);
  });

  test('richieste identiche in corso e cache fanno una sola chiamata',
      () async {
    var calls = 0;
    final client = AniListClient(
      client: MockClient((http.Request req) async {
        calls++;
        await Future<void>.delayed(const Duration(milliseconds: 10));
        return http.Response(
          jsonEncode({
            'data': {
              'Page': {
                'pageInfo': {'hasNextPage': false},
                'media': [fakeMedia(1, 'Test Blade')],
              },
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    final results = await Future.wait([
      client.browse(category: AnimeCategory.trending),
      client.browse(category: AnimeCategory.trending),
    ]);
    expect(results.first.items.single.title, 'Test Blade');
    expect(calls, 1);
    // Seconda volta: risposta dalla cache, nessuna nuova chiamata.
    await client.browse(category: AnimeCategory.trending);
    expect(calls, 1);
  });
}
