import 'package:agora/services/update_service.dart';
import 'package:flutter_test/flutter_test.dart';

ReleaseCandidate _c(UpdateSource s, String v, [String url = 'u']) =>
    ReleaseCandidate(
      source: s,
      version: v,
      changelog: '',
      downloadUrl: '$url-$v-${s.name}',
      fileSize: 100,
    );

void main() {
  group('compareVersions', () {
    test('semver', () {
      expect(compareVersions('1.0.10', '1.0.9'), greaterThan(0));
      expect(compareVersions('1.0.9', '1.0.10'), lessThan(0));
      expect(compareVersions('v1.0.10', '1.0.10'), 0);
      expect(compareVersions('1.1', '1.0.99'), greaterThan(0));
    });
    test('build number', () {
      expect(compareVersions('1.0.10+111', '1.0.10+110'), greaterThan(0));
      expect(compareVersions('1.0.10+110b', '1.0.10+110'), 0);
      expect(compareVersions('1.0.10+1', '1.0.10'), greaterThan(0));
    });
  });

  group('resolveDownloadUrl', () {
    const base = 'https://agora.byteflow.asia';
    test('relative', () {
      expect(
        resolveDownloadUrl(base, '/api/app/releases/android/1.0.10/agora.apk'),
        'https://agora.byteflow.asia/api/app/releases/android/1.0.10/agora.apk',
      );
      expect(resolveDownloadUrl('$base/', 'x.apk'), '$base/x.apk');
    });
    test('absolute kept', () {
      expect(resolveDownloadUrl(base, 'https://cdn.x/a.apk'), 'https://cdn.x/a.apk');
    });
  });

  group('parse', () {
    test('backend 200', () {
      final r = parseBackendRelease({
        'success': true,
        'version': '1.0.10',
        'notes': '说明',
        'size': 91168634,
        'url': '/api/app/releases/android/1.0.10/agora.apk',
        'released_at': '2026-12-01T00:00:00Z',
      }, 'https://agora.byteflow.asia')!;
      expect(r.source, UpdateSource.backend);
      expect(r.changelog, '说明');
      expect(r.fileSize, 91168634);
      expect(r.downloadUrl, startsWith('https://agora.byteflow.asia/api/'));
    });
    test('backend 404', () {
      expect(
        parseBackendRelease({'success': false, 'reason': 'no_release'}, 'https://a'),
        isNull,
      );
    });
    test('github without apk', () {
      expect(parseGithubRelease({'tag_name': 'v1.0.10', 'assets': []}), isNull);
    });
    test('github with apk', () {
      final r = parseGithubRelease({
        'tag_name': 'v1.0.10',
        'assets': [
          {'name': 'a.ipa', 'browser_download_url': 'x'},
          {'name': 'a.apk', 'browser_download_url': 'https://gh/a.apk', 'size': 5},
        ],
      })!;
      expect(r.version, '1.0.10');
      expect(r.downloadUrl, 'https://gh/a.apk');
    });
  });

  group('selectRelease', () {
    test('none', () => expect(selectRelease(null, null), isNull));
    test('only backend', () {
      final s = selectRelease(null, _c(UpdateSource.backend, '1.0.10'))!;
      expect(s.primary.source, UpdateSource.backend);
      expect(s.fallbackDownloadUrl, isNull);
    });
    test('same version prefers github with fallback', () {
      final b = _c(UpdateSource.backend, '1.0.10');
      final s = selectRelease(_c(UpdateSource.github, '1.0.10'), b)!;
      expect(s.primary.source, UpdateSource.github);
      expect(s.fallbackDownloadUrl, b.downloadUrl);
    });
    test('backend newer wins', () {
      final s = selectRelease(
        _c(UpdateSource.github, '1.0.9'),
        _c(UpdateSource.backend, '1.0.10'),
      )!;
      expect(s.primary.source, UpdateSource.backend);
      expect(s.fallbackDownloadUrl, isNull);
    });
    test('github newer, no fallback of older pkg', () {
      final s = selectRelease(
        _c(UpdateSource.github, '1.0.11'),
        _c(UpdateSource.backend, '1.0.10'),
      )!;
      expect(s.primary.source, UpdateSource.github);
      expect(s.fallbackDownloadUrl, isNull);
    });
  });

  group('fallback decision', () {
    test('retryable errors', () {
      for (final e in [
        DownloadError.networkError,
        DownloadError.timeout,
        DownloadError.serverError,
        DownloadError.sizeMismatch,
      ]) {
        expect(shouldTryNextSource(e), isTrue, reason: '$e');
      }
      for (final e in [
        DownloadError.cancelled,
        DownloadError.storageError,
        DownloadError.writeError,
        DownloadError.directoryError,
      ]) {
        expect(shouldTryNextSource(e), isFalse, reason: '$e');
      }
    });
    test('size check 1%', () {
      expect(isSizeAcceptable(1000, 1000), isTrue);
      expect(isSizeAcceptable(995, 1000), isTrue);
      expect(isSizeAcceptable(980, 1000), isFalse);
      expect(isSizeAcceptable(0, 1000), isFalse);
      expect(isSizeAcceptable(10, 0), isTrue);
    });
    test('attempt order and dedupe', () {
      final list = buildDownloadAttempts(
        primary: const DownloadAttempt('gh', 'GitHub'),
        fallback: const DownloadAttempt('be', '自有服务器'),
        mirrors: const [
          DownloadAttempt('gh', 'GitHub (源站)'),
          DownloadAttempt('proxy', 'GitHub Proxy'),
        ],
      );
      expect(list.map((a) => a.url), ['gh', 'be', 'proxy']);
    });
  });
}
