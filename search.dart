import 'package:flutter/material.dart';

import '../core/models.dart';
import '../state.dart';
import 'subject.dart';

class _Hit {
  final Subject subject;
  final Unit unit;
  final Lesson lesson;
  _Hit(this.subject, this.unit, this.lesson);
}

class LessonsScreen extends StatefulWidget {
  final bool favOnly;
  const LessonsScreen({super.key, this.favOnly = false});

  @override
  State<LessonsScreen> createState() => _LessonsScreenState();
}

class _LessonsScreenState extends State<LessonsScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final q = _q.trim().toLowerCase();
    final hits = <_Hit>[];
    for (final s in st.subjects) {
      for (final u in s.units) {
        for (final l in u.lessons) {
          if (widget.favOnly && !l.fav) continue;
          if (q.isNotEmpty &&
              !(l.title.toLowerCase().contains(q) ||
                  l.code.contains(q) ||
                  u.title.toLowerCase().contains(q) ||
                  s.title.toLowerCase().contains(q))) {
            continue;
          }
          hits.add(_Hit(s, u, l));
        }
      }
    }
    final playlist = hits.map((h) => h.lesson).toList();
    return Scaffold(
      appBar: AppBar(
        title: widget.favOnly
            ? const Text('المفضلة')
            : TextField(
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'ابحث في الدروس والوحدات والمواد...',
                  border: InputBorder.none,
                ),
                onChanged: (v) => setState(() => _q = v),
              ),
      ),
      body: hits.isEmpty
          ? Center(
              child: Text(
                widget.favOnly ? 'لا توجد دروس مفضلة' : 'لا توجد نتائج',
              ),
            )
          : ListView.builder(
              itemCount: hits.length,
              itemBuilder: (_, i) => LessonTile(
                lesson: hits[i].lesson,
                playlist: playlist,
                extra: '${hits[i].subject.title} › ${hits[i].unit.title}',
              ),
            ),
    );
  }
}
