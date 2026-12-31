import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart' as yt;

import 'app_state.dart';
import 'models.dart';

class DownloadProvider extends ChangeNotifier {
  DownloadProvider(this.state) {
    _init();
  }

  final AppState state;
  final List<DownloadTask> tasks = [];
  final List<HistoryEntry> history = [];
  final Dio _dio = Dio();
  final yt.YoutubeExplode _youtube = yt.YoutubeExplode();
  final Map<int, CancelToken> _tokens = {};

  Database? _db;
  int _running = 0;
  bool isReady = false;

  Future<void> _init() async {
    try {
      final dbPath = p.join(await getDatabasesPath(), 'media_downloader.db');
      _db = await openDatabase(
        dbPath,
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''CREATE TABLE downloads(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            url TEXT, title TEXT, platform TEXT, kind TEXT, quality TEXT,
            file_path TEXT, total_bytes INTEGER, received_bytes INTEGER,
            status TEXT, error TEXT
          )''');
          await db.execute('''CREATE TABLE history(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            url TEXT, platform TEXT, title TEXT, thumbnail TEXT, created_at INTEGER
          )''');
        },
      );
      final rows = await _db!.query('downloads', where: 'status = ?', whereArgs: ['completed']);
      for (final r in rows) {
        tasks.add(DownloadTask.fromMap(Map<String, Object?>.from(r)));
      }
      final hrows = await _db!.query('history', orderBy: 'created_at DESC', limit: 100);
      for (final r in hrows) {
        history.add(HistoryEntry.fromMap(Map<String, Object?>.from(r)));
      }
    } catch (e) {
      debugPrint('DB init error: $e');
    }
    isReady = true;
    notifyListeners();
  }

  Future<String> _baseDir() async {
    if (state.downloadDir.trim().isNotEmpty) return state.downloadDir.trim();
    try {
      final ext = await getExternalStorageDirectory();
      if (ext != null) return p.join(ext.path, 'MediaDownloaderPro');
    } catch (_) {}
    final docs = await getApplicationDocumentsDirectory();
    return p.join(docs.path, 'MediaDownloaderPro');
  }

  String _sanitize(String s) {
    var v = s.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    if (v.isEmpty) v = 'media';
    if (v.length > 70) v = v.substring(0, 70);
    return v;
  }

  Future<void> enqueue(MediaInfo info, MediaOption option) async {
    final kind = option.kind == 0 ? 'video' : option.kind == 1 ? 'audio' : 'image';
    final dir = Directory(p.join(await _baseDir(), kind));
    await dir.create(recursive: true);
    final ext = option.container.isEmpty ? 'bin' : option.container;
    final base = _sanitize(info.title);
    var filePath = p.join(dir.path, '$base.$ext');
    var n = 1;
    while (await File(filePath).exists()) {
      filePath = p.join(dir.path, '${base}_$n.$ext');
      n++;
    }
    final task = DownloadTask(
      url: info.sourceUrl,
      title: info.title,
      platform: info.platform,
      kind: kind,
      quality: option.label,
      filePath: filePath,
      totalBytes: option.sizeBytes ?? 0,
      raw: option.raw ?? option.url,
    );
    if (_db != null) {
      task.id = await _db!.insert('downloads', task.toMap());
    }
    tasks.insert(0, task);
    notifyListeners();
    _pump();
  }

  void _pump() {
    while (_running < state.maxConcurrent) {
      DownloadTask? next;
      for (final t in tasks.reversed) {
        if (t.status == 'queued') {
          next = t;
          break;
        }
      }
      if (next == null) break;
      _running++;
      _run(next).whenComplete(() {
        _running--;
        if (_running < 0) _running = 0;
        _pump();
      });
    }
  }

  Future<void> _run(DownloadTask task) async {
    if (task.id == null) return;
    task.status = 'downloading';
    task.error = null;
    notifyListeners();
    final token = CancelToken();
    _tokens[task.id!] = token;
    try {
      if (task.platform == 'YouTube' && task.raw is yt.StreamInfo) {
        await _downloadYouTube(task, token);
      } else {
        await _downloadHttp(task, token);
      }
      if (task.status != 'paused' && task.status != 'cancelled') {
        task.status = 'completed';
        task.speed = 0;
      }
    } on DioException catch (e) {
      if (task.status != 'cancelled' && task.status != 'paused') {
        task.status = 'failed';
        task.error = e.type == DioExceptionType.connectionTimeout ? 'انتهت مهلة الاتصال' : (e.message ?? 'خطأ في الشبكة');
      }
    } catch (e) {
      if (task.status != 'cancelled' && task.status != 'paused') {
        task.status = 'failed';
        task.error = e.toString();
      }
    } finally {
      _tokens.remove(task.id);
      task.speed = 0;
      await _update(task);
      notifyListeners();
    }
  }

  Future<void> _update(DownloadTask task) async {
    if (_db == null || task.id == null) return;
    try {
      await _db!.update('downloads', task.toMap(), where: 'id = ?', whereArgs: [task.id]);
    } catch (_) {}
  }

  Future<void> _downloadHttp(DownloadTask task, CancelToken token) async {
    final url = task.raw as String? ?? task.url;
    final file = File(task.filePath);
    final append = task.receivedBytes > 0 && await file.exists();
    final raf = await file.open(mode: append ? FileMode.append : FileMode.write);
    if (!append) task.receivedBytes = 0;
    task.pauseRequested = false;
    try {
      final headers = <String, dynamic>{};
      if (append) headers['Range'] = 'bytes=${task.receivedBytes}-';
      final resp = await _dio.get<ResponseBody>(
        url,
        options: Options(
          responseType: ResponseType.stream,
          headers: headers,
          followRedirects: true,
          receiveTimeout: const Duration(hours: 3),
          sendTimeout: const Duration(seconds: 30),
          validateStatus: (s) => s != null && s < 400,
        ),
        cancelToken: token,
      );
      final len = int.tryParse(resp.headers.value('content-length') ?? '');
      if (len != null && len > 0) task.totalBytes = len + (append ? task.receivedBytes : 0);
      final stream = resp.data!.stream;
      var lastTick = DateTime.now();
      var lastBytes = task.receivedBytes;
      await for (final chunk in stream) {
        if (task.status == 'cancelled') break;
        if (task.pauseRequested) {
          task.status = 'paused';
          break;
        }
        raf.writeFromSync(chunk);
        task.receivedBytes += chunk.length;
        final now = DateTime.now();
        final ms = now.difference(lastTick).inMilliseconds;
        if (ms >= 400) {
          task.speed = (task.receivedBytes - lastBytes) * 1000 / ms;
          lastTick = now;
          lastBytes = task.receivedBytes;
          notifyListeners();
        }
      }
    } finally {
      await raf.close();
    }
  }

  Future<void> _downloadYouTube(DownloadTask task, CancelToken token) async {
    final info = task.raw as yt.StreamInfo;
    final file = File(task.filePath);
    // Resume is not supported on YouTube streams; restart cleanly.
    if (task.receivedBytes > 0) task.receivedBytes = 0;
    final raf = await file.open(mode: FileMode.write);
    task.pauseRequested = false;
    try {
      final stream = _youtube.videos.streamsClient.get(info);
      var lastTick = DateTime.now();
      var lastBytes = 0;
      await for (final chunk in stream) {
        if (task.status == 'cancelled') break;
        if (task.pauseRequested) {
          task.status = 'paused';
          break;
        }
        raf.writeFromSync(chunk);
        task.receivedBytes += chunk.length;
        final now = DateTime.now();
        final ms = now.difference(lastTick).inMilliseconds;
        if (ms >= 400) {
          task.speed = (task.receivedBytes - lastBytes) * 1000 / ms;
          lastTick = now;
          lastBytes = task.receivedBytes;
          notifyListeners();
        }
      }
    } finally {
      await raf.close();
    }
  }

  void pauseTask(DownloadTask task) {
    if (task.status != 'downloading') return;
    task.pauseRequested = true;
  }

  void resumeTask(DownloadTask task) {
    if (task.status != 'paused' && task.status != 'failed') return;
    if (task.status == 'paused' && task.platform == 'YouTube') {
      task.receivedBytes = 0;
    }
    task.status = 'queued';
    task.error = null;
    notifyListeners();
    _pump();
  }

  void retryTask(DownloadTask task) {
    if (task.status == 'failed' || task.status == 'cancelled') {
      if (task.status == 'cancelled') task.receivedBytes = 0;
      task.status = 'queued';
      task.error = null;
      notifyListeners();
      _pump();
    }
  }

  void cancelTask(DownloadTask task) {
    task.status = 'cancelled';
    task.speed = 0;
    if (task.id != null) _tokens[task.id!]?.cancel('cancelled');
    _update(task);
    notifyListeners();
  }

  Future<void> deleteTask(DownloadTask task) async {
    try {
      final f = File(task.filePath);
      if (await f.exists()) await f.delete();
    } catch (_) {}
    if (task.id != null && _db != null) {
      await _db!.delete('downloads', where: 'id = ?', whereArgs: [task.id]);
    }
    tasks.remove(task);
    notifyListeners();
  }

  Future<void> renameTask(DownloadTask task, String newName) async {
    final dir = p.dirname(task.filePath);
    final ext = p.extension(task.filePath);
    final safe = _sanitize(newName);
    final newPath = p.join(dir, '$safe$ext');
    try {
      final f = File(task.filePath);
      if (await f.exists()) await f.rename(newPath);
      final updated = DownloadTask(
        id: task.id,
        url: task.url,
        title: task.title,
        platform: task.platform,
        kind: task.kind,
        quality: task.quality,
        filePath: newPath,
        totalBytes: task.totalBytes,
        receivedBytes: task.receivedBytes,
        status: task.status,
        error: task.error,
      );
      final i = tasks.indexOf(task);
      if (i >= 0) tasks[i] = updated;
      await _update(updated);
      notifyListeners();
    } catch (e) {
      debugPrint('rename error $e');
    }
  }

  Future<void> addHistory(MediaInfo info) async {
    final e = HistoryEntry(
      url: info.sourceUrl,
      platform: info.platform,
      title: info.title,
      thumbnail: info.thumbnailUrl,
    );
    history.insert(0, e);
    if (_db != null) {
      e.id = await _db!.insert('history', e.toMap());
    }
    if (history.length > 100) history.removeRange(100, history.length);
    notifyListeners();
  }

  Future<void> clearHistory() async {
    history.clear();
    if (_db != null) await _db!.delete('history');
    notifyListeners();
  }
}
