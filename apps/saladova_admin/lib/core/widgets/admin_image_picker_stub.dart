import 'dart:typed_data';

class PickedAdminImage {
  final String filename;
  final String mimeType;
  final Uint8List bytes;

  const PickedAdminImage({
    required this.filename,
    required this.mimeType,
    required this.bytes,
  });
}

Future<PickedAdminImage?> pickAdminImageFile() async {
  throw UnsupportedError('Image file picking is supported on Flutter Web Admin.');
}
