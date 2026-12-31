import 'dart:io';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../download_provider.dart';
import '../l10n.dart';
import '../models.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  int _filter = -1;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<DownloadProvider>();
    final all = p.tasks.where((t) => t.status == 'completed').toList();
    final items = all.where((t) => _filter < 0 || (t.kind == 'video' && _filter == 0) || (t.kind == 'audio' && _filter == 1) || (t.kind == 'image' && _filter == 2)).toList();

    return Scaffold(
      appBar: AppBar(title: Text(L.t('library')), centerTitle: true),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: SegmentedButton<int>(
              segments: [
                ButtonSegment(value: -1, label: Text(L.t('all'))),
                ButtonSegment(value: 0, label: Text(L.t('video'))),
                ButtonSegment(value: 1, label: Text(L.t('audio'))),
                ButtonSegment(value: 2, label: Text(L.t('image'))),
              ],
              selected: {_filter},
              onSelectionChanged: (s) => setState(() => _filter = s.first),
            ),
          ),
          Expanded(
            child: items.isEmpty
                ? Center(child: Text(L.t('no_library')))
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: items.length,
                    itemBuilder: (ctx, i) {
                      final t = items[i];
                      final exists = File(t.filePath).existsSync();
                      return Card(
                        child: ListTile(
                          leading: Icon(
                            t.kind == 'video' ? Icons.movie_outlined : t.kind == 'audio' ? Icons.music_note : Icons.image_outlined,
                          ),
                          title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(exists ? '${t.quality} • ${t.filePath.split('/').last}' : 'الملف غير موجود'),
                          onTap: exists ? () => OpenFilex.open(t.filePath) : null,
                          trailing: PopupMenuButton<String>(
                            onSelected: (v) async {
                              if (v == 'open') {
                                if (exists) OpenFilex.open(t.filePath);
                              } else if (v == 'share') {
                                if (exists) await Share.shareXFiles([XFile(t.filePath)]);
                              } else if (v == 'rename') {
                                await _rename(context, t);
                              } else if (v == 'delete') {
                                await _delete(context, t);
                              }
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem(value: 'open', child: Text(L.t('open'))),
                              PopupMenuItem(value: 'share', child: Text(L.t('share'))),
                              PopupMenuItem(value: 'rename', child: Text(L.t('rename'))),
                              PopupMenuItem(value: 'delete', child: Text(L.t('delete'))),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _rename(BuildContext context, DownloadTask t) async {
    final ctrl = TextEditingController(text: t.title);
    final res = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(L.t('rename')),
        content: TextField(controller: ctrl),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(L.t('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context, ctrl.text), child: Text(L.t('saved'))),
        ],
      ),
    );
    if (res != null && res.trim().isNotEmpty && context.mounted) {
      await context.read<DownloadProvider>().renameTask(t, res.trim());
    }
  }

  Future<void> _delete(BuildContext context, DownloadTask t) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(L.t('delete')),
        content: Text(t.title),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(L.t('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(L.t('delete'))),
        ],
      ),
    );
    if (yes == true && context.mounted) {
      await context.read<DownloadProvider>().deleteTask(t);
    }
  }
}
