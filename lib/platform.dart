enum Site { youtube, facebook, instagram, tiktok, telegram, x, pinterest, vimeo, soundcloud, direct, other }

Site detectSite(String rawUrl) {
  final url = rawUrl.trim();
  Uri? uri;
  try {
    uri = Uri.parse(url);
  } catch (_) {
    return Site.other;
  }
  String h = (uri.host).toLowerCase();
  if (h.startsWith('www.')) h = h.substring(4);
  if (h == 'youtu.be' || h == 'youtube.com' || h.endsWith('.youtube.com')) return Site.youtube;
  if (h.endsWith('facebook.com') || h == 'fb.watch' || h.endsWith('fb.com')) return Site.facebook;
  if (h.endsWith('instagram.com')) return Site.instagram;
  if (h.endsWith('tiktok.com')) return Site.tiktok;
  if (h == 't.me' || h.endsWith('telegram.me') || h.endsWith('telegram.org')) return Site.telegram;
  if (h == 'x.com' || h == 'twitter.com' || h.endsWith('.twitter.com')) return Site.x;
  if (h.endsWith('pinterest.com') || h == 'pin.it') return Site.pinterest;
  if (h.endsWith('vimeo.com')) return Site.vimeo;
  if (h.endsWith('soundcloud.com')) return Site.soundcloud;
  final p = uri.path.toLowerCase();
  for (final ext in ['.mp4', '.mov', '.webm', '.mkv', '.mp3', '.m4a', '.wav', '.aac', '.ogg', '.jpg', '.jpeg', '.png', '.webp', '.gif']) {
    if (p.endsWith(ext)) return Site.direct;
  }
  return Site.other;
}

String siteName(Site s) => switch (s) {
      Site.youtube => 'YouTube',
      Site.facebook => 'Facebook',
      Site.instagram => 'Instagram',
      Site.tiktok => 'TikTok',
      Site.telegram => 'Telegram',
      Site.x => 'X (Twitter)',
      Site.pinterest => 'Pinterest',
      Site.vimeo => 'Vimeo',
      Site.soundcloud => 'SoundCloud',
      Site.direct => 'Direct',
      Site.other => 'Web',
    };
