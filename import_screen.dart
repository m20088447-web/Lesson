import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/streamable.dart';
import '../state.dart';
import 'common.dart';

class _Row {
  final String? heading;
  final String? code;
  final String raw;
  final bool invalid;
  bool dup;
  String? dupNote;
  VideoInfo? info;
  _Row({
    this.heading,
    this.code,
    required this.raw,
    this.invalid = false,
    this.dup = false,
    this.dupNote,
  });
  bool get isHeading => heading != null;
}

/// استيراد روابط. إن مُرِّر [unitId] تذهب كل الدروس لتلك الوحدة،
/// وإلا فالأسطر التي تبدأ بـ # (أو عناوين عربية) تنشئ وحدات.
class ImportScreen extends StatefulWidget {
  final String subjectId;
  final String? unitId;
  final String initialText;
  const ImportScreen({
    super.key,
    required this.subjectId,
    this.unitId,
    this.initialText = '',
  });

  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  late final TextEditingController _text = TextEditingController(
    text: widget.initialText,
  );
  List<_Row>? _rows;
  bool _busy = false;
  int _done = 0;
  int _total = 0;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _analyze() async {
    final st = AppScope.read(context);
    final parsed = parseInput(_text.text);
    final existing = st.allCodes();
    final seen = <String>{};
    final rows = <_Row>[];
    for (final p in parsed) {
      if (p.isHeading) {
        if (widget.unitId == null)
          rows.add(_Row(heading: p.heading, raw: p.raw));
        continue;
      }
      if (p.invalid) {
        rows.add(_Row(raw: p.raw, invalid: true));
        continue;
      }
      final code = p.code!;
      final r = _Row(code: code, raw: p.raw);
      if (existing.contains(code)) {
        r.dup = true;
        r.dupNote = 'موجود مسبقًا في مكتبتك';
      } else if (!seen.add(code)) {
        r.dup = true;
        r.dupNote = 'مكرر في النص الملصوق';
      }
      rows.add(r);
    }
    setState(() {
      _rows = rows;
      _busy = true;
      _done = 0;
    });
    await _fetchPending(st);
  }

  Future<void> _fetchPending(AppState st) async {
    final rows = _rows!;
    final pending = rows
        .where(
          (r) =>
              r.code != null &&
              !r.dup &&
              (r.info == null || r.info!.state == FetchState.networkError),
        )
        .toList();
    setState(() {
      _busy = true;
      _done = 0;
      _total = pending.length;
    });
    final infos = await st.client().fetchAll(
      pending.map((r) => r.code!).toList(),
      onProgress: (d, t) {
        if (mounted) setState(() => _done = d);
      },
    );
    for (var i = 0; i < pending.length; i++) {
      pending[i].info = infos[i];
    }
    if (mounted) setState(() => _busy = false);
  }

  List<_Row> get _links =>
      (_rows ?? []).where((r) => r.code != null && !r.dup).toList();
  int get _okCount =>
      _links.where((r) => r.info?.state == FetchState.ok).length;
  int get _notFoundCount =>
      _links.where((r) => r.info?.state == FetchState.notFound).length;
  int get _netCount =>
      _links.where((r) => r.info?.state == FetchState.networkError).length;
  int get _dupCount => (_rows ?? []).where((r) => r.dup).length;
  int get _invalidCount => (_rows ?? []).where((r) => r.invalid).length;

  void _save({required bool includeBad}) {
    final st = AppScope.read(context);
    final subject = st.subjectById(widget.subjectId);
    if (subject == null) return;
    var saved = 0;
    st.addLessonsBatch(() {
      Unit? current;
      if (widget.unitId != null) {
        for (final u in subject.units) {
          if (u.id == widget.unitId) current = u;
        }
      }
      Unit unitFor(String title) {
        for (final u in subject.units) {
          if (u.title == title) return u;
        }
        final u = Unit(id: st.newId(), title: title);
        subject.units.add(u);
        return u;
      }

      for (final r in _rows!) {
        if (r.isHeading) {
          current = unitFor(r.heading!);
          continue;
        }
        if (r.code == null || r.dup || r.info == null) continue;
        final okRow = r.info!.state == FetchState.ok;
        if (!okRow && !includeBad) continue;
        current ??= unitFor('دروس جديدة');
        current!.lessons.add(st.buildLesson(r.code!, r.info!));
        saved++;
      }
    });
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messenger.showSnackBar(SnackBar(content: Text('تمت إضافة $saved درس')));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final rows = _rows;
    return Scaffold(
      appBar: AppBar(
        title: const Text('استيراد روابط'),
        actions: [
          if (rows != null)
            IconButton(
              tooltip: 'تعديل النص',
              icon: const Icon(Icons.edit_note),
              onPressed: _busy ? null : () => setState(() => _rows = null),
            ),
        ],
      ),
      body: rows == null ? _input() : _results(rows, cs),
    );
  }

  Widget _input() => Padding(
    padding: const EdgeInsets.all(12),
    child: Column(
      children: [
        Text(
          widget.unitId == null
              ? 'الصق الروابط أو الأكواد. سطر يبدأ بـ # (أو عنوان عربي) يبدأ وحدة جديدة.'
              : 'الصق الروابط أو الأكواد، كل رابط في سطر.',
        ),
        const SizedBox(height: 8),
        Expanded(
          child: TextField(
            controller: _text,
            maxLines: null,
            expands: true,
            textAlignVertical: TextAlignVertical.top,
            textDirection: TextDirection.ltr,
            keyboardType: TextInputType.multiline,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: '# الدوال\nhttps://streamable.com/2yfp3c\nuh60j3',
            ),
            style: const TextStyle(fontFamily: 'monospace'),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            icon: const Icon(Icons.cloud_download_outlined),
            label: const Text('فحص وجلب العناوين'),
            onPressed: () {
              if (_text.text.trim().isEmpty) return;
              _analyze();
            },
          ),
        ),
      ],
    ),
  );

  Widget _results(List<_Row> rows, ColorScheme cs) {
    final bad = _notFoundCount + _netCount;
    return Column(
      children: [
        if (_busy)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                LinearProgressIndicator(
                  value: _total == 0 ? null : _done / _total,
                ),
                const SizedBox(height: 6),
                Text('جاري الفحص $_done / $_total'),
              ],
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.all(10),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                Chip(label: Text('صحيح $_okCount')),
                if (_notFoundCount > 0)
                  Chip(
                    backgroundColor: cs.errorContainer,
                    label: Text('غير موجود $_notFoundCount'),
                  ),
                if (_netCount > 0)
                  Chip(
                    backgroundColor: cs.errorContainer,
                    label: Text('تعذر الفحص $_netCount'),
                  ),
                if (_dupCount > 0) Chip(label: Text('مكرر $_dupCount')),
                if (_invalidCount > 0)
                  Chip(
                    backgroundColor: cs.errorContainer,
                    label: Text('غير صالح $_invalidCount'),
                  ),
              ],
            ),
          ),
        Expanded(
          child: ListView.builder(
            itemCount: rows.length,
            itemBuilder: (_, i) => _rowTile(rows[i], cs),
          ),
        ),
        if (!_busy)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_netCount > 0)
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.refresh),
                        label: Text(
                          'إعادة المحاولة للذي تعذر فحصه ($_netCount)',
                        ),
                        onPressed: () => _fetchPending(AppScope.read(context)),
                      ),
                    ),
                  if (_notFoundCount > 0)
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.copy),
                        label: const Text('نسخ الأكواد غير الموجودة'),
                        onPressed: () => copyText(
                          context,
                          _links
                              .where(
                                (r) => r.info?.state == FetchState.notFound,
                              )
                              .map((r) => 'https://streamable.com/${r.code}')
                              .join('\n'),
                          'تم نسخ الأكواد للتصحيح',
                        ),
                      ),
                    ),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _okCount == 0
                          ? null
                          : () => _save(includeBad: false),
                      child: Text('حفظ الصحيح فقط ($_okCount)'),
                    ),
                  ),
                  if (bad > 0)
                    TextButton(
                      onPressed: () => _save(includeBad: true),
                      child: Text('حفظ الكل مع غير المؤكد (${_okCount + bad})'),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _rowTile(_Row r, ColorScheme cs) {
    if (r.isHeading) {
      return Container(
        color: cs.primaryContainer,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Text(
          '📁 ${r.heading}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      );
    }
    if (r.invalid) {
      return ListTile(
        dense: true,
        leading: Icon(Icons.error_outline, color: cs.error),
        title: Text(r.raw, textDirection: TextDirection.ltr),
        subtitle: const Text('ليس رابطًا أو كودًا صالحًا'),
      );
    }
    if (r.dup) {
      return ListTile(
        dense: true,
        leading: const Icon(Icons.content_copy, color: Colors.grey),
        title: Text(r.code!, textDirection: TextDirection.ltr),
        subtitle: Text(r.dupNote ?? 'مكرر'),
      );
    }
    final info = r.info;
    if (info == null) {
      return ListTile(
        dense: true,
        leading: const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        title: Text(r.code!, textDirection: TextDirection.ltr),
      );
    }
    switch (info.state) {
      case FetchState.ok:
        return ListTile(
          dense: true,
          leading: const Icon(Icons.check_circle, color: Colors.green),
          title: Text(info.title ?? '(بدون عنوان)'),
          subtitle: Text(
            [
              r.code!,
              formatDuration(info.duration),
            ].where((e) => e.isNotEmpty).join(' • '),
            textDirection: TextDirection.ltr,
          ),
        );
      case FetchState.notFound:
        return ListTile(
          dense: true,
          tileColor: cs.errorContainer,
          leading: Icon(Icons.cancel, color: cs.error),
          title: Text(r.code!, textDirection: TextDirection.ltr),
          subtitle: const Text('غير موجود — غالبًا خطأ في حرف من الكود'),
        );
      case FetchState.networkError:
        return ListTile(
          dense: true,
          leading: Icon(Icons.wifi_off, color: cs.error),
          title: Text(r.code!, textDirection: TextDirection.ltr),
          subtitle: Text(info.message ?? 'تعذر الفحص'),
        );
    }
  }
}
