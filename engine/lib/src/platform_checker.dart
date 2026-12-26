/// Investment, trading, and betting platform checker (v3).
///
/// Fake platforms show growing balances and refuse withdrawals. What
/// happened to the user is stronger evidence than the name, because
/// these sites change names constantly.
library;

import 'check.dart';
import 'link_checker.dart';
import 'safety_pack.dart';

/// What the user says happened. `null` means not answered.
class PlatformAnswers {
  const PlatformAnswers({
    this.payToWithdraw,
    this.cannotWithdraw,
    this.metOnline,
    this.guaranteed,
    this.installedFromLink,
    this.paysInCrypto,
    this.shownPapers,
  });

  /// Asked for a tax, fee, or deposit before money can come out.
  final bool? payToWithdraw;
  final bool? cannotWithdraw;

  /// Heard about it from someone met online, or a chat group.
  final bool? metOnline;
  final bool? guaranteed;

  /// Shown a registration, license, or certificate as proof (v6).
  final bool? shownPapers;

  /// The app came from a link or file, not the official store.
  final bool? installedFromLink;
  final bool? paysInCrypto;
}

String _squash(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

class PlatformChecker {
  const PlatformChecker({this.pack = SafetyPack.empty});

  final SafetyPack pack;

  static const _stop =
      'Do not send any more money, even to "unlock" what is there. Take '
      'screenshots of the balance, the chats, and the payment details, then '
      'open "I already paid".';

  CheckResult check(String nameOrSite,
      [PlatformAnswers answers = const PlatformAnswers()]) {
    final name = nameOrSite.trim();
    final reasons = <CheckReason>[];
    var status = CheckStatus.unknown;
    void raise(CheckStatus s) {
      if (s == CheckStatus.reported) status = s;
      if (s == CheckStatus.suspicious && status != CheckStatus.reported) {
        status = s;
      }
    }

    CheckResult? link;
    if (linkPattern.hasMatch(name)) {
      link = LinkChecker(pack: pack).check(name);
      if (link.needsPause) {
        raise(link.status);
        reasons.addAll(link.reasons);
      }
    }
    final squashed = _squash(name);
    if (link?.status != CheckStatus.reported && squashed.length >= 4) {
      for (final p in pack.platforms) {
        if (_squash(p.name) == squashed) {
          raise(CheckStatus.reported);
          reasons.add(CheckReason(
              'reported',
              'The name "${p.name}" appears in complaints published by '
                  '${p.source}. A different company can have the same name.'));
          break;
        }
      }
    }

    final payToWithdraw = answers.payToWithdraw == true;
    if (payToWithdraw) {
      raise(CheckStatus.suspicious);
      reasons.insert(
          0,
          const CheckReason(
              'pay_to_withdraw',
              'They want money before you can take your money out. Real '
                  'brokers and betting sites take fees from your balance. '
                  'This is how fake platforms get one last payment.'));
    }
    if (answers.cannotWithdraw == true) {
      raise(CheckStatus.suspicious);
      reasons.add(const CheckReason(
          'cannot_withdraw',
          'You could not take your money out. The balance on the screen may '
              'not be real.'));
    }
    if (answers.guaranteed == true) {
      raise(CheckStatus.suspicious);
      reasons.add(const CheckReason(
          'guaranteed',
          'Nobody can promise profits. A promise like that is a warning '
              'sign on its own.'));
    }
    if (answers.installedFromLink == true) {
      raise(CheckStatus.suspicious);
      reasons.add(const CheckReason(
          'sideloaded',
          'The app came from a link, not the official store. Nobody checked '
              'it.'));
    }
    if (answers.metOnline == true) {
      reasons.add(const CheckReason(
          'met_online',
          'You heard about it from someone you met online or in a chat '
              'group. That is how most fake trading platforms find people.'));
      if (answers.paysInCrypto == true) raise(CheckStatus.suspicious);
    }
    if (answers.paysInCrypto == true) {
      reasons.add(const CheckReason(
          'crypto', 'Crypto payments usually cannot be reversed.'));
    }

    if (answers.shownPapers == true) {
      reasons.add(const CheckReason(
          'registered_not_allowed',
          'Being registered is not the same as being allowed to take your '
              'money. Papers can be real, borrowed or made up. Ask the '
              'regulator, not the company: is this company allowed to take '
              'deposits or investments?'));
      if (answers.metOnline == true) raise(CheckStatus.suspicious);
    }

    if (link?.status == CheckStatus.official && status == CheckStatus.unknown) {
      return CheckResult(
        status: CheckStatus.official,
        subject: link!.subject,
        organization: link.organization,
        headline: link.headline,
        reasons: [...link.reasons, ...reasons],
        nextStep: 'Make sure you typed the address yourself, and that the '
            'app came from the official store.',
      );
    }

    return CheckResult(
      status: status,
      subject: name,
      headline: payToWithdraw
          ? 'Stop. Do not pay to get your money out'
          : switch (status) {
              CheckStatus.reported => 'People have reported this platform',
              CheckStatus.suspicious => 'This looks like a fake platform',
              _ => 'We do not know this platform',
            },
      reasons: [
        ...reasons,
        if (status == CheckStatus.unknown || answers.shownPapers == true)
          const CheckReason(
              'look_up',
              'Look the company up before you put money in: brokers at '
                  'brokercheck.finra.org, advisers at investor.gov, and '
                  'crypto or currency traders at nfa.futures.org. Not being '
                  'listed there is a warning sign.'),
        if (status == CheckStatus.unknown)
          const CheckReason(
              'test_withdrawal',
              'Being allowed to take out a small amount early proves '
                  'nothing. Fake platforms allow it to win your trust.'),
      ],
      nextStep: status == CheckStatus.unknown
          ? 'Wait a day and ask someone who does not know the person who '
              'told you about it.'
          : _stop,
    );
  }
}
