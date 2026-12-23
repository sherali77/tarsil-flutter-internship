import 'dart:convert';
import 'dart:typed_data';

Uint8List? decodeSignature(String text) {
  if (text.isEmpty) return null;
  try {
    final bytes = base64Decode(text);
    return bytes.isEmpty ? null : bytes;
  } on FormatException {
    return null;
  }
}
