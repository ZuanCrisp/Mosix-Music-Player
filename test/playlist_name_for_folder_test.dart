import 'package:flutter_test/flutter_test.dart';
import 'package:mosix/screens/settings/library_settings_page.dart';

void main() {
  test('a folder playlist is named after the last folder', () {
    expect(
      playlistNameForFolder('/storage/emulated/0/Music/LaguKeren'),
      'LaguKeren',
    );
    expect(
      playlistNameForFolder('/storage/emulated/0/Music/LaguKeren/'),
      'LaguKeren',
    );
    expect(
      playlistNameForFolder(
        'content://com.android.externalstorage.documents/tree/primary%3AMusic%2FLaguKeren',
      ),
      'LaguKeren',
    );
    expect(playlistNameForFolder('primary:Music/LaguKeren'), 'LaguKeren');
    expect(playlistNameForFolder('primary:LaguKeren'), 'LaguKeren');
    expect(playlistNameForFolder(r'C:\Users\me\Music\LaguKeren'), 'LaguKeren');
    expect(playlistNameForFolder('LaguKeren'), 'LaguKeren');
  });
}
