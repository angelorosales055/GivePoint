import 'package:flutter/widgets.dart';

/// Hosts resources (such as [TextEditingController]s or [MapController]s)
/// inside a modal dialog or bottom sheet so they are disposed strictly inside
/// [State.dispose] — AFTER the route's closing animation finishes.
///
/// Disposing a controller immediately after `await showDialog(...)` or
/// `await showModalBottomSheet(...)` can crash Flutter with
/// "A TextEditingController was used after being disposed" followed by
/// "Assertion failed: _dependents.isEmpty is not true" while the route animates
/// out. Wrapping the modal's child in [ModalResourceHost] prevents that class
/// of bug permanently.
class ModalResourceHost<T> extends StatefulWidget {
  const ModalResourceHost({
    super.key,
    required this.create,
    required this.dispose,
    required this.builder,
  });

  final T Function() create;
  final void Function(T resource) dispose;
  final Widget Function(BuildContext context, T resource) builder;

  @override
  State<ModalResourceHost<T>> createState() => _ModalResourceHostState<T>();
}

class _ModalResourceHostState<T> extends State<ModalResourceHost<T>> {
  late final T _resource;

  @override
  void initState() {
    super.initState();
    _resource = widget.create();
  }

  @override
  void dispose() {
    widget.dispose(_resource);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _resource);
}
