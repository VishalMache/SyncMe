import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/app_colors.dart';
import '../constants/app_radii.dart';
import '../constants/app_sizes.dart';
import '../constants/app_text_styles.dart';

/// Reusable input components matching the UI Design System specs.

/// INP-001 & INP-002: Standard and Multiline Text Fields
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
        if (label.isNotEmpty) ...[
          Text(label, style: AppTextStyles.labelMedium.copyWith(color: AppColors.onSurfaceMuted)),
          const SizedBox(height: AppSizes.spacingXS),
        ],
        TextFormField(
          controller: controller,
          validator: validator,
          maxLength: maxLength,
          maxLines: maxLines,
          minLines: maxLines > 1 ? (maxLines > 4 ? 4 : maxLines) : 1, // Minimum height for multiline
          keyboardType: keyboardType,
          readOnly: readOnly,
          onChanged: onChanged,
          textCapitalization: textCapitalization,
          inputFormatters: inputFormatters,
          style: AppTextStyles.bodyLarge,
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: AppTextStyles.bodyLarge.copyWith(color: AppColors.onSurfaceMuted),
            filled: true,
            fillColor: AppColors.surface,
            contentPadding: const EdgeInsets.all(AppSizes.spacingM),
            suffixIcon: suffixIcon,
            prefixIcon: prefixIcon,
            counterText: '', // Hide default counter, we show custom if needed
            border: OutlineInputBorder(
              borderRadius: AppRadii.borderS,
              borderSide: const BorderSide(color: AppColors.border, width: 1),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: AppRadii.borderS,
              borderSide: const BorderSide(color: AppColors.border, width: 1),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: AppRadii.borderS,
              borderSide: const BorderSide(color: AppColors.primary, width: 2),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: AppRadii.borderS,
              borderSide: const BorderSide(color: AppColors.error, width: 2),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: AppRadii.borderS,
              borderSide: const BorderSide(color: AppColors.error, width: 2),
            ),
          ),
        ),
        if (maxLength != null)
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(top: 4.0),
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller ?? TextEditingController(),
                builder: (context, value, _) {
                  return Text(
                    '${value.text.length}/$maxLength',
                    style: AppTextStyles.bodySmall,
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}

/// INP-003: Search Field
class AppSearchField extends StatefulWidget {
  final String hintText;
  final ValueChanged<String>? onChanged;

  const AppSearchField({
    super.key,
    this.hintText = 'Search...',
    this.onChanged,
  });

  @override
  State<AppSearchField> createState() => _AppSearchFieldState();
}

class _AppSearchFieldState extends State<AppSearchField> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      setState(() {
        _isFocused = _focusNode.hasFocus;
      });
    });
    _controller.addListener(() {
      if (widget.onChanged != null) {
        widget.onChanged!(_controller.text);
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: _isFocused ? AppColors.surface : AppColors.surfaceVariant,
        borderRadius: AppRadii.borderFull,
        boxShadow: _isFocused
            ? [
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 2,
                  offset: const Offset(0, 0),
                )
              ]
            : null,
      ),
      child: TextField(
        controller: _controller,
        focusNode: _focusNode,
        style: AppTextStyles.bodyLarge,
        decoration: InputDecoration(
          hintText: widget.hintText,
          hintStyle: AppTextStyles.bodyLarge.copyWith(color: AppColors.onSurfaceMuted),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: AppSizes.spacingM, vertical: 12),
          prefixIcon: const Icon(Icons.search_rounded, size: AppSizes.iconSM, color: AppColors.onSurfaceMuted),
          suffixIcon: _controller.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close_rounded, size: AppSizes.iconSM, color: AppColors.onSurfaceMuted),
                  onPressed: () {
                    _controller.clear();
                    _focusNode.unfocus();
                  },
                )
              : null,
        ),
      ),
    );
  }
}

/// INP-004: Code Display Box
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
    final bgColor = widget.isDarkTheme ? AppColors.darkSurface : AppColors.secondary;
    final textColor = widget.isDarkTheme ? AppColors.primary : Colors.white;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.label.isNotEmpty) ...[
          Text(
            widget.label,
            style: AppTextStyles.labelMedium.copyWith(color: widget.isDarkTheme ? Colors.white70 : AppColors.onSurfaceMuted),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSizes.spacingXS),
        ],
        Container(
          padding: const EdgeInsets.symmetric(vertical: AppSizes.spacingL, horizontal: AppSizes.spacingM),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: AppRadii.borderM,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  widget.code.toUpperCase(),
                  style: AppTextStyles.inviteCode.copyWith(color: textColor),
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(
                icon: Icon(
                  _copied ? Icons.check_circle_rounded : Icons.copy_rounded,
                  color: _copied ? AppColors.success : Colors.white70,
                ),
                onPressed: _handleCopy,
                tooltip: 'Copy Code',
              ),
            ],
          ),
        ),
        if (widget.caption != null) ...[
          const SizedBox(height: AppSizes.spacingXS),
          Text(
            widget.caption!,
            style: AppTextStyles.bodySmall.copyWith(
              color: widget.isDarkTheme ? Colors.white54 : AppColors.onSurfaceMuted,
              fontStyle: FontStyle.italic,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}
