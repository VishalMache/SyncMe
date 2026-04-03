import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../bloc/map_bloc.dart';
import '../repository/pin_repository.dart';
import '../../../core/utils/validators.dart';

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
    _PinType('meetup', '📍 Meetup', Color(0xFF27AE60)),
    _PinType('danger', '⚠️ Danger', Color(0xFFE67E22)),
    _PinType('custom', '🔵 Custom', Color(0xFF2980B9)),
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
        SnackBar(content: Text('Failed to drop pin: $e')),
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
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(25),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 10),
              width: 36, height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: _selectedColor.withAlpha(30),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(Icons.push_pin_rounded,
                              color: _selectedColor, size: 20),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text('Drop a Pin',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF2C3E50),
                              )),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: atLimit
                                ? const Color(0xFFC0392B).withAlpha(20)
                                : const Color(0xFF27AE60).withAlpha(20),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '$pinCount / $_maxPins pins',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: atLimit
                                  ? const Color(0xFFC0392B)
                                  : const Color(0xFF27AE60),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    if (atLimit)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFC0392B).withAlpha(15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.warning_rounded,
                                color: Color(0xFFC0392B), size: 16),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Maximum 10 pins reached. Remove a pin to add a new one.',
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: 12,
                                  color: Color(0xFFC0392B),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      // Type chips
                      const Text('Pin Type',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF7F8C8D),
                          )),
                      const SizedBox(height: 8),
                      Row(
                        children: _types.map((t) {
                          final sel = _selectedType == t.id;
                          return Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: GestureDetector(
                                onTap: () =>
                                    setState(() => _selectedType = t.id),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 150),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 10),
                                  decoration: BoxDecoration(
                                    color: sel
                                        ? t.color.withAlpha(30)
                                        : Colors.grey[100],
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: sel
                                          ? t.color
                                          : Colors.transparent,
                                      width: 2,
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Text(t.label.split(' ')[0],
                                          style: const TextStyle(fontSize: 20)),
                                      const SizedBox(height: 2),
                                      Text(
                                        t.label.split(' ')[1],
                                        style: TextStyle(
                                          fontFamily: 'Poppins',
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: sel
                                              ? t.color
                                              : const Color(0xFF7F8C8D),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),

                      // Label
                      TextFormField(
                        controller: _labelController,
                        maxLength: Validators.maxPinLabelLength,
                        decoration: InputDecoration(
                          labelText: 'Label *',
                          labelStyle:
                              const TextStyle(fontFamily: 'Poppins'),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                BorderSide(color: _selectedColor, width: 2),
                          ),
                          counterText: '',
                        ),
                        style: const TextStyle(fontFamily: 'Poppins'),
                        validator: Validators.validatePinLabel,
                      ),
                      const SizedBox(height: 10),

                      // Note
                      TextFormField(
                        controller: _noteController,
                        maxLines: 2,
                        maxLength: Validators.maxPinNoteLength,
                        decoration: InputDecoration(
                          labelText: 'Note (optional)',
                          labelStyle:
                              const TextStyle(fontFamily: 'Poppins'),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide:
                                BorderSide(color: _selectedColor, width: 2),
                          ),
                        ),
                        style: const TextStyle(fontFamily: 'Poppins'),
                        validator: Validators.validatePinNote,
                      ),
                      const SizedBox(height: 16),

                      // Drop button
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: _isLoading ? null : _drop,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _selectedColor,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          icon: _isLoading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white),
                                )
                              : const Icon(Icons.push_pin_rounded),
                          label: Text(
                            _isLoading ? 'Dropping…' : 'Drop Pin',
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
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
  final Color color;
  const _PinType(this.id, this.label, this.color);
}
