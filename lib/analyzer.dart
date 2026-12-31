import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import 'models.dart';
import 'platform.dart';

class AnalyzeException implements Exception {
  final String message;
  AnalyzeException(this.message);
  @override
  String toString() => message;
}

class MediaAnalyzer {
  final YoutubeExplode _yt = YoutubeExplode();

  Future<MediaInfo> analyze(String rawUrl) async {
    final url = rawUrl.trim();
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      throw AnalyzeException('الرابط غير صالح');
    }
    final site = detectSite(url);
    if (site == Site.youtube) return _analyzeYouTube(url);
    return _analyzeGeneric(url, site);
  }

  Future<MediaInfo> _analyzeYouTube(String url) async {
    try {
      final video = await _yt.videos.get(url);
      final manifest = await _yt.videos.streamsClient.getManifest(url);

      final opts = <MediaOption>[];
      final muxed = manifest.muxed.toList()
        ..sort((a, b) => _qualityRank(b.videoQuality.name).compareTo(_qualityRank(a.videoQuality.name)));
      for (final s in muxed) {
        opts.add(MediaOption(
          id: 'v-${s.videoQuality.name}-${s.container.name}-${opts.length}',
          label: _prettyQuality(s.videoQuality.name),
          container: s.container.name,
          kind: 0,
          sizeBytes: s.size.totalBytes,
          bitrate: null,
          url: s.url.toString(),
          raw: s,
        ));
      }
      final aud = manifest.audioOnly.toList()
        ..sort((a, b) => b.bitrate.bitsPerSecond.compareTo(a.bitrate.bitsPerSecond));
      for (final s in aud) {
        final kbps = (s.bitrate.bitsPerSecond / 1000).round();
        opts.add(MediaOption(
          id: 'a-$kbps-${opts.length}',
          label: '$kbps kbps',
          container: s.container.name,
          kind: 1,
          sizeBytes: s.size.totalBytes,
          bitrate: s.bitrate.bitsPerSecond,
          url: s.url.toString(),
          raw: s,
        ));
      }
      opts.add(MediaOption(
        id: 'img-thumb',
        label: 'صورة مصغّرة',
        container: 'jpg',
        kind: 2,
        sizeBytes: null,
        url: video.thumbnails.maxResUrl,
      ));

      return MediaInfo(
        sourceUrl: url,
        platform: 'YouTube',
        title: video.title,
        thumbnailUrl: video.thumbnails.highResUrl,
        duration: video.duration,
        author: video.author,
        options: opts,
      );
    } on AnalyzeException {
      rethrow;
    } catch (e) {
      throw AnalyzeException('تعذر تحليل رابط يوتيوب: $e');
    }
  }

  int _qualityRank(String q) {
    final s = q.toLowerCase();
    if (s.contains('2160') || s.contains('4k')) return 9;
    if (s.contains('1440')) return 8;
    if (s.contains('1080')) return 7;
    if (s.contains('720')) return 6;
    if (s.contains('480')) return 5;
    if (s.contains('360')) return 4;
    if (s.contains('240')) return 3;
    if (s.contains('144')) return 2;
    return 1;
  }

  String _prettyQuality(String q) {
    final s = q.toLowerCase();
    final m = RegExp(r'(\d{3,4})').firstMatch(s);
    final digits = m?.group(1) ?? s;
    return '${digits}p';
  }

  Future<MediaInfo> _analyzeGeneric(String url, Site site) async {
    final name = siteName(site);
    String? html;
    String? contentType;
    int? contentLength;

    try {
      final head = await http
          .head(Uri.parse(url), headers: {'User-Agent': 'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36'})
          .timeout(const Duration(seconds: 15));
      contentType = head.headers['content-type'];
      contentLength = int.tryParse(head.headers['content-length'] ?? '');
    } catch (_) {}

    final isDirect = site == Site.direct ||
        (contentType != null &&
            (contentType.startsWith('video/') || contentType.startsWith('audio/') || contentType.startsWith('image/')));

    if (isDirect) {
      final kind = contentType != null && contentType.startsWith('audio/')
          ? 1
          : contentType != null && contentType.startsWith('image/')
              ? 2
              : 0;
      final ext = _extFromUrl(url, contentType);
      return MediaInfo(
        sourceUrl: url,
        platform: name,
        title: Uri.decodeFull(url.split('/').last.split('?').first),
        thumbnailUrl: kind == 2 ? url : null,
        options: [
          MediaOption(
            id: 'direct',
            label: kind == 1 ? 'الأصلي' : kind == 2 ? 'أعلى دقة' : 'الأصلي',
            container: ext,
            kind: kind,
            sizeBytes: contentLength,
            url: url,
          )
        ],
      );
    }

    try {
      final resp = await http
          .get(Uri.parse(url), headers: {'User-Agent': 'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36'})
          .timeout(const Duration(seconds: 20));
      html = resp.body;
    } catch (e) {
      throw AnalyzeException('تعذر فتح الرابط: $e');
    }

    final meta = <String, String>{};
    for (final m in RegExp(r'<meta\b[^>]*>', caseSensitive: false).allMatches(html)) {
      final tag = m.group(0) ?? '';
      final attrs = <String, String>{};
      for (final a in RegExp(r"""([\w:-]+)\s*=\s*["']([^"']*)["']""").allMatches(tag)) {
        attrs[(a.group(1) ?? '').toLowerCase()] = a.group(2) ?? '';
      }
      final key = (attrs['property'] ?? attrs['name'] ?? '').toLowerCase();
      final val = attrs['content'];
      if (key.isNotEmpty && val != null) meta[key] = val;
    }

    String? title;
    final tm = RegExp(r'<title[^>]*>(.*?)</title>', caseSensitive: false, dotAll: true).firstMatch(html);
    title = _clean(tm?.group(1) ?? '');
    if (title.isEmpty) title = meta['og:title'] ?? meta['twitter:title'] ?? Uri.parse(url).host;
    final thumb = meta['og:image'] ?? meta['twitter:image'];

    final opts = <MediaOption>[];
    final seen = <String>{};

    void addUrl(String? u, int kind) {
      if (u == null || u.isEmpty) return;
      var v = _clean(u);
      if (v.startsWith('//')) v = 'https:$v';
      if (!v.startsWith('http')) {
        try {
          v = Uri.parse(url).resolve(v).toString();
        } catch (_) {
          return;
        }
      }
      if (!seen.add(v)) return;
      final ext = _extFromUrl(v, null);
      opts.add(MediaOption(
        id: 'g-${opts.length}',
        label: kind == 0 ? 'أفضل جودة متاحة' : kind == 1 ? 'صوت' : 'صورة',
        container: ext,
        kind: kind,
        url: v,
      ));
    }

    addUrl(meta['og:video:secure_url'], 0);
    addUrl(meta['og:video:url'], 0);
    addUrl(meta['og:video'], 0);
    addUrl(meta['twitter:player:stream'], 0);
    for (final m in RegExp(r"""<video\b[^>]*\bsrc\s*=\s*["']([^"']+)""", caseSensitive: false).allMatches(html)) {
      addUrl(m.group(1), 0);
    }
    for (final m in RegExp(r"""<source\b[^>]*\bsrc\s*=\s*["']([^"']+)""", caseSensitive: false).allMatches(html)) {
      addUrl(m.group(1), 0);
    }
    addUrl(meta['og:audio:secure_url'], 1);
    addUrl(meta['og:audio'], 1);
    for (final m in RegExp(r"""<audio\b[^>]*\bsrc\s*=\s*["']([^"']+)""", caseSensitive: false).allMatches(html)) {
      addUrl(m.group(1), 1);
    }
    if (thumb != null) addUrl(thumb, 2);

    if (opts.isEmpty) {
      throw AnalyzeException('مش قادر أطلع رابط تنزيل مباشر من الرابط ده');
    }

    return MediaInfo(
      sourceUrl: url,
      platform: name,
      title: title,
      thumbnailUrl: thumb,
      options: opts,
    );
  }

  String _clean(String s) {
    return s
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  String _extFromUrl(String url, String? contentType) {
    final path = Uri.tryParse(url)?.path.toLowerCase() ?? '';
    final m = RegExp(r'\.([a-z0-9]{2,5})$').firstMatch(path);
    if (m != null) {
      final e = m.group(1)!;
      if (['mp4', 'mov', 'webm', 'mkv', 'mp3', 'm4a', 'wav', 'aac', 'ogg', 'jpg', 'jpeg', 'png', 'webp', 'gif'].contains(e)) return e;
    }
    if (contentType != null) {
      if (contentType.contains('mp4')) return 'mp4';
      if (contentType.contains('webm')) return 'webm';
      if (contentType.contains('mpeg')) return 'mp3';
      if (contentType.contains('audio/mp4')) return 'm4a';
      if (contentType.contains('wav')) return 'wav';
      if (contentType.contains('png')) return 'png';
      if (contentType.contains('webp')) return 'webp';
      if (contentType.contains('jpeg') || contentType.contains('jpg')) return 'jpg';
    }
    return 'bin';
  }
}
