import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../widgets.dart';
import 'product_detail.dart';

class Catalog {
  Catalog(this.categories, this.products);
  final List<Category> categories;
  final List<ProductSummary> products;

  List<Category> children(int parent) => categories.where((c) => c.parent == parent).toList();

  Category? byId(int id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  Set<int> descendantsAndSelf(int id) {
    final ids = {id};
    for (final c in children(id)) {
      ids.addAll(descendantsAndSelf(c.id));
    }
    return ids;
  }

  List<ProductSummary> productsIn(Category c) {
    final ids = descendantsAndSelf(c.id);
    return products.where((p) => p.categories.any(ids.contains)).toList();
  }

  /// The category's own picture, or the first product photo inside it.
  String? coverFor(Category c) {
    if (c.image != null) return c.image;
    final ids = descendantsAndSelf(c.id);
    for (final p in products) {
      if (p.thumb != null && p.categories.any(ids.contains)) return p.thumb;
    }
    return null;
  }
}

Future<Catalog> loadCatalog() async => Catalog(await repo.categories(), await repo.products());

void _openCategory(BuildContext context, Catalog catalog, Category category) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoryPage(catalog, category)));

// ---- Card specs -------------------------------------------------------------------

/// What one card shows: a category, its gradient and whether it spans the full width.
class _Spec {
  const _Spec(this.category, this.from, this.to, {this.wide = false, this.cover});
  final Category category;
  final Color from;
  final Color to;
  final bool wide;
  final String? cover;
}

typedef _Palette = (Color, Color);

const List<_Palette> _palette = [
  (Color(0xFFF32635), Color(0xFFFF6A2B)), // red-orange
  (Color(0xFFFF7A18), Color(0xFFFFB020)), // amber
  (Color(0xFFC2186F), Color(0xFFFF4DA6)), // magenta
  (Color(0xFF1B5FD1), Color(0xFF2F8CFF)), // blue
  (Color(0xFF0E9F7E), Color(0xFF2DD4A8)), // green
  (Color(0xFF6D28D9), Color(0xFFA78BFA)), // violet
  (Color(0xFF4A5164), Color(0xFF7A8399)), // slate
];

/// The site's top-level families get fixed colours so the landing page always looks the same.
const _families = [
  (220, 0, true), // Professional Lighting: red-orange, wide
  (228, 1, false), // Deron: amber
  (284, 2, false), // Qube: magenta
  (235, 3, true), // Audio System: blue, wide
  (233, 4, false), // Accessories: green
  (15, 6, false), // Legacy: slate
];

/// Shortcuts to the categories people look for most.
const _quick = [
  (221, 'Moving heads', Icons.light_mode),
  (288, 'Waterproof', Icons.water_drop),
  (227, 'Studio lights', Icons.wb_incandescent),
  (241, 'Speakers', Icons.speaker),
  (243, 'Microphones', Icons.mic),
  (245, 'Mixers', Icons.tune),
];

List<_Spec> _familySpecs(Catalog catalog) => [
      for (final (id, color, wide) in _families)
        if (catalog.byId(id) case final c?)
          _Spec(c, _palette[color].$1, _palette[color].$2, wide: wide, cover: catalog.coverFor(c)),
    ];

/// Subcategories use the same cards: every third one is wide, colours cycle through the palette.
List<_Spec> _subSpecs(Catalog catalog, Category parent) {
  final subs = catalog.children(parent.id);
  return [
    for (var i = 0; i < subs.length; i++)
      _Spec(
        subs[i],
        _palette[(i + parent.id) % _palette.length].$1,
        _palette[(i + parent.id) % _palette.length].$2,
        wide: i % 3 == 0,
        cover: catalog.coverFor(subs[i]),
      ),
  ];
}

// ---- Landing --------------------------------------------------------------------

class ProductsTab extends StatefulWidget {
  const ProductsTab({super.key});
  @override
  State<ProductsTab> createState() => _ProductsTabState();
}

class _ProductsTabState extends State<ProductsTab> {
  final _future = loadCatalog();
  String _query = '';

  @override
  Widget build(BuildContext context) => Loader<Catalog>(
        future: _future,
        builder: (context, cat) {
          final q = _query.trim().toLowerCase();
          final results = q.isEmpty
              ? <ProductSummary>[]
              : cat.products.where((p) => p.name.toLowerCase().contains(q) || (p.sku ?? '').toLowerCase().contains(q)).toList();
          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: SearchBar(
                hintText: 'Search ${cat.products.length} products',
                leading: const Icon(Icons.search),
                elevation: const WidgetStatePropertyAll(0),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Expanded(child: q.isNotEmpty ? ProductList(results) : _Landing(cat)),
          ]);
        },
      );
}

class _Landing extends StatelessWidget {
  const _Landing(this.catalog);
  final Catalog catalog;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 28), children: [
      _Reveal(
        delay: 0,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Find your', style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800, height: 1.05)),
            Text('perfect fixture', style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800, height: 1.05, fontStyle: FontStyle.italic, color: Theme.of(context).colorScheme.primary)),
          ]),
        ),
      ),
      _Reveal(
        delay: 60,
        child: SizedBox(
          height: 42,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _quick.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final (id, label, icon) = _quick[i];
              final target = catalog.byId(id);
              return ActionChip(
                avatar: Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
                label: Text(label),
                side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
                onPressed: target == null ? null : () => _openCategory(context, catalog, target),
              );
            },
          ),
        ),
      ),
      const SizedBox(height: 18),
      _Bento(catalog: catalog, specs: _familySpecs(catalog), firstDelay: 120),
    ]);
  }
}

/// Lays cards out in rows: a wide card alone, or two half cards side by side.
class _Bento extends StatelessWidget {
  const _Bento({required this.catalog, required this.specs, required this.firstDelay});
  final Catalog catalog;
  final List<_Spec> specs;
  final int firstDelay;

  @override
  Widget build(BuildContext context) {
    final rows = <List<_Spec>>[];
    for (final s in specs) {
      if (s.wide || rows.isEmpty || rows.last.length == 2 || rows.last.first.wide) {
        rows.add([s]);
      } else {
        rows.last.add(s);
      }
    }
    var index = 0;
    return Column(children: [
      for (final row in rows)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(children: [
            for (var i = 0; i < row.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(
                child: _Reveal(
                  delay: firstDelay + 90 * index++,
                  child: _CategoryCard(catalog: catalog, spec: row[i], wide: row.length == 1),
                ),
              ),
            ],
          ]),
        ),
    ]);
  }
}

/// Fades and slides its child in after [delay] ms, so the cards arrive one after another.
class _Reveal extends StatefulWidget {
  const _Reveal({required this.delay, required this.child});
  final int delay;
  final Widget child;

  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  late final Animation<double> _curve = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _curve,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.14), end: Offset.zero).animate(_curve),
          child: widget.child,
        ),
      );
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.catalog, required this.spec, required this.wide});
  final Catalog catalog;
  final _Spec spec;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final category = spec.category;
    final height = wide ? 196.0 : 176.0;
    final imageSize = wide ? 210.0 : 124.0;
    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [spec.from, spec.to]),
        boxShadow: [BoxShadow(color: spec.from.withValues(alpha: 0.35), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _openCategory(context, catalog, category),
            child: Stack(children: [
              // Soft light blob behind the product, like a spotlight.
              Positioned(
                right: -30, bottom: -30,
                child: Container(
                  width: imageSize + 40, height: imageSize + 40,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.16)),
                ),
              ),
              Positioned(
                right: wide ? -6 : -22, bottom: wide ? -14 : -18,
                width: imageSize, height: imageSize,
                child: _Cutout(spec.cover, spec.to),
              ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(20)),
                    child: Text('${category.count} products', style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
                  ),
                  const Spacer(),
                  SizedBox(
                    width: wide ? 190 : 104,
                    child: Text(
                      category.name,
                      maxLines: wide ? 2 : 3,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: Colors.white, height: 1.1, fontSize: wide ? 24 : 17),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(children: [
                    Text('Explore', style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontWeight: FontWeight.w700, fontSize: 12.5)),
                    const SizedBox(width: 4),
                    const Icon(Icons.arrow_forward, size: 15, color: Colors.white),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Product photos have a light-grey studio background. Multiplying them with the card colour and
/// fading the edges makes the product look cut out and lit by the card instead of pasted on it.
class _Cutout extends StatelessWidget {
  const _Cutout(this.url, this.tint);
  final String? url;
  final Color tint;

  @override
  Widget build(BuildContext context) => ShaderMask(
        blendMode: BlendMode.dstIn,
        // Fully transparent by the edge midpoints, so the square photo edges never show.
        shaderCallback: (rect) => const RadialGradient(
          radius: 0.56,
          colors: [Colors.white, Colors.white, Colors.transparent],
          stops: [0, 0.68, 1],
        ).createShader(rect),
        child: ColorFiltered(
          colorFilter: ColorFilter.mode(Color.lerp(Colors.white, tint, 0.85)!, BlendMode.multiply),
          child: Img(url, fit: BoxFit.contain),
        ),
      );
}

// ---- Category + product lists ---------------------------------------------------------

/// A category with subcategories looks like the landing page; a leaf category lists its products.
class CategoryPage extends StatelessWidget {
  const CategoryPage(this._cat, this.category, {super.key});
  final Catalog _cat;
  final Category category;

  @override
  Widget build(BuildContext context) {
    final products = _cat.productsIn(category);
    final subs = _subSpecs(_cat, category);
    if (subs.isEmpty) {
      return Scaffold(appBar: AppBar(title: Text(category.name)), body: ProductList(products));
    }
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 28), children: [
        _Reveal(
          delay: 0,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(category.name, style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800, height: 1.05)),
              const SizedBox(height: 4),
              Text('${products.length} products in ${subs.length} categories', style: text.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ]),
          ),
        ),
        _Bento(catalog: _cat, specs: subs, firstDelay: 80),
        _Reveal(
          delay: 80 + 90 * subs.length,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52), side: BorderSide(color: Theme.of(context).colorScheme.outline)),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => Scaffold(appBar: AppBar(title: Text(category.name)), body: ProductList(products)),
            )),
            icon: const Icon(Icons.view_list),
            label: Text('View all ${products.length} products'),
          ),
        ),
      ]),
    );
  }
}

class ProductList extends StatelessWidget {
  const ProductList(this.products, {super.key});
  final List<ProductSummary> products;

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) return const Center(child: Text('No products found.'));
    return ListView.builder(
      itemCount: products.length,
      itemBuilder: (context, i) {
        final p = products[i];
        return ListTile(
          leading: SizedBox(width: 56, height: 56, child: ClipRRect(borderRadius: BorderRadius.circular(8), child: Img(p.thumb))),
          title: Text(p.name),
          subtitle: p.summary.isEmpty ? null : Text(p.summary, maxLines: 2, overflow: TextOverflow.ellipsis),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductDetailPage(p))),
        );
      },
    );
  }
}
