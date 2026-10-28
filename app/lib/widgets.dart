import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> openUrl(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

/// Network image cached on the device, so each image is downloaded once.
class Img extends StatelessWidget {
  const Img(this.url, {super.key, this.fit = BoxFit.cover});
  final String? url;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Center(child: Icon(Icons.image_outlined, color: Colors.white24)),
    );
    if (url == null) return placeholder;
    return CachedNetworkImage(
      imageUrl: url!, fit: fit,
      placeholder: (_, _) => placeholder,
      errorWidget: (_, _, _) => placeholder,
    );
  }
}

class HtmlBlock extends StatelessWidget {
  const HtmlBlock(this.html, {super.key});
  final String html;

  @override
  Widget build(BuildContext context) => HtmlWidget(
        html,
        onTapUrl: (url) async {
          await openUrl(url);
          return true;
        },
      );
}

/// Loads a future once and renders loading / error / data states.
class Loader<T> extends StatelessWidget {
  const Loader({super.key, required this.future, required this.builder});
  final Future<T> future;
  final Widget Function(BuildContext, T) builder;

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: future,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('Could not load content.\n${snap.error}', textAlign: TextAlign.center));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          return builder(context, snap.data as T);
        },
      );
}
