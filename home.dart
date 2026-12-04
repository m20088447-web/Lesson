import 'package:flutter/material.dart';

import '../core/models.dart';
import '../state.dart';
import 'common.dart';
import 'search.dart';
import 'settings.dart';
import 'subject.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final total = st.allLessons.length;
    final done = st.allLessons.where((l) => l.done).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('منصتي التعليمية'),
        actions: [
          IconButton(
            tooltip: 'بحث',
            icon: const Icon(Icons.search),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const LessonsScreen()),
            ),
          ),
          IconButton(
            tooltip: 'المفضلة',
            icon: const Icon(Icons.star_outline),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const LessonsScreen(favOnly: true),
              ),
            ),
          ),
          IconButton(
            tooltip: 'الإعدادات',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('مادة جديدة'),
        onPressed: () async {
          final t = await askText(context, 'مادة جديدة', hint: 'مثال: فيزياء');
          if (t != null) st.addSubject(t);
        },
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _Stat('المواد', '${st.subjects.length}'),
                  _Stat('الوحدات', '${st.totalUnits}'),
                  _Stat('الدروس', '$total'),
                  _Stat('المكتملة', '$done'),
                ],
              ),
            ),
          ),
          if (st.subjects.isEmpty)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Text(
                'لا توجد مواد بعد.\nأضف مادة ثم افتحها واستورد الروابط.',
                textAlign: TextAlign.center,
              ),
            ),
          for (final s in st.subjects) _SubjectCard(subject: s),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  const _Stat(this.label, this.value);
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        value,
        style: Theme.of(context).textTheme.headlineSmall
            ?.copyWith(fontWeight: FontWeight.bold),
      ),
      Text(label),
    ],
  );
}

class _SubjectCard extends StatelessWidget {
  final Subject subject;
  const _SubjectCard({required this.subject});

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final lessons = subject.allLessons.toList();
    final done = lessons.where((l) => l.done).length;
    final bad = lessons.where((l) => l.status != LessonStatus.ok).length;
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
        title: Text(
          subject.title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${subject.units.length} وحدات • ${lessons.length} درس • مكتمل $done',
              ),
              if (bad > 0)
                Text(
                  '⚠ $bad درس يحتاج مراجعة',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: lessons.isEmpty ? 0 : done / lessons.length,
              ),
            ],
          ),
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (v) async {
            if (v == 'rename') {
              final t = await askText(
                context,
                'تعديل اسم المادة',
                initial: subject.title,
              );
              if (t != null) st.renameSubject(subject, t);
            } else if (v == 'delete') {
              final ok = await confirm(
                context,
                'حذف المادة؟',
                'سيتم حذف "${subject.title}" بكل وحداتها ودروسها.',
              );
              if (ok) st.deleteSubject(subject);
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'rename', child: Text('تعديل الاسم')),
            PopupMenuItem(value: 'delete', child: Text('حذف')),
          ],
        ),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SubjectScreen(subjectId: subject.id),
          ),
        ),
      ),
    );
  }
}
