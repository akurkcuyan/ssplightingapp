import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../widgets.dart';

String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

/// Spec sheets in the download center are named after the product (or its SKU).
Future<DownloadFile?> _specSheet(Product p) async {
  final groups = await repo.downloads();
  final sheets = groups.where((g) => g.id.contains('Spec Sheets')).expand((g) => g.files);
  final keys = {_norm(p.name), if (p.sku != null) _norm(p.sku!)};
  for (final f in sheets) {
    if (keys.contains(_norm(f.name))) return f;
  }
  return null;
}

class ProductDetailPage extends StatelessWidget {
  const ProductDetailPage(this.summary, {super.key});
  final ProductSummary summary;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(summary.name)),
        body: Loader<(Product, DownloadFile?)>(
          future: () async {
            final p = await repo.product(summary.id);
            return (p, await _specSheet(p));
          }(),
          builder: (context, data) => _Body(data.$1, data.$2),
        ),
      );
}

class _Body extends StatelessWidget {
  const _Body(this.p, this.sheet);
  final Product p;
  final DownloadFile? sheet;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListView(padding: const EdgeInsets.only(bottom: 40), children: [
      if (p.images.isNotEmpty) _Gallery(p.images),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(p.name, style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          if (p.sku != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text('SKU: ${p.sku}', style: text.bodySmall)),
          if (p.summary.isNotEmpty) ...[const SizedBox(height: 12), HtmlBlock(p.summary)],
          const SizedBox(height: 16),
          Wrap(spacing: 10, runSpacing: 10, children: [
            if (sheet != null)
              FilledButton.icon(onPressed: () => openUrl(sheet!.url), icon: const Icon(Icons.picture_as_pdf), label: const Text('Spec sheet (PDF)')),
            OutlinedButton.icon(onPressed: () => openUrl(p.url), icon: const Icon(Icons.open_in_new), label: const Text('View on website')),
          ]),
        ]),
      ),
      const SizedBox(height: 20),
      _Tabs(p),
    ]);
  }
}

// ---- Gallery ----------------------------------------------------------------------

class _Gallery extends StatefulWidget {
  const _Gallery(this.images);
  final List<ProductImage> images;
  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    final scheme = Theme.of(context).colorScheme;
    // Product photos are 5:6, so the gallery uses that ratio and fills the full width with no side gaps.
    return AspectRatio(
      aspectRatio: 5 / 6,
      child: Stack(children: [
        PageView.builder(
          controller: _controller,
          itemCount: images.length,
          onPageChanged: (i) => setState(() => _page = i),
          itemBuilder: (_, i) => GestureDetector(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _Fullscreen(images, i), fullscreenDialog: true)),
            child: ColoredBox(color: const Color(0xFFF2F2F2), child: Img(images[i].full, fit: BoxFit.cover)),
          ),
        ),
        // Dots tell the customer there are more photos to swipe through.
        if (images.length > 1)
          Positioned(
            left: 0, right: 0, bottom: 14,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(20)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  for (var i = 0; i < images.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      height: 7,
                      width: i == _page ? 20 : 7,
                      decoration: BoxDecoration(color: i == _page ? scheme.primary : Colors.white70, borderRadius: BorderRadius.circular(4)),
                    ),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

class _Fullscreen extends StatefulWidget {
  const _Fullscreen(this.images, this.index);
  final List<ProductImage> images;
  final int index;
  @override
  State<_Fullscreen> createState() => _FullscreenState();
}

class _FullscreenState extends State<_Fullscreen> {
  late final _controller = PageController(initialPage: widget.index);
  late int _page = widget.index;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: widget.images.length > 1 ? Text('${_page + 1} / ${widget.images.length}') : null,
        ),
        body: PageView.builder(
          controller: _controller,
          itemCount: widget.images.length,
          onPageChanged: (i) => setState(() => _page = i),
          itemBuilder: (_, i) => InteractiveViewer(minScale: 1, maxScale: 5, child: Center(child: Img(widget.images[i].full, fit: BoxFit.contain))),
        ),
      );
}

// ---- Tabs (same as the website: description, technical details, manual, fixtures, media) -------

class _Tab {
  const _Tab(this.label, this.icon, this.build);
  final String label;
  final IconData icon;
  final Widget Function(BuildContext) build;
}

class _Tabs extends StatefulWidget {
  const _Tabs(this.p);
  final Product p;
  @override
  State<_Tabs> createState() => _TabsState();
}

class _TabsState extends State<_Tabs> {
  int _selected = 0;

  List<_Tab> get _tabs {
    final p = widget.p;
    return [
      if (p.description.isNotEmpty) _Tab('Description', Icons.notes, (_) => HtmlBlock(p.description)),
      if (p.specs.isNotEmpty) _Tab('Technical details', Icons.tune, (_) => _SpecTable(p.specs)),
      if (p.manuals.isNotEmpty) _Tab('User manual', Icons.menu_book_outlined, (_) => _Files(p.manuals)),
      if (p.fixtures.isNotEmpty) _Tab('Fixtures', Icons.settings_input_component, (_) => _Files(p.fixtures)),
      if (!p.media.isEmpty) _Tab('Media', Icons.play_circle_outline, (_) => _MediaTab(p.media)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final tabs = _tabs;
    if (tabs.isEmpty) return const SizedBox.shrink();
    final selected = _selected.clamp(0, tabs.length - 1);
    // All tabs are visible at once, like the website: 5 tabs as 3 + 2, 4 tabs as 2 + 2.
    final sizes = tabs.length == 5 ? [3, 2] : tabs.length == 4 ? [2, 2] : [tabs.length];
    var at = 0;
    final rows = [for (final size in sizes) [for (var k = 0; k < size; k++) at++]];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(children: [
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                for (var i = 0; i < row.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _TabTile(tab: tabs[row[i]], selected: row[i] == selected, onTap: () => setState(() => _selected = row[i])),
                  ),
                ],
              ]),
            ),
        ]),
      ),
      const SizedBox(height: 16),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: KeyedSubtree(key: ValueKey(selected), child: tabs[selected].build(context)),
        ),
      ),
    ]);
  }
}

class _TabTile extends StatelessWidget {
  const _TabTile({required this.tab, required this.selected, required this.onTap});
  final _Tab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? Colors.white : scheme.onSurfaceVariant;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      height: 76,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: selected ? null : scheme.surfaceContainer,
        gradient: selected ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF32635), Color(0xFFFF6A2B)]) : null,
        border: selected ? null : Border.all(color: scheme.outlineVariant),
        boxShadow: selected ? [BoxShadow(color: const Color(0xFFF32635).withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 6))] : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(tab.icon, size: 25, color: color),
              const SizedBox(height: 5),
              Text(tab.label, maxLines: 2, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, height: 1.1, color: color)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _SpecTable extends StatelessWidget {
  const _SpecTable(this.rows);
  final List<List<String>> rows;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    var n = 0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Column(children: [
        for (final r in rows)
          if (r.length > 1 && r[1].isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              color: scheme.surfaceContainerHighest,
              child: Text(r[0].toUpperCase(), style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w800, letterSpacing: 1, fontSize: 12)),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              color: n++ % 2 == 0 ? scheme.surfaceContainer : scheme.surfaceContainerLow,
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 4, child: Text(r[0], style: TextStyle(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600))),
                const SizedBox(width: 12),
                Expanded(flex: 6, child: Text(r.length > 1 ? r[1] : '', style: const TextStyle(fontWeight: FontWeight.w600, height: 1.3))),
              ]),
            ),
      ]),
    );
  }
}

class _Files extends StatelessWidget {
  const _Files(this.files);
  final List<ProductFile> files;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(children: [
      for (final f in files)
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            leading: Container(
              width: 44, height: 44,
              decoration: BoxDecoration(color: (f.ext == 'pdf' ? scheme.primary : scheme.secondary).withValues(alpha: 0.18), borderRadius: BorderRadius.circular(12)),
              child: Icon(f.ext == 'pdf' ? Icons.picture_as_pdf : Icons.insert_drive_file_outlined, color: f.ext == 'pdf' ? scheme.primary : scheme.secondary),
            ),
            title: Text(f.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(f.ext.toUpperCase()),
            trailing: const Icon(Icons.download_rounded),
            onTap: () => openUrl(f.url),
          ),
        ),
    ]);
  }
}

class _MediaTab extends StatelessWidget {
  const _MediaTab(this.media);
  final ProductMedia media;

  static String? _youtubeId(String url) => RegExp(r'(?:embed/|youtu\.be/|v=)([\w-]{6,})').firstMatch(url)?.group(1);

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final v in media.videos)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: InkWell(
                  onTap: () {
                    final id = _youtubeId(v);
                    openUrl(id == null ? v : 'https://www.youtube.com/watch?v=$id');
                  },
                  child: Stack(fit: StackFit.expand, children: [
                    Img(_youtubeId(v) == null ? null : 'https://img.youtube.com/vi/${_youtubeId(v)}/hqdefault.jpg'),
                    const ColoredBox(color: Colors.black26),
                    const Center(child: Icon(Icons.play_circle_fill, size: 64, color: Colors.white)),
                  ]),
                ),
              ),
            ),
          ),
        for (final url in media.images)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: ClipRRect(borderRadius: BorderRadius.circular(18), child: Img(url, fit: BoxFit.fitWidth)),
          ),
        if (media.note.isNotEmpty) Text(media.note),
      ]);
}
