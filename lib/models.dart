class MediaOption {
  final String id;
  final String label;
  final String container;
  final int kind; // 0 video, 1 audio, 2 image
  final int? sizeBytes;
  final int? bitrate;
  final String? url;
  final Object? raw;

  const MediaOption({
    required this.id,
    required this.label,
    required this.container,
    required this.kind,
    this.sizeBytes,
    this.bitrate,
    this.url,
    this.raw,
  });
}

class MediaInfo {
  final String sourceUrl;
  final String platform;
  final String title;
  final String? thumbnailUrl;
  final Duration? duration;
  final List<MediaOption> options;
  final String? author;

  const MediaInfo({
    required this.sourceUrl,
    required this.platform,
    required this.title,
    this.thumbnailUrl,
    this.duration,
    required this.options,
    this.author,
  });
}

class HistoryEntry {
  int? id;
  final String url;
  final String platform;
  final String title;
  final String? thumbnail;
  final DateTime createdAt;

  HistoryEntry({
    this.id,
    required this.url,
    required this.platform,
    required this.title,
    this.thumbnail,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, Object?> toMap() => {
        'id': id,
        'url': url,
        'platform': platform,
        'title': title,
        'thumbnail': thumbnail,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory HistoryEntry.fromMap(Map<String, Object?> m) => HistoryEntry(
        id: m['id'] as int?,
        url: m['url'] as String,
        platform: m['platform'] as String,
        title: m['title'] as String,
        thumbnail: m['thumbnail'] as String?,
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
      );
}

class DownloadTask {
  int? id;
  final String url;
  final String title;
  final String platform;
  final String kind; // video / audio / image
  final String quality;
  final String filePath;
  int totalBytes;
  int receivedBytes;
  String status; // queued / downloading / paused / completed / failed / cancelled
  String? error;
  double speed;
  final Object? raw;
  bool pauseRequested = false;

  DownloadTask({
    this.id,
    required this.url,
    required this.title,
    required this.platform,
    required this.kind,
    required this.quality,
    required this.filePath,
    this.totalBytes = 0,
    this.receivedBytes = 0,
    this.status = 'queued',
    this.error,
    this.speed = 0,
    this.raw,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'url': url,
        'title': title,
        'platform': platform,
        'kind': kind,
        'quality': quality,
        'file_path': filePath,
        'total_bytes': totalBytes,
        'received_bytes': receivedBytes,
        'status': status,
        'error': error,
      };

  factory DownloadTask.fromMap(Map<String, Object?> m) => DownloadTask(
        id: m['id'] as int?,
        url: m['url'] as String,
        title: m['title'] as String,
        platform: m['platform'] as String? ?? '',
        kind: m['kind'] as String? ?? 'video',
        quality: m['quality'] as String? ?? '',
        filePath: m['file_path'] as String,
        totalBytes: m['total_bytes'] as int? ?? 0,
        receivedBytes: m['received_bytes'] as int? ?? 0,
        status: m['status'] as String? ?? 'queued',
        error: m['error'] as String?,
      );
}
