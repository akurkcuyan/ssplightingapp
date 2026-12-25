class Category {
  Category({required this.id, required this.name, required this.parent, required this.count, this.image});
  final int id;
  final String name;
  final int parent;
  final int count;
  final String? image;

  factory Category.fromJson(Map<String, dynamic> j) =>
      Category(id: j['id'], name: j['name'], parent: j['parent'], count: j['count'], image: j['image']);
}

class ProductSummary {
  ProductSummary({required this.id, required this.name, this.sku, required this.summary, this.thumb, required this.categories});
  final int id;
  final String name;
  final String? sku;
  final String summary;
  final String? thumb;
  final List<int> categories;

  factory ProductSummary.fromJson(Map<String, dynamic> j) => ProductSummary(
        id: j['id'], name: j['name'], sku: j['sku'], summary: j['summary'], thumb: j['thumb'],
        categories: List<int>.from(j['categories']),
      );
}

class ProductImage {
  ProductImage(this.full, this.thumb);
  final String full;
  final String thumb;
}

/// A file attached to a product (user manual, fixture library) or listed in the download center.
class ProductFile {
  ProductFile(this.name, this.ext, this.url);
  final String name;
  final String ext;
  final String url;
}

class ProductMedia {
  ProductMedia({this.images = const [], this.videos = const [], this.note = ''});
  final List<String> images;
  final List<String> videos;
  final String note;

  bool get isEmpty => images.isEmpty && videos.isEmpty && note.isEmpty;
}

class Product {
  Product({
    required this.id, required this.name, this.sku, required this.url, required this.summary,
    required this.description, required this.images, required this.attributes,
    this.specs = const [], this.manuals = const [], this.fixtures = const [], ProductMedia? media,
  }) : media = media ?? ProductMedia();
  final int id;
  final String name;
  final String? sku;
  final String url;
  final String summary;
  final String description;
  final List<ProductImage> images;
  final Map<String, List<String>> attributes;

  /// Technical details as [label, value] rows (a row with an empty value is a section heading).
  final List<List<String>> specs;
  final List<ProductFile> manuals;
  final List<ProductFile> fixtures;
  final ProductMedia media;

  static List<ProductFile> _files(dynamic list) =>
      [for (final f in (list ?? const []) as List) ProductFile(f['name'], f['ext'], f['url'])];

  factory Product.fromJson(Map<String, dynamic> j) {
    final m = j['media'] as Map<String, dynamic>?;
    return Product(
      id: j['id'], name: j['name'], sku: j['sku'], url: j['url'], summary: j['summary'],
      description: j['description'],
      images: [for (final i in j['images']) ProductImage(i['full'], i['thumb'])],
      attributes: {for (final a in j['attributes']) a['name']: List<String>.from(a['terms'])},
      specs: [for (final r in (j['specs'] ?? const []) as List) List<String>.from(r)],
      manuals: _files(j['manuals']),
      fixtures: _files(j['fixtures']),
      media: m == null
          ? null
          : ProductMedia(images: List<String>.from(m['images']), videos: List<String>.from(m['videos']), note: m['note'] ?? ''),
    );
  }
}

class NewsItem {
  NewsItem({required this.id, required this.date, required this.title, required this.url, required this.excerpt, required this.content, this.image});
  final int id;
  final DateTime date;
  final String title;
  final String url;
  final String excerpt;
  final String content;
  final String? image;

  factory NewsItem.fromJson(Map<String, dynamic> j) => NewsItem(
        id: j['id'], date: DateTime.parse(j['date']), title: j['title'], url: j['url'],
        excerpt: j['excerpt'], content: j['content'], image: j['image'],
      );
}

class DownloadFile {
  DownloadFile(this.name, this.ext, this.url);
  final String name;
  final String ext;
  final String url;
}

class DownloadGroup {
  DownloadGroup({required this.id, required this.title, required this.files});
  final String id;
  final String title;
  final List<DownloadFile> files;

  factory DownloadGroup.fromJson(Map<String, dynamic> j) => DownloadGroup(
        id: j['id'], title: j['title'],
        files: [for (final f in j['files']) DownloadFile(f['name'], f['ext'], f['url'])],
      );
}

class Application {
  Application(this.title, this.image);
  final String title;
  final String image;
}

class HomeData {
  HomeData({required this.slides, required this.featured, required this.applications});
  final List<String> slides;
  final List<int> featured;
  final List<Application> applications;

  factory HomeData.fromJson(Map<String, dynamic> j) => HomeData(
        slides: List<String>.from(j['slides']),
        featured: List<int>.from(j['featured']),
        applications: [for (final a in j['applications']) Application(a['title'], a['image'])],
      );
}

class Office {
  Office(this.address, this.email, {this.phone, this.whatsapp, this.map});
  final String address;
  final String email;
  // The site may list a phone number, a WhatsApp link or both.
  final String? phone;
  final String? whatsapp;
  final String? map;
}

class ContactInfo {
  ContactInfo({required this.generalEmail, this.hours, this.whatsapp, required this.website, required this.offices});
  final String generalEmail;
  final String? hours;
  final String? whatsapp;
  final String website;
  final List<Office> offices;

  factory ContactInfo.fromJson(Map<String, dynamic> j) => ContactInfo(
        generalEmail: j['generalEmail'], hours: j['hours'], whatsapp: j['whatsapp'], website: j['website'],
        offices: [
          for (final o in j['offices'])
            Office(o['address'], o['email'], phone: o['phone'], whatsapp: o['whatsapp'], map: o['map']),
        ],
      );
}
