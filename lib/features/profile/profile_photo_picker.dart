import 'dart:ui' as ui;
import 'package:image_picker/image_picker.dart';
import '../../api/api_client.dart';
import 'profile_repository.dart';

const profilePhotoUploadLimit = 512 * 1024;

Future<ProfilePhoto> readProfilePhoto(
  XFile file, {
  bool optimizeForUpload = true,
}) async {
  if (await file.length() > 5 * 1024 * 1024) {
    throw const ApiException('사진은 5MB 이하로 선택해 주세요.');
  }
  final bytes = await file.readAsBytes();
  final png =
      bytes.length >= 8 &&
      bytes[0] == 137 &&
      bytes[1] == 80 &&
      bytes[2] == 78 &&
      bytes[3] == 71;
  final jpeg =
      bytes.length >= 3 &&
      bytes[0] == 255 &&
      bytes[1] == 216 &&
      bytes[2] == 255;
  if (!png && !jpeg) throw const ApiException('JPG 또는 PNG 사진을 선택해 주세요.');
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      if (descriptor.width * descriptor.height > 12000000) {
        throw const ApiException('1200만 화소 이하의 사진을 선택해 주세요.');
      }
      final longest = descriptor.width > descriptor.height
          ? descriptor.width
          : descriptor.height;
      if (!optimizeForUpload ||
          (longest <= 1024 && bytes.length <= profilePhotoUploadLimit)) {
        return ProfilePhoto(bytes, png ? 'image/png' : 'image/jpeg');
      }
      var edge = longest < 1024 ? longest : 1024;
      while (edge > 0) {
        final scale = edge / longest;
        final codec = await descriptor.instantiateCodec(
          targetWidth: (descriptor.width * scale).round().clamp(
            1,
            descriptor.width,
          ),
          targetHeight: (descriptor.height * scale).round().clamp(
            1,
            descriptor.height,
          ),
        );
        try {
          final frame = await codec.getNextFrame();
          try {
            final data = await frame.image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            if (data == null) {
              throw const ApiException('사진을 처리하지 못했어요. 다른 사진을 선택해 주세요.');
            }
            if (data.lengthInBytes <= profilePhotoUploadLimit) {
              return ProfilePhoto(
                data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
                'image/png',
              );
            }
          } finally {
            frame.image.dispose();
          }
        } finally {
          codec.dispose();
        }
        edge = (edge * .75).floor();
      }
      throw const ApiException('사진 용량을 줄이지 못했어요. 다른 사진을 선택해 주세요.');
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}

Future<ProfilePhoto?> pickProfilePhoto() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 1024,
    maxHeight: 1024,
    imageQuality: 80,
    requestFullMetadata: false,
  );
  return file == null ? null : readProfilePhoto(file);
}

Future<ProfilePhoto?> recoverProfilePhoto() async {
  final result = await ImagePicker().retrieveLostData();
  if (result.exception != null) throw const ApiException('선택했던 사진을 다시 골라 주세요.');
  if (result.files?.isNotEmpty != true) return null;
  return readProfilePhoto(result.files!.first);
}
