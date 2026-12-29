import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:mosix/models/track.dart';
import 'package:mosix/services/history_database.dart';
import 'package:mosix/services/platform_bridge.dart';
import 'package:mosix/utils/artist_utils.dart' show splitArtistNames;

/// Discord fetches images itself. Local artwork must never be sent as an asset
/// key, and private/signed URLs must not be published as listening activity.
String? discordPublicArtwork(String? value) {
  final uri = _publicCdnImage(Uri.tryParse(value?.trim() ?? ''));
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasFragment ||
      // Discord takes image addresses of up to 300 characters.
      uri.toString().length > 300) {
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

/// Public image servers of the music services: they answer over HTTPS too.
const _imageCdns = [
  'dzcdn.net',
  'ggpht.com',
  'googleusercontent.com',
  'media-amazon.com',
  'mzstatic.com',
  'qobuz.com',
  'saavncdn.com',
  'scdn.co',
  'sndcdn.com',
  'tidal.com',
  'ytimg.com',
];

<<<<<<< HEAD
/// [uri] over HTTPS when it is on one of the [_imageCdns]. YouTube's
/// thumbnails also lose their query, which only picks a crop.
Uri? _publicCdnImage(Uri? uri) {
  if (uri == null || !uri.hasAuthority) return uri;
  final host = uri.host.toLowerCase();
  if (!_imageCdns.any((cdn) => host == cdn || host.endsWith('.$cdn'))) {
    return uri;
  }
  return Uri(
    scheme: uri.scheme == 'http' ? 'https' : uri.scheme,
    userInfo: uri.userInfo,
    host: uri.host,
    path: uri.path,
    query: uri.hasQuery && !host.endsWith('ytimg.com') ? uri.query : null,
    fragment: uri.hasFragment ? uri.fragment : null,
  );
}

const _accented = 'àáâãäåāăąçćčèéêëēęěìíîïīıñńňòóôõöøōőùúûüūůűýÿśšşźžżğłř';
const _unaccented = 'aaaaaaaaaccceeeeeeeiiiiiinnnoooooooouuuuuuuyyssszzzglr';

/// Lowercase words without accents or punctuation. Text of punctuation alone
/// is kept as it is.
String _normalized(String? text) {
  final lower = (text ?? '').trim().toLowerCase();
  final folded = String.fromCharCodes(
    lower.codeUnits.map((unit) {
      final index = _accented.indexOf(String.fromCharCode(unit));
      return index < 0 ? unit : _unaccented.codeUnitAt(index);
    }),
  );
  final words = folded
      .replaceAll(RegExp("['’‘`´]"), '')
      .replaceAll('&', ' and ')
      .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true), ' ')
      .trim();
  return words.isEmpty ? lower : words;
}

/// A guest credit in a title. "with" counts only in brackets: outside them it
/// is part of the title, as in "Die With A Smile".
final _featuring = RegExp(
  r'\s*[\(\[]\s*(?:feat|ft|featuring|with)\b[^\)\]]*[\)\]]'
  r'|\s+(?:feat|ft|featuring)\b\.?\s[^\(\[\)\]]*',
  caseSensitive: false,
);

/// Notes on an edition of the same recording, in brackets or after a dash.
/// Live, remixed and other versions are different recordings and stay.
final _edition = () {
  const same =
      r'(?:remaster(?:ed)?|explicit|clean|deluxe|expanded|bonus track|'
      r'album version|single version|original version|original mix|'
      r'official (?:audio|video|music video|lyric video))';
  const other =
      r'(?:live|remix|acoustic|demo|instrumental|karaoke|sped|slowed|cover)';
  return RegExp(
    '\\s*[\\(\\[](?![^\\)\\]]*\\b$other\\b)[^\\)\\]]*\\b$same\\b[^\\)\\]]*[\\)\\]]'
    '|\\s+[-–—]\\s+(?!.*\\b$other\\b)[^-–—]*\\b$same\\b[^-–—\\)\\]]*\$',
    caseSensitive: false,
  );
}();

/// The title as a listener would say it, for a search.
String _plainTitle(String? text) {
  final plain = (text ?? '')
      .replaceAll(_featuring, ' ')
      .replaceAll(_edition, ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return plain.isEmpty ? (text ?? '').trim() : plain;
}

String _normalizedTitle(String? text) => _normalized(_plainTitle(text));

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
  final contained = left.containsAll(right) || right.containsAll(left);
  // The same names in any order, or the same lead artist with one credit list
  // containing the other: catalogs often leave guests out.
  return contained &&
      (left.length == right.length || left.first == right.first);
}

/// Strictly retain version qualifiers: a remix must not borrow a different
/// track's cover merely because it ranked first in search. The song on its own
/// album wins, then the album's cover from another of its songs, then the same
/// recording on another release (a single or a compilation).
String? discordMatchedArtwork(MediaItem item, Iterable<Track> candidates) {
  final title = _normalizedTitle(item.title);
  final album = _normalizedTitle(item.album);
  String? albumCover;
  String? otherRelease;
  for (final track in candidates) {
    if (!_sameArtists(track.artistName, item.artist)) continue;
    final sameAlbum =
        album.isNotEmpty && _normalizedTitle(track.albumName) == album;
    final sameSong =
        _normalizedTitle(track.name) == title &&
        (item.duration == null ||
            track.duration <= 0 ||
            (item.duration!.inSeconds - track.duration).abs() <= 10);
    if (!sameAlbum && !sameSong) continue;
    final cover = discordPublicArtwork(track.coverUrl);
    if (cover == null) continue;
    if (sameSong && (sameAlbum || album.isEmpty)) return cover;
    if (sameAlbum) {
      albumCover ??= cover;
    } else {
      otherRelease ??= cover;
    }
  }
  return albumCover ?? otherRelease;
=======
/// The credited artists, whichever separator a tag or a catalog writes.
Set<String> _artists(String? text) => {
  for (final name in splitArtistNames(text ?? '')) _normalized(name),
};

/// The cover of [item] among [candidates]: from its own album, else from
/// another release of the same recording, such as the single. A remix must
/// not borrow a cover merely because it ranked first in search, so title and
/// artists always have to match, and another album also needs the length.
String? discordMatchedArtwork(MediaItem item, Iterable<Track> candidates) {
  final album = _normalized(item.album);
  final length = item.duration?.inSeconds;
  String? otherRelease;
  for (final track in candidates) {
    if (_normalized(track.name) != _normalized(item.title) ||
        !setEquals(_artists(track.artistName), _artists(item.artist))) {
      continue;
    }
    final apart = length == null || track.duration <= 0
        ? null
        : (length - track.duration).abs();
    if (apart != null && apart > 5) continue;
    final cover = discordPublicArtwork(track.coverUrl);
    if (cover == null) continue;
    if (album.isEmpty || _normalized(track.albumName) == album) return cover;
    if (apart != null && apart <= 3) otherRelease ??= cover;
  }
  return otherRelease;
>>>>>>> theirs
}

class DiscordArtworkResolver {
  DiscordArtworkResolver({
    Future<String?> Function(MediaItem)? historyCover,
    Future<List<String>> Function()? providers,
    Future<List<Track>> Function(String provider, String query)? search,
  }) : _historyCover = historyCover ?? _fromHistory,
       _providers = providers ?? PlatformBridge.getMetadataProviderPriority,
       _search = search ?? _searchCatalog;

  static const _lookupTime = Duration(seconds: 20);

  /// A provider that has not answered by then leaves time for the next.
  static const _providerTime = Duration(seconds: 6);

  final Future<String?> Function(MediaItem) _historyCover;
  final Future<List<String>> Function() _providers;
  final Future<List<Track>> Function(String provider, String query) _search;
  final _cache = <String, ({String? url, DateTime expires})>{};
  final _pending = <String, Future<String?>>{};

  /// The card is already up without a cover while this runs, so a slow
  /// service may take its time.
  static const _timeout = Duration(seconds: 20);

  /// A lookup that failed, unlike one that found nothing, is tried again soon.
  static const _failureLifetime = Duration(seconds: 20);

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
<<<<<<< HEAD
    var failed = false;
    final deadline = DateTime.now().add(_timeout);
    final request = _lookup(item, deadline)
        .timeout(_timeout)
        .then<String?>(
          (url) => url,
          onError: (Object _) {
            failed = true;
            return null;
          },
        );
=======
    final deadline = DateTime.now().add(_lookupTime);
    final request = _lookup(
      item,
      deadline,
    ).timeout(_lookupTime, onTimeout: () => null);
>>>>>>> theirs
    _pending[key] = request;
    try {
      final url = await request;
      _cache.remove(key);
      while (_cache.length >= 64) {
        _cache.remove(_cache.keys.first);
      }
      _cache[key] = (
        url: url,
        expires: DateTime.now().add(
          failed ? _failureLifetime : Duration(minutes: url == null ? 5 : 60),
        ),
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
    if (item.title.trim().isEmpty || (item.artist ?? '').trim().isEmpty) {
      return null;
    }
<<<<<<< HEAD
    final artist = _artistNames(item.artist).firstOrNull ?? item.artist!;
    final cover = discordMatchedArtwork(
      item,
      await _search('${_plainTitle(item.title)} $artist'),
    );
    final album = _plainTitle(item.album);
    if (cover != null || album.isEmpty || !DateTime.now().isBefore(deadline)) {
      return cover;
    }
    // The song may be listed under another name; its album has the cover too.
    return discordMatchedArtwork(item, await _search('$album $artist'));
=======
    // One provider at a time: the combined search goes on until it has filled
    // its list, long after the first provider named the right song.
    for (final provider in await _providers()) {
      if (!DateTime.now().isBefore(deadline)) break;
      try {
        final cover = discordMatchedArtwork(
          item,
          await _search(
            provider,
            '${item.title} ${item.artist}',
          ).timeout(_providerTime),
        );
        if (cover != null) return cover;
      } catch (_) {
        /* The next provider may know the song. */
      }
    }
    return null;
>>>>>>> theirs
  }

  static Future<String?> _fromHistory(MediaItem item) async {
    final source = item.extras?['source'];
    final row = source is String && source.isNotEmpty
        ? await HistoryDatabase.instance.findByFilePath(source)
        : await HistoryDatabase.instance.getById(item.id);
    return row?['coverUrl'] as String?;
  }

  static Future<List<Track>> _searchCatalog(
    String provider,
    String query,
  ) async => [
    for (final row in await PlatformBridge.searchTracksWithMetadataProvider(
      provider,
      query,
      limit: 8,
    ))
      Track.fromBackendMap(row),
  ];
}
