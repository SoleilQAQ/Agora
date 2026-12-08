/// 更新源选择相关的纯函数（不依赖网络 / 平台，便于单测）
library;

/// 更新来源
enum UpdateSource { github, backend }

extension UpdateSourceLabel on UpdateSource {
  /// 面向用户的来源名称
  String get label => switch (this) {
    UpdateSource.github => 'GitHub',
    UpdateSource.backend => '自有服务器',
  };
}

/// 单个来源解析出的发布信息
class ReleaseCandidate {
  final UpdateSource source;
  final String version;
  final String changelog;
  final String downloadUrl;
  final int fileSize;
  final DateTime? publishedAt;

  const ReleaseCandidate({
    required this.source,
    required this.version,
    required this.changelog,
    required this.downloadUrl,
    required this.fileSize,
    this.publishedAt,
  });
}

/// 源选择结果
class ReleaseSelection {
  final ReleaseCandidate primary;

  /// 仅当 GitHub 为主源且后端提供同版本包时设置（后端绝对 URL）
  final String? fallbackDownloadUrl;

  const ReleaseSelection(this.primary, {this.fallbackDownloadUrl});
}

/// 比较版本号：a > b 返回正数，相等返回 0，a < b 返回负数。
/// 支持 1.0.6 / v1.0.6 / 1.0.6+106 / 1.0.6+106b。
int compareVersions(String a, String b) {
  final aParts = a.trim().replaceFirst(RegExp(r'^v'), '').split('+');
  final bParts = b.trim().replaceFirst(RegExp(r'^v'), '').split('+');

  List<int> semver(String s) {
    final parts = s.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    while (parts.length < 3) {
      parts.add(0);
    }
    return parts;
  }

  final av = semver(aParts.first);
  final bv = semver(bParts.first);
  for (var i = 0; i < 3; i++) {
    if (av[i] != bv[i]) return av[i].compareTo(bv[i]);
  }

  final aBuild = aParts.length > 1 ? _parseBuildNumber(aParts[1]) : null;
  final bBuild = bParts.length > 1 ? _parseBuildNumber(bParts[1]) : null;
  if (aBuild != null && bBuild != null) return aBuild.compareTo(bBuild);
  // 一方有构建号、另一方没有：有构建号者视为更新（与旧逻辑一致）
  if (aBuild != null) return 1;
  if (bBuild != null) return -1;
  return 0;
}

int _parseBuildNumber(String build) {
  final match = RegExp(r'^(\d+)').firstMatch(build);
  return match == null ? 0 : int.tryParse(match.group(1)!) ?? 0;
}

/// 把后端返回的（可能是相对的）URL 与 base 拼接为绝对 URL
String resolveDownloadUrl(String baseUrl, String url) {
  final parsed = Uri.parse(url.trim());
  if (parsed.hasScheme) return parsed.toString();
  return Uri.parse(baseUrl).resolveUri(parsed).toString();
}

/// 解析 GitHub releases/latest 响应，无 apk 资产时返回 null
ReleaseCandidate? parseGithubRelease(Map<String, dynamic> data) {
  final tagName = data['tag_name'] as String? ?? '';
  final version = tagName.replaceAll(RegExp(r'^v'), '');
  if (version.isEmpty) return null;
  final assets = data['assets'] as List<dynamic>? ?? const [];
  for (final asset in assets) {
    if (asset is! Map) continue;
    final name = asset['name'] as String? ?? '';
    if (!name.endsWith('.apk')) continue;
    final url = asset['browser_download_url'] as String? ?? '';
    if (url.isEmpty) return null;
    final publishedAt = data['published_at'] as String?;
    return ReleaseCandidate(
      source: UpdateSource.github,
      version: version,
      changelog: data['body'] as String? ?? '暂无更新说明',
      downloadUrl: url,
      fileSize: (asset['size'] as num?)?.toInt() ?? 0,
      publishedAt: publishedAt == null ? null : DateTime.tryParse(publishedAt),
    );
  }
  return null;
}

/// 解析后端 /api/app/releases/android/latest 响应，无发布时返回 null
ReleaseCandidate? parseBackendRelease(
  Map<String, dynamic> data,
  String baseUrl,
) {
  if (data['success'] != true) return null;
  final version = (data['version'] as String? ?? '').replaceAll(
    RegExp(r'^v'),
    '',
  );
  final url = data['url'] as String? ?? '';
  if (version.isEmpty || url.isEmpty) return null;
  final notes = (data['notes'] as String? ?? '').trim();
  final releasedAt = data['released_at'] as String?;
  return ReleaseCandidate(
    source: UpdateSource.backend,
    version: version,
    changelog: notes.isEmpty ? '暂无更新说明' : notes,
    downloadUrl: resolveDownloadUrl(baseUrl, url),
    fileSize: (data['size'] as num?)?.toInt() ?? 0,
    publishedAt: releasedAt == null ? null : DateTime.tryParse(releasedAt),
  );
}

/// 两源择优：取版本更高者，同版本优先 GitHub 并以后端包作为下载兜底
ReleaseSelection? selectRelease(
  ReleaseCandidate? github,
  ReleaseCandidate? backend,
) {
  if (github == null && backend == null) return null;
  if (github == null) return ReleaseSelection(backend!);
  if (backend == null) return ReleaseSelection(github);
  final cmp = compareVersions(backend.version, github.version);
  if (cmp > 0) return ReleaseSelection(backend);
  return ReleaseSelection(
    github,
    fallbackDownloadUrl: cmp == 0 ? backend.downloadUrl : null,
  );
}

/// 文件大小校验（1% 误差容限；未知大小时只要求非空）
bool isSizeAcceptable(int actual, int expected) {
  if (actual <= 0) return false;
  if (expected <= 0) return true;
  return (actual - expected).abs() < expected * 0.01;
}

/// 一次下载尝试
class DownloadAttempt {
  final String url;
  final String label;
  const DownloadAttempt(this.url, this.label);
}

/// 下载尝试顺序：主 URL → 后端兜底 → 镜像列表（按 URL 去重）
List<DownloadAttempt> buildDownloadAttempts({
  required DownloadAttempt primary,
  DownloadAttempt? fallback,
  List<DownloadAttempt> mirrors = const [],
}) {
  final seen = <String>{};
  final result = <DownloadAttempt>[];
  for (final a in [primary, ?fallback, ...mirrors]) {
    if (a.url.isEmpty || !seen.add(a.url)) continue;
    result.add(a);
  }
  return result;
}
