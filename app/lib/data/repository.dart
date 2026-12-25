import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'models.dart';

/// Where the synced JSON is hosted (output of tools/sync, published to GitHub Pages by .github/workflows/sync.yml).
/// Override at build time: --dart-define=DATA_BASE_URL=https://example.com/data ; pass an empty value to use only the
/// bundled seed data.
const kDataBaseUrl = String.fromEnvironment('DATA_BASE_URL', defaultValue: 'https://akurkcuyan.github.io/ssplightingapp/data');

const _listFiles = [
  'home.json', 'categories.json', 'products.json', 'news.json', 'downloads.json', 'about.json', 'contact.json',
];

/// Reads content from (1) the on-device cache, (2) the remote data host, (3) the bundled seed.
/// The website itself is never contacted for data, only for page links and images.
class Repository {
  Directory? _dir;

  Future<Directory> _cache() async {
    if (_dir != null) return _dir!;
    final base = await getApplicationSupportDirectory();
    return _dir = await Directory('${base.path}/data').create(recursive: true);
  }

  Future<String?> _cached(String name) async {
    final f = File('${(await _cache()).path}/$name');
    return await f.exists() ? f.readAsString() : null;
  }

  Future<void> _store(String name, String body) async {
    final f = File('${(await _cache()).path}/$name');
    await f.parent.create(recursive: true);
    await f.writeAsString(body);
  }

  Future<String> _read(String name) async =>
      await _cached(name) ?? await rootBundle.loadString('assets/data/$name');

  Future<dynamic> _json(String name) async => jsonDecode(await _read(name));

  Future<String?> _fetch(String name) async {
    if (kDataBaseUrl.isEmpty) return null;
    final res = await http.get(Uri.parse('$kDataBaseUrl/$name')).timeout(const Duration(seconds: 20));
    return res.statusCode == 200 ? utf8.decode(res.bodyBytes) : null;
  }

  /// Downloads fresh data only when the remote version stamp differs from ours.
  /// Returns true when new data was stored. Failures are silent: the app keeps working offline.
  Future<bool> refresh() async {
    try {
      final remote = await _fetch('meta.json');
      if (remote == null) return false;
      final local = jsonDecode(await _read('meta.json'))['version'];
      if (jsonDecode(remote)['version'] == local) return false;
      for (final name in _listFiles) {
        final body = await _fetch(name);
        if (body != null) await _store(name, body);
      }
      final products = File('${(await _cache()).path}/product');
      if (await products.exists()) await products.delete(recursive: true);
      await _store('meta.json', remote);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<HomeData> home() async => HomeData.fromJson(await _json('home.json'));

  Future<List<Category>> categories() async =>
      [for (final c in await _json('categories.json')) Category.fromJson(c)];

  Future<List<ProductSummary>> products() async =>
      [for (final p in await _json('products.json')) ProductSummary.fromJson(p)];

  Future<List<NewsItem>> news() async => [for (final n in await _json('news.json')) NewsItem.fromJson(n)];

  Future<List<DownloadGroup>> downloads() async =>
      [for (final g in await _json('downloads.json')) DownloadGroup.fromJson(g)];

  Future<String> aboutHtml() async => (await _json('about.json'))['html'] as String;

  Future<ContactInfo> contact() async => ContactInfo.fromJson(await _json('contact.json'));

  /// Product detail is fetched on demand and cached, so the first launch stays light.
  Future<Product> product(int id) async {
    final name = 'product/$id.json';
    var body = await _cached(name);
    if (body == null) {
      try {
        body = await _fetch(name);
        if (body != null) await _store(name, body);
      } catch (_) {}
    }
    body ??= await rootBundle.loadString('assets/data/$name');
    return Product.fromJson(jsonDecode(body));
  }
}

final repo = Repository();
