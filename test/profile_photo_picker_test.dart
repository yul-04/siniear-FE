import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:siniear_fe/api/api_client.dart';
import 'package:siniear_fe/features/profile/profile_photo_picker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Detailed phone photo is resized to a bounded upload while retaining its aspect ratio',
    () async {
      const width = 1280, height = 640;
      final pixels = Uint8List(width * height * 4);
      final random = Random(42);
      for (var i = 0; i < pixels.length; i += 4) {
        pixels[i] = random.nextInt(256);
        pixels[i + 1] = random.nextInt(256);
        pixels[i + 2] = random.nextInt(256);
        pixels[i + 3] = 255;
      }
      final completer = Completer<ui.Image>();
      ui.decodeImageFromPixels(
        pixels,
        width,
        height,
        ui.PixelFormat.rgba8888,
        completer.complete,
      );
      final image = await completer.future;
      late Uint8List original;
      try {
        final data = (await image.toByteData(format: ui.ImageByteFormat.png))!;
        original = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
      } finally {
        image.dispose();
      }
      expect(original.length, greaterThan(profilePhotoUploadLimit));
      final file = XFile.fromData(original, name: 'phone.png');
      final photo = await readProfilePhoto(file);
      expect(photo.bytes.length, lessThanOrEqualTo(profilePhotoUploadLimit));
      expect(photo.contentType, 'image/png');
      expect(photo.filename, 'profile.png');
      final codec = await ui.instantiateImageCodec(photo.bytes);
      try {
        final frame = await codec.getNextFrame();
        try {
          expect(frame.image.width, lessThanOrEqualTo(1024));
          expect(frame.image.width / frame.image.height, closeTo(2, .01));
        } finally {
          frame.image.dispose();
        }
      } finally {
        codec.dispose();
      }
      // Badge imports keep their original validated bytes.
      final badge = await readProfilePhoto(file, optimizeForUpload: false);
      expect(badge.bytes, original);
    },
  );

  test(
    'Small PNG stays unchanged and invalid formats remain rejected',
    () async {
      final data = await rootBundle.load('assets/cards/card-avatar.png');
      final source = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final codec = await ui.instantiateImageCodec(
        source,
        targetWidth: 32,
        targetHeight: 32,
      );
      late Uint8List bytes;
      try {
        final frame = await codec.getNextFrame();
        try {
          final small = (await frame.image.toByteData(
            format: ui.ImageByteFormat.png,
          ))!;
          bytes = small.buffer.asUint8List(
            small.offsetInBytes,
            small.lengthInBytes,
          );
        } finally {
          frame.image.dispose();
        }
      } finally {
        codec.dispose();
      }
      final photo = await readProfilePhoto(
        XFile.fromData(bytes, name: 'avatar.png'),
      );
      expect(photo.bytes, bytes);
      await expectLater(
        readProfilePhoto(
          XFile.fromData(Uint8List.fromList([71, 73, 70]), name: 'bad.gif'),
        ),
        throwsA(isA<ApiException>()),
      );
    },
  );
}
