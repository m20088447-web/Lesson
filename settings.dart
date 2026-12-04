import 'package:flutter/material.dart';

import '../core/models.dart';
import '../state.dart';
import 'common.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _user;
  late final TextEditingController _pass;
  String _progress = '';

  @override
  void initState() {
    super.initState();
    final st = AppScope.read(context);
    _user = TextEditingController(text: st.username);
    _pass = TextEditingController(text: st.password);
  }

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'حساب Streamable (اختياري)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          const Text(
            'غير مطلوب عادةً. إن كانت بعض الفيديوهات لا تعطي عنوانًا بدونه فأدخل بيانات حسابك.',
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _user,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(
              labelText: 'اسم المستخدم / البريد',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _pass,
            obscureText: true,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(
              labelText: 'كلمة المرور',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () {
              st.setCredentials(_user.text, _pass.text);
              toast(context, 'تم الحفظ');
            },
            child: const Text('حفظ'),
          ),
          const Divider(height: 36),
          Text('فحص الروابط', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.verified_outlined),
            label: Text(
              _progress.isEmpty ? 'إعادة فحص كل الدروس غير المؤكدة' : _progress,
            ),
            onPressed: () async {
              final bad = st.allLessons
                  .where((l) => l.status != LessonStatus.ok)
                  .toList();
              if (bad.isEmpty) {
                toast(context, 'كل الدروس مؤكدة');
                return;
              }
              final fixed = await st.recheck(
                bad,
                onProgress: (d, t) {
                  if (mounted) setState(() => _progress = 'جاري الفحص $d / $t');
                },
              );
              if (!mounted) return;
              setState(() => _progress = '');
              toast(context, 'تم تأكيد $fixed من ${bad.length}');
            },
          ),
          const Divider(height: 36),
          Text(
            'النسخ الاحتياطي والتصدير',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () =>
                copyText(context, st.exportJson(), 'تم نسخ النسخة الاحتياطية'),
            child: const Text('نسخ نسخة احتياطية كاملة (JSON)'),
          ),
          OutlinedButton(
            onPressed: () =>
                copyText(context, st.exportLinks(), 'تم نسخ الروابط'),
            child: const Text('نسخ كل الروابط مرتبة'),
          ),
          OutlinedButton(
            onPressed: () => copyText(
              context,
              st.exportCsv(),
              'تم النسخ (CSV يفتح في Excel)',
            ),
            child: const Text('نسخ جدول بالعناوين (CSV)'),
          ),
          OutlinedButton(
            onPressed: () async {
              final c = TextEditingController();
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('استعادة نسخة احتياطية'),
                  content: TextField(
                    controller: c,
                    maxLines: 6,
                    decoration: const InputDecoration(
                      hintText: 'الصق نص JSON هنا',
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('إلغاء'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('استعادة'),
                    ),
                  ],
                ),
              );
              if (ok != true || !context.mounted) return;
              if (!await confirm(
                context,
                'استبدال كل البيانات؟',
                'ستُستبدل المكتبة الحالية بالنسخة الملصوقة.',
              )) {
                return;
              }
              final err = st.importJson(c.text);
              if (context.mounted) toast(context, err ?? 'تمت الاستعادة');
            },
            child: const Text('استعادة من نسخة احتياطية'),
          ),
        ],
      ),
    );
  }
}
