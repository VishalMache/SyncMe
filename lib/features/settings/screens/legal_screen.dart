import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shows one of the legal texts that ship with the app.
class LegalScreen extends StatelessWidget {
  final String title;
  final String asset;
  const LegalScreen({super.key, required this.title, required this.asset});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: FutureBuilder<String>(
          future: rootBundle.loadString(asset),
          builder: (context, snapshot) => ListView(
            padding: const EdgeInsets.all(20),
            children: [
              for (final line in (snapshot.data ?? '').split('\n'))
                if (line.trim().isNotEmpty) _line(context, line),
            ],
          ),
        ),
      );

  // ponytail: headings, bullets, and bold only. Use a Markdown package if the
  // texts ever need links or tables.
  Widget _line(BuildContext context, String line) {
    final heading = line.startsWith('#');
    final text = line
        .replaceFirst(RegExp(r'^#+\s*'), '')
        .replaceFirst(RegExp(r'^\s*[*-]\s+'), '•  ')
        .replaceAll('**', '');
    return Padding(
      padding: EdgeInsets.only(top: heading ? 20 : 0, bottom: 8),
      child: SelectableText(
        text,
        style: heading
            ? Theme.of(context).textTheme.titleMedium
            : Theme.of(context).textTheme.bodyMedium,
      ),
    );
  }
}
