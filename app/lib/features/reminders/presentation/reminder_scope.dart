import 'package:flutter/widgets.dart';

import '../application/reminder_controller.dart';

class ReminderScope extends InheritedWidget {
  const ReminderScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final ReminderController controller;

  static ReminderController? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ReminderScope>()?.controller;

  @override
  bool updateShouldNotify(ReminderScope oldWidget) =>
      controller != oldWidget.controller;
}
