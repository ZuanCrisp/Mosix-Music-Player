const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

function runtime(provider, globals) {
  let extension;
  const context = vm.createContext({
    URL, URLSearchParams,
    registerExtension(value) { extension = value; },
    log: { info() {}, debug() {}, warn() {}, error() {} },
    storage: { get() {}, set() {} },
    utils: { isDownloadCancelled: () => false, sleep() {}, randomUserAgent: () => 'test' },
    gobackend: { getLocalTime: () => ({ hour: 12, timezone: 'Europe/Paris' }) },
    ...globals,
  });
  vm.runInContext(fs.readFileSync(
    path.join(__dirname, '../sources', provider, 'index.js'), 'utf8'
  ), context);
  return { context, extension };
}
// Values from the extension's context have other prototypes.
const plain = value => JSON.parse(JSON.stringify(value));

// ---------- Spotify ----------

const sectionUri = 'spotify:section:0000000000000000000abc';
const picture = (hex, isFallback) => ({
  sources: [{ url: 'https://i.scdn.co/image/example', width: 640, height: 640 }],
  extractedColors: { colorDark: { hex, isFallback } },
});
const spotifyArtist = (n, image) => ({ content: { data: {
  uri: `spotify:artist:example${n}`, profile: { name: `Artist ${n}` }, visuals: { avatarImage: image },
} } });
const spotifyHome = (title, count) => ({ data: { home: { sectionContainer: { sections: { items: [
  { uri: sectionUri, data: { title }, sectionItems: {
    totalCount: 3,
    items: [spotifyArtist(1, picture('#AABBCC', false)), spotifyArtist(2, picture('#535353', true)),
      spotifyArtist(3, picture('red', false))].slice(0, count),
  } },
  { uri: 'spotify:section:0000000000000000000def', data: { title: { text: 'Songs' } }, sectionItems: {
    totalCount: 1,
    items: [{ content: { data: { uri: 'spotify:track:example', name: 'Song', albumOfTrack: { coverArt: picture('#010203', false) } } } }],
  } },
] } } } } });

function spotify(answer) {
  const { context, extension } = runtime('spotify-web', {});
  const payloads = [];
  context.ensureInitialized = () => {};
  context.query = payload => { payloads.push(plain(payload)); return answer(payload); };
  return { extension, payloads };
}

test('Spotify sends colours, totals and a link only for lists that hold more', () => {
  const { extension, payloads } = spotify(() => spotifyHome({ text: 'Artists' }, 2));
  const [artists, songs] = plain(extension.getHomeFeed().sections);
  assert.equal(artists.items[0].color, '#aabbcc');
  assert.ok(!('color' in artists.items[1]), 'a fallback colour is not the picture\'s');
  assert.equal(artists.total, 3);
  assert.equal(artists.more, sectionUri);
  assert.ok(!('layout' in artists));
  assert.equal(songs.layout, 'quick-picks');
  assert.equal(songs.items[0].color, '#010203');
  assert.ok(!('more' in songs));
  assert.ok(!('sectionItemsLimit' in payloads[0].variables));
});

test('Spotify section page returns only the asked list in one request', () => {
  const { extension, payloads } = spotify(() => spotifyHome({ transformedLabel: 'Artists' }, 3));
  const result = plain(extension.getHomeFeed({ section: sectionUri }));
  assert.equal(result.success, true);
  assert.deepEqual(result.sections.map(section => section.title), ['Artists']);
  assert.equal(result.sections[0].items.length, 3);
  assert.ok(!('color' in result.sections[0].items[2]), 'a malformed colour is dropped');
  assert.ok(!('more' in result.sections[0]));
  extension.getHomeFeed({ section: sectionUri });
  assert.equal(payloads.length, 1);
  assert.equal(payloads[0].variables.sectionItemsLimit, 100);
  const missing = plain(extension.getHomeFeed({ section: 'spotify:section:0000000000000000000zzz' }));
  assert.equal(missing.success, false);
  assert.deepEqual(missing.sections, []);
});

// ---------- YouTube Music ----------

const runs = (text, browseId, params) => ({ runs: [{ text, ...(browseId && {
  navigationEndpoint: { browseEndpoint: { browseId, params } },
}) }] });
const shelf = (title, contents) => ({ musicCarouselShelfRenderer: {
  header: { musicCarouselShelfBasicHeaderRenderer: { title } }, contents,
} });
const card = (name, browseId, aspectRatio = 'RATIO_SQUARE') => ({ musicTwoRowItemRenderer: {
  title: runs(name), subtitle: runs('Artist'), aspectRatio, navigationEndpoint: { browseEndpoint: { browseId } },
} });
const row = (rank, name, endpoint) => ({ musicResponsiveListItemRenderer: {
  flexColumns: [runs(name), { runs: [{ text: 'Example band' }, { text: ' • ' }, { text: '1M views' }] }]
    .map(text => ({ musicResponsiveListItemFlexColumnRenderer: { text } })),
  navigationEndpoint: endpoint,
  customIndexColumn: { musicCustomIndexColumnRenderer: { text: runs(String(rank)) } },
} });
const mood = (name, color, params) => ({ musicNavigationButtonRenderer: {
  buttonText: runs(name), solid: { leftStripeColor: color },
  clickCommand: { browseEndpoint: { browseId: 'FEmusic_moods_and_genres_category', params } },
} });
const youtubePage = (contents, header) => ({ header, contents: { singleColumnBrowseResultsRenderer: {
  tabs: [{ tabRenderer: { content: { sectionListRenderer: { contents } } } }],
} } });
const moodParams = 'ggExample_Mood-1%3D';
const youtubePages = {
  FEmusic_home: youtubePage([shelf(runs('Home list'), [card('List', 'VLPLexample')])]),
  FEmusic_explore: youtubePage([
    { gridRenderer: { items: [mood('Charts', 1, 'short')] } },
    shelf(runs('New albums', 'FEmusic_new_releases_albums'), [card('Album', 'MPREb_example')]),
    shelf(runs('Moods', 'FEmusic_moods_and_genres'), [mood('Calm', 0xff00a0ff, moodParams), mood('Broken', 1, '../x')]),
    shelf(runs('Trending', 'VLOLAKexample'), [row(1, 'Song', { watchEndpoint: { videoId: 'video1' } })]),
    shelf(runs('Videos'), [card('Video', 'MPREb_video', 'RATIO_RECTANGLE_16_9')]),
  ]),
  FEmusic_charts: youtubePage([
    shelf(runs('Top artists'), [row(1, 'Artist', { browseEndpoint: { browseId: 'UCexample' } })]),
    shelf(runs('Top shows'), [row(1, 'Show', { browseEndpoint: { browseId: 'MPSPexample' } })]),
  ]),
  FEmusic_new_releases_albums: youtubePage([
    { gridRenderer: { items: Array.from({ length: 120 }, (_, n) => card(`Album ${n}`, `MPREb_${n}`)) } },
  ], { musicHeaderRenderer: { title: runs('All albums') } }),
  FEmusic_moods_and_genres_category: youtubePage([
    shelf(runs('Slow', 'FEmusic_moods_and_genres_category', moodParams), [card('List', 'VLPLslow')]),
    { gridRenderer: { header: { gridHeaderRenderer: { title: runs('Spotlight') } }, items: [card('List', 'VLPLspot')] } },
    shelf(runs('Videos'), [card('Video', 'MPREb_video', 'RATIO_RECTANGLE_16_9')]),
  ]),
};

function youtube(broken = {}) {
  const requests = [];
  const { extension } = runtime('ytmusic-spotiflac', { fetch(url, options) {
    assert.equal(new URL(url).hostname, 'music.youtube.com');
    const body = JSON.parse(options.body);
    requests.push(body);
    if (broken[body.browseId]) return broken[body.browseId]();
    return { ok: true, json: () => youtubePages[body.browseId] };
  } });
  return { extension, requests };
}
const titles = feed => plain(feed.sections.map(section => section.title));

test('YouTube Music adds new albums, the song chart and top artists for every app', () => {
  const { extension, requests } = youtube();
  const sections = plain(extension.getHomeFeed().sections);
  assert.deepEqual(sections.map(section => section.title), ['Home list', 'New albums', 'Trending', 'Top artists']);
  const [home, albums, trending, artists] = sections;
  assert.deepEqual(Object.keys(home), ['uri', 'title', 'items']);
  assert.equal(albums.more, 'albums');
  assert.equal(trending.layout, 'quick-picks');
  assert.equal(trending.ranked, true);
  assert.equal(trending.items[0].artists, 'Example band');
  assert.ok(!('more' in trending));
  assert.equal(artists.ranked, true);
  assert.equal(artists.items[0].type, 'artist');
  assert.deepEqual(requests.map(body => body.browseId), ['FEmusic_home', 'FEmusic_explore', 'FEmusic_charts']);
});

test('YouTube Music sends moods only to apps that ask, with a cache of their own', () => {
  const { extension, requests } = youtube();
  assert.ok(!titles(extension.getHomeFeed()).includes('Moods'));
  const feed = plain(extension.getHomeFeed({ layouts: ['moods'] }));
  assert.deepEqual(feed.sections.find(section => section.layout === 'moods').items, [{
    id: `mood:${moodParams}`, type: 'category', name: 'Calm', provider_id: 'ytmusic-spotiflac', color: '#00a0ff',
  }]);
  assert.ok(!titles(extension.getHomeFeed()).includes('Moods'));
  assert.equal(requests.length, 6);
});

test('YouTube Music keeps the sections that arrived when an extra request fails', () => {
  const failures = [() => { throw new Error('offline'); }, () => ({ ok: false, status: 500 }), () => ({ ok: true, json: () => null })];
  for (const fail of failures) {
    const { extension, requests } = youtube({ FEmusic_explore: fail });
    const feed = extension.getHomeFeed({ layouts: ['moods'] });
    assert.equal(feed.success, true);
    assert.deepEqual(titles(feed), ['Home list', 'Top artists']);
    assert.equal(requests.length, 3, 'extras are not tried again');
  }
});

test('YouTube Music still reports a home page that does not load', () => {
  const { extension, requests } = youtube({ FEmusic_home: () => ({ ok: false, status: 500 }) });
  assert.equal(extension.getHomeFeed().success, false);
  assert.equal(requests.length, 1);
});

test('YouTube Music opens the album list and a mood, without music videos', () => {
  const { extension, requests } = youtube();
  const albums = extension.getHomeFeed({ section: 'albums' });
  assert.deepEqual(titles(albums), ['All albums']);
  assert.equal(albums.sections[0].items.length, 100);
  const calm = extension.getHomeFeed({ section: `mood:${moodParams}` });
  assert.deepEqual(titles(calm), ['Slow', 'Spotlight']);
  assert.equal(calm.sections[0].more, `mood:${moodParams}`);
  assert.equal(requests[1].params, moodParams);
  extension.getHomeFeed({ section: 'albums' });
  assert.equal(requests.length, 2);
  extension.initialize({ homeCountry: 'JP' });
  extension.getHomeFeed({ section: 'albums' });
  assert.equal(requests.length, 3, 'another country has its own list');
});

// ---------- Ids that come back from storage ----------

const badIds = {
  'spotify-web': ['', 'spotify:section:short', 'spotify:album:0000000000000000000abc', `${sectionUri}&x`],
  'ytmusic-spotiflac': ['', 'mood:', 'mood:../../browse', 'FEmusic_home', 'albums:1'],
};
for (const [provider, ids] of Object.entries(badIds)) {
  test(`${provider} refuses section ids it did not hand out, without a request`, () => {
    const offline = () => { throw new Error('unexpected request'); };
    const { extension } = runtime(provider, { fetch: offline, http: { get: offline, post: offline, request: offline } });
    for (const section of ids) {
      const result = plain(extension.getHomeFeed({ section }));
      assert.equal(result.success, false, section);
      assert.match(result.error, /^Unknown .* section$/);
      assert.deepEqual(result.sections, []);
    }
  });
}
