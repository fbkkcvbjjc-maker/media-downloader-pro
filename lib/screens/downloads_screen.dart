import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../download_provider.dart';
import '../l10n.dart';
import '../models.dart';

class DownloadsScreen extends StatelessWidget {
  const DownloadsScreen({super.key});

  String _fmt(int b) {
    if (b <= 0) return '-';
    const u = ['B', 'KB', 'MB', 'GB'];
    double v = b.toDouble();
    int i = 0;
    while (v >= 1024 && i < u.length - 1) {
      v /= 1024;
      i++;
    }
    return '${v.toStringAsFixed(i == 0 ? 0 : 1)} ${u[i]}';
  }

  String _status(DownloadTask t) {
    switch (t.status) {
      case 'queued': return L.t('queued');
      case 'downloading': return L.t('downloading');
      case 'paused': return L.t('paused');
      case 'completed': return L.t('completed');
      case 'failed': return L.t('failed');
      case 'cancelled': return L.t('cancelled');
      default: return t.status;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<DownloadProvider>();
    final list = p.tasks;
    return Scaffold(
      appBar: AppBar(title: Text(L.t('downloads')), centerTitle: true),
      body: list.isEmpty
          ? Center(child: Text(L.t('no_downloads')))
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: list.length,
              itemBuilder: (ctx, i) {
                final t = list[i];
                final hasTotal = t.totalBytes > 0;
                final frac = hasTotal ? (t.receivedBytes / t.totalBytes).clamp(0.0, 1.0) : null;
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 6),
                        Row(children: [
                          Text(_status(t)),
                          const Spacer(),
                          Text('${_fmt(t.receivedBytes)} / ${_fmt(t.totalBytes)}'),
                        ]),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(value: frac == null ? null : frac.toDouble()),
                        const SizedBox(height: 4),
                        Row(children: [
                          if (t.status == 'downloading')
                            Text('${t.speed > 0 ? _fmt(t.speed.round()) + '/s' : ''} ${frac != null ? '• ${(frac * 100).toStringAsFixed(0)}%' : ''}'),
                          const Spacer(),
                          if (t.status == 'downloading') ...[
                            IconButton(tooltip: L.t('pause'), onPressed: () => p.pauseTask(t), icon: const Icon(Icons.pause)),
                            IconButton(tooltip: L.t('cancel'), onPressed: () => p.cancelTask(t), icon: const Icon(Icons.cancel_outlined)),
                          ],
                          if (t.status == 'paused')
                            IconButton(tooltip: L.t('resume'), onPressed: () => p.resumeTask(t), icon: const Icon(Icons.play_arrow)),
                          if (t.status == 'failed' || t.status == 'cancelled')
                            IconButton(tooltip: L.t('retry'), onPressed: () => p.retryTask(t), icon: const Icon(Icons.refresh)),
                          if (t.status == 'completed')
                            IconButton(tooltip: L.t('delete'), onPressed: () => _confirmDelete(context, p, t), icon: const Icon(Icons.delete_outline)),
                        ]),
                        if (t.error != null) Text(t.error!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  void _confirmDelete(BuildContext context, DownloadProvider p, DownloadTask t) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(L.t('delete')),
        content: Text(t.title),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(L.t('cancel'))),
          FilledButton(onPressed: () { Navigator.pop(context); p.deleteTask(t); }, child: Text(L.t('delete'))),
        ],
      ),
    );
  }
}
