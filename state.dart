import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'core/models.dart';
import 'core/streamable.dart';

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);
  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// قراءة بدون اشتراك (تصلح داخل initState).
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

Future<HttpReply> _httpGet(Uri u, Map<String, String> h) async {
  final r = await http.get(u, headers: h).timeout(const Duration(seconds: 15));
  return HttpReply(
    r.statusCode,
    utf8.decode(r.bodyBytes, allowMalformed: true),
  );
}

class AppState extends ChangeNotifier {
  List<Subject> subjects = [];
  String username = '';
  String password = '';
  bool loginDone = false;
  late SharedPreferences _prefs;
  int _counter = 0;

  String newId() => '${DateTime.now().microsecondsSinceEpoch}_${_counter++}';

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    username = _prefs.getString('streamable_user') ?? '';
    password = _prefs.getString('streamable_pass') ?? '';
    loginDone = _prefs.getBool('login_done') ?? false;
    final raw = _prefs.getString('library');
    if (raw != null && raw.isNotEmpty) {
      try {
        subjects = (jsonDecode(raw) as List)
            .map((e) => Subject.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      } catch (_) {
        subjects = [];
      }
    }
  }

  void _commit() {
    notifyListeners();
    _prefs.setString(
      'library',
      jsonEncode(subjects.map((s) => s.toJson()).toList()),
    );
  }

  /// يُستدعى من شاشة الدخول الأولى (مع الحساب أو بدونه).
  void completeLogin(String u, String p) {
    loginDone = true;
    _prefs.setBool('login_done', true);
    setCredentials(u, p);
  }

  void setCredentials(String u, String p) {
    username = u.trim();
    password = p;
    _prefs.setString('streamable_user', username);
    _prefs.setString('streamable_pass', password);
    notifyListeners();
  }

  StreamableClient client() =>
      StreamableClient(_httpGet, username: username, password: password);

  // ------------------------------------------------------------- استعلامات
  Subject? subjectById(String id) {
    for (final s in subjects) {
      if (s.id == id) return s;
    }
    return null;
  }

  Set<String> allCodes() =>
      subjects.expand((s) => s.allLessons).map((l) => l.code).toSet();

  int get totalUnits => subjects.fold(0, (a, s) => a + s.units.length);
  Iterable<Lesson> get allLessons => subjects.expand((s) => s.allLessons);

  // --------------------------------------------------------------- المواد
  Subject addSubject(String title) {
    final s = Subject(id: newId(), title: title.trim());
    subjects.add(s);
    _commit();
    return s;
  }

  void renameSubject(Subject s, String title) {
    s.title = title.trim();
    _commit();
  }

  void deleteSubject(Subject s) {
    subjects.remove(s);
    _commit();
  }

  // --------------------------------------------------------------- الوحدات
  Unit addUnit(Subject s, String title) {
    final u = Unit(id: newId(), title: title.trim());
    s.units.add(u);
    _commit();
    return u;
  }

  void renameUnit(Unit u, String title) {
    u.title = title.trim();
    _commit();
  }

  void deleteUnit(Subject s, Unit u) {
    s.units.remove(u);
    _commit();
  }

  void moveUnit(Subject s, Unit u, int delta) => _move(s.units, u, delta);

  // --------------------------------------------------------------- الدروس
  Lesson addLesson(Unit u, String code, VideoInfo info) {
    final l = Lesson(id: newId(), code: code, title: code);
    _apply(l, info);
    u.lessons.add(l);
    _commit();
    return l;
  }

  /// إضافة جماعية بدون حفظ بعد كل عنصر.
  void addLessonsBatch(void Function() mutate) {
    mutate();
    _commit();
  }

  Lesson buildLesson(String code, VideoInfo info) {
    final l = Lesson(id: newId(), code: code, title: code);
    _apply(l, info);
    return l;
  }

  void _apply(Lesson l, VideoInfo info) {
    switch (info.state) {
      case FetchState.ok:
        l.status = LessonStatus.ok;
        if (info.title != null) l.title = info.title!;
        l.thumb = info.thumb ?? l.thumb;
        l.duration = info.duration ?? l.duration;
        break;
      case FetchState.notFound:
        l.status = LessonStatus.notFound;
        break;
      case FetchState.networkError:
        l.status = LessonStatus.unverified;
        break;
    }
  }

  void editLesson(Lesson l, {required String title, required String code}) {
    final c = extractCode(code);
    l.title = title.trim().isEmpty ? l.title : title.trim();
    if (c != null && c != l.code) {
      l.code = c;
      l.status = LessonStatus.unverified;
      l.thumb = null;
      l.duration = null;
    }
    _commit();
  }

  void deleteLesson(Unit u, Lesson l) {
    u.lessons.remove(l);
    _commit();
  }

  void moveLesson(Unit u, Lesson l, int delta) => _move(u.lessons, l, delta);

  void toggleDone(Lesson l) {
    l.done = !l.done;
    _commit();
  }

  void toggleFav(Lesson l) {
    l.fav = !l.fav;
    _commit();
  }

  void _move<T>(List<T> list, T item, int delta) {
    final i = list.indexOf(item);
    final j = i + delta;
    if (i < 0 || j < 0 || j >= list.length) return;
    list.removeAt(i);
    list.insert(j, item);
    _commit();
  }

  /// يعيد فحص الدروس عبر Streamable. يرجع عدد الدروس التي صارت مؤكدة.
  Future<int> recheck(
    List<Lesson> lessons, {
    void Function(int done, int total)? onProgress,
  }) async {
    final infos = await client().fetchAll(
      lessons.map((l) => l.code).toList(),
      onProgress: onProgress,
    );
    var fixed = 0;
    for (var i = 0; i < lessons.length; i++) {
      final wasOk = lessons[i].status == LessonStatus.ok;
      _apply(lessons[i], infos[i]);
      if (!wasOk && lessons[i].status == LessonStatus.ok) fixed++;
    }
    _commit();
    return fixed;
  }

  // -------------------------------------------------------------- التصدير
  String exportJson() =>
      const JsonEncoder.withIndent(' ')
          .convert(subjects.map((s) => s.toJson()).toList());

  /// يرجع null إذا نجح، أو رسالة الخطأ.
  String? importJson(String text) {
    try {
      final list = (jsonDecode(text) as List)
          .map((e) => Subject.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      subjects = list;
      _commit();
      return null;
    } catch (_) {
      return 'النص ليس نسخة احتياطية صالحة';
    }
  }

  String exportLinks() {
    final b = StringBuffer();
    for (final s in subjects) {
      for (final u in s.units) {
        if (u.lessons.isEmpty) continue;
        b.writeln('# ${s.title} - ${u.title}');
        for (final l in u.lessons) {
          b.writeln(l.url);
        }
        b.writeln();
      }
    }
    return b.toString().trim();
  }

  String exportCsv() {
    String q(String s) => '"${s.replaceAll('"', '""')}"';
    final b = StringBuffer('subject,unit,title,url,status,duration\n');
    for (final s in subjects) {
      for (final u in s.units) {
        for (final l in u.lessons) {
          b.writeln(
            [
              q(s.title),
              q(u.title),
              q(l.title),
              q(l.url),
              l.status.name,
              formatDuration(l.duration),
            ].join(','),
          );
        }
      }
    }
    return b.toString();
  }
}
