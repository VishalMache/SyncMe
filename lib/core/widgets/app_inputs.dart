import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_text_styles.dart';

/// Text field with a small label above it. The app theme draws the box.
class AppTextField extends StatelessWidget {
  final String label;
  final String? hintText;
  final TextEditingController? controller;
  final String? Function(String?)? validator;
  final int? maxLength;
  final int maxLines;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;

  /// Called for the Done key of the keyboard.
  final ValueChanged<String>? onSubmitted;

  const AppTextField({
    super.key,
    required this.label,
    this.hintText,
    this.controller,
    this.validator,
    this.maxLength,
    this.maxLines = 1,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.onSubmitted,
  });

  static OutlineInputBorder _border(Color color, double width) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(label,
                style: AppTextStyles.bodySmall
                    .copyWith(fontWeight: FontWeight.w600)),
          ),
        TextFormField(
          controller: controller,
          validator: validator,
          maxLength: maxLength,
          maxLines: maxLines,
          minLines: maxLines > 4 ? 4 : maxLines,
          keyboardType: keyboardType,
          textCapitalization: textCapitalization,
          onFieldSubmitted: onSubmitted,
          textInputAction: onSubmitted == null ? null : TextInputAction.done,
          style: AppTextStyles.bodyLarge,
          decoration: InputDecoration(
            hintText: hintText,
            counterText: '', // Our own counter is below.
            filled: true,
            // White with a thin outline reads on the cream page and in sheets.
            fillColor: Colors.white,
            border: _border(AppColors.border, 1),
            enabledBorder: _border(AppColors.border, 1),
            focusedBorder: _border(AppColors.onSurface, 1.5),
            errorBorder: _border(AppColors.error, 1.5),
            focusedErrorBorder: _border(AppColors.error, 1.5),
            errorStyle: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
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
                  style: AppTextStyles.bodySmall.copyWith(fontSize: 12),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
