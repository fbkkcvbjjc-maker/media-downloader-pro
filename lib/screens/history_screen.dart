import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../download_provider.dart';
import '../l10n.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<DownloadProvider>();
    return Scaffold(
      appBar: AppBar(
        title: Text(L.t('history')),
        centerTitle: true,
        actions: [
          if (p.history.isNotEmpty)
            TextButton(onPressed: p.clearHistory, child: Text(L.t('clear_history'))),
        ],
      ),
      body: p.history.isEmpty
          ? Center(child: Text(L.t('no_history')))
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: p.history.length,
              itemBuilder: (ctx, i) {
                final h = p.history[i];
                return Card(
                  child: ListTile(
                    leading: h.thumbnail != null
                        ? ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.network(h.thumbnail!, width: 56, height: 40, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.perm_media_outlined)))
                        : const Icon(Icons.link),
                    title: Text(h.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('${h.platform} • ${h.url}', maxLines: 1, overflow: TextOverflow.ellipsis),
                    onTap: () async {
                      await Clipboard.setData(ClipboardData(text: h.url));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(L.t('saved'))));
                      }
                    },
                  ),
                );
              },
            ),
    );
  }
}
