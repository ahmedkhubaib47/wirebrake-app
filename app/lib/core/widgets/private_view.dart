import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../services/device_service.dart';

/// Keeps a screen out of the recent-apps picture and screenshots, where the
/// phone supports it. It cannot stop someone looking, a photo, or every
/// kind of screen sharing.
class PrivateView extends ConsumerStatefulWidget {
  const PrivateView({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PrivateView> createState() => _PrivateViewState();
}

class _PrivateViewState extends ConsumerState<PrivateView> {
  /// Private screens can be stacked. Protection ends with the last one.
  static int _open = 0;
  late final DeviceService _device;

  @override
  void initState() {
    super.initState();
    _device = ref.read(deviceServiceProvider);
    if (_open++ == 0) _device.secureScreen(true);
  }

  @override
  void dispose() {
    if (--_open == 0) _device.secureScreen(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
