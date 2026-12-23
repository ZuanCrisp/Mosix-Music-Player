import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:mosix/models/track.dart';
import 'package:mosix/services/history_database.dart';
import 'package:mosix/services/platform_bridge.dart';

/// Discord fetches images itself. Local artwork must never be sent as an asset
/// key, and private/signed URLs must not be published as listening activity.
String? discordPublicArtwork(String? value) {
  final uri = Uri.tryParse(value?.trim() ?? '');
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasFragment ||
      // Discord rejects the whole activity over a longer image address.
      uri.toString().length > 256) {
    return null;
  }
  final host = uri.host.toLowerCase();
  if (!host.contains('.') ||
      host.endsWith('.local') ||
      host.endsWith('.localhost') ||
      host.endsWith('.internal') ||
      InternetAddress.tryParse(host) != null) {
    return null;
  }
  // Image CDN transforms are public, unlike authentication/signature params.
  const transforms = {
    'w',
    'h',
    'width',
    'height',
    'size',
    'quality',
    'q',
    'format',
    'fm',
    'fit',
    'crop',
    'auto',
  };
  if (uri.queryParametersAll.entries.any(
    (entry) =>
        !transforms.contains(entry.key.toLowerCase()) ||
        entry.value.any(
          (value) => !RegExp(r'^[a-zA-Z0-9,._-]{1,40}$').hasMatch(value),
        ),
  )) {
    return null;
  }
  return uri.toString();
}

String _normalized(String? text) =>
    (text ?? '').trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

final _featuring = RegExp(
  r'\s*[\(\[]?\s*\b(?:feat|ft|featuring|with)\b\.?\s+[^\)\]]*[\)\]]?',
  caseSensitive: false,
);

/// The title without a "(feat. ...)" part, which catalogs write differently.
String _normalizedTitle(String? text) =>
    _normalized((text ?? '').replaceAll(_featuring, ' '));

/// Artist lists are joined with ";", ",", "&", "x" or "feat." depending on the
/// tagger or catalog, so compare them as sets of names.
final _artistSeparator = RegExp(
  r'\s*(?:;|,|/|&|\band\b|\bx\b|\b(?:feat|ft|featuring|with)\b\.?)\s*',
  caseSensitive: false,
);

/// The credited names as written, in order.
List<String> _artistNames(String? text) => [
  for (final name in (text ?? '').split(_artistSeparator))
    if (name.trim().isNotEmpty) name.trim(),
];

Set<String> _artists(String? text) => {
  for (final name in _artistNames(text)) _normalized(name),
};

bool _sameArtists(String? a, String? b) {
  final left = _artists(a);
  final right = _artists(b);
  if (left.isEmpty || right.isEmpty) return false;
  // Same lead artist, and one credit list contains the other: catalogs often
  // leave guests out of the artist field.
  return left.first == right.first &&
      (left.containsAll(right) || right.containsAll(left));
}

/// Strictly retain version qualifiers: a remix must not borrow a different
/// track's cover merely because it ranked first in search. A matching album
/// wins; otherwise the same recording from another release (a single or a
/// compilation) is used, since its cover is the closest available.
String? discordMatchedArtwork(MediaItem item, Iterable<Track> candidates) {
  String? fallback;
  for (final track in candidates) {
    if (_normalizedTitle(track.name) != _normalizedTitle(item.title) ||
        !_sameArtists(track.artistName, item.artist)) {
      continue;
    }
    if (item.duration != null &&
        track.duration > 0 &&
        (item.duration!.inSeconds - track.duration).abs() > 5) {
      continue;
    }
    final cover = discordPublicArtwork(track.coverUrl);
    if (cover == null) continue;
    final album = item.album?.trim() ?? '';
    if (album.isEmpty ||
        _normalizedTitle(track.albumName) == _normalizedTitle(album)) {
      return cover;
    }
    fallback ??= cover;
  }
  return fallback;
}

class DiscordArtworkResolver {
  DiscordArtworkResolver({
    Future<String?> Function(MediaItem)? historyCover,
    Future<List<Track>> Function(String)? search,
  }) : _historyCover = historyCover ?? _fromHistory,
       _search = search ?? _searchCatalog;

  final Future<String?> Function(MediaItem) _historyCover;
  final Future<List<Track>> Function(String) _search;
  final _cache = <String, ({String? url, DateTime expires})>{};
  final _pending = <String, Future<String?>>{};

  Future<String?> resolve(MediaItem item) async {
    final direct = discordPublicArtwork(item.artUri?.toString());
    if (direct != null) return direct;
    final key = [
      item.id,
      item.title,
      item.artist,
      item.album,
      item.artUri,
      item.duration,
    ].join('\u0000');
    final cached = _cache[key];
    if (cached != null && cached.expires.isAfter(DateTime.now())) {
      return cached.url;
    }
    if (_pending[key] case final pending?) return pending;
    final deadline = DateTime.now().add(const Duration(seconds: 8));
    final request = _lookup(
      item,
      deadline,
    ).timeout(const Duration(seconds: 8), onTimeout: () => null);
    _pending[key] = request;
    try {
      final url = await request;
      _cache.remove(key);
      while (_cache.length >= 64) {
        _cache.remove(_cache.keys.first);
      }
      _cache[key] = (
        url: url,
        expires: DateTime.now().add(Duration(minutes: url == null ? 5 : 60)),
      );
      return url;
    } finally {
      _pending.remove(key);
    }
  }

  Future<String?> _lookup(MediaItem item, DateTime deadline) async {
    try {
      final saved = discordPublicArtwork(await _historyCover(item));
      if (saved != null) return saved;
    } catch (_) {
      /* Library access must not block presence. */
    }
    if (!DateTime.now().isBefore(deadline) ||
        item.title.trim().isEmpty ||
        (item.artist ?? '').trim().isEmpty) {
      return null;
    }
    try {
      return discordMatchedArtwork(
        item,
        await _search(
          '${item.title.replaceAll(_featuring, ' ').trim()} '
          '${_artistNames(item.artist).firstOrNull ?? item.artist}',
        ),
      );
    } catch (_) {
      return null;
    }
  }

  static Future<String?> _fromHistory(MediaItem item) async {
    final source = item.extras?['source'];
    final row = source is String && source.isNotEmpty
        ? await HistoryDatabase.instance.findByFilePath(source)
        : await HistoryDatabase.instance.getById(item.id);
    return row?['coverUrl'] as String?;
  }

  static Future<List<Track>> _searchCatalog(String query) async => [
    for (final row in await PlatformBridge.searchTracksWithMetadataProviders(
      query,
      limit: 8,
      includeExtensions: true,
    ))
      Track.fromBackendMap(row),
  ];
}
