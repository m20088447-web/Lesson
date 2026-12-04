import 'package:flutter/material.dart';

import '../core/models.dart';
import '../state.dart';
import 'common.dart';
import 'import_screen.dart';
import 'player.dart';

class SubjectScreen extends StatelessWidget {
  final String subjectId;
  const SubjectScreen({super.key, required this.subjectId});

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final subject = st.subjectById(subjectId);
    if (subject == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('المادة غير موجودة')),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(subject.title),
        actions: [
          IconButton(
            tooltip: 'استيراد روابط',
            icon: const Icon(Icons.playlist_add),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ImportScreen(subjectId: subject.id),
              ),
            ),
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'unit') {
                final t = await askText(context, 'وحدة جديدة');
                if (t != null) st.addUnit(subject, t);
              } else if (v == 'recheck') {
                final bad = subject.allLessons
                    .where((l) => l.status != LessonStatus.ok)
                    .toList();
                if (bad.isEmpty) {
                  toast(context, 'كل الدروس مؤكدة');
                  return;
                }
                toast(context, 'جاري إعادة فحص ${bad.length} درس...');
                final fixed = await st.recheck(bad);
                if (context.mounted)
                  toast(context, 'تم تأكيد $fixed من ${bad.length}');
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'unit', child: Text('إضافة وحدة')),
              PopupMenuItem(
                value: 'recheck',
                child: Text('إعادة فحص غير المؤكد'),
              ),
            ],
          ),
        ],
      ),
      body: subject.units.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'لا توجد وحدات.\nاضغط زر الاستيراد في الأعلى والصق الروابط — '
                  'الأسطر التي تبدأ بـ # تصبح وحدات.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(10),
              children: [
                for (final u in subject.units)
                  _UnitCard(subject: subject, unit: u),
              ],
            ),
    );
  }
}

class _UnitCard extends StatelessWidget {
  final Subject subject;
  final Unit unit;
  const _UnitCard({required this.subject, required this.unit});

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final done = unit.lessons.where((l) => l.done).length;
    return Card(
      child: ExpansionTile(
        key: PageStorageKey(unit.id),
        title: Text(
          unit.title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text('${unit.lessons.length} درس • مكتمل $done'),
        childrenPadding: EdgeInsets.zero,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              TextButton.icon(
                icon: const Icon(Icons.playlist_add, size: 18),
                label: const Text('استيراد'),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        ImportScreen(subjectId: subject.id, unitId: unit.id),
                  ),
                ),
              ),
              TextButton.icon(
                icon: const Icon(Icons.add, size: 18),
                label: const Text('درس'),
                onPressed: () async {
                  final t = await askText(
                    context,
                    'رابط أو كود الفيديو',
                    hint: 'https://streamable.com/xxxxxx',
                  );
                  if (t == null || !context.mounted) return;
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ImportScreen(
                        subjectId: subject.id,
                        unitId: unit.id,
                        initialText: t,
                      ),
                    ),
                  );
                },
              ),
              const Spacer(),
              PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'rename') {
                    final t = await askText(
                      context,
                      'تعديل اسم الوحدة',
                      initial: unit.title,
                    );
                    if (t != null) st.renameUnit(unit, t);
                  } else if (v == 'up') {
                    st.moveUnit(subject, unit, -1);
                  } else if (v == 'down') {
                    st.moveUnit(subject, unit, 1);
                  } else if (v == 'delete') {
                    final ok = await confirm(
                      context,
                      'حذف الوحدة؟',
                      'سيتم حذف "${unit.title}" وكل دروسها.',
                    );
                    if (ok) st.deleteUnit(subject, unit);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'rename', child: Text('تعديل الاسم')),
                  PopupMenuItem(value: 'up', child: Text('تحريك للأعلى')),
                  PopupMenuItem(value: 'down', child: Text('تحريك للأسفل')),
                  PopupMenuItem(value: 'delete', child: Text('حذف')),
                ],
              ),
            ],
          ),
          if (unit.lessons.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('لا توجد دروس في هذه الوحدة'),
            ),
          for (final l in unit.lessons)
            LessonTile(lesson: l, unit: unit, playlist: unit.lessons),
        ],
      ),
    );
  }
}

class LessonTile extends StatelessWidget {
  final Lesson lesson;
  final Unit? unit; // لإتاحة الحذف والتحريك
  final List<Lesson> playlist;
  final String? extra;
  const LessonTile({
    super.key,
    required this.lesson,
    required this.playlist,
    this.unit,
    this.extra,
  });

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final l = lesson;
    final statusText = l.status == LessonStatus.notFound
        ? 'الكود غير موجود'
        : l.status == LessonStatus.unverified
        ? 'غير مؤكد'
        : '';
    final sub = [
      if (extra != null) extra!,
      l.code,
      formatDuration(l.duration),
      statusText,
    ].where((e) => e.isNotEmpty).join(' • ');
    return ListTile(
      leading: Icon(
        l.done ? Icons.check_circle : Icons.play_circle_outline,
        color: l.done ? Colors.green : cs.primary,
        size: 30,
      ),
      title: Text(l.title),
      subtitle: Text(
        sub,
        style: TextStyle(
          color: l.status == LessonStatus.ok ? null : cs.error,
          fontSize: 12,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (l.fav) const Icon(Icons.star, color: Colors.amber, size: 20),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'fav') {
                st.toggleFav(l);
              } else if (v == 'done') {
                st.toggleDone(l);
              } else if (v == 'edit') {
                await _edit(context, st);
              } else if (v == 'copy') {
                await copyText(context, l.url, 'تم نسخ الرابط');
              } else if (v == 'recheck') {
                await st.recheck([l]);
                if (context.mounted) {
                  toast(
                    context,
                    l.status == LessonStatus.ok
                        ? 'الرابط صحيح'
                        : 'ما زال غير مؤكد',
                  );
                }
              } else if (unit != null) {
                if (v == 'up') st.moveLesson(unit!, l, -1);
                if (v == 'down') st.moveLesson(unit!, l, 1);
                if (v == 'delete') {
                  final ok = await confirm(context, 'حذف الدرس؟', l.title);
                  if (ok) st.deleteLesson(unit!, l);
                }
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'fav',
                child: Text(l.fav ? 'إزالة من المفضلة' : 'إضافة للمفضلة'),
              ),
              PopupMenuItem(
                value: 'done',
                child: Text(l.done ? 'إلغاء الإكمال' : 'تم الإكمال'),
              ),
              const PopupMenuItem(
                value: 'edit',
                child: Text('تعديل العنوان/الكود'),
              ),
              const PopupMenuItem(
                value: 'recheck',
                child: Text('إعادة فحص الرابط'),
              ),
              const PopupMenuItem(value: 'copy', child: Text('نسخ الرابط')),
              if (unit != null) ...const [
                PopupMenuItem(value: 'up', child: Text('تحريك للأعلى')),
                PopupMenuItem(value: 'down', child: Text('تحريك للأسفل')),
                PopupMenuItem(value: 'delete', child: Text('حذف')),
              ],
            ],
          ),
        ],
      ),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              PlayerScreen(playlist: playlist, index: playlist.indexOf(l)),
        ),
      ),
    );
  }

  Future<void> _edit(BuildContext context, AppState st) async {
    final t = TextEditingController(text: lesson.title);
    final c = TextEditingController(text: lesson.url);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل الدرس'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: t,
              decoration: const InputDecoration(labelText: 'العنوان'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: c,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(labelText: 'الرابط أو الكود'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (ok == true) {
      st.editLesson(lesson, title: t.text, code: c.text);
      if (lesson.status == LessonStatus.unverified) {
        await st.recheck([lesson]);
      }
    }
  }
}
