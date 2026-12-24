import 'package:go_router/go_router.dart';

import '../features/compare/compare_screen.dart';
import '../features/brake/brake_screen.dart';
import '../features/case/case_screen.dart';
import '../features/checker/checker_screen.dart';
import '../features/checker/verdict_screen.dart';
import '../features/conversation/conversation_screen.dart';
import '../features/drills/drills_screen.dart';
import '../features/family/family_screen.dart';
import '../features/family_live/family_alerts_screen.dart';
import '../features/help/ask_family_screen.dart';
import '../features/help/help_now_screen.dart';
import '../features/help/my_bank_screen.dart';
import '../features/home/home_screen.dart';
import '../features/money/money_out_screen.dart';
import '../features/more/more_screen.dart';
import '../features/exposure/exposure_screen.dart';
import '../features/trusted/call_aftercare_screen.dart';
import '../features/teller/bank_staff_screen.dart';
import '../features/teller/teller_card_screen.dart';
import '../features/trusted/second_look_screen.dart';
import '../features/trusted/payment_rules_screen.dart';
import '../features/protection/check_result_view.dart';
import '../features/protection/official_screen.dart';
import '../features/protection/platform_screen.dart';
import '../features/protection/protection_screen.dart';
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
            CheckerScreen(draft: state.extra as MessageDraft?),
      ),
      GoRoute(
        path: '/compare',
        builder: (context, state) {
          final input = state.extra as (String, String)?;
          return CompareScreen(
            earlier: input?.$1 ?? '',
            latest: input?.$2 ?? '',
          );
        },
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
      GoRoute(path: '/help', builder: (c, s) => const HelpNowScreen()),
      GoRoute(
        path: '/ask-family',
        builder: (c, s) => AskFamilyScreen(
          args: s.extra as AskFamilyArgs? ?? const AskFamilyArgs(),
        ),
      ),
      GoRoute(
        path: '/family-live',
        builder: (c, s) => const FamilyAlertsScreen(),
      ),
      GoRoute(path: '/my-bank', builder: (c, s) => const MyBankScreen()),
      GoRoute(path: '/money-out', builder: (c, s) => const MoneyOutScreen()),
      GoRoute(path: '/bank-staff', builder: (c, s) => const BankStaffScreen()),
      GoRoute(path: '/teller', builder: (c, s) => const TellerCardScreen()),
      GoRoute(
        path: '/second-look',
        builder: (c, s) => const SecondLookScreen(),
      ),
      GoRoute(
        path: '/payment-rules',
        builder: (c, s) => const PaymentRulesScreen(),
      ),
      GoRoute(path: '/qr', builder: (c, s) => const QrPreviewScreen()),
      GoRoute(
        path: '/check-result',
        builder: (c, s) => CheckResultScreen(args: s.extra! as CheckResultArgs),
      ),
      GoRoute(path: '/platform', builder: (c, s) => const PlatformScreen()),
      GoRoute(path: '/official', builder: (c, s) => const OfficialScreen()),
      GoRoute(path: '/protection', builder: (c, s) => const ProtectionScreen()),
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
