import '../army/unit_type.dart';
import 'attacker_ai_config.dart';
import 'battle_field.dart';

const int campaignWithDefensiveTactics = 3;

bool hasDefensiveTactics(int campaign) =>
    campaign == campaignWithDefensiveTactics;

const double wallAbandonFraction = 0.30;

double get safeDistanceFromAFailingWall => wallDistrictReach;

const double gateWatchedReach = 140;

const double gateExitClearance = 40;

const double wallArcherEndGap = 18;

double get breachChargeReach => wallDistrictReach;

const int breachHoldLine = 3;

double get breachLineStandoff => BattleField.unitRadius + 2;

const double breachBackupStandoff = 70;

const double breachBolsterFraction = 0.40;

const double breachArcherStandoff = 100;

const double breachArcherBandFloorFraction = 0.40;

double get breachArcherNearest =>
    aiFiringRangeOf(UnitType.archer) * breachArcherBandFloorFraction;

double get breachArcherFurthest => aiFiringRangeOf(UnitType.archer);

const int breachWallArcherNumerator = 3;
const int breachWallArcherDenominator = 4;

double get breachWallArcherSpacing => lineSpacing;

const double sortieFitFraction = 0.5;

const int sortiePartySize = 2;

const double sortieRetreatFraction = 0.5;

const int flankPartySize = 2;

const double flankRetreatFraction = 0.5;
