import 'dart:convert';
import 'dart:io';

import 'package:saju_app/core/api.dart';
import 'package:saju_app/core/token_store.dart';
import 'package:saju_app/models/models.dart';

/// 실제 서버(SQLite 개발 모드)에서 받아 둔 응답. 서버 계약이 바뀌면 다시 받는다.
Map<String, dynamic> fixture(String name) =>
    (jsonDecode(File('test/fixtures/$name.json').readAsStringSync()) as Map).cast<String, dynamic>();

List<dynamic> fixtureList(String name) => jsonDecode(File('test/fixtures/$name.json').readAsStringSync()) as List;

/// 서버 없이 화면을 돌리는 가짜 API. 응답은 fixture 를 그대로 쓴다.
class FakeApi extends Api {
  FakeApi({List<Profile>? profiles})
      : _profiles = profiles ??
            fixtureList('profiles').map((e) => Profile.fromJson((e as Map).cast())).toList(),
        super('http://fake', MemoryTokenStore());

  List<Profile> _profiles;
  final calls = <String>[];

  @override
  Future<List<Profile>> profiles() async {
    calls.add('profiles');
    return _profiles;
  }

  @override
  Future<Profile> createProfile(ProfileInput p) async {
    calls.add('create:${jsonEncode(p.toJson())}');
    final created = Profile.fromJson(fixture('profile_create'));
    _profiles = [..._profiles, created];
    return created;
  }

  @override
  Future<SajuResult> saju(String profileId) async {
    calls.add('saju:$profileId');
    final ambiguousId = fixture('saju_ambiguous')['profile_id'];
    return SajuResult.fromJson(fixture(profileId == ambiguousId ? 'saju_ambiguous' : 'saju_known_time'));
  }

  @override
  Future<Fortune> fortune(String profileId, Period period, DateTime date) async {
    calls.add('fortune:${period.name}:${ymd(date)}');
    return Fortune.fromJson(fixture('fortune_${period.name}'));
  }

  @override
  Future<Compatibility> createCompatibility(String profileId, String partnerId, String relationType) async {
    calls.add('compat:$profileId:$partnerId:$relationType');
    _compatSeen = true;
    return Compatibility.fromJson(fixture('compat_result'));
  }

  bool _compatSeen = false;

  @override
  Future<List<CompatBrief>> compatibilityList() async => _compatSeen
      ? fixtureList('compat_list').map((e) => CompatBrief.fromJson((e as Map).cast())).toList()
      : const [];

  @override
  Future<Compatibility> compatibility(String id) async => Compatibility.fromJson(fixture('compat_result'));

  @override
  Future<void> deleteCompatibility(String id) async {
    calls.add('compat_delete:$id');
    _compatSeen = false;
  }

  @override
  Future<List<Notice>> notices() async => const [];
}
