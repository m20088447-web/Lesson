// تشغيل: dart run test/core_test.dart
import 'dart:convert';

import '../lib/core/streamable.dart';
import '../lib/core/models.dart';

int _fails = 0;
void check(String name, Object? actual, Object? expected) {
  if ('$actual' != '$expected') {
    _fails++;
    print('FAIL $name: got <$actual> expected <$expected>');
  } else {
    print('ok   $name');
  }
}

Future<void> main() async {
  // ---- extractCode
  check('url', extractCode('https://streamable.com/2yfp3c'), '2yfp3c');
  check('url no scheme', extractCode('streamable.com/AbC123'), 'abc123');
  check(
    'embed url',
    extractCode('https://streamable.com/e/zk7ep0?autoplay=1'),
    'zk7ep0',
  );
  check('query', extractCode('https://streamable.com/zk7ep0?x=1'), 'zk7ep0');
  check('bare', extractCode('uh60j3'), 'uh60j3');
  check('too short', extractCode('ab'), null);
  check('garbage', extractCode('هذا'), null);

  // ---- parseInput
  final lines = parseInput('''
**الدوال**
```
https://streamable.com/2yfp3c
uh60j3
```
# كهربية ساكنة
https://streamable.com/hvrp20 https://streamable.com/67fu3n
تربية إسلامية
bad!!
''');
  check('count', lines.length, 8);
  check('h1', lines[0].heading, 'الدوال');
  check('l1', lines[1].code, '2yfp3c');
  check('l2', lines[2].code, 'uh60j3');
  check('h2', lines[3].heading, 'كهربية ساكنة');
  check('l3', lines[4].code, 'hvrp20');
  check('l4', lines[5].code, '67fu3n');
  check('h3', lines[6].heading, 'تربية إسلامية');
  check('invalid', lines[7].invalid, true);

  // ---- StreamableClient (شبكة وهمية)
  final calls = <String>[];
  Future<HttpReply> fake(Uri u, Map<String, String> h) async {
    calls.add(u.toString());
    final s = u.toString();
    if (s.contains('/videos/good01')) {
      return HttpReply(
        200,
        jsonEncode({
          'title': 'شرح الدوال 1',
          'thumbnail_url': '//cdn.example/t.jpg',
          'files': {
            'mp4': {'duration': 125.4},
          },
        }),
      );
    }
    if (s.contains('/videos/nope01')) return const HttpReply(404, '{}');
    if (s.contains('/videos/auth01')) {
      return HttpReply(
        h.containsKey('Authorization') ? 200 : 401,
        jsonEncode({'title': 'مع حساب'}),
      );
    }
    if (s.contains('/videos/oemb01')) return const HttpReply(500, '');
    if (s.contains('oembed') && s.contains('oemb01')) {
      return HttpReply(
        200,
        jsonEncode({'title': 'من oEmbed', 'thumbnail_url': 'https://x/y.jpg'}),
      );
    }
    throw Exception('network down');
  }

  final c = StreamableClient(fake);
  var r = await c.fetch('good01');
  check('ok state', r.state, FetchState.ok);
  check('ok title', r.title, 'شرح الدوال 1');
  check('ok thumb', r.thumb, 'https://cdn.example/t.jpg');
  check('ok dur', r.duration, 125);
  r = await c.fetch('nope01');
  check('404', r.state, FetchState.notFound);
  r = await c.fetch('oemb01');
  check('oembed fallback', r.title, 'من oEmbed');
  r = await c.fetch('down01');
  check('network error', r.state, FetchState.networkError);
  final withAuth = StreamableClient(fake, username: 'u', password: 'p');
  r = await withAuth.fetch('auth01');
  check('auth', r.title, 'مع حساب');

  final all = await c.fetchAll(['good01', 'nope01', 'oemb01'], concurrency: 2);
  check(
    'fetchAll order',
    all.map((e) => e.state.name).join(','),
    'ok,notFound,ok',
  );

  // ---- models roundtrip
  final lib = Subject(
    id: 's',
    title: 'فيزياء',
    units: [
      Unit(
        id: 'u',
        title: 'وحدة',
        lessons: [
          Lesson(
            id: 'l',
            code: 'abc123',
            title: 't',
            status: LessonStatus.ok,
            fav: true,
          ),
        ],
      ),
    ],
  );
  final back = Subject.fromJson(
    jsonDecode(jsonEncode(lib.toJson())) as Map<String, dynamic>,
  );
  check('roundtrip', back.units.first.lessons.first.status, LessonStatus.ok);
  check('roundtrip fav', back.units.first.lessons.first.fav, true);
  check('duration', formatDuration(3725), '1:02:05');
  check('duration short', formatDuration(125), '02:05');

  if (_fails > 0) {
    print('\n$_fails FAILED');
    throw Exception('tests failed');
  }
  print('\nALL PASSED');
}
