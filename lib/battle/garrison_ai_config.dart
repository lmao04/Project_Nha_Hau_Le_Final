import 'defender_ai_config.dart';

const Set<int> campaignsWithThinkingGarrison = <int>{1, 2};

bool hasThinkingGarrison(int campaign) =>
    campaignsWithThinkingGarrison.contains(campaign);

const double breachApproachReach = 20;

const double garrisonStandDownSeconds = 4;

double get garrisonArcherStandoff => breachArcherStandoff;

double get garrisonBreachStandoff => breachLineStandoff;

double get garrisonWallPostSpacing => breachWallArcherSpacing;
