import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';

/// 알파 시험용: 앱이 붙을 서버 주소를 바꾼다(앱을 다시 만들 필요 없음).
/// 같은 와이파이의 컴퓨터에서 서버를 띄웠다면 "192.168.0.5:8000" 처럼 그 컴퓨터 주소를 넣는다.
class ServerAddressScreen extends ConsumerStatefulWidget {
  const ServerAddressScreen({super.key});
  @override
  ConsumerState<ServerAddressScreen> createState() => _ServerAddressScreenState();
}

class _ServerAddressScreenState extends ConsumerState<ServerAddressScreen> {
  late final _url = TextEditingController(text: ref.read(apiBaseUrlProvider));
  bool _busy = false;
  String? _result;
  bool _ok = false;

  /// 로그인 없이 열리는 공지 목록으로 연결만 확인한다.
  Future<void> _check() async {
    final url = normalizeApiBaseUrl(_url.text);
    if (url.isEmpty) return;
    setState(() {
      _busy = true;
      _result = null;
    });
    try {
      await Dio(BaseOptions(connectTimeout: const Duration(seconds: 8), receiveTimeout: const Duration(seconds: 8)))
          .get<dynamic>('$url/notices');
      _ok = true;
      _result = '연결됐어요.';
    } catch (_) {
      _ok = false;
      _result = '연결하지 못했어요. 주소와 와이파이, 서버가 켜져 있는지 확인해 주세요.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save({bool reset = false}) async {
    final before = ref.read(apiBaseUrlProvider);
    await ref.read(apiBaseUrlProvider.notifier).set(reset ? '' : _url.text);
    final after = ref.read(apiBaseUrlProvider);
    if (!mounted) return;
    _url.text = after;
    showSnack(context, before == after ? '저장했어요.' : '서버 주소를 바꿨어요. 새 서버에서 다시 로그인해 주세요.');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('서버 주소 (시험용)')),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(24), children: [
            const Text('앱이 연결할 서버 주소예요. 시험할 때만 바꿔 주세요.'),
            const SizedBox(height: 16),
            TextField(
              key: const Key('server_url'),
              controller: _url,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: '서버 주소',
                hintText: '예: 192.168.0.5:8000',
              ),
            ),
            const SizedBox(height: 8),
            Text('기본값: ${AppConfig.apiBaseUrl}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: _busy ? null : _check, child: const Text('연결 확인')),
            if (_result != null) ...[
              const SizedBox(height: 8),
              Text(_result!, style: TextStyle(color: _ok ? Colors.green.shade700 : Colors.red.shade700)),
            ],
            const SizedBox(height: 16),
            FilledButton(onPressed: _busy ? null : _save, child: const Text('저장')),
            TextButton(onPressed: _busy ? null : () => _save(reset: true), child: const Text('기본값으로 되돌리기')),
          ]),
        ),
      );
}
