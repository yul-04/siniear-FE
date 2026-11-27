import 'package:flutter/material.dart';
import '../../design_system/redesign/redesign.dart';

void returnToCardBook(BuildContext context) =>
    openBookDestination(context, '/card-book');

void openBookDestination(BuildContext context, String target) {
  final navigator = Navigator.of(context);
  final routes = context.findAncestorWidgetOfExactType<MaterialApp>()?.routes;
  if (!(routes?.containsKey(target) ?? false)) {
    navigator.maybePop();
    return;
  }
  var found = false;
  navigator.popUntil((route) {
    found = route.settings.name == target;
    return found || route.isFirst;
  });
  if (!found) navigator.pushNamed(target);
}

class CardBookNavigation extends StatelessWidget {
  const CardBookNavigation({super.key, this.detail = false});
  final bool detail;
  @override
  Widget build(BuildContext context) => Center(
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: SiniearProfileNavigation(
        selected: SiniearProfileDestination.cards,
        dimInactiveLabels: true,
        roundedSelection: false,
        onSelected: (destination) {
          if (destination == SiniearProfileDestination.home) {
            Navigator.popUntil(context, (r) => r.isFirst);
            return;
          }
          if (destination == SiniearProfileDestination.cards) {
            if (detail) returnToCardBook(context);
            return;
          }
          final route = destination == SiniearProfileDestination.profile
              ? '/profile'
              : '/my-meetings';
          final routes = context
              .findAncestorWidgetOfExactType<MaterialApp>()
              ?.routes;
          if (routes?.containsKey(route) ?? false) {
            openBookDestination(context, route);
          }
        },
      ),
    ),
  );
}
