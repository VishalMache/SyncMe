import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/widgets/lake.dart';

/// Shows one of the legal texts that ship with the app.
class LegalScreen extends StatelessWidget {
  final String title;
  final String asset;
  const LegalScreen({super.key, required this.title, required this.asset});

  static final _body = AppTextStyles.bodyLarge
      .copyWith(fontSize: 16, height: 1.55, color: AppColors.onSurface);

  @override
  Widget build(BuildContext context) => LakePage(
        title: title,
        body: FutureBuilder<String>(
          future: rootBundle.loadString(asset),
          builder: (context, snapshot) => SelectionArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 48),
              children: [
                for (final line in (snapshot.data ?? '').split('\n'))
                  // The page title already shows the top heading.
                  if (line.trim().isNotEmpty && !line.startsWith('# '))
                    Align(
                      alignment: Alignment.centerLeft,
                      // About 70 letters in a line is easy to read.
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 600),
                        child: _line(line),
                      ),
                    ),
              ],
            ),
          ),
        ),
      );

  // ponytail: headings, bullets, and bold only. Use a Markdown package if the
  // texts ever need links or tables.
  Widget _line(String line) {
    final level = RegExp(r'^#+').stringMatch(line)?.length ?? 0;
    final bullet = RegExp(r'^\s*[*-]\s+').hasMatch(line);
    final parts = line
        .replaceFirst(RegExp(r'^#+\s*'), '')
        .replaceFirst(RegExp(r'^\s*[*-]\s+'), '')
        .split('**');
    final text = Text.rich(
      TextSpan(children: [
        // Every second part was between two ** marks.
        for (final (i, part) in parts.indexed)
          TextSpan(
              text: part,
              style: i.isOdd
                  ? const TextStyle(fontWeight: FontWeight.w700)
                  : null),
      ]),
      style: switch (level) {
        0 => _body,
        2 => AppTextStyles.headlineMedium,
        _ => AppTextStyles.headlineSmall,
      },
    );
    if (level > 0) {
      return Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 10), child: text);
    }
    if (!bullet) {
      return Padding(padding: const EdgeInsets.only(bottom: 14), child: text);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 20, child: Text('•', style: _body)),
          Expanded(child: text),
        ],
      ),
    );
  }
}
