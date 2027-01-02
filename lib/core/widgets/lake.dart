// Shared pieces of the Signal design system.
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../constants/app_colors.dart';
import '../constants/app_text_styles.dart';

const lakeShadow = [
  BoxShadow(color: Color(0x24101312), blurRadius: 16, offset: Offset(0, 4)),
];

/// One or two letters for a name: "Asha Rao" gives AR.
String lakeInitials(String? name) {
  final parts =
      (name ?? '').trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  if (parts.isEmpty) return '';
  return parts.take(2).map((p) => p.characters.first.toUpperCase()).join();
}

/// The SyncMe logo, exactly as drawn by its owner.
class LakeLogo extends StatelessWidget {
  final double size;
  const LakeLogo({super.key, this.size = 30});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.zero,
        child: Image.asset('assets/images/logo.png',
            width: size, height: size, fit: BoxFit.cover),
      );
}

/// The logo and the app name in one line.
class LakeBrand extends StatelessWidget {
  final Color color;
  const LakeBrand({super.key, this.color = AppColors.onSurface});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const LakeLogo(size: 32),
          const SizedBox(width: 8),
          Text('SyncMe',
              style: AppTextStyles.headlineMedium.copyWith(
                  fontWeight: FontWeight.w800, fontSize: 20, color: color)),
        ],
      );
}

/// Square white button with round corners that floats over a map.
class LakeRoundButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool active;
  const LakeRoundButton(
      {super.key,
      required this.icon,
      required this.label,
      this.onTap,
      this.active = false});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Container(
        width: 48, height: 48,
        decoration: BoxDecoration(
          color: active ? AppColors.onSurface : Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: lakeShadow,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Icon(icon,
                color: active ? Colors.white : AppColors.onSurface,
                size: 22,
                semanticLabel: label),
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
          width: 36, height: 4,
          margin: const EdgeInsets.only(top: 10, bottom: 16),
          decoration: BoxDecoration(
            color: AppColors.border,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      );
}

/// Button looks that the theme does not cover.
class LakeButtons {
  /// Black with white text: the second main action on a page.
  static final dark = ElevatedButton.styleFrom(
    backgroundColor: AppColors.onSurface,
    foregroundColor: Colors.white,
  );

  /// Red: only for SOS and for actions that delete.
  static final danger = ElevatedButton.styleFrom(
    backgroundColor: AppColors.error,
    foregroundColor: Colors.white,
  );

  /// Light grey for the quiet choice in a sheet (Cancel, Close).
  static final quiet = ElevatedButton.styleFrom(
    backgroundColor: AppColors.row,
    foregroundColor: AppColors.onSurface,
  );
}

/// The button pinned to the bottom of a page. It moves up with the keyboard,
/// which would cover a plain `bottomNavigationBar`.
class LakeBottom extends StatelessWidget {
  final Widget child;
  const LakeBottom({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: child,
        ),
      );
}

/// A page of the app: white, a plain back arrow, and a large title on the left.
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
      backgroundColor: AppColors.background,
      bottomNavigationBar: bottom == null
          ? null
          : LakeBottom(child: bottom!),
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (canPop || trailing != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 12, 0),
                child: SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      if (canPop)
                        IconButton(
                          tooltip: 'Back',
                          icon: const Icon(LucideIcons.arrowLeft,
                              color: AppColors.onSurface),
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                      const Spacer(),
                      ?trailing,
                    ],
                  ),
                ),
              ),
            if (title != null)
              Padding(
                padding: EdgeInsets.fromLTRB(
                    20, canPop || trailing != null ? 4 : 24, 20, 16),
                child: Text(
                  title!,
                  style: AppTextStyles.displayLarge,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            Expanded(child: body),
          ],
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
            color: AppColors.onSurfaceMuted,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.8,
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
    this.color = AppColors.row,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(16),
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
    this.color = AppColors.row,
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

/// Round photo. Without a photo: the initials on the colour of this person.
class LakeAvatar extends StatelessWidget {
  final String? url;
  final String? id;
  final String? name;
  final double size;
  final Color? ring;
  const LakeAvatar(
      {super.key, this.url, this.id, this.name, this.size = 44, this.ring});

  @override
  Widget build(BuildContext context) {
    final initials = lakeInitials(name);
    final letters = Container(
      color: AppColors.person(id),
      alignment: Alignment.center,
      child: initials.isEmpty
          ? Icon(LucideIcons.user, color: Colors.white, size: size * 0.5)
          : Text(initials,
              style: TextStyle(
                  fontFamily: AppTextStyles.title,
                  fontWeight: FontWeight.w800,
                  fontSize: size * 0.36,
                  color: Colors.white)),
    );
    return Container(
      width: size, height: size,
      padding: EdgeInsets.all(ring == null ? 0 : size > 60 ? 4 : 2.5),
      decoration: BoxDecoration(color: ring, shape: BoxShape.circle),
      child: ClipOval(
        child: url == null || url!.isEmpty
            ? letters
            : Image.network(url!,
                fit: BoxFit.cover, errorBuilder: (_, _, _) => letters),
      ),
    );
  }
}

/// Picture of a group. Without a picture: a colour block with the first letter.
class LakeCover extends StatelessWidget {
  final String? url;
  final String? id;
  final String? name;
  final double radius;
  const LakeCover({super.key, this.url, this.id, this.name, this.radius = 16});

  @override
  Widget build(BuildContext context) {
    final block = LayoutBuilder(
      builder: (context, box) => Container(
        color: AppColors.person(id),
        alignment: Alignment.center,
        child: Text(lakeInitials(name).characters.take(1).toString(),
            style: TextStyle(
                fontFamily: AppTextStyles.title,
                fontWeight: FontWeight.w800,
                fontSize: box.biggest.shortestSide * 0.46,
                color: Colors.white)),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: url == null || url!.isEmpty
          ? block
          : Image.network(url!,
              fit: BoxFit.cover, errorBuilder: (_, _, _) => block),
    );
  }
}

/// Small grey word next to a name: Owner.
class LakePill extends StatelessWidget {
  final String text;
  const LakePill.muted(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
            color: AppColors.row, borderRadius: BorderRadius.circular(8)),
        child: Text(text,
            style: AppTextStyles.labelMedium
                .copyWith(color: AppColors.onSurfaceMuted)),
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
                color: AppColors.row,
                borderRadius: BorderRadius.circular(20),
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
