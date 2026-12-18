import 'package:shared_preferences/shared_preferences.dart';

class CampaignProgress {
  CampaignProgress();

  static const int firstCampaign = 1;

  static const int campaignCount = 3;

  static List<int> get allCampaigns =>
      List<int>.generate(campaignCount, (index) => index + 1);

  static const int finalCampaign = campaignCount;

  static bool isFinalCampaign(int campaign) => campaign == finalCampaign;

  static String victoryKey(int campaign) => 'campaign_${campaign}_won';

  final Set<int> _won = <int>{};

  bool get isLoaded => _isLoaded;
  bool _isLoaded = false;

  bool hasWon(int campaign) => _won.contains(campaign);

  bool isUnlocked(int campaign) {
    if (campaign <= firstCampaign) {
      return true;
    }
    return hasWon(campaign - 1);
  }

  bool isLocked(int campaign) => !isUnlocked(campaign);

  int? unlockedBy(int campaign) =>
      campaign <= firstCampaign ? null : campaign - 1;

  Future<void> load() async {
    final store = await SharedPreferences.getInstance();
    _won
      ..clear()
      ..addAll(
        allCampaigns.where((c) => store.getBool(victoryKey(c)) ?? false),
      );
    _isLoaded = true;
  }

  Future<bool> recordVictory(int campaign) async {
    if (hasWon(campaign)) {
      return false;
    }
    _won.add(campaign);
    final store = await SharedPreferences.getInstance();
    await store.setBool(victoryKey(campaign), true);
    return true;
  }

  Future<void> clear() async {
    _won.clear();
    final store = await SharedPreferences.getInstance();
    for (final campaign in allCampaigns) {
      await store.remove(victoryKey(campaign));
    }
  }
}
