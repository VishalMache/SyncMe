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

  @override
  Widget build(BuildContext context) => LakePage(
        title: title,
        body: FutureBuilder<String>(
          future: rootBundle.loadString(asset),
          builder: (context, snapshot) => ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              for (final line in (snapshot.data ?? '').split('\n'))
                if (line.trim().isNotEmpty) _line(line),
            ],
          ),
        ),
      );

  // ponytail: headings, bullets, and bold only. Use a Markdown package if the
  // texts ever need links or tables.
  Widget _line(String line) {
    final level = RegExp(r'^#+').stringMatch(line)?.length ?? 0;
    final text = line
        .replaceFirst(RegExp(r'^#+\s*'), '')
        .replaceFirst(RegExp(r'^\s*[*-]\s+'), '•  ')
        .replaceAll('**', '');
    return Padding(
      padding: EdgeInsets.only(top: level > 0 ? 16 : 0, bottom: 8),
      child: SelectableText(
        text,
        style: switch (level) {
          0 => AppTextStyles.bodyLarge
              .copyWith(color: AppColors.onSurfaceMuted),
          1 => AppTextStyles.displayMedium,
          _ => AppTextStyles.headlineMedium,
        },
      ),
    );
  }
}
