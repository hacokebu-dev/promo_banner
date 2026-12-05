import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// 이 기기에서 배너를 띄운 기록. 하루 횟수·전체 횟수·마지막 노출 시각만 남긴다(사용자를 식별하는 정보 없음).
class PromoHistory {
  PromoHistory({Map<String, CampaignRecord>? records, this.lastShownAt}) : records = records ?? {};

  final Map<String, CampaignRecord> records;

  /// 어떤 배너든 마지막으로 띄운 시각.
  DateTime? lastShownAt;

  int shownOn(String id, DateTime day) => records[id]?.days[_dayKey(day)] ?? 0;
  int shownTotal(String id) => records[id]?.total ?? 0;

  /// 사용자가 "오늘 그만 보기"·"일주일간 열지 않기"로 숨긴 배너인지.
  bool hiddenAt(String id, DateTime now) {
    final until = records[id]?.hiddenUntil;
    return until != null && now.isBefore(until);
  }

  /// [now]가 속한 날(기기 시간)부터 [days]일 동안 숨긴다. 1이면 오늘 자정까지, 7이면 6일 뒤 자정까지.
  void hideFor(String id, DateTime now, {required int days}) =>
      records.putIfAbsent(id, CampaignRecord.new).hiddenUntil = DateTime(now.year, now.month, now.day + days);

  void recordShown(String id, DateTime at) {
    final r = records.putIfAbsent(id, CampaignRecord.new);
    final key = _dayKey(at);
    r.days[key] = (r.days[key] ?? 0) + 1;
    // 오래된 날짜 기록은 지운다(오늘만 판단에 쓴다).
    r.days.removeWhere((k, _) => k != key);
    r.total++;
    lastShownAt = at;
  }

  /// 지금 promo.json에 없는 캠페인 기록은 지운다(저장소가 끝없이 커지지 않게).
  void retainOnly(Iterable<String> ids) {
    final keep = ids.toSet();
    records.removeWhere((id, _) => !keep.contains(id));
  }

  Map<String, dynamic> toJson() => {
    'v': 1,
    if (lastShownAt != null) 'last': lastShownAt!.millisecondsSinceEpoch,
    'c': {for (final e in records.entries) e.key: e.value.toJson()},
  };

  factory PromoHistory.fromJson(Object? j) {
    if (j is! Map<String, dynamic>) return PromoHistory();
    final last = j['last'];
    final c = j['c'];
    return PromoHistory(
      lastShownAt: last is int ? DateTime.fromMillisecondsSinceEpoch(last) : null,
      records: {
        if (c is Map<String, dynamic>)
          for (final e in c.entries) e.key: CampaignRecord.fromJson(e.value),
      },
    );
  }
}

class CampaignRecord {
  CampaignRecord({Map<String, int>? days, this.total = 0, this.hiddenUntil}) : days = days ?? {};

  /// "2026-12-10" → 그날 띄운 횟수.
  final Map<String, int> days;
  int total;

  /// "오늘 그만 보기"·"일주일간 열지 않기"로 숨긴 기한(그날 0시). 그때까지 띄우지 않는다.
  DateTime? hiddenUntil;

  Map<String, dynamic> toJson() => {
    'd': days,
    't': total,
    if (hiddenUntil != null) 'u': hiddenUntil!.millisecondsSinceEpoch,
  };

  factory CampaignRecord.fromJson(Object? j) {
    if (j is! Map<String, dynamic>) return CampaignRecord();
    final d = j['d'];
    final t = j['t'];
    final u = j['u'];
    return CampaignRecord(
      days: {
        if (d is Map<String, dynamic>)
          for (final e in d.entries)
            if (e.value is int) e.key: e.value as int,
      },
      total: t is int ? t : 0,
      hiddenUntil: u is int ? DateTime.fromMillisecondsSinceEpoch(u) : null,
    );
  }
}

String _dayKey(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

/// 기록을 어디에 둘지. 앱에서는 [SharedPrefsPromoStore], 테스트에서는 [MemoryPromoStore].
abstract class PromoStore {
  Future<PromoHistory> load();
  Future<void> save(PromoHistory history);
}

class SharedPrefsPromoStore implements PromoStore {
  SharedPrefsPromoStore({this.key = 'promo_banner.history.v1'});

  final String key;

  @override
  Future<PromoHistory> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null) return PromoHistory();
    try {
      return PromoHistory.fromJson(jsonDecode(raw));
    } on FormatException {
      return PromoHistory();
    }
  }

  @override
  Future<void> save(PromoHistory history) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(history.toJson()));
  }
}

class MemoryPromoStore implements PromoStore {
  PromoHistory history = PromoHistory();

  @override
  Future<PromoHistory> load() async => history;

  @override
  Future<void> save(PromoHistory history) async => this.history = history;
}
