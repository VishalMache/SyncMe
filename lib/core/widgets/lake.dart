// Shared pieces of the Lake design kit.
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../constants/app_colors.dart';
import '../constants/app_text_styles.dart';

/// Illustrations that stand in when a person or group has no photo.
class LakeArt {
  static String _pick(String? id, int first, int count) =>
      'assets/illustrations/${first + (id ?? '').hashCode.abs() % count}.webp';

  /// One of four illustrated faces. The same id always gets the same face.
  static String avatar(String? id) => _pick(id, 0, 4);

  /// One of two group covers.
  static String cover(String? id) => _pick(id, 4, 2);

  /// A photo from the network, or the illustration when there is none.
  static Widget image(String? url, String fallback) => url == null
      ? Image.asset(fallback, fit: BoxFit.cover)
      : Image.network(url,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Image.asset(fallback, fit: BoxFit.cover));
}

const lakeShadow = [
  BoxShadow(color: Color(0x1F18191B), blurRadius: 18, offset: Offset(0, 6)),
];

/// The SyncMe mark: a route of three points that ends in a map pin.
class LakeLogo extends StatelessWidget {
  final double size;
  const LakeLogo({super.key, this.size = 30});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _LogoPainter());
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 192);
    final coral = Paint()
      ..color = AppColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7;
    final ink = Paint()
      ..color = AppColors.onSurface
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    const points = [Offset(16, 173), Offset(61, 102), Offset(98, 146)];
    canvas.drawPath(
      Path()
        ..moveTo(16, 173)
        ..lineTo(61, 102)
        ..lineTo(98, 146)
        ..lineTo(132, 111),
      coral,
    );
    for (final point in points) {
      canvas.drawCircle(point, 12, Paint()..color = AppColors.onSurface);
    }
    canvas.drawPath(
      Path()
        ..moveTo(132, 110)
        ..quadraticBezierTo(96, 61, 96, 39)
        ..arcToPoint(const Offset(168, 39),
            radius: const Radius.circular(36), largeArc: true)
        ..quadraticBezierTo(168, 61, 132, 110)
        ..close(),
      ink,
    );
    canvas.drawCircle(const Offset(132, 39), 16, ink);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// White pill with the logo and the app name.
class LakeBrand extends StatelessWidget {
  const LakeBrand({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.fromLTRB(14, 0, 18, 0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: lakeShadow,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const LakeLogo(size: 28),
          const SizedBox(width: 8),
          Text('SyncMe',
              style: AppTextStyles.headlineMedium
                  .copyWith(fontWeight: FontWeight.w800, fontSize: 20)),
        ],
      ),
    );
  }
}

/// Round white button that floats over a map or a page.
class LakeRoundButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  const LakeRoundButton(
      {super.key, required this.icon, required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Container(
        width: 48, height: 48,
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: lakeShadow,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Icon(icon,
                color: AppColors.onSurface, size: 22, semanticLabel: label),
          ),
        ),
      ),
    );
  }
}

/// The small grey bar at the top of a sheet.
class LakeHandle extends StatelessWidget {
  const LakeHandle({super.key});

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          width: 52, height: 5,
          margin: const EdgeInsets.only(top: 10, bottom: 14),
          decoration: BoxDecoration(
            color: const Color(0xFFC9CDD2),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      );
}

/// Button looks that the theme does not cover.
class LakeButtons {
  /// Black pill with white text: the second main action on a page.
  static final dark = ElevatedButton.styleFrom(
    backgroundColor: AppColors.onSurface,
    foregroundColor: Colors.white,
  );

  /// Red pill: only for SOS and for actions that delete.
  static final danger = ElevatedButton.styleFrom(
    backgroundColor: AppColors.error,
    foregroundColor: Colors.white,
  );

  /// Light grey pill for the quiet choice in a sheet (Cancel, Close).
  static final quiet = ElevatedButton.styleFrom(
    backgroundColor: AppColors.row,
    foregroundColor: AppColors.onSurface,
  );
}

/// A page of the app: soft peach light at the top, round back button,
/// title in the middle, and one optional widget on the right.
class LakePage extends StatelessWidget {
  final String? title;
  final Widget? trailing;
  final Widget body;
  final Widget? bottom;
  final bool showBack;
  const LakePage({
    super.key,
    this.title,
    this.trailing,
    required this.body,
    this.bottom,
    this.showBack = true,
  });

  @override
  Widget build(BuildContext context) {
    final canPop = showBack && Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: AppColors.surfaceVariant,
      bottomNavigationBar: bottom == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: bottom!,
            ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.topLeft,
            radius: 0.9,
            colors: [Color(0xFFFFEADF), AppColors.surfaceVariant],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              if (title != null || canPop || trailing != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                  child: SizedBox(
                    height: 48,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (title != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 60),
                            child: Text(
                              title!,
                              style: AppTextStyles.headlineMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        if (canPop)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: LakeRoundButton(
                              icon: LucideIcons.arrowLeft,
                              label: 'Back',
                              onTap: () => Navigator.of(context).maybePop(),
                            ),
                          ),
                        if (trailing != null)
                          Align(
                              alignment: Alignment.centerRight, child: trailing),
                      ],
                    ),
                  ),
                ),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small label in capital letters above a group of fields or rows.
class LakeLabel extends StatelessWidget {
  final String text;
  const LakeLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          text.toUpperCase(),
          style: AppTextStyles.labelSmall.copyWith(
            color: AppColors.onSurface,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.6,
          ),
        ),
      );
}

/// White rounded box that holds a row or a short block.
class LakeCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color color;
  const LakeCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(19),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// One row in a list: icon or picture, title, small text, and an end widget.
class LakeRow extends StatelessWidget {
  final IconData? icon;
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color color;
  final Color iconColor;
  const LakeRow({
    super.key,
    this.icon,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.color = Colors.white,
    this.iconColor = AppColors.primary,
  });

  @override
  Widget build(BuildContext context) {
    return LakeCard(
      color: color,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Row(
          children: [
            if (leading != null) leading!,
            if (icon != null) Icon(icon, color: iconColor, size: 24),
            if (leading != null || icon != null) const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title,
                      style: AppTextStyles.headlineSmall.copyWith(fontSize: 16),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  if (subtitle != null)
                    Text(subtitle!,
                        style: AppTextStyles.bodySmall,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ],
        ),
      ),
    );
  }
}

/// Round photo with a white edge. Shows an illustration when there is no photo.
class LakeAvatar extends StatelessWidget {
  final String? url;
  final String? id;
  final double size;
  final Color ring;
  const LakeAvatar(
      {super.key, this.url, this.id, this.size = 44, this.ring = Colors.white});

  @override
  Widget build(BuildContext context) => Container(
        width: size, height: size,
        padding: EdgeInsets.all(size > 60 ? 4 : 2.5),
        decoration: BoxDecoration(color: ring, shape: BoxShape.circle),
        child: ClipOval(child: LakeArt.image(url, LakeArt.avatar(id))),
      );
}

/// Small coloured word: Live, Paused, Owner.
class LakePill extends StatelessWidget {
  final String text;
  final Color color;
  final Color background;
  const LakePill(this.text,
      {super.key,
      this.color = AppColors.success,
      this.background = const Color(0xFFDFF3E6)});

  const LakePill.muted(this.text, {super.key})
      : color = AppColors.onSurfaceMuted,
        background = AppColors.row;

  const LakePill.warm(this.text, {super.key})
      : color = AppColors.tintText,
        background = AppColors.tint;

  const LakePill.danger(this.text, {super.key})
      : color = Colors.white,
        background = AppColors.error;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
            color: background, borderRadius: BorderRadius.circular(20)),
        child: Text(text,
            style: AppTextStyles.labelMedium.copyWith(color: color)),
      );
}

/// Empty, error, or "nothing found": icon, title, one line, one action.
class LakeState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? text;
  final String? action;
  final VoidCallback? onAction;
  const LakeState({
    super.key,
    required this.icon,
    required this.title,
    this.text,
    this.action,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72, height: 72,
              decoration: BoxDecoration(
                color: AppColors.tint,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Icon(icon, color: AppColors.primary, size: 30),
            ),
            const SizedBox(height: 20),
            Text(title,
                style: AppTextStyles.headlineMedium,
                textAlign: TextAlign.center),
            if (text != null) ...[
              const SizedBox(height: 8),
              Text(text!,
                  style: AppTextStyles.bodyLarge
                      .copyWith(color: AppColors.onSurfaceMuted),
                  textAlign: TextAlign.center),
            ],
            if (action != null) ...[
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: onAction,
                style: LakeButtons.dark
                    .copyWith(minimumSize: const WidgetStatePropertyAll(Size(160, 52))),
                child: Text(action!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Opens a white sheet with round top corners and a handle.
Future<T?> showLakeSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool isDismissible = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    isDismissible: isDismissible,
    enableDrag: isDismissible,
    backgroundColor: Colors.white,
    builder: (context) => SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            24, 0, 24, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [const LakeHandle(), builder(context)],
          ),
        ),
      ),
    ),
  );
}

/// Asks a yes/no question in a sheet. Returns true only for the main button.
Future<bool> lakeConfirm(
  BuildContext context, {
  required String title,
  required String text,
  required String yes,
  String no = 'Cancel',
  bool danger = false,
  bool isDismissible = true,
}) async =>
    await showLakeSheet<bool>(
      context,
      isDismissible: isDismissible,
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: AppTextStyles.headlineMedium),
          const SizedBox(height: 8),
          Text(text,
              style: AppTextStyles.bodyLarge
                  .copyWith(color: AppColors.onSurfaceMuted)),
          const SizedBox(height: 20),
          ElevatedButton(
            style: danger ? LakeButtons.danger : null,
            onPressed: () => Navigator.pop(context, true),
            child: Text(yes),
          ),
          const SizedBox(height: 4),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: AppColors.onSurface,
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: () => Navigator.pop(context, false),
            child: Text(no),
          ),
        ],
      ),
    ) ??
    false;
