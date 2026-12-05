import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_theme.dart';

class QuantityInput extends StatefulWidget {
  final int value;
  final int maxValue;
  final ValueChanged<int> onChanged;
  final VoidCallback? onMaxExceeded;
  final Color? textColor;

  const QuantityInput({
    super.key,
    required this.value,
    required this.maxValue,
    required this.onChanged,
    this.onMaxExceeded,
    this.textColor,
  });

  @override
  State<QuantityInput> createState() => _QuantityInputState();
}

class _QuantityInputState extends State<QuantityInput> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.value}');
    _focusNode = FocusNode()
      ..addListener(() {
        if (!_focusNode.hasFocus) {
          final parsed = int.tryParse(_controller.text.trim()) ?? 0;
          final clamped = parsed.clamp(0, widget.maxValue);
          if (_controller.text != '$clamped') {
            _controller.text = '$clamped';
          }
          if (clamped != widget.value) {
            widget.onChanged(clamped);
          }
        }
      });
  }

  @override
  void didUpdateWidget(covariant QuantityInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    final currentParsed = int.tryParse(_controller.text.trim());
    if (widget.value != oldWidget.value &&
        (!_focusNode.hasFocus || currentParsed != widget.value)) {
      _controller.text = '${widget.value}';
      _controller.selection = TextSelection.collapsed(
        offset: _controller.text.length,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _updateValue(int next) {
    final clamped = next.clamp(0, widget.maxValue);
    _controller.text = '$clamped';
    _controller.selection = TextSelection.collapsed(
      offset: _controller.text.length,
    );
    widget.onChanged(clamped);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.remove_circle_outline),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          onPressed: widget.value > 0 ? () => _updateValue(widget.value - 1) : null,
        ),
        SizedBox(
          width: 68,
          child: TextField(
            controller: _controller,
            focusNode: _focusNode,
            enabled: widget.maxValue > 0 || widget.value > 0,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 15,
              color: widget.textColor ?? AppTheme.textDark,
            ),
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: AppTheme.warmCream,
              contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: AppTheme.primarySaffron),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Color(0xFF9CA3AF)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: AppTheme.primarySaffron, width: 1.8),
              ),
            ),
            onTap: () {
              _controller.selection = TextSelection(
                baseOffset: 0,
                extentOffset: _controller.text.length,
              );
            },
            onChanged: (raw) {
              if (raw.isEmpty) {
                widget.onChanged(0);
                return;
              }
              final parsed = int.tryParse(raw) ?? 0;
              final clamped = parsed.clamp(0, widget.maxValue);
              if (parsed > widget.maxValue) {
                _controller.text = '$clamped';
                _controller.selection = TextSelection.collapsed(
                  offset: _controller.text.length,
                );
                widget.onMaxExceeded?.call();
              } else if (raw.length > 1 && raw.startsWith('0')) {
                _controller.text = '$clamped';
                _controller.selection = TextSelection.collapsed(
                  offset: _controller.text.length,
                );
              }
              widget.onChanged(clamped);
            },
          ),
        ),
        IconButton(
          icon: const Icon(Icons.add_circle_outline),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          onPressed: widget.value < widget.maxValue
              ? () => _updateValue(widget.value + 1)
              : null,
        ),
      ],
    );
  }
}
