import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPicker;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_error.dart';
import '../../core/ganji.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import 'birth_rules.dart';

/// 출생 프로필 입력·수정. first=true 면 가입 직후 첫 입력(저장 후 바로 사주 원국으로).
class ProfileFormScreen extends ConsumerStatefulWidget {
  const ProfileFormScreen({super.key, this.editId, this.first = false, this.relation});
  final String? editId;
  final bool first;

  /// 미리 고를 관계(궁합 화면에서 상대를 추가할 때 'partner'). 이때는 홈에서 보는 프로필을 바꾸지 않는다.
  final String? relation;

  @override
  ConsumerState<ProfileFormScreen> createState() => _ProfileFormScreenState();
}

class _ProfileFormScreenState extends ConsumerState<ProfileFormScreen> {
  final _nick = TextEditingController();
  String _relation = 'self', _gender = 'female';
  bool _lunar = false, _leap = false, _timeUnknown = false, _busy = false, _loaded = false;
  int _y = 1990, _m = 1, _d = 1, _hh = 12, _mm = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.editId == null) {
      _loaded = true;
      if (!widget.first) _relation = widget.relation ?? 'family';
    }
  }

  void _fill(Profile p) {
    _nick.text = p.nickname;
    _relation = p.relation;
    _gender = p.gender;
    _lunar = p.calendarType == 'lunar';
    _leap = p.isLeapMonth;
    final ds = p.birthDate.split('-').map(int.parse).toList();
    _y = ds[0];
    _m = ds[1];
    _d = ds[2];
    _timeUnknown = p.birthTime == null;
    if (p.birthTime != null) {
      final ts = p.birthTime!.split(':').map(int.parse).toList();
      _hh = ts[0];
      _mm = ts[1];
    }
    _loaded = true;
  }

  Future<void> _save() async {
    final nick = _nick.text.trim();
    final err = nick.isEmpty ? '이름(별칭)을 입력해 주세요.' : checkBirthDate(lunar: _lunar, y: _y, m: _m, d: _d);
    setState(() => _error = err);
    if (err != null) return;
    final input = ProfileInput(
      nickname: nick,
      relation: _relation,
      gender: _gender,
      calendarType: _lunar ? 'lunar' : 'solar',
      isLeapMonth: _lunar && _leap,
      birthDate: ymdOf(_y, _m, _d),
      birthTime: _timeUnknown ? null : '${two(_hh)}:${two(_mm)}',
    );
    setState(() => _busy = true);
    try {
      final ctl = ref.read(profilesProvider.notifier);
      if (widget.editId == null) {
        final keepSelection = widget.relation != null;
        final p = await ctl.create(input, select: !keepSelection);
        if (!mounted) return;
        if (widget.first) {
          context.go('/saju?welcome=1');
        } else {
          if (!keepSelection) ref.read(selectedProfileIdProvider.notifier).select(p.id);
          context.pop(p.id);
        }
      } else {
        await ctl.edit(widget.editId!, input);
        if (!mounted) return;
        showSnack(context, '저장했어요. 사주 결과를 다시 계산했어요.');
        context.pop();
      }
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      final list = ref.watch(profilesProvider);
      final p = list.value?.where((p) => p.id == widget.editId).firstOrNull;
      if (p == null) {
        return Scaffold(
          appBar: AppBar(),
          body: list.isLoading ? const Loading() : const Center(child: Text('프로필을 찾을 수 없어요.')),
        );
      }
      _fill(p);
    }
    final editing = widget.editId != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.first
              ? '내 출생정보'
              : editing
              ? '프로필 수정'
              : '프로필 추가',
        ),
        automaticallyImplyLeading: !widget.first,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            if (widget.first)
              const Padding(
                padding: EdgeInsets.only(bottom: 16),
                child: Text('태어난 날과 시간을 알려 주시면 바로 사주를 세워 드려요.', style: TextStyle(fontSize: 15)),
              ),
            if (editing)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(10)),
                child: const Text('생년월일시나 성별을 바꾸면 사주 결과가 다시 계산돼요.'),
              ),
            TextField(
              key: const Key('profile_nickname'),
              controller: _nick,
              maxLength: 40,
              decoration: const InputDecoration(labelText: '이름(별칭)', counterText: ''),
            ),
            const SizedBox(height: 16),
            if (!widget.first) ...[
              const _Label('관계'),
              Wrap(
                spacing: 8,
                children: [
                  for (final r in relationKo.entries)
                    ChoiceChip(
                      label: Text(r.value),
                      selected: _relation == r.key,
                      onSelected: (_) => setState(() => _relation = r.key),
                    ),
                ],
              ),
              if (_relation != 'self')
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    '다른 사람의 정보는 본인에게 알리고 입력해 주세요. 실명 대신 별칭을 쓰고, 생년월일시만 받아요.',
                    style: TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                ),
              const SizedBox(height: 16),
            ],
            const _Label('성별'),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'female', label: Text('여성')),
                ButtonSegment(value: 'male', label: Text('남성')),
              ],
              selected: {_gender},
              onSelectionChanged: (s) => setState(() => _gender = s.first),
            ),
            const SizedBox(height: 20),
            const _Label('생년월일'),
            Row(
              children: [
                Expanded(
                  child: SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('양력')),
                      ButtonSegment(value: true, label: Text('음력')),
                    ],
                    selected: {_lunar},
                    onSelectionChanged: (s) => setState(() {
                      _lunar = s.first;
                      if (!_lunar) _leap = false;
                    }),
                  ),
                ),
                if (_lunar) ...[
                  const SizedBox(width: 8),
                  Checkbox(
                    key: const Key('profile_leap'),
                    value: _leap,
                    onChanged: (v) => setState(() => _leap = v ?? false),
                  ),
                  const Text('윤달'),
                ],
              ],
            ),
            const SizedBox(height: 8),
            _DateWheels(
              key: ValueKey('date_$_lunar${_loaded ? 1 : 0}'),
              y: _y,
              m: _m,
              d: _d,
              lunar: _lunar,
              onChanged: (y, m, d) => setState(() {
                _y = y;
                _m = m;
                _d = d;
              }),
            ),
            if (_lunar)
              const Text('음력은 2050년 11월 18일까지 입력할 수 있어요.', style: TextStyle(fontSize: 12, color: AppColors.muted)),
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                '지금은 한국에서 태어난 경우만 정확해요. 태어난 시간은 그때 한국 시계로 적어 주세요.',
                key: Key('profile_korea_only'),
                style: TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                const Expanded(child: _Label('태어난 시간')),
                Checkbox(
                  key: const Key('profile_time_unknown'),
                  value: _timeUnknown,
                  onChanged: (v) => setState(() => _timeUnknown = v ?? false),
                ),
                const Text('모름'),
              ],
            ),
            if (_timeUnknown)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.accentSoft, borderRadius: BorderRadius.circular(10)),
                child: const Text(
                  '시간을 모르면 시주(태어난 시의 기둥)를 빼고 보여 드려요. '
                  '절기가 바뀌는 날에 태어났다면 월주가 두 가지일 수 있어 함께 알려 드려요.',
                  style: TextStyle(fontSize: 13, height: 1.4),
                ),
              )
            else
              _TimeWheels(
                hh: _hh,
                mm: _mm,
                onChanged: (h, m) => setState(() {
                  _hh = h;
                  _mm = m;
                }),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  _error!,
                  key: const Key('profile_error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('profile_save'),
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text(widget.first ? '내 사주 보기' : '저장'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
  );
}

/// 연·월·일 휠. 음력은 30일까지, 양력은 그 달 날수까지.
class _DateWheels extends StatelessWidget {
  const _DateWheels({
    super.key,
    required this.y,
    required this.m,
    required this.d,
    required this.lunar,
    required this.onChanged,
  });
  final int y, m, d;
  final bool lunar;
  final void Function(int y, int m, int d) onChanged;

  @override
  Widget build(BuildContext context) {
    final maxY = lunar ? lunarMax.$1 : solarMax.$1;
    final years = [for (var i = solarMin.$1; i <= maxY; i++) i];
    final days = lunar ? 30 : daysInSolarMonth(y.clamp(1900, maxY), m);
    return _Wheels(
      children: [
        _Wheel(
          items: [for (final v in years) '$v년'],
          index: years.indexOf(y.clamp(1900, maxY)),
          onChanged: (i) => onChanged(years[i], m, d.clamp(1, lunar ? 30 : daysInSolarMonth(years[i], m))),
          flex: 3,
          wheelKey: const Key('wheel_year'),
        ),
        _Wheel(
          items: [for (var i = 1; i <= 12; i++) '$i월'],
          index: m - 1,
          onChanged: (i) => onChanged(y, i + 1, d.clamp(1, lunar ? 30 : daysInSolarMonth(y, i + 1))),
          flex: 2,
          wheelKey: const Key('wheel_month'),
        ),
        _Wheel(
          key: ValueKey('days$days'),
          items: [for (var i = 1; i <= days; i++) '$i일'],
          index: d.clamp(1, days) - 1,
          onChanged: (i) => onChanged(y, m, i + 1),
          flex: 2,
          wheelKey: const Key('wheel_day'),
        ),
      ],
    );
  }
}

class _TimeWheels extends StatelessWidget {
  const _TimeWheels({required this.hh, required this.mm, required this.onChanged});
  final int hh, mm;
  final void Function(int h, int m) onChanged;

  @override
  Widget build(BuildContext context) => _Wheels(
    children: [
      _Wheel(
        items: [for (var i = 0; i < 24; i++) '${two(i)}시'],
        index: hh,
        onChanged: (i) => onChanged(i, mm),
        flex: 1,
        wheelKey: const Key('wheel_hour'),
      ),
      _Wheel(
        items: [for (var i = 0; i < 60; i++) '${two(i)}분'],
        index: mm,
        onChanged: (i) => onChanged(hh, i),
        flex: 1,
        wheelKey: const Key('wheel_minute'),
      ),
    ],
  );
}

class _Wheels extends StatelessWidget {
  const _Wheels({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
    height: 150,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.line),
    ),
    child: Row(children: children),
  );
}

class _Wheel extends StatefulWidget {
  const _Wheel({
    super.key,
    required this.items,
    required this.index,
    required this.onChanged,
    required this.flex,
    required this.wheelKey,
  });
  final List<String> items;
  final int index, flex;
  final ValueChanged<int> onChanged;
  final Key wheelKey;

  @override
  State<_Wheel> createState() => _WheelState();
}

class _WheelState extends State<_Wheel> {
  late final FixedExtentScrollController _c = FixedExtentScrollController(initialItem: widget.index);

  @override
  void didUpdateWidget(covariant _Wheel old) {
    super.didUpdateWidget(old);
    if (_c.hasClients && _c.selectedItem != widget.index) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_c.hasClients && _c.selectedItem != widget.index) _c.jumpToItem(widget.index);
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Expanded(
    flex: widget.flex,
    child: CupertinoPicker(
      key: widget.wheelKey,
      scrollController: _c,
      itemExtent: 36,
      onSelectedItemChanged: widget.onChanged,
      children: [for (final s in widget.items) Center(child: Text(s, style: const TextStyle(fontSize: 18)))],
    ),
  );
}
