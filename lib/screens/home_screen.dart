import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../analyzer.dart';
import '../download_provider.dart';
import '../l10n.dart';
import '../models.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _controller = TextEditingController();
  bool _loading = false;
  String? _error;
  MediaInfo? _info;
  String? _selectedOptionId;
  int _kind = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null) _controller.text = data!.text!;
  }

  Future<void> _analyze() async {
    final url = _controller.text.trim();
    if (url.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
      _info = null;
    });
    try {
      final info = await MediaAnalyzer().analyze(url);
      if (!mounted) return;
      final firstVideo = info.options.where((o) => o.kind == 0).isNotEmpty
          ? info.options.firstWhere((o) => o.kind == 0)
          : info.options.first;
      setState(() {
        _info = info;
        _kind = firstVideo.kind;
        _selectedOptionId = firstVideo.id;
      });
      context.read<DownloadProvider>().addHistory(info);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _fmtBytes(int? b) {
    if (b == null || b <= 0) return L.t('unknown');
    const units = ['B', 'KB', 'MB', 'GB'];
    double v = b.toDouble();
    int i = 0;
    while (v >= 1024 && i < units.length - 1) {
      v /= 1024;
      i++;
    }
    return '${v.toStringAsFixed(i == 0 ? 0 : 1)} ${units[i]}';
  }

  String _fmtDuration(Duration? d) {
    if (d == null) return '';
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (h > 0) return '$h:$m:$s';
    return '${d.inMinutes}:$s';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final opts = _info?.options.where((o) => o.kind == _kind).toList() ?? [];
    final selected = opts.where((o) => o.id == _selectedOptionId).toList();
    final hasKinds = _info?.options.map((o) => o.kind).toSet() ?? <int>{};

    return Scaffold(
      appBar: AppBar(title: Text(L.t('app')), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _controller,
            maxLines: 2,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: L.t('url_hint'),
              border: const OutlineInputBorder(),
              prefixIcon: const Icon(Icons.link),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              OutlinedButton.icon(onPressed: _paste, icon: const Icon(Icons.paste), label: Text(L.t('paste'))),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => setState(() => _controller.clear()),
                icon: const Icon(Icons.clear),
                label: Text(L.t('clear')),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: _loading ? null : _analyze,
                icon: const Icon(Icons.search),
                label: Text(L.t('analyze')),
              ),
            ],
          ),
          if (_loading) ...[
            const SizedBox(height: 20),
            const LinearProgressIndicator(),
            const SizedBox(height: 6),
            Center(child: Text(L.t('analyzing'))),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(_error!, style: TextStyle(color: cs.error)),
            ),
          if (_info != null) ...[
            const SizedBox(height: 16),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_info!.thumbnailUrl != null)
                    AspectRatio(
                      aspectRatio: 16 / 9,
                      child: Image.network(_info!.thumbnailUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(height: 180, color: cs.surfaceContainerHighest, child: const Icon(Icons.image_not_supported, size: 48))),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_info!.title, style: Theme.of(context).textTheme.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 6),
                        Wrap(spacing: 10, runSpacing: 4, children: [
                          Chip(label: Text(_info!.platform)),
                          if (_info!.author != null) Text(_info!.author!, style: Theme.of(context).textTheme.bodySmall),
                          if (_info!.duration != null) Text(_fmtDuration(_info!.duration), style: Theme.of(context).textTheme.bodySmall),
                        ]),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (hasKinds.length > 1)
              SegmentedButton<int>(
                segments: [
                  if (hasKinds.contains(0)) ButtonSegment(value: 0, label: Text(L.t('video'))),
                  if (hasKinds.contains(1)) ButtonSegment(value: 1, label: Text(L.t('audio'))),
                  if (hasKinds.contains(2)) ButtonSegment(value: 2, label: Text(L.t('image'))),
                ],
                selected: {_kind},
                onSelectionChanged: (s) {
                  final k = s.first;
                  final first = _info!.options.firstWhere((o) => o.kind == k);
                  setState(() {
                    _kind = k;
                    _selectedOptionId = first.id;
                  });
                },
              ),
            const SizedBox(height: 8),
            Text(L.t('select_quality'), style: Theme.of(context).textTheme.titleSmall),
            ...opts.map((o) => RadioListTile<String>(
                  value: o.id,
                  groupValue: _selectedOptionId,
                  onChanged: (v) => setState(() => _selectedOptionId = v),
                  title: Text(o.label),
                  subtitle: Text('${o.container.toUpperCase()} • ${_fmtBytes(o.sizeBytes)}'),
                )),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: selected.isEmpty
                  ? null
                  : () async {
                      await context.read<DownloadProvider>().enqueue(_info!, selected.first);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(L.t('download_started'))));
                      }
                    },
              icon: const Icon(Icons.download),
              label: Text(L.t('download')),
            ),
            const SizedBox(height: 30),
          ],
        ],
      ),
    );
  }
}
