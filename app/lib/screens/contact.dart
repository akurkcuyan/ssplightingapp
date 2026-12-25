import 'package:flutter/material.dart';

import '../data/models.dart';
import '../data/repository.dart';
import '../widgets.dart';

const _flags = {
  'France': '🇫🇷',
  'Germany': '🇩🇪',
  'China': '🇨🇳',
  'Georgia': '🇬🇪',
  'Italy': '🇮🇹',
  'Turkey': '🇹🇷',
};

/// Offices are stored as "street, city, Country"; the country is the last comma-separated part.
({String place, String country}) _split(String address) {
  final parts = address.split(',');
  if (parts.length < 2) return (place: address, country: '');
  return (place: parts.sublist(0, parts.length - 1).join(',').trim(), country: parts.last.trim());
}

class ContactTab extends StatelessWidget {
  const ContactTab({super.key});

  @override
  Widget build(BuildContext context) => Loader<ContactInfo>(
        future: repo.contact(),
        builder: (context, c) => ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
          _Intro(c),
          const _Heading('Offices worldwide'),
          for (final o in c.offices) _OfficeCard(o),
          const SizedBox(height: 12),
          _DistributorCard(c.generalEmail),
        ]),
      );
}

class _Intro extends StatelessWidget {
  const _Intro(this.info);
  final ContactInfo info;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF32635), Color(0xFFFF6A2B)]),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text("Let's talk lighting & sound",
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: Colors.white, height: 1.15)),
          const SizedBox(height: 6),
          const Text('Questions, quotes or technical support. Reach the team that is closest to you.',
              style: TextStyle(color: Colors.white, height: 1.4)),
          if (info.hours != null) ...[
            const SizedBox(height: 14),
            Row(children: [
              const Icon(Icons.schedule, size: 18, color: Colors.white),
              const SizedBox(width: 8),
              Expanded(child: Text(info.hours!, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
            ]),
          ],
          const SizedBox(height: 18),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFFD10F27), minimumSize: const Size(0, 46)),
                onPressed: () => openUrl('mailto:${info.generalEmail}'),
                icon: const Icon(Icons.mail_outline),
                label: const Text('Email us'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white),
                  minimumSize: const Size(0, 46),
                ),
                onPressed: () => openUrl(info.website),
                icon: const Icon(Icons.public),
                label: const Text('Website'),
              ),
            ),
          ]),
        ]),
      );
}

class _Heading extends StatelessWidget {
  const _Heading(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 26, 0, 12),
        child: Row(children: [
          Container(width: 4, height: 20, decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 10),
          Text(title.toUpperCase(), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: 1)),
        ]),
      );
}

class _OfficeCard extends StatelessWidget {
  const _OfficeCard(this.office);
  final Office office;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final where = _split(office.address);
    final actions = [
      if (office.phone != null)
        _Action(Icons.call, 'Call', scheme.primary, () => openUrl('tel:${office.phone!.replaceAll(RegExp(r'[^\d+]'), '')}')),
      if (office.whatsapp != null)
        _Action(Icons.chat_outlined, 'WhatsApp', const Color(0xFF1FA855), () => openUrl(office.whatsapp!)),
      _Action(Icons.mail_outline, 'Email', scheme.secondary, () => openUrl('mailto:${office.email}')),
      _Action(Icons.map_outlined, 'Map', scheme.tertiary,
          () => openUrl(office.map ?? 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(office.address)}')),
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 52, height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: scheme.surfaceContainerHighest, shape: BoxShape.circle),
              child: Text(_flags[where.country] ?? '🌍', style: const TextStyle(fontSize: 28)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(where.country.isEmpty ? office.address : where.country,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                if (where.country.isNotEmpty)
                  Text(where.place, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant, height: 1.35)),
              ]),
            ),
          ]),
          const SizedBox(height: 14),
          if (office.phone != null)
            Text(office.phone!, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
          Text(office.email, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
          const SizedBox(height: 14),
          Row(children: [
            for (final (i, action) in actions.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              action,
            ],
          ]),
        ]),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action(this.icon, this.label, this.color, this.onTap);
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Material(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 6),
                Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: color)),
              ]),
            ),
          ),
        ),
      );
}

class _DistributorCard extends StatelessWidget {
  const _DistributorCard(this.email);
  final String email;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1B5FD1), Color(0xFF2F8CFF)]),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Become a distributor', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: Colors.white)),
          const SizedBox(height: 6),
          const Text(
            'Are you a wholesaler in professional audio or lighting? We are looking for new distributors in some regions.',
            style: TextStyle(color: Colors.white, height: 1.4),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF1B5FD1), minimumSize: const Size(0, 46)),
            onPressed: () => openUrl('mailto:$email?subject=Distributor%20enquiry'),
            icon: const Icon(Icons.handshake_outlined),
            label: const Text('Get in touch'),
          ),
        ]),
      );
}
