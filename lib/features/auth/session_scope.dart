import 'package:flutter/widgets.dart';

/// Makes the current login's logout action available to every app route.
class SessionScope extends InheritedWidget {
  const SessionScope({super.key, required this.onLogout, required super.child});
  final Future<void> Function() onLogout;
  static SessionScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SessionScope>();
  @override
  bool updateShouldNotify(SessionScope oldWidget) =>
      onLogout != oldWidget.onLogout;
}
