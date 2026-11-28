import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;
import 'admin_image_picker_stub.dart';
export 'admin_image_picker_stub.dart' show PickedAdminImage;

Future<PickedAdminImage?> pickAdminImageFile() async {
  final input = web.document.createElement('input') as web.HTMLInputElement;
  input.type = 'file';
  input.accept = 'image/webp,image/jpeg,image/png,.webp,.jpg,.jpeg,.png';

  final completer = Completer<PickedAdminImage?>();

  void onChange(web.Event _) {
    final files = input.files;
    if (files == null || files.length == 0) {
      if (!completer.isCompleted) completer.complete(null);
      return;
    }
    final file = files.item(0);
    if (file == null) {
      if (!completer.isCompleted) completer.complete(null);
      return;
    }
    final reader = web.FileReader();
    reader.onload = ((web.Event _) {
      final result = reader.result;
      if (result == null) {
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final buffer = (result as JSArrayBuffer).toDart;
      final bytes = buffer.asUint8List();
      final mime = file.type.isNotEmpty
          ? file.type
          : _inferMimeFromName(file.name);
      if (!completer.isCompleted) {
        completer.complete(
          PickedAdminImage(
            filename: file.name,
            mimeType: mime,
            bytes: Uint8List.fromList(bytes),
          ),
        );
      }
    }).toJS;
    reader.onerror = ((web.Event _) {
      if (!completer.isCompleted) completer.complete(null);
    }).toJS;
    reader.readAsArrayBuffer(file);
  }

  input.onchange = onChange.toJS;
  input.click();
  return completer.future;
}

String _inferMimeFromName(String name) {
  final lower = name.toLowerCase();
  if (lower.endsWith('.webp')) return 'image/webp';
  if (lower.endsWith('.png')) return 'image/png';
  return 'image/jpeg';
}
