/// v3 quality gate for the link, number, and platform checkers.
///
/// The lists are fixed. A change that breaks one entry fails the build:
/// calling a real bank a scam and passing a fake one are both release
/// blockers.
library;

import 'package:test/test.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

const realOfficialLinks = [
  'https://www.chase.com', 'https://secure.chase.com/web/auth/',
  'https://www.wellsfargo.com', 'https://www.bankofamerica.com/login',
  'https://www.usps.com', 'https://tools.usps.com/go/TrackConfirmAction',
  'https://www.irs.gov/refunds', 'https://www.ssa.gov', 'ssa.gov/myaccount',
  'https://www.medicare.gov', 'https://www.amazon.com/gp/css/order-history',
  'https://www.paypal.com/signin', 'https://www.fidelity.com',
  'https://www.aarp.org', 'https://www.google.com', 'dor.georgia.gov',
  'https://www.navyfederal.org', 'https://cash.app', 'www.peachpass.com',
];

const ordinaryLinks = [
  'https://www.nytimes.com/section/us', 'https://www.gsu.edu',
  'https://purchase.com', 'https://www.applebees.com', 'https://startups.com',
  'https://www.pineapple.org', 'https://groupsales.com',
  'https://www.citizensbank.com', 'https://www.mayoclinic.org',
  'https://www.emoryhealthcare.org/appointments', 'https://www.ajc.com',
  'https://www.kroger.com', 'https://en.wikipedia.org/wiki/Phishing',
  'https://www.chasecenter.com', 'https://www.discovery.com',
  'https://www.elections.org', 'https://www.first-baptist-decatur.org',
  'https://www.betterhelp.com', 'https://www.cityofatlanta.org',
];

const fakeLinks = [
  'http://chase-account-verify.com/login', 'https://wellsfargo-secure.net',
  'https://bankofamerica.verify-login.top', 'https://usps-redelivery.top',
  'https://irs-refund.claim-now.xyz', 'https://ssa-benefits-update.com',
  'https://medicare-card-renewal.net', 'https://amazon-refund-center.com',
  'https://paypal.com.account-limited.ru/signin', 'http://185.12.44.9/usps',
  'https://bit.ly/3xYz12', 'https://xn--pple-43d.com', 'paypa1.com',
  'https://www.amazom.com/deals', 'https://ezpass-tollbill.xin/pay',
  'https://chase.com@evil.example.com/login', 'hxxps://usps[.]track-fee[.]cc',
  'chaselogin.com', 'https://secure-citi.com', 'https://coinbase-wallet.app',
  'https://verify-login.web.app', 'https://btc-profit-trade.vip',
  'https://example.com/update.apk', 'https://m\u0430rket-\u0440aypal.com',
];

void main() {
  const links = LinkChecker();

  group('links', () {
    for (final link in realOfficialLinks) {
      test('official: $link', () {
        final r = links.check(link);
        expect(r.status, CheckStatus.official, reason: '$r');
      });
    }
    for (final link in ordinaryLinks) {
      test('ordinary, unknown but never called safe: $link', () {
        final r = links.check(link);
        expect(r.status, CheckStatus.unknown, reason: '$r');
        expect(r.reasons.first.text, contains('does not mean it is safe'));
      });
    }
    for (final link in fakeLinks) {
      test('fake or risky: $link', () {
        final r = links.check(link);
        expect(r.status, CheckStatus.suspicious, reason: '$r');
      });
    }

    test('names the company being imitated and its real address', () {
      final r = links.check('http://chase-account-verify.com');
      expect(r.organization, 'Chase');
      expect(r.reasons.first.text, contains('chase.com'));
    });

    test('reports where a disguised link really goes', () {
      expect(links.check('https://chase.com@evil.example.com/x').subject,
          'evil.example.com');
    });

    test('script and file links are never opened', () {
      expect(links.check('javascript:alert(1)').status, CheckStatus.suspicious);
      expect(links.check('intent://x#Intent;end').status,
          CheckStatus.suspicious);
    });

    test('text without a link gets a plain explanation', () {
      expect(links.check('hello there').has('not_a_link'), isTrue);
      expect(links.check('').has('not_a_link'), isTrue);
    });

    test('no result ever says safe without a "not"', () {
      for (final l in [...realOfficialLinks, ...ordinaryLinks, ...fakeLinks]) {
        final r = links.check(l);
        expect(r.headline.toLowerCase(), isNot(contains('safe')));
      }
    });
  });

  group('numbers', () {
    const numbers = NumberChecker();

    test('listed numbers match, with the caller ID warning', () {
      for (final org in officialOrgs.where((o) => o.phone != null)) {
        final r = numbers.check(formatUsNumber(org.phone!));
        expect(r.status, CheckStatus.official, reason: org.name);
        expect(r.has('spoofing'), isTrue);
        expect(org.source, startsWith('https://'), reason: org.name);
      }
    });

    test('a listed number that fails network checks is suspicious', () {
      expect(numbers.check('800-935-9935', networkFailed: true).status,
          CheckStatus.suspicious);
    });

    test('every way of typing a number gives the same answer', () {
      for (final n in [
        '+1 (212) 555-0161', '212-555-0161', '2125550161', '1 212 555 0161',
        'call 212.555.0161 now',
      ]) {
        expect(numbers.check(n).subject, '(212) 555-0161', reason: n);
      }
    });

    test('unknown numbers are never called safe', () {
      final r = numbers.check('212-555-0161');
      expect(r.status, CheckStatus.unknown);
      expect(r.has('no_list'), isTrue);
    });

    test('risky kinds of number', () {
      expect(numbers.check('900-555-0100').has('premium'), isTrue);
      expect(numbers.check('876-555-0123').has('one_ring'), isTrue);
      expect(numbers.check('+44 20 7946 0958').has('foreign'), isTrue);
      expect(numbers.check('123-456-7890').has('impossible'), isTrue);
    });

    test('reported numbers come from the pack', () {
      const c = NumberChecker(
          pack: SafetyPack(reportedNumbers: {'4045550123': 12}));
      final r = c.check('(404) 555-0123');
      expect(r.status, CheckStatus.reported);
      expect(r.reasons.first.text, contains('12 people'));
      expect(r.has('unverified'), isTrue);
      expect(c.check('404-555-0199').has('no_reports'), isTrue);
    });

    test('a pack cannot make a listed number look reported', () {
      const c =
          NumberChecker(pack: SafetyPack(reportedNumbers: {'8009359935': 99}));
      expect(c.check('800-935-9935').status, CheckStatus.official);
    });
  });

  group('platforms', () {
    const pack = SafetyPack(platforms: [
      ReportedPlatform(
          name: 'Aimsfex', source: 'a state tracker', domains: ['aimsfex.com']),
    ]);
    const p = PlatformChecker(pack: pack);

    test('reported by name or address', () {
      expect(p.check('AIMSFEX').status, CheckStatus.reported);
      expect(p.check('www.aimsfex.com').status, CheckStatus.reported);
      expect(p.check('m.aimsfex.com/login').status, CheckStatus.reported);
    });

    test('paying to withdraw is the strongest warning for any name', () {
      final r = p.check('Any Name', const PlatformAnswers(payToWithdraw: true));
      expect(r.status, CheckStatus.suspicious);
      expect(r.headline, contains('Do not pay'));
      expect(r.reasons.first.id, 'pay_to_withdraw');
    });

    test('pay-to-withdraw is a warning even on a real company name', () {
      final r = p.check(
          'coinbase.com', const PlatformAnswers(payToWithdraw: true));
      expect(r.status, CheckStatus.suspicious);
    });

    test('unknown platforms point to the official registers', () {
      final r = p.check('Sunrise Capital');
      expect(r.status, CheckStatus.unknown);
      expect(r.has('look_up'), isTrue);
      expect(r.has('test_withdrawal'), isTrue);
    });
  });

  group('safety pack', () {
    Map<String, dynamic> good() => {
          'schema': 1,
          'version': '20261222',
          'generated': '2026-12-22',
          'numbers': {'4045550123': 3},
          'platforms': [
            {'name': 'X Trade', 'source': 'DFPI', 'domains': ['x-trade.example']},
          ],
        };

    test('parses', () {
      final pack = SafetyPack.fromJson(good());
      expect(pack.reportedNumbers['4045550123'], 3);
      expect(pack.platforms.single.name, 'X Trade');
    });

    test('rejects anything malformed', () {
      for (final broken in <void Function(Map<String, dynamic>)>[
        (m) => m['schema'] = 2,
        (m) => m['version'] = 'latest',
        (m) => m['numbers'] = {'911': 1},
        (m) => m['numbers'] = {'4045550123': 'many'},
        (m) => m['numbers'] = {'4045550123': 0},
        (m) => m['platforms'] = ['name'],
      ]) {
        final m = good();
        broken(m);
        expect(() => SafetyPack.fromJson(m), throwsFormatException);
      }
    });

    test('older packs are recognized', () {
      const a = SafetyPack(version: '20261221');
      const b = SafetyPack(version: '20261222');
      expect(a.isOlderThan(b), isTrue);
      expect(b.isOlderThan(a), isFalse);
      expect(b.isOlderThan(b), isFalse);
    });
  });
}
