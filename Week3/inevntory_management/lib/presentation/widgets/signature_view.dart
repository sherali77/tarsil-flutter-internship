import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:inevntory_management/core/signature/signature_drawing.dart';
import 'package:inevntory_management/presentation/utils/signature_codec.dart';

class SignatureView extends StatefulWidget {
  final String base64Text;
  const SignatureView({super.key, required this.base64Text});

  @override
  State<SignatureView> createState() => _SignatureViewState();
}

class _SignatureViewState extends State<SignatureView> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _bytes = decodeSignature(widget.base64Text);
  }

  @override
  void didUpdateWidget(SignatureView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.base64Text != widget.base64Text) {
      _bytes = decodeSignature(widget.base64Text);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: signatureWidth / signatureHeight,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: Colors.grey),
        ),
        alignment: Alignment.center,
        child: _bytes == null
            ? const Text('No signature')
            : Image.memory(
                _bytes!,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Text('No signature'),
              ),
      ),
    );
  }
}
