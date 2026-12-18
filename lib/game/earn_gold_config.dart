const double baseTargetLifeSeconds = 1.6;

const double targetGapSeconds = 0.22;

const double slideTimerMultiplier = 0.85;

const Map<int, double> campaignTimerMultipliers = <int, double>{
  1: 0.7,
  2: 1.0,
  3: 1.0,
};

const double defaultCampaignTimerMultiplier = 1.0;

int currentCampaign = 1;

double campaignTimerMultiplier(int campaign) =>
    campaignTimerMultipliers[campaign] ?? defaultCampaignTimerMultiplier;

double tapTargetLifeSeconds(int campaign) =>
    baseTargetLifeSeconds / campaignTimerMultiplier(campaign);

double slideTargetLifeSeconds(int campaign) =>
    baseTargetLifeSeconds /
    (slideTimerMultiplier * campaignTimerMultiplier(campaign));

const int earnGoldGuidedSwipes = 3;

const int swipeGuideCampaign = 1;

const double swipeGuideLoopSeconds = 1.4;

const double swipeGuideRestSeconds = 0.45;

const double swipeGuideHandSize = 40;
