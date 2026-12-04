// نماذج البيانات: مادة -> وحدة -> درس. بدون أي اعتماد على Flutter.

enum LessonStatus { ok, notFound, unverified }

class Lesson {
  String id;
  String code;
  String title;
  String? thumb;
  int? duration; // بالثواني
  LessonStatus status;
  bool done;
  bool fav;

  Lesson({
    required this.id,
    required this.code,
    required this.title,
    this.thumb,
    this.duration,
    this.status = LessonStatus.unverified,
    this.done = false,
    this.fav = false,
  });

  String get url => 'https://streamable.com/$code';
  String get embedUrl => 'https://streamable.com/e/$code?autoplay=1';

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': code,
    'title': title,
    'thumb': thumb,
    'duration': duration,
    'status': status.name,
    'done': done,
    'fav': fav,
  };

  factory Lesson.fromJson(Map<String, dynamic> j) => Lesson(
    id: j['id'] as String,
    code: j['code'] as String,
    title: (j['title'] as String?) ?? (j['code'] as String),
    thumb: j['thumb'] as String?,
    duration: (j['duration'] as num?)?.toInt(),
    status: LessonStatus.values.firstWhere(
      (s) => s.name == j['status'],
      orElse: () => LessonStatus.unverified,
    ),
    done: (j['done'] as bool?) ?? false,
    fav: (j['fav'] as bool?) ?? false,
  );
}

class Unit {
  String id;
  String title;
  List<Lesson> lessons;
  Unit({required this.id, required this.title, List<Lesson>? lessons})
    : lessons = lessons ?? [];

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'lessons': lessons.map((l) => l.toJson()).toList(),
  };

  factory Unit.fromJson(Map<String, dynamic> j) => Unit(
    id: j['id'] as String,
    title: j['title'] as String,
    lessons: ((j['lessons'] as List?) ?? [])
        .map((e) => Lesson.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
  );
}

class Subject {
  String id;
  String title;
  List<Unit> units;
  Subject({required this.id, required this.title, List<Unit>? units})
    : units = units ?? [];

  Iterable<Lesson> get allLessons => units.expand((u) => u.lessons);

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'units': units.map((u) => u.toJson()).toList(),
  };

  factory Subject.fromJson(Map<String, dynamic> j) => Subject(
    id: j['id'] as String,
    title: j['title'] as String,
    units: ((j['units'] as List?) ?? [])
        .map((e) => Unit.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
  );
}

String formatDuration(int? seconds) {
  if (seconds == null || seconds <= 0) return '';
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final s = seconds % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}
