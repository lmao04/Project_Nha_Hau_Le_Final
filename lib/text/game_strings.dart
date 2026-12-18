library;

import 'package:flutter/foundation.dart';

enum GameLanguage {
  vietnamese,
  english;

  String get ownName => switch (this) {
    GameLanguage.vietnamese => 'Tiếng Việt',
    GameLanguage.english => 'English',
  };

  String get code => switch (this) {
    GameLanguage.vietnamese => 'vi',
    GameLanguage.english => 'en',
  };

  static GameLanguage? fromCode(String code) {
    for (final language in GameLanguage.values) {
      if (language.code == code) {
        return language;
      }
    }
    return null;
  }
}

final ValueNotifier<GameLanguage> languageNotifier =
    ValueNotifier<GameLanguage>(GameLanguage.vietnamese);

GameLanguage get currentLanguage => languageNotifier.value;

set currentLanguage(GameLanguage language) => languageNotifier.value = language;

class GameText {
  const GameText({required this.vi, required this.en});

  final String vi;

  final String en;

  String get text => switch (currentLanguage) {
    GameLanguage.vietnamese => vi,
    GameLanguage.english => en,
  };

  String inLanguage(GameLanguage language) =>
      language == GameLanguage.vietnamese ? vi : en;

  String fill(List<Object?> values) {
    var filled = text;
    for (var i = 0; i < values.length; i++) {
      filled = filled.replaceAll('{$i}', '${values[i]}');
    }
    return filled;
  }
}

class GameStrings {
  const GameStrings._();

  static const GameText armyExhausted = GameText(
    vi:
        'Quân ta đã kiệt sức sau trận chiến! Hãy Kết thúc lượt để chuẩn bị '
        'cho đợt tấn công tiếp theo.',
    en:
        'Your army has already exhausted from the battle! Please End the Turn '
        'to prepare for the next attack.',
  );

  static const GameText victoryHeadline = GameText(
    vi: 'Chiến thắng!',
    en: 'Victory!',
  );

  static const GameText pressAnywhereToContinue = GameText(
    vi: 'Chạm vào bất kỳ đâu để tiếp tục',
    en: 'Press anywhere to continue',
  );

  static const GameText enemyIsAttacking = GameText(
    vi: 'Tâu Bệ hạ! Quân địch đang tấn công ta!',
    en: 'Your Majesty! The enemy is attacking us!',
  );

  static const GameText ok = GameText(vi: 'Đồng ý', en: 'OK');

  static const GameText skip = GameText(vi: 'BỎ QUA', en: 'SKIP');

  static const GameText introParagraphOne = GameText(
    vi:
        'Tháng 6 năm 1460, hoàng tử Tư Thành lên ngôi, sau khi các đại thần '
        'trong triều phế truất người anh cùng cha khác mẹ của ngài là Lê '
        'Nghi Dân. Vị vua mới củng cố vương quyền: chia lại Đại Việt thành '
        'các đạo thừa tuyên, mở rộng việc lấy người qua khoa cử để ra làm '
        'quan, và siết chặt tổ chức cùng việc luyện tập của quân đội. Đến '
        'năm 1470, Đại Việt đã quy về một mối và đủ sức phô trương thanh '
        'thế.',
    en:
        'Prince Tư Thành took the throne in June 1460, after court leaders '
        'overthrew his half-brother Lê Nghi Dân. The new king strengthened '
        'the crown: reorganizing Đại Việt into provincial circuits, '
        'expanding examination-based recruitment into government service, '
        'and tightening military organization and training. By 1470, Đại '
        'Việt was more centralized and ready to project its strength.',
  );

  static const GameText introParagraphTwo = GameText(
    vi:
        'Nhưng biên cương phía nam vẫn chưa yên. Sau khi quân Chăm Pa quấy '
        'phá Hóa Châu năm 1469 và vua Trà Toàn lại đem quân đánh vào năm '
        '1470, vua Lê Thánh Tông tuyên bố rằng dân và bờ cõi Đại Việt phải '
        'được giữ gìn. Viện đến tiên tổ và lời bàn của triều thần, ngài hạ '
        'chiếu nam chinh vào tháng 11 năm 1470. Nay quân sĩ đang tụ về, nhà '
        'vua sắp thân chinh cầm quân trong một cuộc viễn chinh quyết định — '
        'cuộc viễn chinh nhằm giữ yên xã tắc và kết thúc mối tranh chấp '
        'hàng trăm năm với Chăm Pa.',
    en:
        'Yet the southern frontier remained unsettled. After Cham raids '
        'into Hóa Châu in 1469 and King Trà Toàn\u2019s renewed attack in '
        '1470, King Lê Thánh Tông declared that Đại Việt\u2019s people and '
        'borders must be protected. Invoking his ancestors and '
        'court\u2019s counsel, he ordered a campaign south in November '
        '1470. Now troops muster as the king prepares to lead a decisive '
        'expedition\u2014one meant to secure the realm and settle a '
        'centuries-old rivalry with Champa.',
  );

  static const GameText creditStory = GameText(
    vi:
        'Vua Lê Thánh Tông đã chiếm được kinh thành Chăm Pa, kết thúc vương '
        'quốc ấy. Chiến dịch của ngài mang về cho Đại Việt thêm đất đai và '
        'của cải. Bờ cõi phương nam từ nay mở rộng, và tên tuổi Đại Việt '
        'vang xa. Nước nhà hưởng thái bình.',
    en:
        'Emperor Lê Thánh Tông has conquered the capital of Champa, ending '
        'that kingdom. His campaign brought more lands and valuables to Đại '
        'Việt. The southern border is wider now, and the name of Đại Việt '
        'carries far. The realm is at peace.',
  );

  static const GameText creditDesigner = GameText(
    vi: 'Thiết kế - Kao Hớn Tinh',
    en: 'Designer - Kao Hớn Tinh',
  );

  static const GameText creditDeveloper = GameText(
    vi: 'Lập trình - Kao Hớn Tinh',
    en: 'Developer - Kao Hớn Tinh',
  );

  static const GameText creditThanks = GameText(
    vi:
        'Xin chân thành cảm ơn Trần Chí Nguyên, Trịnh An Thành, Nguyễn Quốc Thái, & '
        'Claude đã giúp cho tựa game này thành hiện thực.',
    en:
        'Special thank you to Trần Chí Nguyên, Trịnh An Thành, Nguyễn Quốc Thái, & '
        'Claude for making this video game possible.',
  );

  static const GameText creditThanksForPlaying = GameText(
    vi: 'Và xin chân thành cảm ơn bạn đã chơi!',
    en: 'And special thank you for playing!',
  );

  static const GameText gameOverHeadline = GameText(
    vi: 'Kết thúc',
    en: 'Game Over',
  );

  static const GameText gameTitle = GameText(
    vi: 'Nhà Hậu Lê 1470',
    en: 'Nhà Hậu Lê 1470',
  );

  static const GameText gameSubtitle = GameText(
    vi: 'Game Chiến Thuật',
    en: 'A Strategy Game',
  );

  static const GameText tapTheScreen = GameText(
    vi: 'Chạm vào màn hình!',
    en: 'Tap the screen!',
  );

  static const GameText startTheGame = GameText(
    vi: 'Bắt đầu trò chơi',
    en: 'Start the game',
  );

  static const GameText settings = GameText(vi: 'Cài đặt', en: 'Settings');

  static const GameText chooseACampaign = GameText(
    vi: 'Chọn chiến dịch',
    en: 'Choose a campaign',
  );

  static const GameText campaignNumber = GameText(
    vi: 'Chiến dịch {0}',
    en: 'Campaign {0}',
  );

  static const GameText winCampaignToOpen = GameText(
    vi: 'Thắng Chiến dịch {0} để mở',
    en: 'Win Campaign {0} to open',
  );

  static const GameText viewArmy = GameText(
    vi: 'Xem quân đội',
    en: 'View Army',
  );

  static const GameText earnGold = GameText(vi: 'Săn vàng', en: 'Earn Gold');

  static const GameText raiseArmy = GameText(
    vi: 'Tuyển quân',
    en: 'Raise Army',
  );

  static const GameText endTurn = GameText(vi: 'Kết thúc lượt', en: 'End Turn');

  static const GameText launchAttack = GameText(
    vi: 'Xuất quân',
    en: 'Launch Attack',
  );

  static const GameText dayNumber = GameText(vi: 'Ngày {0}', en: 'Day {0}');

  static const GameText goldOwned = GameText(vi: 'Vàng: {0}', en: 'Gold: {0}');

  static const GameText earnGoldLeft = GameText(
    vi: 'Săn vàng: còn {0}',
    en: 'Earn Gold: {0} left',
  );

  static const GameText noEarnGoldAttemptsLeft = GameText(
    vi: 'Hôm nay đã hết lượt săn vàng. Hãy kết thúc lượt để có thêm.',
    en: 'No Earn Gold attempts left today. End the turn for more.',
  );

  static const GameText reservedCount = GameText(
    vi: 'Đã chọn: {0}',
    en: 'Reserved: {0}',
  );

  static const GameText reset = GameText(vi: 'Đặt lại', en: 'Reset');

  static const GameText returnToTheBase = GameText(
    vi: 'Trở về đô thành',
    en: 'Return to the base',
  );

  static const GameText purchase = GameText(vi: 'Mua', en: 'Purchase');

  static const GameText confirmPurchase = GameText(
    vi: 'Xác nhận mua',
    en: 'Confirm purchase',
  );

  static const GameText goldAmount = GameText(vi: '{0} vàng', en: '{0} gold');

  static const GameText totalGold = GameText(
    vi: 'Tổng: {0} vàng',
    en: 'Total: {0} gold',
  );

  static const GameText ownedArmy = GameText(
    vi: 'Quân đội hiện có:',
    en: 'Owned Army:',
  );

  static const GameText dragFromTopToBottom = GameText(
    vi: 'Kéo từ trên xuống dưới',
    en: 'Drag from top to bottom',
  );

  static const GameText yourArmy = GameText(
    vi: 'Quân đội của bạn',
    en: 'Your Army',
  );

  static const GameText unitTimesQuantity = GameText(
    vi: '{0} x{1}',
    en: '{0} x{1}',
  );

  static const GameText cancel = GameText(vi: 'Huỷ', en: 'Cancel');

  static const GameText confirm = GameText(vi: 'Xác nhận', en: 'Confirm');

  static const GameText armyLowerThanEnemy = GameText(
    vi: 'Quân ta hiện ít hơn quân địch:',
    en: 'Your army is currently lower than the enemy:',
  );

  static const GameText aboutToEngage = GameText(
    vi: 'Ta sắp giao chiến với quân địch:',
    en: 'You are about to engage the enemy:',
  );

  static const GameText proceedWithOffensive = GameText(
    vi: 'Bệ hạ có muốn tiến hành trận tấn công này không?',
    en: 'Do you want to proceed with the offensive battle?',
  );

  static const GameText totalEnemyUnits = GameText(
    vi: 'Tổng quân địch: {0}',
    en: 'Total enemy units: {0}',
  );

  static const GameText deployment = GameText(vi: 'Dàn quân', en: 'Deployment');

  static const GameText defaultFormation = GameText(
    vi: 'Mặc định',
    en: 'Default',
  );

  static const GameText startBattle = GameText(
    vi: 'Bắt đầu trận',
    en: 'Start Battle',
  );

  static const GameText deployAtLeastOne = GameText(
    vi: 'Hãy đưa ít nhất một đơn vị ra sân trước khi bắt đầu trận.',
    en: 'Put at least one unit on the field before starting the battle.',
  );

  static const GameText deploymentHelpIdle = GameText(
    vi:
        'Chạm vào một đơn vị để nhấc lên. Kéo bản đồ để nhìn quanh, hoặc '
        'chạm vào bản đồ nhỏ để nhảy tới.',
    en:
        'Tap a unit to pick it up. Drag the map to look around, or tap the '
        'minimap to jump.',
  );

  static const GameText deploymentHelpPicked = GameText(
    vi:
        'Đã chọn {0}: chạm vào nơi cần đặt, hoặc chạm lại để bỏ chọn. Kéo '
        'xuống khay để đưa ra khỏi sân.',
    en:
        '{0} picked: tap where it should go, or tap it again to let go. Drag '
        'it down to the tray to take it off.',
  );

  static const GameText onTheField = GameText(
    vi: 'Trên sân: {0} / {1}',
    en: 'On the field: {0} / {1}',
  );

  static const GameText reserveArriveDuringBattle = GameText(
    vi: 'Dự bị: {0} (vào trận giữa chừng)',
    en: 'Reserve: {0} (arrive during the battle)',
  );

  static const GameText notDeployedCount = GameText(
    vi: 'Chưa ra sân: {0}',
    en: 'Not deployed: {0}',
  );

  static const GameText inReserve = GameText(vi: 'dự bị', en: 'reserve');

  static const GameText deployed = GameText(vi: 'đã ra sân', en: 'deployed');

  static const GameText whereAndHealth = GameText(
    vi: '{0} · {1}%',
    en: '{0} · {1}%',
  );

  static const GameText paused = GameText(vi: 'TẠM DỪNG', en: 'PAUSED');

  static const GameText pause = GameText(vi: 'Tạm dừng', en: 'Pause');

  static const GameText resume = GameText(vi: 'Tiếp tục', en: 'Resume');

  static const GameText stop = GameText(vi: 'Dừng', en: 'Stop');

  static const GameText putDownLadder = GameText(
    vi: 'Đặt xuống',
    en: 'Put down',
  );

  static const GameText pickUpLadder = GameText(vi: 'Nhấc lên', en: 'Pick up');

  static const GameText pausedHelp = GameText(
    vi:
        'Đang tạm dừng: đồng hồ và mọi đơn vị đều đứng yên. Lệnh ra lúc này '
        'sẽ được thực hiện khi tiếp tục.',
    en:
        'Paused: the clock and every unit are frozen. Orders given now are '
        'carried out on Resume.',
  );

  static const GameText youAreHoldingTheBase = GameText(
    vi: 'Ta đang giữ đô thành: {0}s trong {1}s',
    en: 'You are holding the base: {0}s of {1}s',
  );

  static const GameText enemyIsHoldingTheBase = GameText(
    vi: 'Địch đang giữ đô thành: {0}s trong {1}s',
    en: 'The enemy is holding the base: {0}s of {1}s',
  );

  static const GameText battleHelpIdle = GameText(
    vi: 'Chạm vào một đơn vị của ta để chọn.',
    en: 'Tap one of your units to pick it.',
  );

  static const GameText battleHelpPicked = GameText(
    vi:
        'Đã chọn {0}: chạm vào sân để điều tới, Dừng để đứng lại, hoặc chạm '
        'lại để bỏ chọn.',
    en:
        '{0} picked: tap the field to send it there, Stop to halt it, or tap '
        'it again to let go.',
  );

  static const GameText yourUnitsCount = GameText(
    vi: 'Quân của ta: {0}',
    en: 'Your units: {0}',
  );

  static const GameText ladderRaised = GameText(vi: 'đã dựng', en: 'raised');

  static const GameText onTheGround = GameText(
    vi: 'trên mặt đất',
    en: 'on the ground',
  );

  static const GameText healthWithLadder = GameText(
    vi: '{0} · thang',
    en: '{0} · ladder',
  );

  static const GameText retreatTheBattle = GameText(
    vi: 'Lui binh?',
    en: 'Retreat the battle?',
  );

  static const GameText retreatWarning = GameText(
    vi:
        'Lui binh lúc này sẽ mất một phần quân do tiêu hao. '
        'Xác nhận lui binh?',
    en:
        'Retreating from combat now will result in some unit losses from '
        'attrition. Are you sure?',
  );

  static const GameText noRetreatFromThisSiege = GameText(
    vi: 'Trận cuối cùng, không thể lui binh! Chiến hoặc tử!',
    en: 'This is the last stand — there is no retreat! Fight or die!',
  );

  static const GameText defeat = GameText(vi: 'Thất bại', en: 'Defeat');

  static const GameText baseHasFallen = GameText(
    vi: 'Đô thành đã thất thủ. Chiến dịch thất bại.',
    en: 'Your base has fallen. The campaign is lost.',
  );

  static const GameText continueLabel = GameText(
    vi: 'Tiếp tục',
    en: 'Continue',
  );

  static const GameText returnToBase = GameText(
    vi: 'Về đô thành',
    en: 'Return to base',
  );

  static const GameText backToMainScreen = GameText(
    vi: 'Về màn hình chính',
    en: 'Back to the main screen',
  );

  static const GameText everyEnemyDestroyed = GameText(
    vi: 'Toàn bộ quân địch đã bị tiêu diệt.',
    en: 'Every enemy unit was destroyed.',
  );

  static const GameText allOurUnitsDestroyed = GameText(
    vi: 'Toàn bộ quân ta đã bị tiêu diệt.',
    en: 'All of our units were destroyed.',
  );

  static const GameText theBaseWasCaptured = GameText(
    vi: 'Đô thành đã bị chiếm.',
    en: 'The base was captured.',
  );

  static const GameText timeRanOut = GameText(
    vi: 'Đã hết thời gian.',
    en: 'Time ran out.',
  );

  static const GameText earnGoldHint = GameText(
    vi: 'Chạm vào các vòng tròn, quét theo các mũi tên',
    en: 'Tap the circles, swipe along the arrows',
  );

  static const GameText attemptsLeft = GameText(
    vi: 'Lượt còn lại: {0}',
    en: 'Attempts left: {0}',
  );

  static const GameText debugTag = GameText(vi: 'DEBUG', en: 'DEBUG');

  static const GameText earnedOfTarget = GameText(
    vi: '{0} / {1}',
    en: '{0} / {1}',
  );

  static const GameText attemptPlan = GameText(
    vi: 'Kế hoạch: {0} chạm + {1} quét · còn {2}',
    en: 'Plan: {0} taps + {1} slides · {2} left',
  );

  static const GameText youEarnedGold = GameText(
    vi: 'Đã thu được {0} vàng!',
    en: 'You earned {0} gold!',
  );

  static const GameText returningToYourBase = GameText(
    vi: 'Đang trở về đô thành...',
    en: 'Returning to your base...',
  );

  static const GameText goldEarnedNow = GameText(
    vi: 'Được {0} vàng!',
    en: '{0} gold earned!',
  );

  static const GameText unitInfantry = GameText(vi: 'Bộ binh', en: 'Infantry');

  static const GameText unitArcher = GameText(vi: 'Cung binh', en: 'Archer');

  static const GameText unitCavalry = GameText(vi: 'Kỵ binh', en: 'Cavalry');

  static const GameText unitLadder = GameText(vi: 'Thang', en: 'Ladder');

  static const GameText unitOnager = GameText(vi: 'Máy bắn đá', en: 'Onager');

  static const GameText canCarryALadder = GameText(
    vi: 'Có thể mang thang',
    en: 'Can carry a Ladder',
  );

  static const GameText cannotCarryALadder = GameText(
    vi: 'Không thể mang thang',
    en: 'Cannot carry a Ladder',
  );

  static const GameText doesNotCarryLadders = GameText(
    vi: 'Không mang thang',
    en: 'Does not carry Ladders',
  );

  static const GameText roleFrontLine = GameText(
    vi: 'Lính bộ tuyến đầu',
    en: 'Front line foot soldiers',
  );

  static const GameText roleFightsAtRange = GameText(
    vi: 'Đánh từ xa',
    en: 'Fights at range',
  );

  static const GameText roleFastOnHorseback = GameText(
    vi: 'Nhanh nhờ ngựa',
    en: 'Fast on horseback',
  );

  static const GameText roleSiegeGear = GameText(
    vi: 'Khí cụ công thành',
    en: 'Siege gear for walls',
  );

  static const GameText roleSiegeCatapult = GameText(
    vi: 'Máy bắn đá công thành',
    en: 'Siege catapult',
  );

  static const GameText strongVersus = GameText(
    vi: 'Mạnh với {0} ({1}x)',
    en: 'Strong vs {0} ({1}x damage)',
  );

  static const GameText language = GameText(vi: 'Ngôn ngữ', en: 'Language');

  static const GameText audio = GameText(vi: 'Âm thanh', en: 'Audio');

  static const GameText back = GameText(vi: 'Quay lại', en: 'Back');

  static const GameText debugMode = GameText(
    vi: 'Chế độ gỡ lỗi',
    en: 'Debug Mode',
  );

  static const GameText pleaseEnterYourBirthday = GameText(
    vi: 'Vui lòng nhập ngày sinh của bạn:',
    en: 'Please enter your birthday:',
  );

  static const GameText debugGoldInfo = GameText(
    vi: 'Thông tin vàng',
    en: 'Gold info',
  );

  static const GameText debugShowEarnGoldTotal = GameText(
    vi: 'Hiện số vàng thật của mỗi lượt săn vàng',
    en: 'Show the real gold each Earn Gold attempt will give',
  );

  static const GameText debugStartTestBattle = GameText(
    vi: 'Đánh thử',
    en: 'Debug battle',
  );

  static const GameText debugHealAllUnits = GameText(
    vi: 'Hồi phục quân',
    en: 'Heal units',
  );

  static const GameText debugCredits = GameText(vi: 'Credits', en: 'Credits');

  static const GameText nothingToHeal = GameText(
    vi: 'Toàn quân đã đầy máu, không có gì để hồi phục.',
    en: 'Every unit is already at full health, so there is nothing to heal.',
  );

  static const GameText unitsHealed = GameText(
    vi: 'Đã hồi phục {0} đơn vị về đầy máu.',
    en: '{0} units are back to full health.',
  );

  static const Map<String, GameText> byKey = <String, GameText>{
    'armyExhausted': armyExhausted,
    'victoryHeadline': victoryHeadline,
    'pressAnywhereToContinue': pressAnywhereToContinue,
    'enemyIsAttacking': enemyIsAttacking,
    'ok': ok,
    'skip': skip,
    'introParagraphOne': introParagraphOne,
    'introParagraphTwo': introParagraphTwo,
    'creditStory': creditStory,
    'creditDesigner': creditDesigner,
    'creditDeveloper': creditDeveloper,
    'creditThanks': creditThanks,
    'creditThanksForPlaying': creditThanksForPlaying,
    'gameOverHeadline': gameOverHeadline,
    'gameTitle': gameTitle,
    'gameSubtitle': gameSubtitle,
    'tapTheScreen': tapTheScreen,
    'startTheGame': startTheGame,
    'settings': settings,
    'chooseACampaign': chooseACampaign,
    'campaignNumber': campaignNumber,
    'winCampaignToOpen': winCampaignToOpen,
    'viewArmy': viewArmy,
    'earnGold': earnGold,
    'raiseArmy': raiseArmy,
    'endTurn': endTurn,
    'launchAttack': launchAttack,
    'dayNumber': dayNumber,
    'goldOwned': goldOwned,
    'earnGoldLeft': earnGoldLeft,
    'noEarnGoldAttemptsLeft': noEarnGoldAttemptsLeft,
    'reservedCount': reservedCount,
    'reset': reset,
    'returnToTheBase': returnToTheBase,
    'purchase': purchase,
    'confirmPurchase': confirmPurchase,
    'goldAmount': goldAmount,
    'totalGold': totalGold,
    'ownedArmy': ownedArmy,
    'dragFromTopToBottom': dragFromTopToBottom,
    'yourArmy': yourArmy,
    'unitTimesQuantity': unitTimesQuantity,
    'cancel': cancel,
    'confirm': confirm,
    'armyLowerThanEnemy': armyLowerThanEnemy,
    'aboutToEngage': aboutToEngage,
    'proceedWithOffensive': proceedWithOffensive,
    'totalEnemyUnits': totalEnemyUnits,
    'deployment': deployment,
    'defaultFormation': defaultFormation,
    'startBattle': startBattle,
    'deployAtLeastOne': deployAtLeastOne,
    'deploymentHelpIdle': deploymentHelpIdle,
    'deploymentHelpPicked': deploymentHelpPicked,
    'onTheField': onTheField,
    'reserveArriveDuringBattle': reserveArriveDuringBattle,
    'notDeployedCount': notDeployedCount,
    'inReserve': inReserve,
    'deployed': deployed,
    'whereAndHealth': whereAndHealth,
    'paused': paused,
    'pause': pause,
    'resume': resume,
    'stop': stop,
    'putDownLadder': putDownLadder,
    'pickUpLadder': pickUpLadder,
    'pausedHelp': pausedHelp,
    'youAreHoldingTheBase': youAreHoldingTheBase,
    'enemyIsHoldingTheBase': enemyIsHoldingTheBase,
    'battleHelpIdle': battleHelpIdle,
    'battleHelpPicked': battleHelpPicked,
    'yourUnitsCount': yourUnitsCount,
    'ladderRaised': ladderRaised,
    'onTheGround': onTheGround,
    'healthWithLadder': healthWithLadder,
    'retreatTheBattle': retreatTheBattle,
    'retreatWarning': retreatWarning,
    'noRetreatFromThisSiege': noRetreatFromThisSiege,
    'defeat': defeat,
    'baseHasFallen': baseHasFallen,
    'continueLabel': continueLabel,
    'returnToBase': returnToBase,
    'backToMainScreen': backToMainScreen,
    'everyEnemyDestroyed': everyEnemyDestroyed,
    'allOurUnitsDestroyed': allOurUnitsDestroyed,
    'theBaseWasCaptured': theBaseWasCaptured,
    'timeRanOut': timeRanOut,
    'earnGoldHint': earnGoldHint,
    'attemptsLeft': attemptsLeft,
    'debugTag': debugTag,
    'earnedOfTarget': earnedOfTarget,
    'attemptPlan': attemptPlan,
    'youEarnedGold': youEarnedGold,
    'returningToYourBase': returningToYourBase,
    'goldEarnedNow': goldEarnedNow,
    'unitInfantry': unitInfantry,
    'unitArcher': unitArcher,
    'unitCavalry': unitCavalry,
    'unitLadder': unitLadder,
    'unitOnager': unitOnager,
    'canCarryALadder': canCarryALadder,
    'cannotCarryALadder': cannotCarryALadder,
    'doesNotCarryLadders': doesNotCarryLadders,
    'roleFrontLine': roleFrontLine,
    'roleFightsAtRange': roleFightsAtRange,
    'roleFastOnHorseback': roleFastOnHorseback,
    'roleSiegeGear': roleSiegeGear,
    'roleSiegeCatapult': roleSiegeCatapult,
    'strongVersus': strongVersus,
    'language': language,
    'audio': audio,
    'back': back,
    'debugMode': debugMode,
    'pleaseEnterYourBirthday': pleaseEnterYourBirthday,
    'debugGoldInfo': debugGoldInfo,
    'debugShowEarnGoldTotal': debugShowEarnGoldTotal,
    'debugStartTestBattle': debugStartTestBattle,
    'debugHealAllUnits': debugHealAllUnits,
    'debugCredits': debugCredits,
    'nothingToHeal': nothingToHeal,
    'unitsHealed': unitsHealed,
  };
}
