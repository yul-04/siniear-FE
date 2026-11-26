import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:image_picker/image_picker.dart';
import '../../api/api_client.dart';
import 'profile_repository.dart';

Future<ProfilePhoto> readProfilePhoto(XFile file) async {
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
  final codec = await ui.instantiateImageCodec(Uint8List.fromList(bytes));
  try {
    final frame = await codec.getNextFrame();
    try {
      if (frame.image.width * frame.image.height > 12000000) {
        throw const ApiException('1200만 화소 이하의 사진을 선택해 주세요.');
      }
    } finally {
      frame.image.dispose();
    }
  } finally {
    codec.dispose();
  }
  return ProfilePhoto(bytes, png ? 'image/png' : 'image/jpeg');
}

Future<ProfilePhoto?> pickProfilePhoto() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 3000,
    maxHeight: 3000,
    imageQuality: 90,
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
