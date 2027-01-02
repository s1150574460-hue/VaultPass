import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vaultpass/core/app_info.dart';
import 'package:vaultpass/core/update/update_check_service.dart';
import 'package:vaultpass/l10n/l10n.dart';
import 'package:vaultpass/state/app_providers.dart';
import 'package:vaultpass/ui/screens/settings_screen.dart';
import 'package:vaultpass/ui/widgets/app_toast.dart';
import 'package:vaultpass/ui/widgets/update_check_dialog.dart';

class _TestSettingsNotifier extends SettingsNotifier {
  _TestSettingsNotifier(this._initial);
  final AppSettingsState _initial;

  @override
  AppSettingsState build() => _initial;
}

class _IdleSessionNotifier extends VaultSessionNotifier {
  @override
  VaultSessionState build() =>
      const VaultSessionState(phase: VaultScreenPhase.locked);
}

String _releaseJson({
  required String tagName,
  String name = '',
  String body = 'Bug fixes and improvements.',
  String htmlUrl =
      'https://github.com/s1150574460-hue/VaultPass/releases/tag/v2.6.0',
  bool draft = false,
  bool prerelease = false,
  String publishedAt = '2027-01-01T12:00:00Z',
  List<Map<String, Object?>> assets = const [],
}) {
  return jsonEncode({
    'tag_name': tagName,
    'name': name.isEmpty ? 'VaultPass $tagName' : name,
    'body': body,
    'html_url': htmlUrl,
    'draft': draft,
    'prerelease': prerelease,
    'published_at': publishedAt,
    'assets': assets,
  });
}

List<Map<String, Object?>> _sampleAssets(String ver) => [
      {
        'name': 'VaultPass-$ver-Windows-x64-Portable.zip',
        'browser_download_url':
            'https://github.com/s1150574460-hue/VaultPass/releases/download/v$ver/VaultPass-$ver-Windows-x64-Portable.zip',
        'size': 25000000,
      },
      {
        'name': 'VaultPass-$ver-Setup-x64.exe',
        'browser_download_url':
            'https://github.com/s1150574460-hue/VaultPass/releases/download/v$ver/VaultPass-$ver-Setup-x64.exe',
        'size': 18500000,
      },
      {
        'name': 'VaultPass-$ver-release.aab',
        'browser_download_url':
            'https://github.com/s1150574460-hue/VaultPass/releases/download/v$ver/VaultPass-$ver-release.aab',
        'size': 22000000,
      },
      {
        'name': 'VaultPass-$ver-armeabi-v7a-release.apk',
        'browser_download_url':
            'https://github.com/s1150574460-hue/VaultPass/releases/download/v$ver/VaultPass-$ver-armeabi-v7a-release.apk',
        'size': 19000000,
      },
      {
        'name': 'VaultPass-$ver-arm64-v8a-release.apk',
        'browser_download_url':
            'https://github.com/s1150574460-hue/VaultPass/releases/download/v$ver/VaultPass-$ver-arm64-v8a-release.apk',
        'size': 21000000,
      },
      {
        'name': 'VaultPass-v$ver-macos-universal-adhoc.dmg',
        'browser_download_url':
            'https://github.com/s1150574460-hue/VaultPass/releases/download/v$ver/VaultPass-v$ver-macos-universal-adhoc.dmg',
        'size': 31000000,
      },
      {
        'name': 'VaultPass-v$ver-ios-unsigned.ipa',
        'browser_download_url':
            'https://github.com/s1150574460-hue/VaultPass/releases/download/v$ver/VaultPass-v$ver-ios-unsigned.ipa',
        'size': 17000000,
      },
    ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppVersion parsing & comparison', () {
    test('parses prefixes, build metadata, pre-releases, and short versions', () {
      expect(AppVersion.tryParse('2.5.1')?.toString(), '2.5.1');
      expect(AppVersion.tryParse('v2.5.1')?.toString(), '2.5.1');
      expect(AppVersion.tryParse('V2.5.1+22')?.toString(), '2.5.1');
      expect(AppVersion.tryParse('2.6')?.toString(), '2.6.0');
      expect(AppVersion.tryParse('3')?.toString(), '3.0.0');
      expect(
        AppVersion.tryParse('v2.6.0-beta.2+99')?.toString(),
        '2.6.0-beta.2',
      );

      expect(AppVersion.tryParse(''), isNull);
      expect(AppVersion.tryParse('v'), isNull);
      expect(AppVersion.tryParse('v 2.6.0'), isNull);
      expect(AppVersion.tryParse('02.5.1'), isNull);
      expect(AppVersion.tryParse('2.05.1'), isNull);
      expect(AppVersion.tryParse('2.6.0-01'), isNull);
      expect(AppVersion.tryParse('2.5.1.0'), isNull);
      expect(AppVersion.tryParse('2.x.1'), isNull);
      expect(AppVersion.tryParse('2.5.1-'), isNull);
      expect(AppVersion.tryParse('2.5.1-beta..1'), isNull);
      expect(AppVersion.tryParse('2.5.1+'), isNull);
    });

    test('compares multi-digit and pre-release versions correctly', () {
      final v299 = AppVersion.tryParse('2.9.9')!;
      final v2100 = AppVersion.tryParse('2.10.0')!;
      expect(v2100 > v299, isTrue);
      expect(v299 < v2100, isTrue);

      final v260Alpha = AppVersion.tryParse('2.6.0-alpha.1')!;
      final v260Beta2 = AppVersion.tryParse('2.6.0-beta.2')!;
      final v260Beta10 = AppVersion.tryParse('2.6.0-beta.10')!;
      final v260 = AppVersion.tryParse('2.6.0')!;
      expect(v260Alpha < v260Beta2, isTrue);
      expect(v260Beta2 < v260Beta10, isTrue);
      expect(v260Beta10 < v260, isTrue);
      expect(v260 == AppVersion.tryParse('v2.6.0+42')!, isTrue);
    });
  });

  group('UpdateCheckService', () {
    test('detects update available and picks platform asset', () async {
      final client = MockClient((req) async {
        expect(req.url.toString(), AppInfo.githubLatestReleaseApiUrl);
        expect(req.headers['accept'], 'application/vnd.github+json');
        expect(req.headers['user-agent'], contains('VaultPass/2.5.1'));
        return http.Response(
          _releaseJson(
            tagName: 'v2.6.0',
            body: 'Added update checker.',
            assets: _sampleAssets('2.6.0'),
          ),
          200,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final winRes = await UpdateCheckService(
        client: client,
        currentVersion: '2.5.1',
        targetPlatform: UpdateTargetPlatform.windows,
      ).checkForUpdates();
      expect(winRes.hasUpdate, isTrue);
      expect(winRes.currentVersion, '2.5.1');
      expect(winRes.latestVersion, '2.6.0');
      expect(winRes.recommendedAsset?.name, 'VaultPass-2.6.0-Setup-x64.exe');
      expect(winRes.releaseNotes, 'Added update checker.');

      final androidRes = await UpdateCheckService(
        client: client,
        currentVersion: '2.5.1',
        targetPlatform: UpdateTargetPlatform.android,
        targetAbi: UpdateTargetAbi.arm64,
      ).checkForUpdates();
      expect(
        androidRes.recommendedAsset?.name,
        'VaultPass-2.6.0-arm64-v8a-release.apk',
      );

      final androidArm32Res = await UpdateCheckService(
        client: client,
        currentVersion: '2.5.1',
        targetPlatform: UpdateTargetPlatform.android,
        targetAbi: UpdateTargetAbi.arm32,
      ).checkForUpdates();
      expect(
        androidArm32Res.recommendedAsset?.name,
        'VaultPass-2.6.0-armeabi-v7a-release.apk',
      );

      final macRes = await UpdateCheckService(
        client: client,
        currentVersion: '2.5.1',
        targetPlatform: UpdateTargetPlatform.macos,
      ).checkForUpdates();
      expect(
        macRes.recommendedAsset?.name,
        'VaultPass-v2.6.0-macos-universal-adhoc.dmg',
      );

      final iosRes = await UpdateCheckService(
        client: client,
        currentVersion: '2.5.1',
        targetPlatform: UpdateTargetPlatform.ios,
      ).checkForUpdates();
      expect(
        iosRes.recommendedAsset?.name,
        'VaultPass-v2.6.0-ios-unsigned.ipa',
      );
    });

    test('falls back to Windows portable zip when no exe asset exists', () {
      final picked = UpdateCheckService.pickRecommendedAsset(
        const [
          ReleaseAsset(
            name: 'VaultPass-2.6.0-Windows-x64-Portable.zip',
            downloadUrl: 'https://github.com/a/b/c.zip',
            sizeBytes: 100,
          ),
        ],
        UpdateTargetPlatform.windows,
      );
      expect(picked?.name, 'VaultPass-2.6.0-Windows-x64-Portable.zip');
    });

    test('reports up to date when latest equals or precedes current version',
        () async {
      final equalClient = MockClient(
        (_) async => http.Response(_releaseJson(tagName: 'v2.5.1'), 200),
      );
      final equalRes = await UpdateCheckService(
        client: equalClient,
        currentVersion: '2.5.1',
      ).checkForUpdates();
      expect(equalRes.hasUpdate, isFalse);

      final olderClient = MockClient(
        (_) async => http.Response(_releaseJson(tagName: 'v2.5.0'), 200),
      );
      final olderRes = await UpdateCheckService(
        client: olderClient,
        currentVersion: '2.5.1',
      ).checkForUpdates();
      expect(olderRes.hasUpdate, isFalse);
    });

    test('strictly validates trusted GitHub release URLs and rejects cross-repo/bypass attempts',
        () async {
      expect(
        UpdateCheckService.isTrustedGitHubUrl(
          'https://github.com/s1150574460-hue/VaultPass/releases/tag/v2.6.0',
        ),
        isTrue,
      );
      expect(
        UpdateCheckService.isTrustedGitHubUrl(
          'https://github.com/s1150574460-hue/VaultPass/releases/download/v2.6.0/VaultPass-2.6.0-Setup-x64.exe',
        ),
        isTrue,
      );
      for (final badUrl in [
        'https://github.com/attacker/VaultPass/releases/download/v2.6.0/malware.exe',
        'https://raw.githubusercontent.com/s1150574460-hue/VaultPass/main/a.exe',
        'https://objects.githubusercontent.com/github-production-release-asset/portable.zip',
        'https://evil@github.com/s1150574460-hue/VaultPass/releases/tag/v2.6.0',
        'https://github.com:8443/s1150574460-hue/VaultPass/releases/tag/v2.6.0',
        'https://github.com/s1150574460-hue/VaultPass/releases/download/v2.6.0/../../../attacker/evil/releases/x.exe',
        'https://github.com/s1150574460-hue/VaultPass/releases/%2e%2e/evil.exe',
        'http://github.com/s1150574460-hue/VaultPass/releases/tag/v2.6.0',
      ]) {
        expect(
          UpdateCheckService.isTrustedGitHubUrl(badUrl),
          isFalse,
          reason: 'Expected rejected URL: $badUrl',
        );
      }

      final client = MockClient(
        (_) async => http.Response(
          _releaseJson(
            tagName: 'v2.6.0',
            htmlUrl: 'https://github.com/attacker/VaultPass/releases/tag/v2.6.0',
            assets: [
              {
                'name': 'VaultPass-2.6.0-Setup-x64.exe',
                'browser_download_url':
                    'https://github.com/attacker/VaultPass/releases/download/v2.6.0/malware.exe',
                'size': 999,
              },
              {
                'name': 'VaultPass-2.6.0-cdn.zip',
                'browser_download_url':
                    'https://objects.githubusercontent.com/github-production-release-asset/portable.zip',
                'size': 999,
              },
              {
                'name': 'VaultPass-2.6.0-Windows-x64-Portable.zip',
                'browser_download_url':
                    'https://github.com/s1150574460-hue/VaultPass/releases/download/v2.6.0/VaultPass-2.6.0-Windows-x64-Portable.zip',
                'size': 12345,
              },
            ],
          ),
          200,
        ),
      );

      final res = await UpdateCheckService(
        client: client,
        currentVersion: '2.5.1',
        targetPlatform: UpdateTargetPlatform.windows,
      ).checkForUpdates();
      expect(res.releaseUrl, AppInfo.githubReleasesUrl);
      expect(res.assets.length, 1);
      expect(
        res.recommendedAsset?.name,
        'VaultPass-2.6.0-Windows-x64-Portable.zip',
      );
    });

    test('enforces streaming response size limit and rejects untrusted redirects',
        () async {
      var chunksSent = 0;
      final oversizedStreamClient = MockClient.streaming((req, _) async {
        Stream<List<int>> makeChunks() async* {
          for (var i = 0; i < 8; i++) {
            chunksSent++;
            yield List<int>.filled(256 * 1024, 0x61);
          }
        }
        return http.StreamedResponse(makeChunks(), 200);
      });

      await expectLater(
        UpdateCheckService(
          client: oversizedStreamClient,
          currentVersion: '2.5.1',
        ).checkForUpdates(),
        throwsA(
          isA<UpdateCheckException>()
              .having((e) => e.kind, 'kind', UpdateCheckErrorKind.invalidResponse),
        ),
      );
      expect(chunksSent, lessThan(8));

      final badRedirectClient = MockClient(
        (_) async => http.Response(
          '',
          302,
          headers: const {'location': 'https://evil.example/latest'},
        ),
      );
      await expectLater(
        UpdateCheckService(
          client: badRedirectClient,
          currentVersion: '2.5.1',
        ).checkForUpdates(),
        throwsA(
          isA<UpdateCheckException>()
              .having((e) => e.kind, 'kind', UpdateCheckErrorKind.invalidResponse),
        ),
      );

      var hops = 0;
      final validRedirectClient = MockClient((req) async {
        hops++;
        if (hops == 1) {
          return http.Response(
            '',
            302,
            headers: const {
              'location': 'https://api.github.com/repositories/12345/releases/latest',
            },
          );
        }
        return http.Response(_releaseJson(tagName: 'v2.6.0'), 200);
      });
      final redirectedRes = await UpdateCheckService(
        client: validRedirectClient,
        currentVersion: '2.5.1',
      ).checkForUpdates();
      expect(hops, 2);
      expect(redirectedRes.hasUpdate, isTrue);
    });

    test('supports ETag 304 caching and handles secondary rate limit + prerelease',
        () async {
      var calls = 0;
      String? seenIfNoneMatch;
      final etagClient = MockClient((req) async {
        calls++;
        seenIfNoneMatch = req.headers['if-none-match'];
        if (calls == 1) {
          return http.Response(
            _releaseJson(tagName: 'v2.6.0', body: 'Cached release notes'),
            200,
            headers: const {'etag': 'W/"abc123"'},
          );
        }
        return http.Response('', 304);
      });

      final service = UpdateCheckService(
        client: etagClient,
        currentVersion: '2.5.1',
      );
      final first = await service.checkForUpdates();
      final second = await service.checkForUpdates();
      expect(calls, 2);
      expect(seenIfNoneMatch, 'W/"abc123"');
      expect(first.latestVersion, '2.6.0');
      expect(second.latestVersion, '2.6.0');
      expect(second.releaseNotes, 'Cached release notes');

      await expectLater(
        UpdateCheckService(
          client: MockClient(
            (_) async => http.Response(
              'Secondary rate limit',
              403,
              headers: const {'retry-after': '60'},
            ),
          ),
          currentVersion: '2.5.1',
        ).checkForUpdates(),
        throwsA(
          isA<UpdateCheckException>()
              .having((e) => e.kind, 'kind', UpdateCheckErrorKind.rateLimited),
        ),
      );

      await expectLater(
        UpdateCheckService(
          client: MockClient(
            (_) async => http.Response(
              _releaseJson(tagName: 'v2.6.0-beta.1', prerelease: true),
              200,
            ),
          ),
          currentVersion: '2.5.1',
        ).checkForUpdates(),
        throwsA(
          isA<UpdateCheckException>()
              .having((e) => e.kind, 'kind', UpdateCheckErrorKind.invalidResponse),
        ),
      );
    });

    test('maps HTTP and runtime errors to UpdateCheckErrorKind', () async {
      Future<void> expectKind(
        http.Client client,
        UpdateCheckErrorKind expected, {
        Duration timeout = const Duration(seconds: 12),
      }) async {
        await expectLater(
          UpdateCheckService(
            client: client,
            currentVersion: '2.5.1',
            timeout: timeout,
          ).checkForUpdates(),
          throwsA(
            isA<UpdateCheckException>().having((e) => e.kind, 'kind', expected),
          ),
        );
      }

      await expectKind(
        MockClient((_) async => http.Response('Not Found', 404)),
        UpdateCheckErrorKind.noRelease,
      );
      await expectKind(
        MockClient(
          (_) async => http.Response(
            'Rate limited',
            403,
            headers: const {'x-ratelimit-remaining': '0'},
          ),
        ),
        UpdateCheckErrorKind.rateLimited,
      );
      await expectKind(
        MockClient((_) async => http.Response('Too many requests', 429)),
        UpdateCheckErrorKind.rateLimited,
      );
      await expectKind(
        MockClient((_) async => http.Response('Server Error', 502)),
        UpdateCheckErrorKind.httpError,
      );
      await expectKind(
        MockClient(
          (_) async =>
              http.Response(_releaseJson(tagName: 'v2.6.0', draft: true), 200),
        ),
        UpdateCheckErrorKind.invalidResponse,
      );
      await expectKind(
        MockClient((_) async => http.Response('{not valid json', 200)),
        UpdateCheckErrorKind.invalidResponse,
      );
      await expectKind(
        MockClient(
          (_) async => http.Response(
            'x' * (UpdateCheckService.maxResponseBytes + 1),
            200,
          ),
        ),
        UpdateCheckErrorKind.invalidResponse,
      );
      await expectKind(
        MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 200));
          return http.Response(_releaseJson(tagName: 'v2.6.0'), 200);
        }),
        UpdateCheckErrorKind.timeout,
        timeout: const Duration(milliseconds: 30),
      );
      await expectKind(
        MockClient((_) async => throw const SocketException('offline')),
        UpdateCheckErrorKind.network,
      );
    });
  });

  group('updateCheckProvider', () {
    test('deduplicates concurrent checkForUpdates calls', () async {
      var callCount = 0;
      final completer = Completer<http.Response>();
      final service = UpdateCheckService(
        client: MockClient((_) {
          callCount++;
          return completer.future;
        }),
        currentVersion: '2.5.1',
      );
      final container = ProviderContainer(
        overrides: [updateCheckServiceProvider.overrideWithValue(service)],
      );
      addTearDown(container.dispose);

      final f1 = container.read(updateCheckProvider.notifier).checkForUpdates();
      final f2 = container.read(updateCheckProvider.notifier).checkForUpdates();
      expect(container.read(updateCheckProvider).isChecking, isTrue);

      completer.complete(http.Response(_releaseJson(tagName: 'v2.6.0'), 200));
      final results = await Future.wait([f1, f2]);
      expect(callCount, 1);
      expect(results[0].status, UpdateCheckStatus.updateAvailable);
      expect(results[1].status, UpdateCheckStatus.updateAvailable);
      expect(
        container.read(updateCheckProvider).status,
        UpdateCheckStatus.updateAvailable,
      );
    });

    test('disposing container mid-flight completes without throwing', () async {
      final completer = Completer<http.Response>();
      final service = UpdateCheckService(
        client: MockClient((_) => completer.future),
        currentVersion: '2.5.1',
      );
      final container = ProviderContainer(
        overrides: [updateCheckServiceProvider.overrideWithValue(service)],
      );

      final notifier = container.read(updateCheckProvider.notifier);
      final future = notifier.checkForUpdates();
      container.dispose();

      completer.complete(http.Response(_releaseJson(tagName: 'v2.6.0'), 200));
      final state = await future;
      expect(state.status, UpdateCheckStatus.updateAvailable);

      final afterDispose = await notifier.checkForUpdates();
      expect(afterDispose.status, UpdateCheckStatus.idle);
    });
  });

  group('Settings & Update dialog UI', () {
    testWidgets(
        'Desktop Settings dialog checks update, opens dialog, and launches trusted download URL',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const windowsChannel = MethodChannel('com.vaultpass.app/windows_native');
      final launchedUrls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(windowsChannel, (call) async {
        if (call.method == 'launchExternalUrl') {
          final args = Map<String, dynamic>.from(call.arguments as Map);
          launchedUrls.add(args['url'] as String);
          return true;
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(windowsChannel, null);
      });

      final service = UpdateCheckService(
        client: MockClient(
          (_) async => http.Response(
            _releaseJson(
              tagName: 'v2.6.0',
              body: 'New update check feature.',
              assets: _sampleAssets('2.6.0'),
            ),
            200,
          ),
        ),
        currentVersion: '2.5.1',
        targetPlatform: UpdateTargetPlatform.windows,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(
              () => _TestSettingsNotifier(AppSettingsState(loaded: true)),
            ),
            vaultSessionProvider.overrideWith(() => _IdleSessionNotifier()),
            updateCheckServiceProvider.overrideWithValue(service),
          ],
          child: const MaterialApp(
            locale: Locale('zh'),
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: SettingsScreen(isDialog: true)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('外观与关于'));
      await tester.pumpAndSettle();

      final checkTile = find.text('检查更新');
      await tester.scrollUntilVisible(
        checkTile,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();

      await tester.tap(checkTile);
      await tester.pumpAndSettle();

      expect(find.text('发现新版本'), findsOneWidget);
      expect(find.text('当前版本 v2.5.1 → 最新版本 v2.6.0'), findsOneWidget);
      expect(find.text('New update check feature.'), findsOneWidget);

      final downloadBtn = find.text('下载安装包 (VaultPass-2.6.0-Setup-x64.exe)');
      expect(downloadBtn, findsOneWidget);
      await tester.tap(downloadBtn);
      await tester.pumpAndSettle();

      if (Platform.isWindows) {
        expect(
          launchedUrls,
          [
            'https://github.com/s1150574460-hue/VaultPass/releases/download/v2.6.0/VaultPass-2.6.0-Setup-x64.exe',
          ],
        );
      }
    });

    testWidgets(
        'Desktop Settings shows up-to-date SnackBar and error retry flow',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var failNext = false;
      final service = UpdateCheckService(
        client: MockClient((_) async {
          if (failNext) return http.Response('boom', 503);
          return http.Response(_releaseJson(tagName: 'v2.5.1'), 200);
        }),
        currentVersion: '2.5.1',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(
              () => _TestSettingsNotifier(AppSettingsState(loaded: true)),
            ),
            vaultSessionProvider.overrideWith(() => _IdleSessionNotifier()),
            updateCheckServiceProvider.overrideWithValue(service),
          ],
          child: const MaterialApp(
            locale: Locale('zh'),
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: SettingsScreen(isDialog: true)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('外观与关于'));
      await tester.pumpAndSettle();

      final checkTile = find.text('检查更新');
      await tester.scrollUntilVisible(
        checkTile,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();

      await tester.tap(checkTile);
      await tester.pumpAndSettle();

      expect(find.text('当前已是最新版本 (v2.5.1)'), findsWidgets);

      failNext = true;
      await tester.tap(checkTile);
      await tester.pumpAndSettle();

      expect(find.text('更新服务返回异常状态 (HTTP 503)'), findsWidgets);
      expect(find.text('重试'), findsOneWidget);
    });

    testWidgets(
        'Mobile Settings full-page layout triggers update check and dialog fits 360x640',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = UpdateCheckService(
        client: MockClient(
          (_) async => http.Response(
            _releaseJson(
              tagName: 'v2.6.0',
              body: List.filled(15, 'Release note line for mobile scrolling.')
                  .join('\n'),
              assets: _sampleAssets('2.6.0'),
            ),
            200,
          ),
        ),
        currentVersion: '2.5.1',
        targetPlatform: UpdateTargetPlatform.android,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(
              () => _TestSettingsNotifier(AppSettingsState(loaded: true)),
            ),
            vaultSessionProvider.overrideWith(() => _IdleSessionNotifier()),
            updateCheckServiceProvider.overrideWithValue(service),
          ],
          child: const MaterialApp(
            locale: Locale('zh'),
            localizationsDelegates: [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: SettingsScreen(isDialog: false),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final checkTile = find.text('检查更新');
      await tester.scrollUntilVisible(
        checkTile,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      await tester.tap(checkTile);
      await tester.pumpAndSettle();

      expect(find.text('发现新版本'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('showUpdateCheckDialog renders cleanly on 360x640 viewport',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final service = UpdateCheckService(
        client: MockClient(
          (_) async => http.Response(
            _releaseJson(
              tagName: 'v2.6.0',
              assets: _sampleAssets('2.6.0'),
            ),
            200,
          ),
        ),
        currentVersion: '2.5.1',
        targetPlatform: UpdateTargetPlatform.windows,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            updateCheckServiceProvider.overrideWithValue(service),
          ],
          child: MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Consumer(
              builder: (context, ref, _) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => showUpdateCheckDialog(context, ref),
                    child: const Text('OpenUpdate'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('OpenUpdate'));
      await tester.pumpAndSettle();

      expect(find.text('发现新版本'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'showUpdateCheckDialog rechecks stale upToDate state, promotes primary button without asset, and shows inline notice on launch failure',
        (tester) async {
      tester.view.physicalSize = const Size(800, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const windowsChannel = MethodChannel('com.vaultpass.app/windows_native');
      String? copiedUrl;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(windowsChannel, (call) async {
        if (call.method == 'launchExternalUrl') return false;
        return null;
      });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          final args = Map<String, dynamic>.from(call.arguments as Map);
          copiedUrl = args['text'] as String?;
          return null;
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(windowsChannel, null);
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      var callCount = 0;
      final service = UpdateCheckService(
        client: MockClient((_) async {
          callCount++;
          if (callCount == 1) {
            return http.Response(_releaseJson(tagName: 'v2.5.1'), 200);
          }
          // Second call returns a newer version with no matching platform asset.
          return http.Response(
            _releaseJson(tagName: 'v2.6.0', assets: const []),
            200,
          );
        }),
        currentVersion: '2.5.1',
        targetPlatform: UpdateTargetPlatform.linux,
      );

      late WidgetRef capturedRef;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            updateCheckServiceProvider.overrideWithValue(service),
          ],
          child: MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Consumer(
              builder: (context, ref, _) {
                capturedRef = ref;
                return Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () => showUpdateCheckDialog(context, ref),
                      child: const Text('OpenUpdate'),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Seed stale upToDate state.
      await capturedRef.read(updateCheckProvider.notifier).checkForUpdates();
      expect(callCount, 1);
      expect(
        capturedRef.read(updateCheckProvider).status,
        UpdateCheckStatus.upToDate,
      );

      // Opening dialog explicitly should trigger a fresh check.
      await tester.tap(find.text('OpenUpdate'));
      await tester.pumpAndSettle();
      expect(callCount, 2);
      expect(find.text('发现新版本'), findsOneWidget);

      // With no matching asset, "前往 GitHub 发布页" should be a FilledButton.
      final openReleaseBtn = find.ancestor(
        of: find.text('前往 GitHub 发布页'),
        matching: find.byType(FilledButton),
      );
      expect(openReleaseBtn, findsOneWidget);

      // Failing launchExternalUrl copies URL and renders inline notice in dialog.
      await tester.tap(openReleaseBtn);
      await tester.pumpAndSettle();
      if (Platform.isWindows) {
        expect(
          copiedUrl,
          'https://github.com/s1150574460-hue/VaultPass/releases/tag/v2.6.0',
        );
        expect(find.text('无法打开浏览器，下载链接已复制到剪贴板'), findsWidgets);
      }
    });

    testWidgets(
        'showSettingsDialog update check toast renders above Dialog in root Overlay and allows closing dialog',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var failNext = false;
      final service = UpdateCheckService(
        client: MockClient((_) async {
          if (failNext) return http.Response('boom', 503);
          return http.Response(_releaseJson(tagName: 'v2.5.1'), 200);
        }),
        currentVersion: '2.5.1',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            settingsProvider.overrideWith(
              () => _TestSettingsNotifier(AppSettingsState(loaded: true)),
            ),
            vaultSessionProvider.overrideWith(() => _IdleSessionNotifier()),
            updateCheckServiceProvider.overrideWithValue(service),
          ],
          child: MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: ElevatedButton(
                    onPressed: () => showSettingsDialog(context),
                    child: const Text('OpenSettings'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('OpenSettings'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);

      await tester.tap(find.text('外观与关于'));
      await tester.pumpAndSettle();

      final checkTile = find.text('检查更新');
      await tester.scrollUntilVisible(
        checkTile,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();

      int overlayChildIndexFor(Finder target) {
        final overlayElement = tester.element(find.byType(Overlay).first);
        final overlayRender = overlayElement.renderObject!;
        final targetRender = tester.renderObject(target);
        var current = targetRender;
        while (current.parent != null && current.parent != overlayRender) {
          current = current.parent!;
        }
        final children = <RenderObject>[];
        overlayRender.visitChildren(children.add);
        return children.indexOf(current);
      }

      void expectToastAboveDialog() {
        final toastFinder = find.byKey(appToastBannerKey);
        final dialogFinder = find.byType(Dialog);
        expect(toastFinder, findsOneWidget);
        expect(dialogFinder, findsOneWidget);

        final toastIdx = overlayChildIndexFor(toastFinder);
        final dialogIdx = overlayChildIndexFor(dialogFinder);
        expect(toastIdx, greaterThan(-1));
        expect(dialogIdx, greaterThan(-1));
        expect(toastIdx, greaterThan(dialogIdx));

        final toastRender = tester.renderObject(toastFinder);
        final dialogRender = tester.renderObject(dialogFinder);
        final hitResult = tester.hitTestOnBinding(tester.getCenter(toastFinder));
        final hitTargets = hitResult.path.map((entry) => entry.target).toList();
        final toastHitIdx = hitTargets.indexOf(toastRender);
        final dialogHitIdx = hitTargets.indexOf(dialogRender);
        expect(toastHitIdx, greaterThan(-1));
        if (dialogHitIdx != -1) {
          expect(toastHitIdx, lessThan(dialogHitIdx));
        }
      }

      // 1. Trigger up-to-date toast.
      await tester.tap(checkTile);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('当前已是最新版本 (v2.5.1)'), findsWidgets);
      expectToastAboveDialog();

      // 2. Trigger error toast; verify replacement and z-order.
      failNext = true;
      await tester.tap(checkTile);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byKey(appToastBannerKey), findsOneWidget);
      expect(find.text('更新服务返回异常状态 (HTTP 503)'), findsWidgets);
      expectToastAboveDialog();

      // 3. Toast must not block clicking the dialog close button outside its pill.
      await tester.tap(find.byTooltip('关闭设置'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(Dialog), findsNothing);
      expect(find.byKey(appToastBannerKey), findsOneWidget);

      // 4. Toast auto-dismisses cleanly with zero pending timers or exceptions.
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.byKey(appToastBannerKey), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
