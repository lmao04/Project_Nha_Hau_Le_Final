import 'castle_design.dart';

const CastleDesign playerCastleDesign = CastleDesign(
  name: "the player's castle",
  width: 420,
  height: 204,
  rings: <CastleRingSpec>[
    CastleRingSpec(
      gates: <CastleGateSpec>[CastleGateSpec(side: CastleSide.west)],
      stairways: <CastleStairwaySpec>[
        CastleStairwaySpec(side: CastleSide.north),
        CastleStairwaySpec(side: CastleSide.south),
      ],
    ),
  ],
);

const CastleDesign campaignOneCastle = CastleDesign(
  name: 'campaign 1 castle',
  width: 320,
  height: 200,
  rings: <CastleRingSpec>[
    CastleRingSpec(
      gates: <CastleGateSpec>[CastleGateSpec(side: CastleSide.west)],
      stairways: <CastleStairwaySpec>[
        CastleStairwaySpec(side: CastleSide.east),
      ],
    ),
  ],
);

const CastleDesign campaignTwoCastle = CastleDesign(
  name: 'campaign 2 castle',
  width: 580,
  height: 234,
  rings: <CastleRingSpec>[
    CastleRingSpec(
      gates: <CastleGateSpec>[CastleGateSpec(side: CastleSide.west)],
      stairways: <CastleStairwaySpec>[
        CastleStairwaySpec(side: CastleSide.west, along: 0.2),
        CastleStairwaySpec(side: CastleSide.west, along: 0.8),
      ],
    ),
  ],
);

const CastleDesign campaignThreeCastle = CastleDesign(
  name: 'campaign 3 castle',
  width: 840,
  height: 296,
  rings: <CastleRingSpec>[
    CastleRingSpec(
      gates: <CastleGateSpec>[
        CastleGateSpec(side: CastleSide.west),
        CastleGateSpec(side: CastleSide.south),
      ],
      stairways: <CastleStairwaySpec>[
        CastleStairwaySpec(side: CastleSide.west, along: 0.2),
        CastleStairwaySpec(side: CastleSide.west, along: 0.8),
        CastleStairwaySpec(side: CastleSide.east),
      ],
    ),
    CastleRingSpec(
      insetLeft: 280,
      insetTop: 50,
      insetRight: 60,
      insetBottom: 50,
      gates: <CastleGateSpec>[CastleGateSpec(side: CastleSide.west)],
    ),
  ],
);

const Map<int, CastleDesign> enemyCastleByCampaign = <int, CastleDesign>{
  1: campaignOneCastle,
  2: campaignTwoCastle,
  3: campaignThreeCastle,
};

CastleDesign enemyCastleFor(int campaign) =>
    enemyCastleByCampaign[campaign] ?? campaignOneCastle;

const List<CastleDesign> allCastleDesigns = <CastleDesign>[
  playerCastleDesign,
  campaignOneCastle,
  campaignTwoCastle,
  campaignThreeCastle,
];

const int fewestStairways = 1;
const int mostStairways = 3;
