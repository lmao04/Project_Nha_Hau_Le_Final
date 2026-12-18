import '../army/unit_type.dart';
import 'battle_config.dart';
import 'battle_field.dart';
import 'castle_layouts.dart';

const double wallDistrictReach = 105;

const double advanceLineShare = 0.40;

const int gateBatteringParty = 4;

const int fewestGateBatteringParty = 3;

const int breachesBeforeThePush = 2;

const double lineSpacing = BattleField.unitRadius * 2 + 4;

const double gatewayPushThrough = 40;

double aiFiringRangeOf(UnitType type) => attackRangeOf(type).furthest;

double get playerCastleHeight => playerCastleDesign.height;

const int campaignWithSiegeTactics = 3;

bool hasSiegeTactics(int campaign) => campaign == campaignWithSiegeTactics;

const double sallyThreatReach = 110;

const double onagerRetreatDistance = 45;

const int sallyCommitNumerator = 2;
const int sallyCommitDenominator = 3;

const double stillChasingSlack = 1;
