import 'dart:convert';

import 'package:http/http.dart' as http;

const instagramHandle = 'ssp.world';
const instagramProfileUrl = 'https://www.instagram.com/$instagramHandle/';

/// Address of the Instagram proxy (see /instagram-proxy). The proxy holds the Instagram token and
/// returns `{"data":[...]}`; the token never ships inside the app. Empty = feed not connected yet.
/// Set at build time: flutter build ... --dart-define=INSTAGRAM_PROXY_URL=https://HOST/feed
const instagramProxyUrl = String.fromEnvironment('INSTAGRAM_PROXY_URL');

class InstagramPost {
  const InstagramPost({
    required this.id,
    required this.imageUrl,
    required this.permalink,
    required this.caption,
    required this.timestamp,
    required this.isVideo,
    required this.isAlbum,
  });

  final String id;
  final String imageUrl;
  final String permalink;
  final String caption;
  final DateTime timestamp;
  final bool isVideo;
  final bool isAlbum;

  /// An item of the Instagram Graph API `/media` response. Videos use their thumbnail.
  factory InstagramPost.fromJson(Map<String, dynamic> j) {
    final type = j['media_type'] as String?;
    return InstagramPost(
      id: j['id'] as String,
      imageUrl: (type == 'VIDEO' ? j['thumbnail_url'] : j['media_url']) as String? ?? '',
      permalink: j['permalink'] as String,
      caption: (j['caption'] as String?) ?? '',
      timestamp: DateTime.tryParse(j['timestamp'] as String? ?? '') ?? DateTime.now(),
      isVideo: type == 'VIDEO',
      isAlbum: type == 'CAROUSEL_ALBUM',
    );
  }
}

class InstagramRepository {
  InstagramRepository({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  bool get isConfigured => instagramProxyUrl.isNotEmpty;

  Future<List<InstagramPost>> latest() async {
    final res = await _client.get(Uri.parse(instagramProxyUrl)).timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) throw Exception('Instagram service returned ${res.statusCode}');
    final body = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    return (body['data'] as List)
        .cast<Map<String, dynamic>>()
        .map(InstagramPost.fromJson)
        .where((p) => p.imageUrl.isNotEmpty)
        .toList();
  }
}

final instagram = InstagramRepository();
