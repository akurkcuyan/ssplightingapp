import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../widgets.dart';
import 'info_tabs.dart';
import 'product_detail.dart';
import 'products.dart';

/// The site's top-level product families, in the order shown on sspworld.com.
const _brandCategoryIds = [220, 228, 284, 235, 233];

/// Copy shown over the hero photos. The photos come from the website's slider and are mood shots,
/// so the copy is tied to product families, not to what a specific photo shows.
class _HeroCopy {
  const _HeroCopy(this.eyebrow, this.line1, this.line2, this.text, this.cta, this.categoryId);
  final String eyebrow;
  final String line1;
  final String line2;
  final String text;
  final String cta;
  final int categoryId;
}

const _heroCopy = [
  _HeroCopy('Architectural & public spaces', 'Light up every', 'landmark',
      'IP-rated static and wash fixtures built to shine outdoors, in any weather.', 'Waterproof lights', 225),
  _HeroCopy('Audio systems', 'Sound that', 'fills the room',
      'Speakers, amplifiers, mixers and processors for venues of every size.', 'Audio systems', 235),
  _HeroCopy('Microphones & conference', 'Every voice,', 'heard clearly',
      'Wired and wireless microphones and conference systems.', 'Microphones', 243),
  _HeroCopy('Professional lighting', 'Moving heads', 'built to perform',
      'Beam, spot, wash and hybrid fixtures for stage, touring and studio.', 'Professional lighting', 220),
  _HeroCopy('Deron series', 'Compact power,', 'new technology',
      'Stage and effect lighting in compact sizes, with atmospheric effects and controllers.', 'Deron lighting', 228),
  _HeroCopy('Outdoor live', 'Made for the', 'big stage',
      'Waterproof moving heads that keep the show going in the rain.', 'Waterproof heads', 288),
];

class _HomeContent {
  _HomeContent(this.home, this.catalog, this.news);
  final HomeData home;
  final Catalog catalog;
  final List<NewsItem> news;
}

Future<_HomeContent> _load() async =>
    _HomeContent(await repo.home(), await loadCatalog(), await repo.news());

class HomeTab extends StatefulWidget {
  const HomeTab({super.key, required this.onSelectTab});

  /// Switches the bottom navigation (indices follow the order in main.dart).
  final void Function(int index) onSelectTab;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  final _future = _load();

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Loader<_HomeContent>(
          future: _future,
          builder: (context, c) => ListView(padding: const EdgeInsets.only(bottom: 32), children: [
            _Hero(slides: c.home.slides, catalog: c.catalog, onSelectTab: widget.onSelectTab),
            _SectionTitle('Our brands'),
            _Brands(c.catalog),
            _SectionTitle('Featured products'),
            _Featured(c.catalog, c.home.featured),
            _SectionTitle('Endless possibilities', subtitle: 'Tailored for every application'),
            _Applications(c.home.applications),
            _SectionTitle('Latest news', action: 'See all', onAction: () => widget.onSelectTab(2)),
            for (final n in c.news.take(3)) _NewsRow(n),
            const SizedBox(height: 16),
            _ContactCard(onTap: () => widget.onSelectTab(4)),
          ]),
        ),
      );
}

// ---- Hero: full-bleed slider with the logo top-left ------------------------------

class _Hero extends StatefulWidget {
  const _Hero({required this.slides, required this.catalog, required this.onSelectTab});
  final List<String> slides;
  final Catalog catalog;
  final void Function(int) onSelectTab;

  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> {
  final _controller = PageController();
  Timer? _timer;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    if (widget.slides.length > 1) {
      _timer = Timer.periodic(const Duration(seconds: 6), (_) {
        if (!_controller.hasClients) return;
        _controller.animateToPage(
          (_page + 1) % widget.slides.length,
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeInOutCubic,
        );
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _openCategory(int id) {
    final matches = widget.catalog.categories.where((c) => c.id == id);
    if (matches.isEmpty) return widget.onSelectTab(1);
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoryPage(widget.catalog, matches.first)));
  }

  Widget _slide(BuildContext context, int i) {
    final copy = _heroCopy[i % _heroCopy.length];
    final scheme = Theme.of(context).colorScheme;
    final title = Theme.of(context).textTheme.headlineMedium!.copyWith(fontWeight: FontWeight.w800, height: 1.08, letterSpacing: -0.5);
    return Stack(fit: StackFit.expand, children: [
      Img(widget.slides[i]),
      // Dark at the top for the logo, clear in the middle, solid at the bottom for the copy.
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [const Color(0xB3000000), const Color(0x1A000000), const Color(0xB3000000), scheme.surface],
            stops: const [0, .3, .68, 1],
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 52),
        child: Align(
          alignment: Alignment.bottomLeft,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(width: 28, height: 2, color: scheme.primary),
              const SizedBox(width: 10),
              Flexible(
                child: Text(copy.eyebrow.toUpperCase(),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.4, color: Color(0xFFFF6B6B))),
              ),
            ]),
            const SizedBox(height: 12),
            Text(copy.line1, style: title.copyWith(color: Colors.white)),
            Text(copy.line2, style: title.copyWith(color: scheme.primary, fontStyle: FontStyle.italic)),
            const SizedBox(height: 12),
            Text(copy.text, style: const TextStyle(fontSize: 13.5, height: 1.45, color: Colors.white70)),
            const SizedBox(height: 18),
            Row(children: [
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 44), padding: const EdgeInsets.symmetric(horizontal: 20)),
                onPressed: () => _openCategory(copy.categoryId),
                child: Text(copy.cta),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.white12,
                  side: const BorderSide(color: Colors.white54),
                ),
                onPressed: () => widget.onSelectTab(4),
                child: const Text('Contact'),
              ),
            ]),
          ]),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final height = (MediaQuery.sizeOf(context).height * 0.58).clamp(440.0, 580.0);
    final accent = Theme.of(context).colorScheme.primary;
    return SizedBox(
      height: height,
      child: Stack(children: [
        PageView.builder(
          controller: _controller,
          itemCount: widget.slides.length,
          onPageChanged: (i) => setState(() => _page = i),
          itemBuilder: (context, i) => _slide(context, i),
        ),
        Positioned(
          top: top + 12, left: 20,
          child: SvgPicture.asset(
            'assets/icon/ssp-pro-logo.svg',
            height: 50,
            colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
          ),
        ),
        Positioned(
          top: top + 4, right: 8,
          child: Row(children: [
            IconButton(icon: const Icon(Icons.search, color: Colors.white), onPressed: () => widget.onSelectTab(1)),
            IconButton(
              icon: const Icon(Icons.info_outline, color: Colors.white),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => Scaffold(appBar: AppBar(title: const Text('About')), body: const AboutTab()),
              )),
            ),
          ]),
        ),
        Positioned(
          left: 20, bottom: 24,
          child: Row(children: [
            for (var i = 0; i < widget.slides.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.only(right: 6),
                height: 5,
                width: i == _page ? 24 : 6,
                decoration: BoxDecoration(color: i == _page ? accent : Colors.white38, borderRadius: BorderRadius.circular(3)),
              ),
          ]),
        ),
      ]),
    );
  }
}

// ---- Sections --------------------------------------------------------------------

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {this.subtitle, this.action, this.onAction});
  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 12, 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(width: 4, height: 20, decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary, borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: 10),
              Flexible(child: Text(title.toUpperCase(), style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 1))),
            ]),
            if (subtitle != null)
              Padding(padding: const EdgeInsets.only(left: 14, top: 4), child: Text(subtitle!, style: text.bodySmall)),
          ]),
        ),
        if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
      ]),
    );
  }
}

class _Brands extends StatelessWidget {
  const _Brands(this.catalog);
  final Catalog catalog;

  @override
  Widget build(BuildContext context) {
    final brands = [
      for (final id in _brandCategoryIds)
        for (final c in catalog.categories)
          if (c.id == id) c,
    ];
    return SizedBox(
      height: 128,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: brands.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (context, i) {
          final c = brands[i];
          return InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoryPage(catalog, c))),
            child: SizedBox(
              width: 92,
              child: Column(children: [
                Container(
                  width: 84, height: 84,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Theme.of(context).colorScheme.primary, width: 2),
                  ),
                  padding: const EdgeInsets.all(3),
                  child: ClipOval(child: Img(c.image)),
                ),
                const SizedBox(height: 8),
                Text(c.name, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelMedium),
              ]),
            ),
          );
        },
      ),
    );
  }
}

class _Featured extends StatelessWidget {
  const _Featured(this.catalog, this.ids);
  final Catalog catalog;
  final List<int> ids;

  @override
  Widget build(BuildContext context) {
    final byId = {for (final p in catalog.products) p.id: p};
    final products = [for (final id in ids) if (byId[id] != null) byId[id]!];
    final categoryName = {for (final c in catalog.categories) c.id: c.name};
    return SizedBox(
      height: 250,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: products.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final p = products[i];
          return SizedBox(
            width: 168,
            child: Card(
              clipBehavior: Clip.antiAlias,
              margin: EdgeInsets.zero,
              child: InkWell(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductDetailPage(p))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  AspectRatio(aspectRatio: 1, child: Img(p.thumb)),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(
                        p.categories.isEmpty ? '' : categoryName[p.categories.first] ?? '',
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600),
                      ),
                    ]),
                  ),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Applications extends StatelessWidget {
  const _Applications(this.items);
  final List<Application> items;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 240,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (context, i) => ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: SizedBox(
              width: 156,
              child: Stack(fit: StackFit.expand, children: [
                Img(items[i].image),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.center,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Color(0xCC000000)],
                    ),
                  ),
                ),
                Positioned(
                  left: 14, right: 14, bottom: 14,
                  child: Text(items[i].title.toUpperCase(), style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 1, color: Colors.white)),
                ),
              ]),
            ),
          ),
        ),
      );
}

class _NewsRow extends StatelessWidget {
  const _NewsRow(this.item);
  final NewsItem item;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: SizedBox(width: 72, height: 72, child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Img(item.image))),
        title: Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(item.excerpt, maxLines: 2, overflow: TextOverflow.ellipsis),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => NewsPage(item))),
      );
}

class _ContactCard extends StatelessWidget {
  const _ContactCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Material(
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: const BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF32635), Color(0xFFFF6A2B)]),
            ),
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Become a distributor', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: Colors.white)),
                      const SizedBox(height: 4),
                      const Text('Offices and contacts worldwide', style: TextStyle(color: Colors.white)),
                    ]),
                  ),
                  const Icon(Icons.arrow_forward, color: Colors.white),
                ]),
              ),
            ),
          ),
        ),
      );
}
