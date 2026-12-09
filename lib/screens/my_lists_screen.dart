import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/anilist.dart';
import '../data/catalog.dart';
import '../state/app_state.dart';
import '../state/downloads.dart';
import '../theme.dart';
import '../widgets/anime_cover.dart';
import '../widgets/cards.dart';
import 'anime_detail_screen.dart';
import 'anime_screen.dart';

class MyListsScreen extends StatelessWidget {
  const MyListsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final watched = state.completedList.length;
    final plan = state.planToWatchList.length;
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Le mie liste',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              const Tab(text: 'La mia lista'),
              Tab(text: 'Da vedere ($plan)'),
              Tab(text: 'Visti ($watched)'),
              const Tab(text: 'Cronologia'),
              const Tab(text: 'Download'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _Watchlist(),
            _PlanToWatch(),
            _Watched(),
            _History(),
            _Downloads(),
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: AppColors.textMuted),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _Watchlist extends StatelessWidget {
  const _Watchlist();

  static const _grid = SliverGridDelegateWithMaxCrossAxisExtent(
    maxCrossAxisExtent: 160,
    mainAxisSpacing: 16,
    crossAxisSpacing: 12,
    childAspectRatio: 0.5,
  );

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final list = state.watchlist;
    final plan = state.planToWatchList;
    final watching = state.watchingList;
    if (list.isEmpty && plan.isEmpty && watching.isEmpty) {
      return const _Empty(
        icon: Icons.bookmark_border,
        text:
            'La tua lista è vuota.\nTocca il segnalibro su una serie o su un '
            'anime per salvarlo qui.',
      );
    }
    return CustomScrollView(
      slivers: [
        if (watching.isNotEmpty) ...[
          const SliverToBoxAdapter(child: SectionHeader('In corso')),
          _SavedGrid(items: watching),
        ],
        if (plan.isNotEmpty) ...[
          const SliverToBoxAdapter(child: SectionHeader('Da vedere')),
          _SavedGrid(items: plan),
        ],
        if (list.isNotEmpty) ...[
          const SliverToBoxAdapter(child: SectionHeader('Serie AniWave')),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            sliver: SliverGrid.builder(
              gridDelegate: _grid,
              itemCount: list.length,
              itemBuilder: (_, i) => PosterCard(series: list[i], width: null),
            ),
          ),
        ],
      ],
    );
  }
}

/// Griglia di anime reali salvati, con indicatore di stato.
class _SavedGrid extends StatelessWidget {
  const _SavedGrid({required this.items});

  final List<SavedAnime> items;

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverGrid.builder(
        gridDelegate: _Watchlist._grid,
        itemCount: items.length,
        itemBuilder: (context, i) {
          final saved = items[i];
          final summary = AnimeSummary(
            id: saved.id,
            title: saved.title,
            cover: saved.cover,
            coverLarge: saved.cover,
            episodes: saved.totalEpisodes,
            genres: saved.genres,
          );
          return AnimeCard(
            anime: summary,
            status: saved.status,
            episodesWatched: saved.episodesWatched,
            onTap: () => openAnime(context, summary),
          );
        },
      ),
    );
  }
}

/// Anime da vedere, con piattaforme ed episodi in streaming ufficiali.
class _PlanToWatch extends StatelessWidget {
  const _PlanToWatch();

  @override
  Widget build(BuildContext context) {
    final plan = context.watch<AppState>().planToWatchList;
    if (plan.isEmpty) {
      return const _Empty(
        icon: Icons.playlist_play_outlined,
        text:
            'Non hai ancora anime da vedere.\n'
            'Apri la scheda di un anime e tocca "Da vedere": '
            'qui troverai le piattaforme e gli episodi in streaming.',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: plan.length,
      itemBuilder: (context, i) => _PlanTile(saved: plan[i]),
    );
  }
}

class _PlanTile extends StatefulWidget {
  const _PlanTile({required this.saved});

  final SavedAnime saved;

  @override
  State<_PlanTile> createState() => _PlanTileState();
}

class _PlanTileState extends State<_PlanTile> {
  Future<AnimeDetail>? _future;

  void _load(bool expanded) {
    if (expanded && _future == null) {
      setState(() {
        _future = context.read<AniListClient>().detail(widget.saved.id);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final saved = widget.saved;
    final summary = AnimeSummary(
      id: saved.id,
      title: saved.title,
      cover: saved.cover,
      coverLarge: saved.cover,
      episodes: saved.totalEpisodes,
      genres: saved.genres,
    );
    return ExpansionTile(
      onExpansionChanged: _load,
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          width: 44,
          height: 62,
          child: AnimeCover(url: saved.cover),
        ),
      ),
      title: Text(
        saved.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        saved.totalEpisodes == null
            ? 'Episodi in streaming'
            : '${saved.totalEpisodes} episodi · streaming ufficiale',
        style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
      ),
      children: [
        if (_future == null)
          const Padding(
            padding: EdgeInsets.all(16),
            child: CircularProgressIndicator(),
          )
        else
          FutureBuilder<AnimeDetail>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(),
                );
              }
              final detail = snap.data;
              if (detail == null) {
                return const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Text(
                    'Impossibile caricare lo streaming ora. Riprova più tardi.',
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (detail.streaming.isEmpty &&
                        detail.officialEpisodes.isEmpty)
                      const Text(
                        'AniList non indica ancora piattaforme ufficiali '
                        'per questo anime.',
                        style: TextStyle(color: AppColors.textMuted),
                      ),
                    if (detail.streaming.isNotEmpty)
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final link in detail.streaming)
                            FilledButton.tonalIcon(
                              onPressed: () => openLink(context, link.url),
                              icon: const Icon(Icons.play_circle_outline),
                              label: Text(
                                link.language == null
                                    ? link.site
                                    : '${link.site} (${link.language})',
                              ),
                            ),
                        ],
                      ),
                    for (final episode in detail.officialEpisodes)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.play_arrow_outlined),
                        title: Text(
                          episode.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text('Su ${episode.site}'),
                        trailing: const Icon(Icons.open_in_new, size: 18),
                        onTap: () => openLink(context, episode.url),
                      ),
                    TextButton.icon(
                      onPressed: () => openAnime(context, summary),
                      icon: const Icon(Icons.info_outline),
                      label: const Text('Apri la scheda'),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}

/// Tutti gli anime segnati come visti.
class _Watched extends StatelessWidget {
  const _Watched();

  @override
  Widget build(BuildContext context) {
    final watched = context.watch<AppState>().completedList;
    if (watched.isEmpty) {
      return const _Empty(
        icon: Icons.check_circle_outline,
        text:
            'Non hai ancora segnato nessun anime come visto.\n'
            'Apri la scheda di un anime e tocca "Visto".',
      );
    }
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: SectionHeader(
            watched.length == 1
                ? '1 anime visto'
                : '${watched.length} anime visti',
          ),
        ),
        _SavedGrid(items: watched),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }
}

class _History extends StatelessWidget {
  const _History();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final history = state.history;
    if (history.isEmpty) {
      return const _Empty(
        icon: Icons.history,
        text: 'Non hai ancora guardato nulla.\nGli episodi che guardi compariranno qui.',
      );
    }
    return Column(
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (d) => AlertDialog(
                  title: const Text('Cancellare la cronologia?'),
                  content: const Text(
                    'Verranno azzerati anche i progressi degli episodi.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(d, false),
                      child: const Text('Annulla'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(d, true),
                      child: const Text('Cancella'),
                    ),
                  ],
                ),
              );
              if (ok ?? false) state.clearHistory();
            },
            icon: const Icon(Icons.delete_outline),
            label: const Text('Cancella tutto'),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            itemCount: history.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (_, i) {
              final e = history[i];
              final s = Catalog.byId(e.seriesId);
              return InkWell(
                onTap: () => playEpisode(context, e),
                child: Row(
                  children: [
                    SizedBox(width: 140, child: EpisodeThumb(episode: e)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.title,
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            '${e.code} - ${e.title}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            state.isWatched(e)
                                ? 'Visto'
                                : 'Restano ${formatDuration(e.duration - state.progressOf(e))}',
                            style: const TextStyle(
                              color: AppColors.accent2,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Downloads extends StatelessWidget {
  const _Downloads();

  @override
  Widget build(BuildContext context) {
    if (!DownloadManager.supported) {
      return const _Empty(
        icon: Icons.download_outlined,
        text: 'I download sono disponibili nell\'app per Android e iOS.',
      );
    }
    final downloads = context.watch<DownloadManager>();
    final pending = downloads.pending;
    final done = downloads.completed;
    if (pending.isEmpty && done.isEmpty) {
      return const _Empty(
        icon: Icons.download_outlined,
        text:
            'Nessun episodio scaricato.\nTocca l\'icona di download su un '
            'episodio per guardarlo anche senza connessione.',
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(
          children: [
            const Icon(Icons.sd_storage_outlined, color: AppColors.textMuted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${done.length} episodi · ${formatBytes(downloads.totalBytes)}',
                style: const TextStyle(color: AppColors.textMuted),
              ),
            ),
          ],
        ),
        if (pending.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text(
            'In corso',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          for (final item in pending) _DownloadTile(item: item),
        ],
        if (done.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text(
            'Disponibili offline',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          for (final item in done) _DownloadTile(item: item),
        ],
      ],
    );
  }
}

class _DownloadTile extends StatelessWidget {
  const _DownloadTile({required this.item});

  final DownloadItem item;

  @override
  Widget build(BuildContext context) {
    final e = item.episode;
    if (e == null) return const SizedBox.shrink();
    final s = Catalog.byId(e.seriesId);
    final downloads = context.read<DownloadManager>();
    final String status;
    switch (item.status) {
      case DownloadStatus.queued:
        status = 'In coda';
      case DownloadStatus.downloading:
        final p = item.progress;
        status = p == null
            ? formatBytes(item.received)
            : '${(p * 100).round()}% · ${formatBytes(item.received)}'
                  ' di ${formatBytes(item.total!)}';
      case DownloadStatus.failed:
        status = 'Non riuscito: tocca per riprovare';
      case DownloadStatus.done:
        status = formatBytes(item.received);
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: InkWell(
        onTap: switch (item.status) {
          DownloadStatus.done => () => playEpisode(context, e),
          DownloadStatus.failed => () => downloads.retry(e.id),
          _ => null,
        },
        child: Row(
          children: [
            SizedBox(width: 120, child: EpisodeThumb(episode: e)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    '${e.code} - ${e.title}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  if (item.status == DownloadStatus.downloading)
                    LinearProgressIndicator(
                      value: item.progress,
                      minHeight: 3,
                      backgroundColor: Colors.white12,
                      color: AppColors.accent2,
                    ),
                  Text(
                    status,
                    style: TextStyle(
                      fontSize: 12,
                      color: item.status == DownloadStatus.failed
                          ? Colors.redAccent
                          : AppColors.accent2,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: item.status == DownloadStatus.done
                  ? 'Elimina download'
                  : 'Annulla download',
              icon: Icon(
                item.status == DownloadStatus.done
                    ? Icons.delete_outline
                    : Icons.close,
              ),
              onPressed: () => downloads.delete(e.id),
            ),
          ],
        ),
      ),
    );
  }
}
