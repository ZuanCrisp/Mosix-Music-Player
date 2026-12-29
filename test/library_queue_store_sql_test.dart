import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:mosix/models/library_database_models.dart';
import 'package:mosix/services/album_completeness.dart';
import 'package:mosix/services/library_queue_store.dart';
import 'package:mosix/services/sqlite_helpers.dart' as sqlite;

import 'support/counting_list.dart';
import 'support/recording_database.dart';

// Whitespace outside literals is insignificant, and no literal in the queue
// SQL contains a whitespace run.
String _normalized(String sql) => sql.replaceAll(RegExp(r'\s+'), ' ').trim();

class _RecordingDatabase extends RecordingDatabase<String> {
  _RecordingDatabase()
    : super(
        (sql, arguments) => '${_normalized(sql)}\n${jsonEncode(arguments)}',
      );
}

class _ReadOnlyError extends DatabaseException {
  _ReadOnlyError() : super('readonly database');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ReadOnlyDatabase extends _RecordingDatabase {
  final cursor = _PlaybackCursor();
  int? bufferSize;

  @override
  Future<void> execute(String sql, [List<Object?>? arguments]) async {
    throw _ReadOnlyError();
  }

  @override
  Future<QueryCursor> rawQueryCursor(
    String sql,
    List<Object?>? arguments, {
    int? bufferSize,
  }) async {
    this.bufferSize = bufferSize;
    queries.add(_normalized(sql));
    return cursor;
  }
}

class _PlaybackCursor implements QueryCursor {
  int position = -1;
  int closes = 0;

  @override
  Map<String, Object?> get current => {
    'file_path': position == 1 ? '  ' : '/song-$position.flac',
    'id': position,
  };

  @override
  Future<bool> moveNext() async => ++position < 1500;

  @override
  Future<void> close() async {
    closes++;
  }
}

const _sortModes = [
  'latest',
  'oldest',
  'a-z',
  'z-a',
  'artist-asc',
  'artist-desc',
  'album-asc',
  'album-desc',
  'release-oldest',
  'release-newest',
  'genre-asc',
  'genre-desc',
  'size-asc',
  'size-desc',
  'unknown-sort',
];

const _cursor4 = QueueLibraryDbCursor(['c0', 'c1', 2, 'c3']);
const _cursor5 = QueueLibraryDbCursor(['c0', 1, 'c2', 'c3', 'c4']);

final _filters =
    <String, QueueLibraryDbQuery Function(String, QueueLibraryDbCursor?)>{
      'default': (sort, cursor) =>
          QueueLibraryDbQuery(sortMode: sort, cursor: cursor),
      'source-downloaded': (sort, cursor) => QueueLibraryDbQuery(
        sortMode: sort,
        cursor: cursor,
        source: 'downloaded',
      ),
      'source-local': (sort, cursor) =>
          QueueLibraryDbQuery(sortMode: sort, cursor: cursor, source: 'local'),
      'source-other': (sort, cursor) =>
          QueueLibraryDbQuery(sortMode: sort, cursor: cursor, source: 'other'),
      'no-local': (sort, cursor) => QueueLibraryDbQuery(
        sortMode: sort,
        cursor: cursor,
        includeLocal: false,
      ),
      'no-local-source-local': (sort, cursor) => QueueLibraryDbQuery(
        sortMode: sort,
        cursor: cursor,
        includeLocal: false,
        source: 'local',
      ),
      'singles': (sort, cursor) => QueueLibraryDbQuery(
        sortMode: sort,
        cursor: cursor,
        filterMode: 'singles',
      ),
      'singles-downloaded': (sort, cursor) => QueueLibraryDbQuery(
        sortMode: sort,
        cursor: cursor,
        filterMode: 'singles',
        source: 'downloaded',
      ),
      'search': (sort, cursor) => QueueLibraryDbQuery(
        sortMode: sort,
        cursor: cursor,
        searchQuery: ' Hello_50% \\ World ',
      ),
      'album-artist': (sort, cursor) => QueueLibraryDbQuery(
        sortMode: sort,
        cursor: cursor,
        albumArtist: 'Some Artist',
      ),
      'quality-hires': (sort, cursor) => QueueLibraryDbQuery(
        sortMode: sort,
        cursor: cursor,
        quality: ' HiRes ',
      ),
      'quality-cd': (sort, cursor) =>
          QueueLibraryDbQuery(sortMode: sort, cursor: cursor, quality: 'cd'),
      'quality-lossy': (sort, cursor) =>
          QueueLibraryDbQuery(sortMode: sort, cursor: cursor, quality: 'lossy'),
      'format-m4a': (sort, cursor) =>
          QueueLibraryDbQuery(sortMode: sort, cursor: cursor, format: 'M4A'),
      'format-unknown': (sort, cursor) =>
          QueueLibraryDbQuery(sortMode: sort, cursor: cursor, format: 'x_y%'),
      for (final metadata in [
        'complete',
        'missing-any',
        'missing-year',
        'missing-genre',
        'missing-album-artist',
        'missing-track-number',
        'missing-disc-number',
        'missing-artist',
        'incorrect-isrc-format',
        'missing-isrc',
        'missing-label',
        'missing-lyrics',
        'has-replaygain',
        'missing-replaygain',
        'incomplete-album',
        'unknown-album-completeness',
        'unknown-metadata',
      ])
        'metadata-$metadata': (sort, cursor) => QueueLibraryDbQuery(
          sortMode: sort,
          cursor: cursor,
          metadata: metadata,
        ),
      'single-track-albums': (sort, cursor) => QueueLibraryDbQuery(
        sortMode: sort,
        cursor: cursor,
        includeSingleTrackAlbums: true,
      ),
      'single-track-albums-incomplete': (sort, cursor) => QueueLibraryDbQuery(
        sortMode: sort,
        cursor: cursor,
        includeSingleTrackAlbums: true,
        metadata: 'incomplete-album',
      ),
      'combined': (sort, cursor) => QueueLibraryDbQuery(
        sortMode: sort,
        cursor: cursor,
        source: 'downloaded',
        filterMode: 'singles',
        searchQuery: 'hello',
        albumArtist: 'Some Artist',
        quality: 'hires',
        format: 'flac',
        metadata: 'missing-genre',
        limit: 7,
        offset: 21,
      ),
      'combined-local': (sort, cursor) => QueueLibraryDbQuery(
        sortMode: sort,
        cursor: cursor,
        source: 'local',
        filterMode: 'singles',
        searchQuery: 'hello',
        albumArtist: 'Some Artist',
        quality: 'cd',
        format: 'ogg',
        metadata: 'unknown-album-completeness',
        limit: 7,
        offset: 21,
      ),
    };

/// SHA-256 of the normalized SQL and bound arguments of every query each case
/// issues. Captured from 3dcbae367 before changing full queue reads. A
/// mismatch means the Library order, filter or paging SQL changed.
const _expectedDigests = <String, String>{
  'sort:latest':
      '08c101ac5c52e0bc5d2a35f190989a4078b303e4e3e8fb025810dc6be396aeb6',
  'sort:oldest':
      '1fdfb2268c0e04c76337f6518d2b64cdec3d238f6a5a05fcf1be4821a2c4cf00',
  'sort:a-z':
      'a62fa6f5db031647f3e64d0a248ff7a32f2642bdd3056c35ba3f1e8263a9a3e2',
  'sort:z-a':
      '1f7bded68919bf9192ffde28f8c05e7a58ee6521a99f470e9986848f6d19aee8',
  'sort:artist-asc':
      '6e47e44327b49df8bf73f79c69a49664caa18388d9183af83e1feaf743accbd0',
  'sort:artist-desc':
      '62f4e724f797d5dc80dd6bf2a8af64e60141c9744ef54191f087c916058ab195',
  'sort:album-asc':
      '5c00735e1b1bf481e42844dc2c3f212b21586a0196ccd7b627a49c160c18585a',
  'sort:album-desc':
      '84d8874c30c0f2a4e94663fad4bded9f24394a3a60912f2e2d4277858aee4310',
  'sort:release-oldest':
      'a7b38421442392a09179add214c3ec9dfd800f04bec9113bcf346aea5b6b78dc',
  'sort:release-newest':
      '81571b8bfd3e916b1766dcb9a8157c798f52e5c29e3432b1afae2cba77a323c5',
  'sort:genre-asc':
      '70835a7960a27254c728d92b0d2d3c93499f91308c8d943036f9ad71097b9ac7',
  'sort:genre-desc':
      'e5604c124c2e926b934e2ba4d7c18c0b628c98b9cd33753452e541999f33c25e',
  'sort:size-asc':
      'c22c74e1c71eb1b75632b639a2162545d815166ae7534521ce60ded09f53a51e',
  'sort:size-desc':
      '6bec3e4ca91230b380eaa8c5f48c978bfe6eb8345e720df4ffddb63567c71df8',
  'sort:unknown-sort':
      '08c101ac5c52e0bc5d2a35f190989a4078b303e4e3e8fb025810dc6be396aeb6',
  'filter:default':
      '87c19a6b4b60ea600524422475976cf5a9dff1e5832e05dbddaf646d474c7e21',
  'filter:source-downloaded':
      '3033bcece501e03c0b5188dee51470ce72bd80cff992d27735afe9b438da50a8',
  'filter:source-local':
      'e22abd6e8bbe563ed3d399bb7fe60e7fabd43b003bd9288ef5507bf0f3463b38',
  'filter:source-other':
      '9ee9116882a6ee0ba89e97671b97cf5eb2a6b97b45ff9343c91165f954708a28',
  'filter:no-local':
      '3033bcece501e03c0b5188dee51470ce72bd80cff992d27735afe9b438da50a8',
  'filter:no-local-source-local':
      'bc2302a433701952fbf54fd6b51d5465fc6f381caa9e0c6a142b9ac670547e3a',
  'filter:singles':
      '6a276426920cb19ce4b675c1e4deb2652618e525ada79d188baf2a2f58a1e745',
  'filter:singles-downloaded':
      '65807f1a5f97cdd65deba795d3d863eafc2c4a04daa765d71c29f5b2e5bc05f9',
  'filter:search':
      '8d4c9819c5806d721091dc6c94be01c4ba5aad265eba8cfb516cfed9083b8f17',
  'filter:album-artist':
      '657d48e866a702b847d418e965fa781364cac3c8b64cb4c52b077d6232f6d1ed',
  'filter:quality-hires':
      'd438231878e03b75e1edee0d597fb96305b4fc51a1b2d54525182d5ed5e0d4b4',
  'filter:quality-cd':
      'dec4e852f6236ec2a3b3e93a8115b082630a9279c00de64196933f1e6e19d85a',
  'filter:quality-lossy':
      '382f7e4cbd82c4aeac6c0ec151d01bfe60d29e1639352dfc3f38da30df9fe8a2',
  'filter:format-m4a':
      '3d4574f7bfc59cec96a0f38d4f2476a153109471e6a9dad24d9f4722348b3b3f',
  'filter:format-unknown':
      '73d533a60f086257ff080d90540aefa1af16f64e0e9d3d3202af858da73ef7b3',
  'filter:metadata-complete':
      '239efe0e123dc16c341ac855df46b2625d3e22bb1842bdeb3a1e31b392cb587c',
  'filter:metadata-missing-any':
      '419714e555990eba08412628851b2f0457e219b1f00d9b36a822b6209c50f4d5',
  'filter:metadata-missing-year':
      'd918343c6766d204e7eddb23e76fedad5849a4278d8c91504a83ac1b1df04c0b',
  'filter:metadata-missing-genre':
      '6ef4dba4d823c7dd52c392905e98c7a71aea57ef2ee0f12c18891387db97c057',
  'filter:metadata-missing-album-artist':
      'c246201a5187d7bb2c3cdd50e93bed6b85d138ec34512ba995ae66ad4bce993d',
  'filter:metadata-missing-track-number':
      'c3eea3666c8ca9a2beafc23122ef1e2bb63e87df491316106a79d9b35900f8b8',
  'filter:metadata-missing-disc-number':
      '7ada5c750283c55ad84e8cbd88e82307814d830906c18578e702997c9cc029d9',
  'filter:metadata-missing-artist':
      'ea9d13b828226c0579c12316d34c4ebe6725fd62b984f9e301379a1874939390',
  'filter:metadata-incorrect-isrc-format':
      '017bbe8dfa6dbba6bf41e5f268e9022205c8590a028a465e2a6ce748cf42a8e8',
  'filter:metadata-missing-isrc':
      '073dab3a19a8e004c816c76bf4e12dd24ed6fe22256bb2f1afd1d0f9ec497325',
  'filter:metadata-missing-label':
      'ee93a8ef0353816c5f401ba40e772dc8196acb38595fcce7cea4d39ab219875b',
  'filter:metadata-missing-lyrics':
      '8a1af239b6fcd12d4f3efece5bc70bd563baf1ea3f2a92a62e6cb44e65e6e574',
  'filter:metadata-has-replaygain':
      '15fe5af26b375f46a656ef006f8a5eae41028304a6d569e2645737545b236ad7',
  'filter:metadata-missing-replaygain':
      '4ad2b4727319e0bd384bb122ec3f6b3df7681c3efca221e1d9ab770c5ca72030',
  'filter:metadata-incomplete-album':
      'd658a2bc49c639dac5e3b7903acc35dd845509e548eb56fbbb9e2c1095c4dc68',
  'filter:metadata-unknown-album-completeness':
      'cae981bc0efbc160a87a6ba79d95dddbd7b25cfa7df7acf6a8bed3b41c220713',
  'filter:metadata-unknown-metadata':
      '387add07a8a3930da94c8692d08bee1a1dff373225d29bb76f3eb43ec34fd2b0',
  'filter:single-track-albums':
      'f1a2df58166c0881a80f099f3a84406a77865654d0518d1ecdd438a12f73bc46',
  'filter:single-track-albums-incomplete':
      'd658a2bc49c639dac5e3b7903acc35dd845509e548eb56fbbb9e2c1095c4dc68',
  'filter:combined':
      '1f1c48833ffed5e7081c1c9d6c3c806410e917b7477ed2194f5a10263eb68ded',
  'filter:combined-local':
      '853fdf79274c4135dd6ea9da3179584ccf11f83b5dc48537e3b5d9e5aaf7a828',
};

/// Each shadow check of the snapshot SQL, with the row check it replaces.
final _rowChecks = {
  for (final includeLocal in [true, false])
    _normalized(
      albumInventorySql(includeLocal: includeLocal, shadowSnapshot: true),
    ): _normalized(
      albumInventorySql(includeLocal: includeLocal),
    ),
  for (final alias in ['l', 'candidate'])
    _normalized(sqlite.libraryNotShadowedSql(alias, snapshot: true)):
        _normalized(sqlite.libraryNotShadowedSql(alias)),
};
final _snapshotSql = <String>[];

/// Also issues the shadow-snapshot SQL, which must equal the pinned SQL once
/// each shadow check is put back to its row check.
Future<String> _digest(
  Future<void> Function(LibraryQueueStore store) issue,
) async {
  final queries = <String>[];
  for (final fts in [false, true]) {
    final db = _RecordingDatabase();
    await issue(LibraryQueueStore(db, historyFts: fts, localFts: fts));
    queries.addAll(db.queries);
    final snapshot = _RecordingDatabase();
    await issue(
      LibraryQueueStore(
        snapshot,
        historyFts: fts,
        localFts: fts,
        shadowSnapshot: true,
      ),
    );
    _snapshotSql.addAll(snapshot.queries);
    expect([
      for (final sql in snapshot.queries)
        _rowChecks.entries.fold(
          sql,
          (sql, check) => sql.replaceAll(check.key, check.value),
        ),
    ], db.queries);
  }
  return sha256.convert(utf8.encode(queries.join('\n---\n'))).toString();
}

void main() {
  test(
    'album filters read genres once per source and bind both queries',
    () async {
      final tags = CountingList([' Jazz ', 'Soul']);
      final db = _RecordingDatabase();
      final store = LibraryQueueStore(db, historyFts: true, localFts: false);
      await store.albumPage(
        QueueLibraryDbQuery(
          genreTags: tags,
          searchQuery: 'Music',
          combineAlbumSources: true,
          includeLocal: true,
        ),
      );
      final args =
          jsonDecode(db.queries.single.split('\n').last) as List<dynamic>;
      expect(args, [
        'jazz',
        'soul',
        '"music"',
        'jazz',
        'soul',
        '"music"',
        'jazz',
        'soul',
        '%music%',
        'jazz',
        'soul',
        '%music%',
        100,
        0,
      ]);
      expect(tags.reads, tags.length * 2);
    },
  );

  group('read-only playback cursor fallback', () {
    late _ReadOnlyDatabase db;
    late LibraryQueueStore store;
    const request = QueueLibraryDbQuery(sortMode: 'artist-asc');

    setUp(() {
      db = _ReadOnlyDatabase();
      store = LibraryQueueStore(db, historyFts: false, localFts: false);
    });

    test('sorts once, reads bounded batches and skips blank paths', () async {
      final ids = await store.playbackTracks(
        request,
        (row) => row['id'] as int,
      );
      expect(ids, [
        for (var i = 0; i < 1500; i++)
          if (i != 1) i,
      ]);
      expect(db.bufferSize, inInclusiveRange(1, 1499));
      expect(db.queries.single.split('ORDER BY'), hasLength(2));
      expect(db.queries.single, isNot(contains(' LIMIT ')));
      expect(db.cursor.closes, 1);
    });

    test(
      'a cancelled read releases the cursor and drops partial results',
      () async {
        var cancelled = true;
        Future<List<int>> read() => store.playbackTracks(request, (row) {
          final id = row['id'] as int;
          if (id == 520) cancelled = true;
          return id;
        }, isCancelled: () => cancelled);
        expect(await read(), isEmpty);
        expect(db.queries, isEmpty);
        cancelled = false;
        expect(await read(), isEmpty);
        expect(db.cursor.position, lessThan(522));
        expect(db.cursor.closes, 1);
      },
    );

    test('a failed decode also releases the cursor', () async {
      await expectLater(
        store.playbackTracks<int>(request, (_) => throw StateError('bad row')),
        throwsStateError,
      );
      expect(db.cursor.closes, 1);
    });
  });

  test(
    'queue SQL is pinned for every sort mode, filter and page shape',
    () async {
      final actual = <String, String>{};
      for (final sort in _sortModes) {
        actual['sort:$sort'] = await _digest((store) async {
          for (final cursor in [null, _cursor4, _cursor5]) {
            final request = QueueLibraryDbQuery(sortMode: sort, cursor: cursor);
            await store.trackPage(request);
            await store.albumPage(request);
          }
          final paged = QueueLibraryDbQuery(
            sortMode: sort,
            limit: 20,
            offset: 40,
          );
          await store.trackPage(paged);
          await store.albumPage(paged);
        });
      }
      for (final MapEntry(key: name, value: build) in _filters.entries) {
        actual['filter:$name'] = await _digest((store) async {
          for (final (sort, cursor) in [
            ('latest', null),
            ('latest', _cursor4),
            ('size-desc', null),
            ('size-desc', _cursor5),
            ('album-asc', _cursor4),
          ]) {
            final request = build(sort, cursor);
            await store.trackPage(request);
            await store.albumPage(request);
            await store.counts(request);
            await store.artistPage(request);
          }
        });
      }
      final mismatches = [
        for (final MapEntry(:key, :value) in actual.entries)
          if (_expectedDigests[key] != value) "    '$key': '$value',",
      ];
      expect(
        mismatches,
        isEmpty,
        reason: 'Changed SQL digests:\n${mismatches.join('\n')}',
      );
      expect(_expectedDigests.keys, unorderedEquals(actual.keys));
      // No snapshot query probes a row's path keys against History.
      expect(
        _snapshotSql.where((sql) => sql.contains('history_path_keys')),
        isEmpty,
      );
      expect(
        _snapshotSql.where((sql) => sql.contains('library_shadowed')),
        isNotEmpty,
      );
    },
  );
}
