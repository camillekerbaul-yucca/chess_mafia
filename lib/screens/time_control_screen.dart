import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class TimeControlResult {
  final int p1BaseSeconds;
  final int p1IncrementSeconds;
  final int p2BaseSeconds;
  final int p2IncrementSeconds;

  const TimeControlResult({
    required this.p1BaseSeconds,
    required this.p1IncrementSeconds,
    required this.p2BaseSeconds,
    required this.p2IncrementSeconds,
  });

  bool get isSymmetric =>
      p1BaseSeconds == p2BaseSeconds && p1IncrementSeconds == p2IncrementSeconds;
}

class TimeControlScreen extends StatefulWidget {
  const TimeControlScreen({super.key});

  @override
  State<TimeControlScreen> createState() => _TimeControlScreenState();
}

class _TimeControlScreenState extends State<TimeControlScreen> {
  // Presets
  static const _bullet = [
    _Preset(label: '1 min', minutes: 1, inc: 0),
    _Preset(label: '1 | 1', minutes: 1, inc: 1),
    _Preset(label: '2 | 1', minutes: 2, inc: 1),
  ];
  static const _blitz = [
    _Preset(label: '3 min', minutes: 3, inc: 0),
    _Preset(label: '3 | 2', minutes: 3, inc: 2),
    _Preset(label: '5 min', minutes: 5, inc: 0),
  ];
  static const _rapid = [
    _Preset(label: '10 min', minutes: 10, inc: 0),
    _Preset(label: '15 | 10', minutes: 15, inc: 10),
    _Preset(label: '30 min', minutes: 30, inc: 0),
  ];

  _Preset? _selectedPreset;

  // Custom fields (minutes / seconds)
  final _p1TimeCtrl = TextEditingController(text: '10');
  final _p1IncCtrl = TextEditingController(text: '0');
  final _p2TimeCtrl = TextEditingController(text: '10');
  final _p2IncCtrl = TextEditingController(text: '0');

  @override
  void dispose() {
    _p1TimeCtrl.dispose();
    _p1IncCtrl.dispose();
    _p2TimeCtrl.dispose();
    _p2IncCtrl.dispose();
    super.dispose();
  }

  void _applyPreset(_Preset p) {
    setState(() {
      _selectedPreset = p;
      _p1TimeCtrl.text = p.minutes.toString();
      _p2TimeCtrl.text = p.minutes.toString();
      _p1IncCtrl.text = p.inc.toString();
      _p2IncCtrl.text = p.inc.toString();
    });
  }

  int _parseInt(TextEditingController c, {required int fallback}) {
    final v = int.tryParse(c.text.trim());
    return v ?? fallback;
  }

  void _startGame() {
    final p1Min = _parseInt(_p1TimeCtrl, fallback: 10).clamp(0, 10 * 60);
    final p2Min = _parseInt(_p2TimeCtrl, fallback: 10).clamp(0, 10 * 60);
    final p1Inc = _parseInt(_p1IncCtrl, fallback: 0).clamp(0, 60);
    final p2Inc = _parseInt(_p2IncCtrl, fallback: 0).clamp(0, 60);

    Navigator.of(context).pop(
      TimeControlResult(
        p1BaseSeconds: p1Min * 60,
        p1IncrementSeconds: p1Inc,
        p2BaseSeconds: p2Min * 60,
        p2IncrementSeconds: p2Inc,
      ),
    );
  }

  void _onCustomChanged() {
    // Any manual change removes preset selection
    if (_selectedPreset != null) {
      setState(() => _selectedPreset = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Time Control'),
        backgroundColor: Colors.black,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              // ─────────────────────────────────────────────
              // Presets (title row then buttons row)
              // ─────────────────────────────────────────────
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1E1E),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _PresetSection(
                      icon: Icons.flash_on,
                      title: 'Bullet',
                      presets: _bullet,
                      selected: _selectedPreset,
                      onTap: _applyPreset,
                    ),
                    const SizedBox(height: 16),
                    _PresetSection(
                      icon: Icons.local_fire_department,
                      title: 'Blitz',
                      presets: _blitz,
                      selected: _selectedPreset,
                      onTap: _applyPreset,
                    ),
                    const SizedBox(height: 16),
                    _PresetSection(
                      icon: Icons.timer,
                      title: 'Rapid',
                      presets: _rapid,
                      selected: _selectedPreset,
                      onTap: _applyPreset,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // ─────────────────────────────────────────────
              // Custom
              // ─────────────────────────────────────────────
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E1E),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Custom',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 12),

                        _PlayerSection(
                          title: 'Player 1',
                          timeCtrl: _p1TimeCtrl,
                          incCtrl: _p1IncCtrl,
                          onChanged: _onCustomChanged,
                        ),

                        const SizedBox(height: 14),

                        _PlayerSection(
                          title: 'Player 2',
                          timeCtrl: _p2TimeCtrl,
                          incCtrl: _p2IncCtrl,
                          onChanged: _onCustomChanged,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // ─────────────────────────────────────────────
              // Start Game
              // ─────────────────────────────────────────────
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _startGame,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6FA84C),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Start Game',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Preset models + widgets
// ─────────────────────────────────────────────

class _Preset {
  final String label;
  final int minutes;
  final int inc;

  const _Preset({
    required this.label,
    required this.minutes,
    required this.inc,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _Preset &&
          runtimeType == other.runtimeType &&
          label == other.label &&
          minutes == other.minutes &&
          inc == other.inc;

  @override
  int get hashCode => Object.hash(label, minutes, inc);
}

class _PresetSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<_Preset> presets;
  final _Preset? selected;
  final void Function(_Preset) onTap;

  const _PresetSection({
    required this.icon,
    required this.title,
    required this.presets,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: Colors.white70, size: 18),
            const SizedBox(width: 8),
            Text(
              title.toUpperCase(),
              style: const TextStyle(
                color: Colors.white70,
                fontWeight: FontWeight.w900,
                fontSize: 13,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: presets.map((p) {
            final isSelected = selected == p;
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: _PresetButton(
                  label: p.label,
                  selected: isSelected,
                  onTap: () => onTap(p),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _PresetButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PresetButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF6FA84C) : const Color(0xFF2F2F2F),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? const Color(0xFF6FA84C) : Colors.white12,
            width: selected ? 2 : 1,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: selected ? Colors.white : Colors.white70,
            fontWeight: FontWeight.w900,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Custom player section
// ─────────────────────────────────────────────

class _PlayerSection extends StatelessWidget {
  final String title;
  final TextEditingController timeCtrl;
  final TextEditingController incCtrl;
  final VoidCallback onChanged;

  const _PlayerSection({
    required this.title,
    required this.timeCtrl,
    required this.incCtrl,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _NumberField(
                label: 'Set time (min)',
                controller: timeCtrl,
                onChanged: (_) => onChanged(),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _NumberField(
                label: 'Set increment (sec)',
                controller: incCtrl,
                onChanged: (_) => onChanged(),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _NumberField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final void Function(String) onChanged;

  const _NumberField({
    required this.label,
    required this.controller,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(4),
      ],
      onChanged: onChanged,
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white70, fontSize: 12),
        filled: true,
        fillColor: const Color(0xFF262626),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.white12),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF6FA84C), width: 2),
        ),
      ),
    );
  }
}
