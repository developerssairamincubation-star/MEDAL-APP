import 'package:flutter_test/flutter_test.dart';
import 'package:medal/core/seek/seek_chapter_viewer_screen.dart';
import 'package:medal/modules/authority/models/authority_models.dart';

SeekChapterVideo _v(String id, {bool done = false}) =>
    SeekChapterVideo(id: id, kind: 'youtube', done: done, pct: done ? 1 : 0.4);

void main() {
  group('SeekChapterGate: a chapter can only be completed after its videos', () {
    test('not while the page is still loading', () {
      final gate = SeekChapterGate(ready: false, videos: [_v('a', done: true)], scrolledToEnd: true);
      expect(gate.canComplete, isFalse);
    });

    test('not while any video is unwatched', () {
      final gate = SeekChapterGate(
        ready: true,
        videos: [_v('a', done: true), _v('b')],
        scrolledToEnd: true,
      );
      expect(gate.canComplete, isFalse);
      expect(gate.message, contains('1 of 2'));
    });

    test('yes once every video is watched', () {
      final gate = SeekChapterGate(
        ready: true,
        videos: [_v('a', done: true), _v('b', done: true)],
        scrolledToEnd: false,
      );
      expect(gate.canComplete, isTrue);
    });

    test('a chapter without videos needs to be read to the end', () {
      expect(const SeekChapterGate(ready: true, videos: [], scrolledToEnd: false).canComplete, isFalse);
      expect(const SeekChapterGate(ready: true, videos: [], scrolledToEnd: true).canComplete, isTrue);
    });
  });

  test('every SEEK lesson links to its chapter on the official course site', () {
    final lessons = [for (final m in SeekCourseContent.modules) ...m.lessons];
    expect(lessons, hasLength(13));
    expect(lessons.map((l) => l.key).toSet(), hasLength(13));
    for (final l in lessons) {
      final uri = Uri.parse(l.url);
      expect(uri.host, 'www.framerspace.com', reason: l.title);
      expect(uri.queryParameters['cid'], '64815e6241de0ce10ee9c717', reason: l.title);
      expect(uri.queryParameters['mid'], isNotEmpty, reason: l.title);
    }
  });
}
