import 'dart:async';
import 'package:flutter/material.dart';
import 'new_title_dialog.dart';
import 'title_award_controller.dart';

class TitleAwardNavigationObserver extends NavigatorObserver {
  final current = ValueNotifier<Route<dynamic>?>(null);
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      current.value = route;
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      current.value = previousRoute;
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (current.value == oldRoute) current.value = newRoute;
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (current.value == route) current.value = previousRoute;
  }
}

/// Foreground checks only; awards wait while a form or another dialog is open.
class TitleAwardListener extends StatefulWidget {
  const TitleAwardListener({
    super.key,
    required this.controller,
    required this.navigatorKey,
    required this.observer,
    required this.child,
  });
  final TitleAwardController controller;
  final GlobalKey<NavigatorState> navigatorKey;
  final TitleAwardNavigationObserver observer;
  final Widget child;
  @override
  State<TitleAwardListener> createState() => _TitleAwardListenerState();
}

class _TitleAwardListenerState extends State<TitleAwardListener>
    with WidgetsBindingObserver {
  Timer? _poll, _routeTimer;
  DateTime? _lastCheck;
  bool _foreground = true, _presenting = false, _scheduled = false;
  static const _safeRoutes = {
    '/',
    '/profile',
    '/group-card',
    '/personal-card',
    '/my-meetings',
    '/explore',
    '/clubs',
    '/card-book',
  };
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    widget.controller.addListener(_schedule);
    widget.observer.current.addListener(_routeChanged);
    _poll = Timer.periodic(const Duration(seconds: 60), (_) => _check());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _check(force: true);
    });
  }

  @override
  void didUpdateWidget(TitleAwardListener oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_schedule);
      widget.controller.addListener(_schedule);
      _lastCheck = null;
      _routeChanged();
    }
    if (oldWidget.observer != widget.observer) {
      oldWidget.observer.current.removeListener(_routeChanged);
      widget.observer.current.addListener(_routeChanged);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) _check(force: true);
  }

  void _routeChanged() {
    _routeTimer?.cancel();
    _routeTimer = Timer(const Duration(milliseconds: 500), () {
      _check();
      _schedule();
    });
  }

  Future<void> _check({bool force = false}) async {
    if (!mounted || !_foreground) return;
    final now = DateTime.now();
    if (!force &&
        _lastCheck != null &&
        now.difference(_lastCheck!) < const Duration(seconds: 30)) {
      return;
    }
    _lastCheck = now;
    await widget.controller.check();
    if (mounted) _schedule();
  }

  void _schedule() {
    if (!mounted || _scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (mounted) _present();
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  Future<void> _present() async {
    final route = widget.observer.current.value;
    if (!_foreground ||
        _presenting ||
        route is! PageRoute ||
        !route.isCurrent ||
        !_safeRoutes.contains(route.settings.name)) {
      return;
    }
    if (route.animation?.status != AnimationStatus.completed) {
      _routeChanged();
      return;
    }
    final controller = widget.controller;
    final award = controller.next;
    final navigator = widget.navigatorKey.currentState;
    if (award == null || navigator == null) return;
    _presenting = true;
    try {
      final action = await showNewTitleDialog(
        navigator.context,
        groupName: award.groupName,
        title: award.label,
        tier: award.tier?.name,
      );
      if (!mounted || widget.controller != controller) return;
      await controller.acknowledge(award);
      if (!mounted || widget.controller != controller || !navigator.mounted) {
        return;
      }
      if (action == NewTitleAction.viewTitles) {
        await navigator.pushNamed(
          '/group-card',
          arguments: NewTitleNotice(
            membershipId: award.membershipId,
            titleId: award.titleId,
            showPopup: false,
          ),
        );
      }
    } finally {
      _presenting = false;
      if (mounted) _schedule();
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _routeTimer?.cancel();
    widget.controller.removeListener(_schedule);
    widget.observer.current.removeListener(_routeChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
