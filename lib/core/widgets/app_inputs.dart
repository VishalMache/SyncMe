import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/app_colors.dart';
import '../constants/app_text_styles.dart';
import 'lake.dart';

/// Text field with a small label above it. The app theme draws the box.
class AppTextField extends StatelessWidget {
  final String label;
  final String? hintText;
  final TextEditingController? controller;
  final String? Function(String?)? validator;
  final int? maxLength;
  final int maxLines;
  final TextInputType? keyboardType;
  final Widget? suffixIcon;
  final Widget? prefixIcon;
  final bool readOnly;
  final ValueChanged<String>? onChanged;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;

  const AppTextField({
    super.key,
    required this.label,
    this.hintText,
    this.controller,
    this.validator,
    this.maxLength,
    this.maxLines = 1,
    this.keyboardType,
    this.suffixIcon,
    this.prefixIcon,
    this.readOnly = false,
    this.onChanged,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label.isNotEmpty) LakeLabel(label),
        TextFormField(
          controller: controller,
          validator: validator,
          maxLength: maxLength,
          maxLines: maxLines,
          minLines: maxLines > 4 ? 4 : maxLines,
          keyboardType: keyboardType,
          readOnly: readOnly,
          onChanged: onChanged,
          textCapitalization: textCapitalization,
          inputFormatters: inputFormatters,
          style: AppTextStyles.bodyLarge,
          decoration: InputDecoration(
            hintText: hintText,
            suffixIcon: suffixIcon,
            prefixIcon: prefixIcon,
            prefixIconColor: AppColors.onSurfaceMuted,
            counterText: '', // Our own counter is below.
          ),
        ),
        if (maxLength != null && controller != null)
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller!,
                builder: (context, value, _) => Text(
                  '${value.text.length}/$maxLength',
                  style: AppTextStyles.bodySmall,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Shows an invite code in big letters with a button that copies it.
class AppCodeDisplayBox extends StatefulWidget {
  final String code;
  final String label;
  final String? caption;
  final bool isDarkTheme;

  const AppCodeDisplayBox({
    super.key,
    required this.code,
    this.label = 'CODE',
    this.caption,
    this.isDarkTheme = false,
  });

  @override
  State<AppCodeDisplayBox> createState() => _AppCodeDisplayBoxState();
}

class _AppCodeDisplayBoxState extends State<AppCodeDisplayBox> {
  bool _copied = false;

  void _handleCopy() {
    Clipboard.setData(ClipboardData(text: widget.code));
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.isDarkTheme;
    final ink = dark ? Colors.white : AppColors.onSurface;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.label.isNotEmpty) Center(child: LakeLabel(widget.label)),
        LakeCard(
          color: dark ? AppColors.onSurface : AppColors.tint,
          padding: const EdgeInsets.fromLTRB(56, 12, 8, 12),
          child: Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    widget.code.toUpperCase(),
                    style: AppTextStyles.inviteCode.copyWith(color: ink),
                  ),
                ),
              ),
              IconButton(
                icon: Icon(
                  _copied ? LucideIcons.circleCheck : LucideIcons.copy,
                  color: _copied && !dark ? AppColors.success : ink,
                  size: 22,
                ),
                onPressed: _handleCopy,
                tooltip: 'Copy Code',
              ),
            ],
          ),
        ),
        if (widget.caption != null) ...[
          const SizedBox(height: 8),
          Text(widget.caption!,
              style: AppTextStyles.bodySmall, textAlign: TextAlign.center),
        ],
      ],
    );
  }
}
