// قراءة الروابط وجلب بيانات الفيديو من Streamable.
// ملف Dart خالص (بدون Flutter) حتى يمكن اختباره.
import 'dart:convert';

/// سطر بعد التحليل: إما عنوان (وحدة) أو رابط/كود.
class ParsedLine {
  final String? heading;
  final String? code;
  final String raw;
  final bool invalid;
  const ParsedLine.heading(this.heading, this.raw)
    : code = null,
      invalid = false;
  const ParsedLine.link(this.code, this.raw) : heading = null, invalid = false;
  const ParsedLine.invalid(this.raw)
    : heading = null,
      code = null,
      invalid = true;
  bool get isHeading => heading != null;
}

final _urlRe = RegExp(
  r'streamable\.com/(?:[a-z]/)?([A-Za-z0-9]+)',
  caseSensitive: false,
);
final _bareRe = RegExp(r'^[A-Za-z0-9]{4,10}$');
final _hasNonAscii = RegExp(r'[^\x00-\x7F]');

/// يستخرج الكود من رابط كامل أو كود مجرد. يرجع null إن لم يصلح.
String? extractCode(String token) {
  final t = token.trim();
  if (t.isEmpty) return null;
  String? c;
  final m = _urlRe.firstMatch(t);
  if (m != null) {
    c = m.group(1);
  } else if (_bareRe.hasMatch(t)) {
    c = t;
  }
  if (c == null) return null;
  c = c.toLowerCase();
  if (c.length < 4 || c.length > 8) return null;
  return c;
}

/// يحلل نصًا لصقه المستخدم.
/// - سطر يبدأ بـ # أو محاط بـ ** أو نص عربي بلا رابط = عنوان وحدة.
/// - أسطر ``` تُتجاهل.
/// - كل رابط أو كود يُستخرج (يمكن وضع أكثر من واحد في السطر).
List<ParsedLine> parseInput(String text) {
  final out = <ParsedLine>[];
  for (final rawLine in const LineSplitter().convert(text)) {
    var line = rawLine.trim();
    if (line.isEmpty || line.startsWith('```')) continue;

    if (line.startsWith('#')) {
      final h = line.replaceFirst(RegExp(r'^#+\s*'), '').trim();
      if (h.isNotEmpty) out.add(ParsedLine.heading(h, rawLine));
      continue;
    }
    if (line.startsWith('**') && line.endsWith('**') && line.length > 4) {
      final h = line.substring(2, line.length - 2).trim();
      if (h.isNotEmpty) out.add(ParsedLine.heading(h, rawLine));
      continue;
    }
    if (!line.toLowerCase().contains('streamable.com') &&
        _hasNonAscii.hasMatch(line)) {
      out.add(ParsedLine.heading(line, rawLine));
      continue;
    }

    for (final token in line.split(RegExp(r'[\s,;،]+'))) {
      if (token.isEmpty) continue;
      final code = extractCode(token);
      out.add(
        code != null ? ParsedLine.link(code, token) : ParsedLine.invalid(token),
      );
    }
  }
  return out;
}

// ---------------------------------------------------------------- الشبكة

class HttpReply {
  final int status;
  final String body;
  const HttpReply(this.status, this.body);
}

typedef HttpGet = Future<HttpReply> Function(
  Uri url,
  Map<String, String> headers,
);

enum FetchState { ok, notFound, networkError }

class VideoInfo {
  final FetchState state;
  final String? title;
  final String? thumb;
  final int? duration;
  final String? message;
  const VideoInfo(
    this.state, {
    this.title,
    this.thumb,
    this.duration,
    this.message,
  });
}

String? _fixThumb(dynamic v) {
  if (v is! String || v.isEmpty) return null;
  return v.startsWith('//') ? 'https:$v' : v;
}

class StreamableClient {
  final HttpGet get;
  final String? username;
  final String? password;
  StreamableClient(this.get, {this.username, this.password});

  bool get _hasAuth =>
      (username ?? '').isNotEmpty && (password ?? '').isNotEmpty;

  Future<VideoInfo> fetch(String code) async {
    VideoInfo r = await _once(code);
    if (r.state == FetchState.networkError) {
      await Future<void>.delayed(const Duration(milliseconds: 600));
      r = await _once(code);
    }
    return r;
  }

  Future<VideoInfo> _once(String code) async {
    // 1) واجهة Streamable الرسمية (مع حساب اختياري كما في المشروع الأصلي)
    try {
      final headers = <String, String>{'Accept': 'application/json'};
      if (_hasAuth) {
        headers['Authorization'] =
            'Basic ${base64.encode(utf8.encode('$username:$password'))}';
      }
      final r = await get(
        Uri.parse('https://api.streamable.com/videos/$code'),
        headers,
      );
      if (r.status == 404) {
        return const VideoInfo(
          FetchState.notFound,
          message: 'الكود غير موجود في Streamable',
        );
      }
      if (r.status == 200) {
        final j = jsonDecode(r.body);
        if (j is Map) {
          int? dur;
          final files = j['files'];
          if (files is Map && files['mp4'] is Map) {
            final d = files['mp4']['duration'];
            if (d is num) dur = d.round();
          }
          final t = (j['title'] as String?)?.trim();
          return VideoInfo(
            FetchState.ok,
            title: (t == null || t.isEmpty) ? null : t,
            thumb: _fixThumb(j['thumbnail_url']),
            duration: dur,
          );
        }
      }
    } catch (_) {}

    // 2) احتياطي: oEmbed (لا يحتاج حسابًا)
    try {
      final r = await get(
        Uri.parse(
          'https://api.streamable.com/oembed.json?url='
          '${Uri.encodeComponent('https://streamable.com/$code')}',
        ),
        {'Accept': 'application/json'},
      );
      if (r.status == 404) {
        return const VideoInfo(
          FetchState.notFound,
          message: 'الكود غير موجود في Streamable',
        );
      }
      if (r.status == 200) {
        final j = jsonDecode(r.body);
        if (j is Map) {
          final t = (j['title'] as String?)?.trim();
          return VideoInfo(
            FetchState.ok,
            title: (t == null || t.isEmpty) ? null : t,
            thumb: _fixThumb(j['thumbnail_url']),
          );
        }
      }
    } catch (_) {}

    return const VideoInfo(
      FetchState.networkError,
      message: 'تعذر الاتصال أو رد غير متوقع',
    );
  }

  /// يجلب عدة أكواد بالتوازي (بحد أقصى [concurrency]) ويرجع النتائج بنفس الترتيب.
  Future<List<VideoInfo>> fetchAll(
    List<String> codes, {
    int concurrency = 5,
    void Function(int done, int total)? onProgress,
  }) async {
    final results = List<VideoInfo?>.filled(codes.length, null);
    var next = 0;
    var done = 0;
    Future<void> worker() async {
      while (true) {
        final i = next++;
        if (i >= codes.length) return;
        results[i] = await fetch(codes[i]);
        done++;
        onProgress?.call(done, codes.length);
      }
    }

    await Future.wait(
      List.generate(
        concurrency < codes.length ? concurrency : codes.length,
        (_) => worker(),
      ),
    );
    return results.cast<VideoInfo>();
  }
}
