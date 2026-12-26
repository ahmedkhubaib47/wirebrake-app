import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/services/device_service.dart';
import '../../core/services/safety_lists.dart';
import '../../core/widgets/common.dart';

/// Phone protection: call warnings, screen-control apps, safety lists.
class ProtectionScreen extends ConsumerStatefulWidget {
  const ProtectionScreen({super.key});

  @override
  ConsumerState<ProtectionScreen> createState() => _ProtectionScreenState();
}

class _ProtectionScreenState extends ConsumerState<ProtectionScreen>
    with WidgetsBindingObserver {
  bool _loading = true;
  bool _updating = false;
  CallWarnings _calls = CallWarnings.unavailable;
  RemoteControlReport? _remote;
  String? _listNote;

  DeviceService get _device => ref.read(deviceServiceProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // The user leaves to remove an app or change a setting, then returns.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final calls = await _device.callWarnings();
    final remote = await _device.remoteControl();
    if (!mounted) return;
    setState(() {
      _calls = calls;
      _remote = remote;
      _loading = false;
    });
  }

  Future<void> _turnOnCalls() async {
    final state = await _device.enableCallWarnings();
    if (mounted) setState(() => _calls = state);
  }

  Future<void> _updateLists() async {
    setState(() => _updating = true);
    final outcome = await ref.read(safetyPackProvider.notifier).update();
    if (!mounted) return;
    setState(() {
      _updating = false;
      _listNote = switch (outcome) {
        ListsUpdate.updated => 'Lists updated.',
        ListsUpdate.current => 'You already have the newest lists.',
        ListsUpdate.failed =>
          'The lists could not be updated. The ones on your phone still '
              'work.',
        ListsUpdate.notSetUp => 'Updates are not available in this version.',
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Phone protection')),
      body: _loading
          ? const Center(child: Text('Checking...'))
          : ListView(
              cacheExtent: 10000,
              padding: const EdgeInsets.all(20),
              children: [
                _helpCard(),
                _builtInCard(),
                _remoteCard(),
                _callCard(),
                _listCard(),
              ],
            ),
    );
  }

  Future<void> _offer(Future<bool> Function() ask) async {
    final shown = await ask();
    if (!mounted || shown) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Your phone cannot add it from here. Hold an empty spot on your '
          'home screen, choose Widgets, then WireBrake.',
        ),
      ),
    );
  }

  Widget _helpCard() {
    final textTheme = Theme.of(context).textTheme;
    if (Theme.of(context).platform != TargetPlatform.android) {
      return const SizedBox.shrink();
    }
    return SectionCard(
      title: 'Help button',
      icon: Icons.touch_app_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Put "Help me now" where you can reach it during a call.',
            style: textTheme.bodyLarge,
          ),
          const SizedBox(height: 12),
          BigButton(
            label: 'Add to my home screen',
            icon: Icons.add_to_home_screen,
            onPressed: () => _offer(_device.offerWidget),
          ),
          const SizedBox(height: 10),
          BigButton(
            label: 'Add to quick settings',
            icon: Icons.tune,
            filled: false,
            onPressed: () => _offer(_device.offerTile),
          ),
        ],
      ),
    );
  }

  /// Google's own warnings. WireBrake points to them instead of copying
  /// them. Steps read on Google's help pages on December 26, 2026.
  Widget _builtInCard() {
    final textTheme = Theme.of(context).textTheme;
    if (Theme.of(context).platform != TargetPlatform.android) {
      return const SizedBox.shrink();
    }
    return SectionCard(
      title: 'Your phone’s own scam warnings',
      icon: Icons.verified_user_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Google’s apps can warn you too. Some of it is off until you '
            'turn it on.',
            style: textTheme.bodyLarge,
          ),
          const SizedBox(height: 14),
          Text('For text messages', style: textTheme.titleMedium),
          const StepList(
            'Open Google Messages and tap your picture. Tap Messages '
            'settings, then Protection & Safety. Tap Spam and scam '
            'protection, and choose Enhanced protection.',
          ),
          Text(
            'Enhanced protection can also check messages in Google’s cloud, '
            'not only on your phone. Google says it can’t read them there.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: 14),
          Text(
            'For calls, on a Pixel 6 or newer',
            style: textTheme.titleMedium,
          ),
          const StepList(
            'Open the Phone app and tap More, then Settings. Tap Scam '
            'Detection. Turn it on.',
          ),
          Text(
            'The other person hears a beep when it’s on. If you don’t see '
            'one of these settings, your phone doesn’t have it yet. No '
            'warning doesn’t mean a call or text is safe.',
            style: textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _remoteCard() {
    final textTheme = Theme.of(context).textTheme;
    final report = _remote;
    Widget appRow(DeviceApp app, String action, VoidCallback onPressed) =>
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: BigButton(
            label: '${app.label}\n$action',
            icon: Icons.open_in_new,
            filled: false,
            onPressed: onPressed,
          ),
        );
    return SectionCard(
      title: 'Apps that can control your phone',
      icon: Icons.screen_share_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            report == null
                ? 'This check is not available on this phone.'
                : report.isEmpty
                ? 'We did not find any of the common ones. We look for well '
                      'known apps only, so there could be others.'
                : 'These are installed. That doesn’t mean someone is using '
                      'one now. If a caller asked you to install it, hang '
                      'up, turn off Wi-Fi and mobile data, and use another '
                      'phone to call your bank.',
            style: textTheme.bodyLarge,
          ),
          if (report != null) ...[
            for (final app in report.apps)
              appRow(
                app,
                'Open to remove it',
                () => _device.openAppInfo(app.package),
              ),
            for (final app in report.accessibility)
              appRow(
                app,
                'Can read and press your screen. Review',
                _device.openAccessibility,
              ),
          ],
        ],
      ),
    );
  }

  Widget _callCard() {
    final textTheme = Theme.of(context).textTheme;
    // Never promise a check of reports when there is no list to check.
    final hasNumbers = ref.watch(safetyPackProvider).hasNumbers;
    final callKinds = hasNumbers ? 'reported or faked' : 'faked or costly';
    return SectionCard(
      title: 'Call warnings',
      icon: Icons.phone_callback_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(switch (_calls) {
            CallWarnings.on =>
              'On. You will see a warning when a number that is not in your '
                  'contacts ${hasNumbers ? 'has been reported or ' : ''}'
                  'looks faked or costly. Every call '
                  'still rings. No warning does not mean a call is safe.',
            CallWarnings.muted =>
              'Almost ready. Allow notifications so the warning can appear.',
            CallWarnings.off =>
              'See a warning when a $callKinds number calls. '
                  'WireBrake never blocks a call, never listens, and does '
                  'not keep a call list. Android will ask you to make '
                  'WireBrake your caller ID and spam app, which replaces '
                  'the one you use now.',
            CallWarnings.unavailable =>
              'Not available on this phone. It needs Android 10 or newer.',
          }, style: textTheme.bodyLarge),
          if (_calls == CallWarnings.off || _calls == CallWarnings.muted) ...[
            const SizedBox(height: 12),
            BigButton(
              label: _calls == CallWarnings.off
                  ? 'Turn on call warnings'
                  : 'Allow notifications',
              icon: Icons.notifications_active_outlined,
              onPressed: _turnOnCalls,
            ),
          ],
          if (_calls == CallWarnings.on) ...[
            const SizedBox(height: 12),
            BigButton(
              label: 'Turn off in phone settings',
              icon: Icons.settings_outlined,
              filled: false,
              onPressed: _device.openCallSettings,
            ),
          ],
        ],
      ),
    );
  }

  Widget _listCard() {
    final textTheme = Theme.of(context).textTheme;
    final pack = ref.watch(safetyPackProvider);
    final auto = ref.watch(settingsProvider).updateListsDaily;
    final canUpdate = ref.read(safetyListsProvider).isSetUp;
    return SectionCard(
      title: 'Safety lists',
      icon: Icons.fact_check_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${pack.reportedNumbers.length} reported numbers and '
            '${pack.platforms.length} reported platforms'
            '${pack.generated == null ? '' : ', dated ${pack.generated}'}. '
            'They come from public complaints, which are not proof.',
            style: textTheme.bodyLarge,
          ),
          if (canUpdate) ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Update once a day'),
              subtitle: const Text(
                'Downloads the public lists when you open the app. Nothing '
                'about you or what you check is sent.',
              ),
              value: auto,
              onChanged: (value) =>
                  ref.read(settingsProvider.notifier).setUpdateLists(value),
            ),
            const SizedBox(height: 8),
            BigButton(
              label: _updating ? 'Updating...' : 'Update safety lists',
              icon: Icons.download_outlined,
              filled: false,
              onPressed: _updating ? null : _updateLists,
            ),
          ] else
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'This version uses the lists that came with the app.',
                style: textTheme.bodyMedium,
              ),
            ),
          if (_listNote != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_listNote!, style: textTheme.bodyLarge),
            ),
        ],
      ),
    );
  }
}
