import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:mosix/models/settings.dart';
import 'package:mosix/services/playable_media.dart';
import 'package:mosix/services/song_tempo_store.dart';
import 'package:mosix/services/song_value_store.dart';

/// The songs, shows and books that keep their own gain, in dB.
class SongGainStore extends SongValueStore<double> {
  SongGainStore({super.read, super.write}) : super(backupKey);

  static final instance = SongGainStore();

  /// The name of [exportJson]'s entry in the app's backup.
  static const backupKey = 'song_gain_v1';

  /// What [media]'s gain is kept under: the song, or the whole show or
  /// book; null for a station and a file of neither, which keep none.
  static String? keyFor(PlayableMedia media) {
    if (media.kind.isSong) return SongTempoStore.keyFor(media);
    final collection = media.kind.isSpoken ? media.collectionId : null;
    return collection == null
        ? null
        : sha256.convert(utf8.encode('collection:$collection')).toString();
  }

  @override
  Object encodeValue(double value) => value;

  @override
  double? decodeValue(Object? json) =>
      json is num && json.isFinite ? playbackGainFromJson(json) : null;
}
