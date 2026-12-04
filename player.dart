import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/models.dart';
import '../state.dart';

class PlayerScreen extends StatefulWidget {
  final List<Lesson> playlist;
  final int index;
  const PlayerScreen({super.key, required this.playlist, required this.index});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late int _i = widget.index < 0 ? 0 : widget.index;
  late final WebViewController _web;

  Lesson get _lesson => widget.playlist[_i];

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..loadRequest(Uri.parse(_lesson.embedUrl));
  }

  void _go(int delta) {
    final j = _i + delta;
    if (j < 0 || j >= widget.playlist.length) return;
    setState(() => _i = j);
    _web.loadRequest(Uri.parse(_lesson.embedUrl));
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final l = _lesson;
    final landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    final video = WebViewWidget(controller: _web);

    if (landscape) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(child: video),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(l.title, overflow: TextOverflow.ellipsis)),
      body: Column(
        children: [
          AspectRatio(aspectRatio: 16 / 9, child: video),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  l.title,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(l.url, textDirection: TextDirection.ltr),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        icon: Icon(
                          l.done
                              ? Icons.check_circle
                              : Icons.check_circle_outline,
                        ),
                        label: Text(l.done ? 'مكتمل' : 'تم الإكمال'),
                        onPressed: () => st.toggleDone(l),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      icon: Icon(l.fav ? Icons.star : Icons.star_border),
                      label: const Text('مفضلة'),
                      onPressed: () => st.toggleFav(l),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.arrow_forward),
                        label: const Text('السابق'),
                        onPressed: _i > 0 ? () => _go(-1) : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.arrow_back),
                        label: const Text('التالي'),
                        onPressed: _i < widget.playlist.length - 1
                            ? () => _go(1)
                            : null,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
