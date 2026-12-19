import 'package:go_router/go_router.dart';

import '../features/brake/brake_screen.dart';
import '../features/case/case_screen.dart';
import '../features/checker/checker_screen.dart';
import '../features/checker/verdict_screen.dart';
import '../features/conversation/conversation_screen.dart';
import '../features/drills/drills_screen.dart';
import '../features/family/family_screen.dart';
import '../features/home/home_screen.dart';
import '../features/more/more_screen.dart';
import '../features/exposure/exposure_screen.dart';
import '../features/trusted/call_aftercare_screen.dart';
import '../features/teller/teller_card_screen.dart';
import '../features/trusted/second_look_screen.dart';
import '../features/trusted/payment_rules_screen.dart';
import '../features/qr/qr_preview_screen.dart';
import '../features/recovery/recovery_screen.dart';
import '../features/safeword/safeword_screen.dart';
import '../features/settings/settings_screen.dart';

GoRouter buildRouter() {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
      GoRoute(
        path: '/checker',
        builder: (context, state) =>
            CheckerScreen(initialText: state.uri.queryParameters['text'] ?? ''),
      ),
      GoRoute(
        path: '/conversation',
        builder: (context, state) => const ConversationScreen(),
      ),
      GoRoute(
        path: '/verdict',
        builder: (context, state) =>
            VerdictScreen(args: state.extra! as VerdictArgs),
      ),
      GoRoute(
        path: '/safeword',
        builder: (context, state) => const SafeWordScreen(),
      ),
      GoRoute(
        path: '/family',
        builder: (context, state) =>
            FamilyScreen(alertLevel: state.uri.queryParameters['level']),
      ),
      GoRoute(
        path: '/brake',
        builder: (context, state) =>
            BrakeScreen(args: state.extra as BrakeArgs? ?? const BrakeArgs()),
      ),
      GoRoute(path: '/case', builder: (context, state) => const CaseScreen()),
      GoRoute(
        path: '/drills',
        builder: (context, state) => const DrillsScreen(),
      ),
      GoRoute(
        path: '/recovery',
        builder: (context, state) => const RecoveryScreen(),
      ),
      GoRoute(path: '/teller', builder: (c, s) => const TellerCardScreen()),
      GoRoute(path: '/second-look', builder: (c, s) => const SecondLookScreen()),
      GoRoute(path: '/payment-rules', builder: (c, s) => const PaymentRulesScreen()),
      GoRoute(path: '/qr', builder: (c, s) => const QrPreviewScreen()),
      GoRoute(path: '/more', builder: (c, s) => const MoreScreen()),
      GoRoute(path: '/exposure', builder: (c, s) => const ExposureScreen()),
      GoRoute(
        path: '/call-aftercare',
        builder: (c, s) => const CallAftercareScreen(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
  );
}
