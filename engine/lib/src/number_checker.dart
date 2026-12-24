/// Phone number checker (v3).
///
/// Caller ID can be faked, so a number is never evidence that a caller is
/// genuine. "No reports" is reported as exactly that.
library;

import 'check.dart';
import 'directory.dart';
import 'safety_pack.dart';

/// Area codes in the +1 system that bill as international calls and are
/// used in one-ring callback scams.
const _oneRingAreas = {
  '242': 'Bahamas', '246': 'Barbados', '264': 'Anguilla', '268': 'Antigua',
  '284': 'British Virgin Islands', '345': 'Cayman Islands',
  '441': 'Bermuda', '473': 'Grenada', '649': 'Turks and Caicos',
  '658': 'Jamaica', '664': 'Montserrat', '721': 'Sint Maarten',
  '758': 'St. Lucia', '767': 'Dominica', '784': 'St. Vincent',
  '809': 'Dominican Republic', '829': 'Dominican Republic',
  '849': 'Dominican Republic', '868': 'Trinidad and Tobago',
  '869': 'St. Kitts and Nevis', '876': 'Jamaica',
};

const _tollFree = {'800', '833', '844', '855', '866', '877', '888'};

/// A phone number in ordinary text: +1 (212) 555-0161, 212.555.0161.
final RegExp phonePattern = RegExp(
  r'(?<![\d.$-])(?:\+\d{1,3}[ .-]?)?\(?\d{3}\)?[ .-]?\d{3}[ .-]?\d{4}(?![\d-])',
);

/// Ten digits for a U.S.-style number, or null.
String? normalizeUsNumber(String input) {
  final digits = input.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 10) return digits;
  if (digits.length == 11 && digits.startsWith('1')) return digits.substring(1);
  return null;
}

String formatUsNumber(String ten) =>
    '(${ten.substring(0, 3)}) ${ten.substring(3, 6)}-${ten.substring(6)}';

OfficialOrg? officialOrgForNumber(String ten) {
  for (final org in officialOrgs) {
    if (org.phone == ten) return org;
  }
  return null;
}

class NumberChecker {
  const NumberChecker({this.pack = SafetyPack.empty});

  final SafetyPack pack;

  static const _hangUp =
      'If they are on the phone now, hang up. Call the person or company on '
      'a number you already had, or the one on your card or statement.';

  /// Checks one number. [networkFailed] is true when the phone network
  /// reported that caller ID verification failed.
  CheckResult check(String input, {bool networkFailed = false}) {
    final match = phonePattern.firstMatch(input)?.group(0) ?? input;
    final trimmed = match.trim();
    final digits = trimmed.replaceAll(RegExp(r'\D'), '');
    final ten = normalizeUsNumber(trimmed);

    if (digits.length < 3) {
      return const CheckResult(
        status: CheckStatus.unknown,
        subject: '',
        headline: 'That does not look like a phone number',
        reasons: [
          CheckReason('not_a_number', 'Type the full number with area code.'),
        ],
        nextStep: _hangUp,
      );
    }
    final foreign = trimmed.startsWith('+') && !trimmed.startsWith('+1') ||
        digits.startsWith('011') && digits.length > 11;
    if (foreign) {
      return CheckResult(
        status: CheckStatus.suspicious,
        subject: trimmed,
        headline: 'This call is from outside the U.S.',
        reasons: const [
          CheckReason('foreign',
              'U.S. banks and government offices do not call from foreign '
                  'numbers. If you were not expecting it, do not call back.'),
        ],
        nextStep: _hangUp,
      );
    }
    if (ten == null) {
      return CheckResult(
        status: CheckStatus.unknown,
        subject: digits,
        headline: 'We cannot check this number',
        reasons: [
          digits.length <= 6
              ? const CheckReason('short_code',
                  'Short numbers send automated texts. Real companies and '
                      'scammers both use them.')
              : const CheckReason('odd_length',
                  'It does not have the ten digits of a U.S. number.'),
        ],
        nextStep: _hangUp,
      );
    }

    final area = ten.substring(0, 3);
    final shown = formatUsNumber(ten);
    final reasons = <CheckReason>[];
    final failed = networkFailed
        ? const CheckReason('network_failed',
            'The phone network could not confirm this caller ID. It may be '
                'faked.')
        : null;

    final org = officialOrgForNumber(ten);
    if (org != null) {
      return CheckResult(
        status:
            networkFailed ? CheckStatus.suspicious : CheckStatus.official,
        subject: shown,
        organization: org.name,
        headline: networkFailed
            ? 'Someone may be pretending to be ${org.name}'
            : 'This is the listed number for ${org.name}',
        reasons: [
          if (failed != null) failed,
          CheckReason('official_number',
              'You can call ${org.name} on this number yourself.'),
          const CheckReason('spoofing',
              'If they called you, it proves nothing. Scammers can make any '
                  'number show on your screen.'),
        ],
        nextStep: 'Hang up and dial ${org.name} yourself.',
      );
    }

    final count = pack.reportedNumbers[ten];
    if (count != null) {
      reasons.add(CheckReason(
          'reported',
          count == 1
              ? 'Someone complained to the FTC about calls from this number.'
              : '$count people complained to the FTC about calls from this '
                  'number.'));
      reasons.add(const CheckReason('unverified',
          'The FTC does not check these complaints, and scammers sometimes '
              'borrow an innocent person\'s number.'));
      if (failed != null) reasons.add(failed);
      return CheckResult(
        status: CheckStatus.reported,
        subject: shown,
        headline: 'People have reported this number',
        reasons: reasons,
        nextStep: _hangUp,
      );
    }

    var suspicious = false;
    if (failed != null) {
      reasons.add(failed);
      suspicious = true;
    }
    if (!RegExp(r'^[2-9]\d{2}[2-9]\d{6}$').hasMatch(ten) ||
        area.substring(1) == '11') {
      reasons.add(const CheckReason('impossible',
          'This is not a number anyone in the U.S. can have, so the caller '
              'ID is fake.'));
      suspicious = true;
    } else if (area == '900' || ten.substring(3, 6) == '976') {
      reasons.add(const CheckReason('premium',
          'Calling this number costs money by the minute.'));
      suspicious = true;
    } else if (_oneRingAreas.containsKey(area)) {
      reasons.add(CheckReason('one_ring',
          'Area code $area is ${_oneRingAreas[area]}. It looks like a U.S. '
              'number but can cost a lot to call back.'));
      suspicious = true;
    }
    if (suspicious) {
      return CheckResult(
        status: CheckStatus.suspicious,
        subject: shown,
        headline: 'Be careful with this number',
        reasons: reasons,
        nextStep: _hangUp,
      );
    }
    return CheckResult(
      status: CheckStatus.unknown,
      subject: shown,
      headline: pack.hasNumbers
          ? 'No reports found for this number'
          : 'We know nothing about this number',
      reasons: [
        pack.hasNumbers
            ? const CheckReason('no_reports',
                'That does not mean it is safe. Scammers change numbers '
                    'every day and can fake any number they like.')
            : const CheckReason('no_list',
                'This app has no list of reported numbers yet, so we could '
                    'only check how the number is built. That does not '
                    'mean it is safe.'),
        if (_tollFree.contains(area))
          const CheckReason('toll_free',
              'Anyone can rent a toll-free number. It does not mean a real '
                  'company is calling.'),
      ],
      nextStep: _hangUp,
    );
  }
}
