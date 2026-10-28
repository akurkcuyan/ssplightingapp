import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../widgets.dart';

// ---- News -------------------------------------------------------------------

String _date(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class WebsiteNewsList extends StatelessWidget {
  const WebsiteNewsList({super.key});

  @override
  Widget build(BuildContext context) => Loader<List<NewsItem>>(
        future: repo.news(),
        builder: (context, items) => ListView.builder(
          itemCount: items.length,
          itemBuilder: (context, i) {
            final n = items[i];
            return Card(
              clipBehavior: Clip.antiAlias,
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: InkWell(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => NewsPage(n))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (n.image != null) AspectRatio(aspectRatio: 16 / 9, child: Img(n.image)),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(_date(n.date), style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 4),
                      Text(n.title, style: Theme.of(context).textTheme.titleMedium),
                      if (n.excerpt.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(n.excerpt, maxLines: 3, overflow: TextOverflow.ellipsis),
                      ],
                    ]),
                  ),
                ]),
              ),
            );
          },
        ),
      );
}

class NewsPage extends StatelessWidget {
  const NewsPage(this.item, {super.key});
  final NewsItem item;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('News'), actions: [
          IconButton(icon: const Icon(Icons.open_in_new), onPressed: () => openUrl(item.url)),
        ]),
        body: ListView(children: [
          if (item.image != null) AspectRatio(aspectRatio: 16 / 9, child: Img(item.image)),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.title, style: Theme.of(context).textTheme.headlineSmall),
              Text(_date(item.date), style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 12),
              HtmlBlock(item.content),
            ]),
          ),
        ]),
      );
}

// ---- Downloads --------------------------------------------------------------

class DownloadsTab extends StatelessWidget {
  const DownloadsTab({super.key});

  @override
  Widget build(BuildContext context) => Loader<List<DownloadGroup>>(
        future: repo.downloads(),
        builder: (context, groups) => ListView(children: [
          for (final g in groups.where((g) => g.files.isNotEmpty))
            ExpansionTile(
              title: Text(g.title),
              subtitle: Text('${g.files.length} files'),
              children: [
                for (final f in g.files)
                  ListTile(
                    dense: true,
                    leading: Icon(f.ext == 'pdf' ? Icons.picture_as_pdf : Icons.insert_drive_file_outlined),
                    title: Text(f.name),
                    onTap: () => openUrl(f.url),
                  ),
              ],
            ),
        ]),
      );
}

// ---- About ------------------------------------------------------------------

class AboutTab extends StatelessWidget {
  const AboutTab({super.key});

  @override
  Widget build(BuildContext context) => Loader<String>(
        future: repo.aboutHtml(),
        builder: (context, html) => ListView(padding: const EdgeInsets.all(16), children: [HtmlBlock(html)]),
      );
}
