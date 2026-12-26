import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../app/router.dart';
import '../../core/widgets/accessible.dart';
import '../../core/widgets/common.dart';
import 'practice_world.dart';

/// Screens a practice story may open. Anything else could reach a server,
/// link a phone, or read the real app's data.
const practiceRoutes = {
  '/',
  '/help',
  '/guide',
  '/before',
  '/more-money',
  '/paid',
  '/contact',
  '/wait',
  '/case-file',
  '/case',
  '/summary',
  '/compare',
  '/teller',
  '/bank-staff',
  '/quiet',
  '/ask-family',
  '/recovery',
  '/brake',
  '/checker',
  '/verdict',
  '/unchecked',
  '/my-bank',
  '/official',
  '/after-report',
  '/report-page',
  '/worried',
  '/not-in-practice',
};

/// Made-up stories run on the real screens, with nothing real behind them.
class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key});

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  PracticeScenario? _story;
  bool _checkersOff = false;

  @override
  Widget build(BuildContext context) {
    final story = _story;
    if (story != null) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) setState(() => _story = null);
        },
        child: PracticeSession(
          key: ValueKey(story.id),
          story: story,
          checkersOff: _checkersOff,
          onLeave: () => setState(() => _story = null),
        ),
      );
    }
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Practice')),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Try the app with a made-up story. Nothing is called, sent or '
            'saved, and your own cases stay out of it.',
            style: textTheme.bodyLarge,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Turn off every checker'),
            subtitle: const Text('See what still works without them.'),
            value: _checkersOff,
            onChanged: (v) => setState(() => _checkersOff = v),
          ),
          const SizedBox(height: 10),
          for (final s in practiceScenarios)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ChoiceRow(
                icon: Icons.theater_comedy_outlined,
                label: s.title,
                subtitle: s.story,
                onTap: () => setState(() => _story = s),
              ),
            ),
          const SizedBox(height: 12),
          BigButton(
            label: 'Scam quiz',
            icon: Icons.quiz_outlined,
            filled: false,
            onPressed: () => context.push('/drills'),
          ),
          const SizedBox(height: 10),
          BigButton(
            label: 'Compare two warnings (testing)',
            icon: Icons.balance_outlined,
            filled: false,
            onPressed: () => context.push('/evaluation'),
          ),
        ],
      ),
    );
  }
}

/// One story, with its own state and its own screens.
class PracticeSession extends StatefulWidget {
  const PracticeSession({
    super.key,
    required this.story,
    required this.onLeave,
    this.checkersOff = false,
  });

  final PracticeScenario story;
  final bool checkersOff;
  final VoidCallback onLeave;

  @override
  State<PracticeSession> createState() => _PracticeSessionState();
}

class _PracticeSessionState extends State<PracticeSession> {
  late ProviderContainer _world;
  late GoRouter _router;
  late GlobalKey<NavigatorState> _navigator;
  ChildBackButtonDispatcher? _back;

  @override
  void initState() {
    super.initState();
    _begin();
  }

  void _begin() {
    _navigator = GlobalKey<NavigatorState>();
    _world = practiceWorld(
      widget.story,
      notice: _show,
      checkersOff: widget.checkersOff,
    );
    _router = buildRouter(
      start: widget.story.start,
      navigator: _navigator,
      only: practiceRoutes,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The phone's back button moves inside the story first.
    _back ??= Router.maybeOf(
      context,
    )?.backButtonDispatcher?.createChildBackButtonDispatcher();
    _back?.takePriority();
  }

  void _end() {
    final (world, router) = (_world, _router);
    // After the old screens are gone.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      router.dispose();
      world.dispose();
    });
  }

  @override
  void dispose() {
    _end();
    super.dispose();
  }

  void _restart() => setState(() {
    _end();
    _begin();
  });

  Future<void> _show(String title, String text) async {
    final context = _navigator.currentContext;
    if (context == null) return;
    await showDialog<void>(
      context: context,
      useRootNavigator: false,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text('PRACTICE: $title'),
        content: Text('$text\n\nNothing was called, sent or copied.'),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Back to practice'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // White clock and battery on the dark practice bar.
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Material(
        color: WireBrakeColors.navyHeader,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'PRACTICE',
                        style: textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Start this story again',
                      onPressed: _restart,
                      icon: const Icon(Icons.restart_alt, color: Colors.white),
                    ),
                    IconButton(
                      tooltip: 'Leave practice',
                      onPressed: widget.onLeave,
                      icon: const Icon(Icons.close, color: Colors.white),
                    ),
                  ],
                ),
              ),
              // The story stays one tap away, by name.
              InkWell(
                onTap: () => _show(
                  widget.story.title,
                  '${widget.story.story}\n\nTry this: '
                  '${widget.story.tryThis}',
                ),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Read the story: ${widget.story.title}',
                    style: textTheme.bodyLarge?.copyWith(
                      color: Colors.white,
                      decoration: TextDecoration.underline,
                      decorationColor: Colors.white,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  child: UncontrolledProviderScope(
                    key: ObjectKey(_world),
                    container: _world,
                    child: ScaffoldMessenger(
                      child: Router<Object>(
                        routerDelegate: _router.routerDelegate,
                        routeInformationParser: _router.routeInformationParser,
                        routeInformationProvider:
                            _router.routeInformationProvider,
                        backButtonDispatcher: _back,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class NotInPracticeScreen extends StatelessWidget {
  const NotInPracticeScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Not in practice')),
    body: Padding(
      padding: const EdgeInsets.all(20),
      child: Text(
        'This part of the app is left out of practice, so nothing real can '
        'happen.',
        style: Theme.of(context).textTheme.titleLarge,
      ),
    ),
  );
}
