import 'package:flutter/material.dart';
import 'dev/preview_app.dart';

/// Local fixtures only. This entry point never initializes service login.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(await buildPreviewApp());
}
