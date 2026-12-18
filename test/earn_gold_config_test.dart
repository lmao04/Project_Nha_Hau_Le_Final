import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';

const double oldTargetLifeSeconds = 1.6;

void main() {
  group('the timer multipliers', () {
    test('slides run at 0.85 speed by default', () {
      expect(slideTimerMultiplier, 0.85);
    });

    test('campaign 1 runs at 0.7 speed, campaigns 2 and 3 at normal speed', () {
      expect(campaignTimerMultiplier(1), 0.7);
      expect(campaignTimerMultiplier(2), 1.0);
      expect(campaignTimerMultiplier(3), 1.0);
    });

    test('a campaign nobody has set up yet runs at normal speed', () {
      expect(campaignTimerMultiplier(99), 1.0);
    });

    test('the game starts in campaign 1, the passive tutorial', () {
      expect(currentCampaign, 1);
    });
  });

  group('campaigns 2 and 3: the new default speeds', () {
    test('the tap timer is unchanged', () {
      expect(tapTargetLifeSeconds(2), closeTo(oldTargetLifeSeconds, 0.0001));
      expect(tapTargetLifeSeconds(3), closeTo(oldTargetLifeSeconds, 0.0001));
    });

    test('the slide timer runs at 0.85 speed, so it lasts longer', () {
      expect(
        slideTargetLifeSeconds(2),
        closeTo(oldTargetLifeSeconds / 0.85, 0.0001),
      );
      expect(slideTargetLifeSeconds(2), closeTo(1.8824, 0.001));
      expect(
        slideTargetLifeSeconds(3),
        closeTo(slideTargetLifeSeconds(2), 1e-9),
      );
    });

    test('a slide lasts longer than a tap', () {
      expect(
        slideTargetLifeSeconds(2),
        greaterThan(tapTargetLifeSeconds(2)),
        reason: 'tracing a line takes longer than a single tap',
      );
    });

    test('the slide timer is slower than it used to be, not faster', () {
      expect(
        slideTargetLifeSeconds(2),
        greaterThan(oldTargetLifeSeconds),
        reason: 'the slide timer was too fast, so it must last longer now',
      );
    });
  });

  group('campaign 1: the slower tutorial', () {
    test('the tap timer runs at 0.7 speed', () {
      expect(
        tapTargetLifeSeconds(1),
        closeTo(oldTargetLifeSeconds / 0.7, 0.0001),
      );
      expect(tapTargetLifeSeconds(1), closeTo(2.2857, 0.001));
    });

    test('the slide timer stacks both speeds: 0.85 x 0.7', () {
      expect(
        slideTargetLifeSeconds(1),
        closeTo(oldTargetLifeSeconds / (0.85 * 0.7), 0.0001),
      );
      expect(slideTargetLifeSeconds(1), closeTo(2.6891, 0.001));
    });

    test(
      'both timers are exactly 1 / 0.7 longer than in campaigns 2 and 3',
      () {
        expect(
          tapTargetLifeSeconds(1) / tapTargetLifeSeconds(2),
          closeTo(1 / 0.7, 0.0001),
        );
        expect(
          slideTargetLifeSeconds(1) / slideTargetLifeSeconds(2),
          closeTo(1 / 0.7, 0.0001),
        );
      },
    );

    test('both timers are noticeably slower than in campaigns 2 and 3', () {
      expect(
        tapTargetLifeSeconds(1) - tapTargetLifeSeconds(2),
        greaterThan(0.5),
      );
      expect(
        slideTargetLifeSeconds(1) - slideTargetLifeSeconds(2),
        greaterThan(0.5),
      );
    });

    test('a slide still lasts longer than a tap', () {
      expect(slideTargetLifeSeconds(1), greaterThan(tapTargetLifeSeconds(1)));
    });
  });
}
