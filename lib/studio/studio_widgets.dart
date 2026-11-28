import 'package:flutter/material.dart';

import 'studio_models.dart';

/// Couleurs proposées en plus de la palette du document.
const _swatches = <int>[
  0xFFFFFFFF, 0xFF000000, 0xFF424242, 0xFF9E9E9E, 0xFFEEEEEE,
  0xFFC62828, 0xFFE53935, 0xFFD81B60, 0xFF8E24AA, 0xFF5E35B1,
  0xFF1E88E5, 0xFF0D3B66, 0xFF00838F, 0xFF00897B, 0xFF0B6B3A,
  0xFF43A047, 0xFF9CCC65, 0xFFFDD835, 0xFFE8B400, 0xFFFFA000,
  0xFFF4511E, 0xFF8D4A24, 0xFF6D4C41, 0xFFD9A066, 0xFFD4AF37,
];

/// Sélecteur de couleur : couleurs du document (qui suivent la palette) puis couleurs fixes.
class ColorRefPicker extends StatefulWidget {
  final StudioPalette palette;
  final String value;
  final bool allowNone;
  final ValueChanged<String> onChanged;

  const ColorRefPicker({
    super.key,
    required this.palette,
    required this.value,
    required this.onChanged,
    this.allowNone = false,
  });

  @override
  State<ColorRefPicker> createState() => _ColorRefPickerState();
}

class _ColorRefPickerState extends State<ColorRefPicker> {
  late String _value = widget.value;
  late final _hex = TextEditingController(text: _value.startsWith('#') ? _value : '');
  double _alpha = 1;

  @override
  void initState() {
    super.initState();
    final c = hexToColor(_value);
    if (c != null) _alpha = c.a;
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _set(String v) {
    setState(() => _value = v);
    widget.onChanged(v);
  }

  Widget _dot(Color? c, bool selected, VoidCallback onTap, {String? label}) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: c,
            shape: BoxShape.circle,
            border: Border.all(color: selected ? scheme.primary : Colors.black26, width: selected ? 3 : 1),
          ),
          child: c == null ? const Icon(Icons.block, size: 20, color: Colors.black45) : null,
        ),
        if (label != null) Text(label, style: const TextStyle(fontSize: 10)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = widget.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text('Couleurs du document', style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 6),
      Wrap(spacing: 10, runSpacing: 8, children: [
        if (widget.allowNone) _dot(null, _value == 'none', () => _set('none'), label: 'Aucune'),
        for (final s in colorSlots) _dot(resolveColor(s, pal), _value == s, () => _set(s), label: colorSlotNames[s]),
      ]),
      const SizedBox(height: 12),
      Text('Autres couleurs', style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final c in _swatches)
          _dot(Color(c), hexToColor(_value)?.toARGB32() == c, () {
            _alpha = 1;
            _hex.text = colorToHex(Color(c));
            _set(colorToHex(Color(c)));
          }),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(
          child: TextField(
            controller: _hex,
            decoration: const InputDecoration(labelText: 'Code couleur (#RRGGBB)'),
            onSubmitted: (v) {
              final c = hexToColor(v);
              if (c != null) _set(colorToHex(c));
            },
          ),
        ),
      ]),
      if (_value.startsWith('#')) ...[
        const SizedBox(height: 6),
        Row(children: [
          const Text('Opacité'),
          Expanded(
            child: Slider(
              value: _alpha,
              onChanged: (a) {
                final c = hexToColor(_value);
                if (c == null) return;
                _alpha = a;
                _set(colorToHex(c.withValues(alpha: a)));
              },
            ),
          ),
        ]),
      ],
    ]);
  }
}

/// Curseur avec libellé et valeur.
class LabeledSlider extends StatelessWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final String Function(double)? format;
  final ValueChanged<double> onChanged;

  const LabeledSlider({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.format,
  });

  @override
  Widget build(BuildContext context) => Row(children: [
        SizedBox(width: 92, child: Text(label)),
        Expanded(
          child: Slider(value: value.clamp(min, max), min: min, max: max, onChanged: onChanged),
        ),
        SizedBox(
          width: 52,
          child: Text(format?.call(value) ?? value.toStringAsFixed(1), textAlign: TextAlign.right),
        ),
      ]);
}

/// Bouton de la barre d'outils du bas.
class ToolButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool active;

  const ToolButton({super.key, required this.icon, required this.label, this.onTap, this.active = false});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 70,
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: active
            ? BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(10))
            : null,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 22, color: onTap == null ? Colors.black26 : null),
          const SizedBox(height: 2),
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: onTap == null ? Colors.black38 : null)),
        ]),
      ),
    );
  }
}
