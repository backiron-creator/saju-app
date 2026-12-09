import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(
    body: DecoratedBox(
      decoration: BoxDecoration(gradient: AppColors.heroGradient),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '四柱',
              style: TextStyle(fontSize: 52, color: AppColors.accentDeep, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 8),
            // 앱 이름은 2차 디자인 전까지 정한다(계획서). 임시 이름.
            Text(
              '사주',
              style: TextStyle(fontSize: 18, color: AppColors.ink, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    ),
  );
}

/// 온보딩 3장 (문구는 초안. 차별점 한 문장이 정해지면 첫 장에 넣는다)
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _page = PageController();
  int _i = 0;

  static const _pages = [
    ('정확한 만세력', '절기가 바뀌는 시각을 천문 데이터로 계산해\n사주를 세워요.', Icons.auto_awesome),
    ('내 사주 한눈에', '네 기둥 여덟 글자와 오행, 십성, 대운을\n쉽게 풀어 보여 드려요.', Icons.grid_view_rounded),
    ('오늘·이번 주·올해의 운세', '총운, 재물, 애정, 직장, 건강을\n점수로 확인해 보세요.', Icons.wb_sunny_outlined),
  ];

  Future<void> _done(String to) async {
    await markOnboardingSeen(ref);
    if (mounted) context.go(to);
  }

  @override
  Widget build(BuildContext context) {
    final last = _i == _pages.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: () => _done('/login'), child: const Text('건너뛰기')),
            ),
            Expanded(
              child: PageView(
                controller: _page,
                onPageChanged: (i) => setState(() => _i = i),
                children: [
                  for (final (title, body, icon) in _pages)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 128,
                            height: 128,
                            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.heroGradient),
                            child: Icon(icon, size: 56, color: AppColors.accent),
                          ),
                          const SizedBox(height: 32),
                          Text(
                            title,
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.navy),
                          ),
                          const SizedBox(height: 12),
                          Text(body, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, height: 1.5)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var k = 0; k < _pages.length; k++)
                  Container(
                    margin: const EdgeInsets.all(4),
                    width: k == _i ? 20 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: k == _i ? AppColors.accent : AppColors.lavender,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: last
                  ? Column(
                      children: [
                        FilledButton(onPressed: () => _done('/signup'), child: const Text('시작하기')),
                        TextButton(onPressed: () => _done('/login'), child: const Text('이미 계정이 있어요')),
                      ],
                    )
                  : FilledButton(
                      onPressed: () =>
                          _page.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut),
                      child: const Text('다음'),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String? _emailCheck(String? v) => (v == null || !_emailRe.hasMatch(v.trim())) ? '이메일 주소를 확인해 주세요.' : null;

/// 로그인된 상태로 들어오면 여기서 프로필을 확인해
/// 없으면 첫 프로필 입력, 있으면 홈으로 보낸다.
class GateScreen extends ConsumerStatefulWidget {
  const GateScreen({super.key});
  @override
  ConsumerState<GateScreen> createState() => _GateScreenState();
}

class _GateScreenState extends ConsumerState<GateScreen> {
  Object? _error;

  @override
  void initState() {
    super.initState();
    _go();
  }

  Future<void> _go() async {
    setState(() => _error = null);
    try {
      final list = await ref.read(profilesProvider.future);
      if (mounted) context.go(list.isEmpty ? '/profile/new?first=1' : '/home');
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) => _error == null
      ? const SplashScreen()
      : Scaffold(
          body: ErrorView(
            _error!,
            onRetry: () {
              ref.invalidate(profilesProvider);
              _go();
            },
          ),
        );
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pw = TextEditingController();
  bool _busy = false;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref.read(authProvider.notifier).login(_email.text.trim(), _pw.text);
    } catch (e) {
      if (mounted) showSnack(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('로그인')),
    body: SafeArea(
      child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const AppLogoHeader(subtitle: '다시 만나 반가워요'),
            if (ref.watch(signOutNoticeProvider) case final notice?)
              Container(
                key: const Key('signout_notice'),
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.peach, borderRadius: BorderRadius.circular(10)),
                child: Text(notice),
              ),
            TextFormField(
              key: const Key('login_email'),
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(labelText: '이메일'),
              validator: _emailCheck,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('login_password'),
              controller: _pw,
              obscureText: true,
              decoration: const InputDecoration(labelText: '비밀번호'),
              validator: (v) => (v == null || v.isEmpty) ? '비밀번호를 입력해 주세요.' : null,
              onFieldSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 24),
            FilledButton(onPressed: _busy ? null : _submit, child: _busy ? const _Spinner() : const Text('로그인')),
            const SizedBox(height: 8),
            TextButton(onPressed: () => context.go('/signup'), child: const Text('처음이에요 · 회원가입')),
            TextButton(
              onPressed: () => context.push('/server'),
              child: const Text('서버 주소 바꾸기 (시험용)', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Spinner extends StatelessWidget {
  const _Spinner();
  @override
  Widget build(BuildContext context) =>
      const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white));
}

/// 만 나이(서버와 같은 계산)
int ageOn(DateTime birth, DateTime today) =>
    today.year -
    birth.year -
    ((today.month < birth.month || (today.month == birth.month && today.day < birth.day)) ? 1 : 0);

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});
  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  bool _terms = false, _privacy = false, _marketing = false, _ai = false, _busy = false;

  bool get _allChecked => _terms && _privacy && _marketing && _ai;

  final _birthText = TextEditingController();

  /// 숫자 8자리를 다 넣었을 때만 날짜가 된다. 없는 날짜(2월 30일 등)는 null.
  DateTime? get _birth => parseBirthDigits(_birthText.text);

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_birth == null) return showSnack(context, '생년월일 8자리를 입력해 주세요. 예: 19900515');
    if (ageOn(_birth!, DateTime.now()) < AppConfig.minSignupAge) {
      return showSnack(context, '만 ${AppConfig.minSignupAge}세 미만은 가입할 수 없어요.');
    }
    if (!(_terms && _privacy)) return showSnack(context, '이용약관과 개인정보 처리방침에 동의해 주세요.');
    setState(() => _busy = true);
    try {
      await ref
          .read(authProvider.notifier)
          .signup(
            email: _email.text.trim(),
            password: _pw.text,
            birthDate: _birth!,
            terms: _terms,
            privacy: _privacy,
            marketing: _marketing,
            aiTransfer: _ai,
          );
    } catch (e) {
      if (mounted) showSnack(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _consent(String title, bool value, ValueChanged<bool> on, {required bool required, String? doc}) => Row(
    children: [
      Checkbox(value: value, onChanged: (v) => setState(() => on(v ?? false))),
      Expanded(
        child: GestureDetector(
          onTap: () => setState(() => on(!value)),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: required ? '[필수] ' : '[선택] ',
                  style: TextStyle(color: required ? AppColors.navy : AppColors.muted, fontWeight: FontWeight.w600),
                ),
                TextSpan(text: title),
              ],
            ),
          ),
        ),
      ),
      if (doc != null) TextButton(onPressed: () => context.push('/terms/$doc'), child: const Text('보기')),
    ],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('회원가입')),
    body: SafeArea(
      child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            TextFormField(
              key: const Key('signup_email'),
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: '이메일'),
              validator: _emailCheck,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('signup_password'),
              controller: _pw,
              obscureText: true,
              decoration: const InputDecoration(labelText: '비밀번호', helperText: '8자 이상'),
              validator: (v) => (v == null || v.length < 8) ? '비밀번호는 8자 이상이어야 해요.' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('signup_password2'),
              controller: _pw2,
              obscureText: true,
              decoration: const InputDecoration(labelText: '비밀번호 확인'),
              validator: (v) => v != _pw.text ? '비밀번호가 서로 달라요.' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('signup_birth'),
              controller: _birthText,
              keyboardType: TextInputType.number,
              inputFormatters: [BirthDigitsFormatter()],
              decoration: const InputDecoration(
                labelText: '생년월일',
                hintText: '숫자 8자리, 예: 19900515',
                helperText: '숫자만 누르면 점은 저절로 찍혀요. 만 14세 이상만 가입할 수 있고, 나이 확인에만 쓰고 저장하지 않아요.',
                helperMaxLines: 3,
              ),
              validator: (v) {
                final digits = (v ?? '').replaceAll('.', '');
                if (digits.length < 8) return '생년월일 8자리를 입력해 주세요. 예: 19900515';
                final d = parseBirthDigits(v ?? '');
                if (d == null || d.isAfter(DateTime.now())) return '없는 날짜예요. 다시 확인해 주세요.';
                return null;
              },
            ),
            const SizedBox(height: 20),
            const Text('약관 동의', style: TextStyle(fontWeight: FontWeight.w700)),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _allChecked,
              title: const Text('모두 동의', style: TextStyle(fontWeight: FontWeight.w700)),
              onChanged: (v) => setState(() => _terms = _privacy = _marketing = _ai = v ?? false),
            ),
            const Divider(height: 1),
            _consent('이용약관', _terms, (v) => _terms = v, required: true, doc: 'terms'),
            _consent('개인정보 수집·이용', _privacy, (v) => _privacy = v, required: true, doc: 'privacy'),
            _consent('마케팅 정보 받기', _marketing, (v) => _marketing = v, required: false),
            _consent('AI 상담을 위한 개인정보 국외 이전(2차 기능)', _ai, (v) => _ai = v, required: false, doc: 'ai_transfer'),
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('signup_submit'),
              onPressed: _busy ? null : _submit,
              child: _busy ? const _Spinner() : const Text('가입하기'),
            ),
            TextButton(onPressed: () => context.go('/login'), child: const Text('이미 계정이 있어요 · 로그인')),
          ],
        ),
      ),
    ),
  );
}

/// 약관·방침 본문은 아직 없다(법무 검토 중). 자리만 둔다.
class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key, required this.kind});
  final String kind;

  static const titles = {'terms': '이용약관', 'privacy': '개인정보 처리방침', 'ai_transfer': '개인정보 국외 이전 안내'};

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(titles[kind] ?? '약관')),
    body: const Padding(padding: EdgeInsets.all(24), child: Text('본문을 준비하고 있어요. 확정되면 이곳에 표시돼요.')),
  );
}

/// "19900515" 또는 "1990.05.15" → 날짜. 8자리가 아니거나 없는 날짜면 null.
DateTime? parseBirthDigits(String text) {
  final d = text.replaceAll(RegExp(r'[^0-9]'), '');
  if (d.length != 8) return null;
  final y = int.parse(d.substring(0, 4)), m = int.parse(d.substring(4, 6)), day = int.parse(d.substring(6));
  if (y < 1900 || m < 1 || m > 12 || day < 1) return null;
  final date = DateTime(y, m, day);
  return (date.month == m && date.day == day) ? date : null;
}

/// 숫자만 받고 1990.05.15 모양으로 점을 찍는다(최대 8자리).
class BirthDigitsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 8) digits = digits.substring(0, 8);
    final b = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i == 4 || i == 6) b.write('.');
      b.write(digits[i]);
    }
    final text = b.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
