import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

final avatarPrepareProvider =
    Provider<Future<Uint8List> Function(Uint8List)>((ref) => prepareAvatar);

final avatarPickerProvider = Provider<AvatarPicker>((ref) => AvatarPicker());

class AvatarPicker {
  Future<Uint8List?> pick() async {
    final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
        requestFullMetadata: false);
    if (file == null) return null;
    if (await file.length() > 20 * 1024 * 1024) {
      throw const FormatException(
          'Please choose a smaller photo (under 20 MB).');
    }
    return file.readAsBytes();
  }
}

Future<Uint8List> prepareAvatar(Uint8List bytes) =>
    compute(resizeAvatar, bytes);

/// Decode and resize off the UI thread, including on desktop where picker
/// resize options may not be supported. Never trust the filename or MIME type.
Uint8List resizeAvatar(Uint8List bytes) {
  final decoder = img.findDecoderForData(bytes);
  if (decoder is! img.JpegDecoder &&
      decoder is! img.PngDecoder &&
      decoder is! img.WebPDecoder) {
    throw const FormatException('Choose a JPEG, PNG or WebP photo.');
  }
  final info = decoder!.startDecode(bytes);
  if (info == null ||
      info.width <= 0 ||
      info.height <= 0 ||
      info.width > 12000 ||
      info.height > 12000 ||
      info.width * info.height > 40000000) {
    throw const FormatException('Please choose a smaller, valid photo.');
  }
  final decoded = decoder.decodeFrame(0);
  if (decoded == null) {
    throw const FormatException('Unable to read this photo.');
  }
  final oriented = img.bakeOrientation(decoded);
  final scaled = oriented.width > 512 || oriented.height > 512
      ? img.copyResize(oriented,
          width: oriented.width >= oriented.height ? 512 : null,
          height: oriented.height > oriented.width ? 512 : null,
          interpolation: img.Interpolation.average)
      : oriented;
  return Uint8List.fromList(img.encodeJpg(scaled, quality: 85));
}
