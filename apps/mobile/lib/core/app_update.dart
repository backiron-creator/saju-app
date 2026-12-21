import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'config.dart';

/// 앱 안에서 바로 업데이트하기 (플레이스토어 밖에서 받은 시험용 APK 만).
///
/// GitHub Actions 가 새 APK 를 Releases 의 android-alpha 에 올릴 때 version.json 도 같이 올린다.
///   {"build": 52, "apk_url": "https://github.com/.../saju-alpha.apk", "notes": "바뀐 점"}
/// 앱은 켤 때 이 파일을 읽어, 지금 깔린 번호(APP_BUILD)보다 크면 "업데이트" 창을 띄운다.
/// 버튼을 누르면 APK 를 앱 안에서 받아 안드로이드 설치 화면을 연다.
///
/// 플레이스토어용(AAB)은 이 기능을 끄고 설치 권한도 넣지 않는다(구글 정책: 스토어 앱은 스스로 업데이트 금지).
/// 덮어 설치가 되려면 늘 같은 출시용 키로 서명돼야 한다(docs/android-release.md).
class UpdateInfo {
  const UpdateInfo({required this.build, required this.apkUrl, this.notes = ''});

  final int build;
  final String apkUrl;
  final String notes;

  static UpdateInfo? fromJson(Object? j) {
    if (j is! Map) return null;
    final build = j['build'];
    final url = j['apk_url'];
    final n = build is int ? build : int.tryParse('$build');
    if (n == null || url is! String || !url.startsWith('https://')) return null;
    return UpdateInfo(build: n, apkUrl: url, notes: (j['notes'] as String?)?.trim() ?? '');
  }
}

/// 지금 깔린 앱 번호. 개발용 빌드('개발')는 null → 업데이트 확인 안 함.
int? get currentBuild => int.tryParse(AppConfig.appBuild);

/// 업데이트 기능을 쓸 수 있는 앱인지(안드로이드 시험용 APK 이고 번호가 있음)
bool get selfUpdateEnabled =>
    AppConfig.selfUpdate && AppConfig.updateManifestUrl.isNotEmpty && currentBuild != null && Platform.isAndroid;

/// [latest] 가 지금 앱보다 새것인지
bool isNewer(UpdateInfo latest, int current) => latest.build > current;

Dio _dio() => Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 60),
      followRedirects: true,
    ));

/// 올라가 있는 최신 버전 정보. 못 읽으면 null(조용히 넘어간다).
Future<UpdateInfo?> fetchLatest({Dio? dio}) async {
  try {
    final res = await (dio ?? _dio()).get<Object?>(
      AppConfig.updateManifestUrl,
      // 캐시된 옛 파일을 받지 않게 매번 다른 주소로
      queryParameters: {'t': DateTime.now().millisecondsSinceEpoch},
      options: Options(responseType: ResponseType.json),
    );
    final data = res.data;
    return UpdateInfo.fromJson(data is String ? jsonDecode(data) : data);
  } catch (_) {
    return null;
  }
}

/// 새 버전이 있으면 그 정보, 없거나 확인할 수 없으면 null
Future<UpdateInfo?> checkForUpdate() async {
  final cur = currentBuild;
  if (!selfUpdateEnabled || cur == null) return null;
  final latest = await fetchLatest();
  return latest != null && isNewer(latest, cur) ? latest : null;
}

const _channel = MethodChannel('app.saju/update');

enum InstallResult { started, needsPermission, failed }

/// APK 를 받아 설치 화면을 연다. [onProgress] 는 0~1.
Future<InstallResult> downloadAndInstall(UpdateInfo info, {void Function(double)? onProgress}) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/update-${info.build}.apk');
  if (!await file.exists() || await file.length() == 0) {
    final part = File('${file.path}.part');
    await _dio().download(info.apkUrl, part.path, onReceiveProgress: (got, total) {
      if (total > 0) onProgress?.call(got / total);
    });
    await part.rename(file.path);
  }
  onProgress?.call(1);
  final r = await _channel.invokeMethod<String>('install', {'path': file.path});
  return switch (r) {
    'started' => InstallResult.started,
    'permission' => InstallResult.needsPermission,
    _ => InstallResult.failed,
  };
}

/// 업데이트 창
Future<void> showUpdateDialog(BuildContext context, UpdateInfo info) => showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _UpdateDialog(info: info),
    );

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({required this.info});
  final UpdateInfo info;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  double? _progress; // null 이면 아직 안 누름
  String? _message;

  Future<void> _start() async {
    setState(() {
      _progress = 0;
      _message = null;
    });
    try {
      final r = await downloadAndInstall(widget.info, onProgress: (p) {
        if (mounted) setState(() => _progress = p);
      });
      if (!mounted) return;
      setState(() {
        _progress = null;
        _message = switch (r) {
          InstallResult.started => '설치 화면에서 "업데이트" 를 눌러 주세요.',
          InstallResult.needsPermission =>
            '처음 한 번만: 방금 열린 설정에서 "이 출처 허용" 을 켜고 돌아와 다시 "업데이트" 를 눌러 주세요.',
          InstallResult.failed => '설치 화면을 열지 못했어요. 잠시 뒤 다시 해 주세요.',
        };
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _progress = null;
          _message = '내려받지 못했어요. 인터넷 연결을 확인하고 다시 눌러 주세요.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _progress != null;
    return AlertDialog(
      key: const Key('update_dialog'),
      title: const Text('새 버전이 나왔어요'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('지금 ${AppConfig.versionLabel} → 새 빌드 ${widget.info.build}'),
          if (widget.info.notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(widget.info.notes, style: Theme.of(context).textTheme.bodySmall),
          ],
          if (busy) ...[
            const SizedBox(height: 16),
            LinearProgressIndicator(value: _progress == 0 ? null : _progress),
            const SizedBox(height: 6),
            Text('내려받는 중 ${((_progress ?? 0) * 100).round()}%'),
          ],
          if (_message != null) ...[
            const SizedBox(height: 12),
            Text(_message!),
          ],
        ],
      ),
      actions: [
        TextButton(onPressed: busy ? null : () => Navigator.of(context).pop(), child: const Text('나중에')),
        FilledButton(
          key: const Key('update_now'),
          onPressed: busy ? null : _start,
          child: const Text('업데이트'),
        ),
      ],
    );
  }
}
