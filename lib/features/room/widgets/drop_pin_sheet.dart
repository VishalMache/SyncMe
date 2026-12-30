import '../../../core/utils/api_errors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../bloc/map_bloc.dart';
import '../repository/pin_repository.dart';
import '../../../core/utils/validators.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';

/// Bottom sheet triggered by a long-press on the map.
class DropPinSheet extends StatefulWidget {
  final LatLng position;
  final String roomId;

  const DropPinSheet({
    super.key,
    required this.position,
    required this.roomId,
  });

  static Future<void> show(
    BuildContext context, {
    required LatLng position,
    required String roomId,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MultiBlocProvider(
        providers: [
          BlocProvider.value(value: context.read<MapBloc>()),
        ],
        child: RepositoryProvider.value(
          value: context.read<PinRepository>(),
          child: DropPinSheet(position: position, roomId: roomId),
        ),
      ),
    );
  }

  @override
  State<DropPinSheet> createState() => _DropPinSheetState();
}

class _DropPinSheetState extends State<DropPinSheet> {
  final _formKey = GlobalKey<FormState>();
  final _labelController = TextEditingController();
  final _noteController = TextEditingController();
  String _selectedType = 'meetup';
  bool _isLoading = false;

  static const _maxPins = 10;

  static const _types = [
    _PinType('meetup', 'Meetup', Icons.location_on_rounded, Color(0xFF27AE60)),
    _PinType('danger', 'Danger', Icons.warning_rounded, Color(0xFFE67E22)),
    _PinType('custom', 'Custom', Icons.bookmark_rounded, Color(0xFF2980B9)),
  ];

  Color get _selectedColor =>
      _types.firstWhere((t) => t.id == _selectedType).color;

  @override
  void dispose() {
    _labelController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _drop() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      final repo = context.read<PinRepository>();
      final pin = await repo.dropPin(
        roomId: widget.roomId,
        type: _selectedType,
        label: _labelController.text.trim(),
        note: _noteController.text.trim().isEmpty
            ? null
            : _noteController.text.trim(),
        latitude: widget.position.latitude,
        longitude: widget.position.longitude,
      );
      if (!mounted) return;
      context.read<MapBloc>().add(MapPinAdded(pin));
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errorText(e))),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pinCount = context.select((MapBloc b) => b.state.pinCount);
    final atLimit = pinCount >= _maxPins;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        decoration: BoxDecoration(
          color: const Color(0xFFF8F9FA), // Modern off-white
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.15),
              blurRadius: 30,
              offset: const Offset(0, -10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Grab Handle
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40, height: 4,
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.05),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header Row
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: _selectedColor.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(Icons.push_pin_rounded,
                                  color: _selectedColor, size: 22),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Drop a Pin',
                                      style: AppTextStyles.headlineSmall.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.secondary,
                                      )),
                                  Text(
                                    atLimit ? 'Limit reached' : 'Mark a location on the map',
                                    style: AppTextStyles.bodySmall.copyWith(
                                      color: AppColors.onSurfaceMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: atLimit
                                    ? AppColors.error.withOpacity(0.1)
                                    : AppColors.success.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '$pinCount / $_maxPins',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: atLimit ? AppColors.error : AppColors.success,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),

                        if (atLimit)
                          _buildLimitWarning()
                        else ...[
                          // ── Pin Type Selection ──
                          const _SectionHeader(title: 'PIN CATEGORY'),
                          const SizedBox(height: 12),
                          Row(
                            children: _types.map((t) {
                              final isSelected = _selectedType == t.id;
                              return Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: _TypeCard(
                                    type: t,
                                    isSelected: isSelected,
                                    onTap: () => setState(() => _selectedType = t.id),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 24),

                          // ── Details Card ──
                          const _SectionHeader(title: 'DETAILS'),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.03),
                                  blurRadius: 15,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                TextFormField(
                                  controller: _labelController,
                                  maxLength: Validators.maxPinLabelLength,
                                  decoration: InputDecoration(
                                    labelText: 'Label *',
                                    hintText: 'e.g. Base Camp',
                                    border: InputBorder.none,
                                    icon: Icon(Icons.edit_rounded, color: _selectedColor, size: 20),
                                    counterText: '',
                                  ),
                                  style: const TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w600, fontSize: 15),
                                  validator: Validators.validatePinLabel,
                                ),
                                const Divider(height: 32),
                                TextFormField(
                                  controller: _noteController,
                                  maxLines: 2,
                                  maxLength: Validators.maxPinNoteLength,
                                  decoration: InputDecoration(
                                    labelText: 'Note (optional)',
                                    hintText: 'Add extra info...',
                                    border: InputBorder.none,
                                    icon: Icon(Icons.notes_rounded, color: AppColors.onSurfaceMuted, size: 20),
                                  ),
                                  style: const TextStyle(fontFamily: 'Poppins', fontSize: 14),
                                  validator: Validators.validatePinNote,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 32),

                          // ── Submit Button ──
                          GestureDetector(
                            onTap: _isLoading ? null : _drop,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              width: double.infinity,
                              height: 56,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: _isLoading
                                      ? [Colors.grey.shade400, Colors.grey.shade500]
                                      : [const Color(0xFFFF8A65), const Color(0xFFFF6E40)],
                                ),
                                borderRadius: BorderRadius.circular(18),
                                boxShadow: [
                                  if (!_isLoading)
                                    BoxShadow(
                                      color: const Color(0xFFFF8A65).withOpacity(0.4),
                                      blurRadius: 15,
                                      offset: const Offset(0, 5),
                                    )
                                ],
                              ),
                              child: Center(
                                child: _isLoading
                                    ? const SizedBox(
                                        width: 24, height: 24,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                      )
                                    : Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.add_location_alt_rounded, color: Colors.white, size: 20),
                                          const SizedBox(width: 8),
                                          Text(
                                            'Drop Pin',
                                            style: AppTextStyles.labelLarge.copyWith(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLimitWarning() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.error.withOpacity(0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.error.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: const BoxDecoration(color: AppColors.error, shape: BoxShape.circle),
            child: const Icon(Icons.warning_rounded, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pin Limit Reached',
                  style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.bold, color: AppColors.error),
                ),
                Text(
                  'Remove a pin to add a new one.',
                  style: TextStyle(fontFamily: 'Poppins', fontSize: 12, color: AppColors.error),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: const TextStyle(
          fontFamily: 'Poppins',
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: AppColors.onSurfaceMuted,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

class _TypeCard extends StatelessWidget {
  final _PinType type;
  final bool isSelected;
  final VoidCallback onTap;

  const _TypeCard({
    required this.type,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: isSelected ? type.color : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? type.color : Colors.black.withOpacity(0.05),
            width: 2,
          ),
          boxShadow: [
            if (isSelected)
              BoxShadow(
                color: type.color.withOpacity(0.3),
                blurRadius: 10,
                offset: const Offset(0, 4),
              )
            else
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 5,
                offset: const Offset(0, 2),
              ),
          ],
        ),
        child: Column(
          children: [
            Icon(
              type.icon,
              color: isSelected ? Colors.white : type.color,
              size: 28,
            ),
            const SizedBox(height: 8),
            Text(
              type.label,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: isSelected ? Colors.white : AppColors.secondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PinType {
  final String id;
  final String label;
  final IconData icon;
  final Color color;
  const _PinType(this.id, this.label, this.icon, this.color);
}
