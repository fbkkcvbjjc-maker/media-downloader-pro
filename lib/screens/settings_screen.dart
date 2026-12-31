import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_state.dart';
import '../l10n.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: Text(L.t('settings')), centerTitle: true),
      body: ListView(
        children: [
          ListTile(
            title: Text(L.t('language')),
            trailing: SegmentedButton<String>(
              segments: const [ButtonSegment(value: 'ar', label: Text('العربية')), ButtonSegment(value: 'en', label: Text('English'))],
              selected: {s.lang},
              onSelectionChanged: (v) => s.setLang(v.first),
            ),
          ),
          ListTile(
            title: Text(L.t('theme')),
            trailing: SegmentedButton<ThemeMode>(
              segments: [ButtonSegment(value: ThemeMode.light, label: Text(L.t('light'))), ButtonSegment(value: ThemeMode.dark, label: Text(L.t('dark'))), ButtonSegment(value: ThemeMode.system, label: Text(L.t('system')))],
              selected: {s.themeMode},
              onSelectionChanged: (v) => s.setTheme(v.first),
            ),
          ),
          SwitchListTile(
            title: Text(L.t('wifi_only')),
            value: s.wifiOnly,
            onChanged: (v) => s.setWifiOnly(v),
          ),
          ListTile(
            title: Text('${L.t('max_concurrent')}: ${s.maxConcurrent}'),
            subtitle: Slider(
              min: 1,
              max: 5,
              divisions: 4,
              value: s.maxConcurrent.toDouble(),
              onChanged: (v) => s.setMaxConcurrent(v.round()),
            ),
          ),
          ListTile(
            title: Text(L.t('download_dir')),
            subtitle: Text(s.downloadDir.isEmpty ? 'افتراضي (MediaDownloaderPro)' : s.downloadDir),
            trailing: IconButton(
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                final ctrl = TextEditingController(text: s.downloadDir);
                final res = await showDialog<String>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: Text(L.t('download_dir')),
                    content: TextField(controller: ctrl),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context), child: Text(L.t('cancel'))),
                      FilledButton(onPressed: () => Navigator.pop(context, ctrl.text), child: Text(L.t('saved'))),
                    ],
                  ),
                );
                if (res != null) await s.setDownloadDir(res.trim());
              },
            ),
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: OutlinedButton.icon(
              onPressed: () async {
                await s.reset();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(L.t('saved'))));
                }
              },
              icon: const Icon(Icons.restart_alt),
              label: Text(L.t('reset')),
            ),
          ),
        ],
      ),
    );
  }
}
