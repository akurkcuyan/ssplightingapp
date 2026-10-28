import 'package:flutter/material.dart';

import '../data/instagram.dart';
import '../widgets.dart';
import 'info_tabs.dart';

enum _Source { instagram, website }

/// News tab: our Instagram posts first, with the website's news as a second section.
class NewsTab extends StatefulWidget {
  const NewsTab({super.key});
  @override
  State<NewsTab> createState() => _NewsTabState();
}

class _NewsTabState extends State<NewsTab> {
  _Source _source = _Source.instagram;

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: SegmentedButton<_Source>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: _Source.instagram, icon: Icon(Icons.photo_camera_outlined), label: Text('Instagram')),
              ButtonSegment(value: _Source.website, icon: Icon(Icons.article_outlined), label: Text('Website news')),
            ],
            selected: {_source},
            onSelectionChanged: (s) => setState(() => _source = s.first),
          ),
        ),
        Expanded(
          child: IndexedStack(index: _source.index, children: const [_InstagramFeed(), WebsiteNewsList()]),
        ),
      ]);
}

class _InstagramFeed extends StatefulWidget {
  const _InstagramFeed();
  @override
  State<_InstagramFeed> createState() => _InstagramFeedState();
}

class _InstagramFeedState extends State<_InstagramFeed> {
  late Future<List<InstagramPost>> _future = _load();

  Future<List<InstagramPost>> _load() =>
      instagram.isConfigured ? instagram.latest() : Future.value(const <InstagramPost>[]);

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future.catchError((_) => <InstagramPost>[]);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<InstagramPost>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          final posts = snap.data ?? const <InstagramPost>[];
          final message = snap.hasError
              ? 'Posts could not be loaded. Check your connection and pull down to retry.'
              : !instagram.isConfigured
                  ? 'The feed will appear here soon. Meanwhile, follow us on Instagram.'
                  : posts.isEmpty
                      ? 'No posts yet.'
                      : null;
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: posts.length + 1 + (message == null ? 0 : 1),
              separatorBuilder: (_, _) => const SizedBox(height: 16),
              itemBuilder: (context, i) {
                if (i == 0) return const _ProfileCard();
                if (message != null) return Padding(padding: const EdgeInsets.all(24), child: Text(message, textAlign: TextAlign.center));
                return _PostCard(posts[i - 1]);
              },
            ),
          );
        },
      );
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          // Instagram's brand gradient.
          gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFFF58529), Color(0xFFDD2A7B), Color(0xFF8134AF)]),
        ),
        child: Row(children: [
          const CircleAvatar(radius: 22, backgroundColor: Colors.white24, child: Icon(Icons.photo_camera, color: Colors.white)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('@$instagramHandle', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
              Text('SSP World on Instagram', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white70)),
            ]),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFFDD2A7B), minimumSize: const Size(0, 38)),
            onPressed: () => openUrl(instagramProfileUrl),
            child: const Text('Follow'),
          ),
        ]),
      );
}

class _PostCard extends StatelessWidget {
  const _PostCard(this.post);
  final InstagramPost post;

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static String _date(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: InkWell(
          onTap: () => openUrl(post.permalink),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AspectRatio(
              aspectRatio: 1,
              child: Stack(fit: StackFit.expand, children: [
                Img(post.imageUrl),
                if (post.isVideo || post.isAlbum)
                  Positioned(
                    top: 12, right: 12,
                    child: Icon(post.isVideo ? Icons.play_circle_fill : Icons.collections, color: Colors.white, shadows: const [Shadow(blurRadius: 6, color: Colors.black54)]),
                  ),
              ]),
            ),
            if (post.caption.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                child: Text(post.caption, maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(height: 1.45)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: Row(children: [
                Text(_date(post.timestamp), style: Theme.of(context).textTheme.bodySmall),
                const Spacer(),
                Text('View on Instagram', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700)),
              ]),
            ),
          ]),
        ),
      );
}
