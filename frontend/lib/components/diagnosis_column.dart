import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:green3neo/interface/backend_api/api/logging.dart'
    as backend_logging;
import 'package:green3neo/localizer.dart';
import 'package:material_ui/material_ui.dart';
import 'package:watch_it/watch_it.dart';

class DiagnosisColumn extends WatchingWidget {
  DiagnosisColumn({super.key, required this.initialPath});

  final String initialPath;
  final _FileContentsWatch _fileContentsWatch = _FileContentsWatch();

  @override
  Widget build(BuildContext context) {
    final contents = watchStream<Stream<String>, String>(
      null,
      target: _fileContentsWatch.forPath(initialPath),
      initialValue: '',
    );

    return Material(
      elevation: 8,
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        children: [
          ListTile(
            title: const Text('File path'), // FIXME Localize
            subtitle: SelectableText(initialPath),
          ),
          const Divider(height: 1),
          Expanded(
            child: contents.hasError
                ? Center(child: Text('${contents.error}'))
                : (contents.connectionState == ConnectionState.waiting
                      ? const Center(child: CircularProgressIndicator())
                      : _LogEntryList(content: contents.data ?? '')),
          ),
        ],
      ),
    );
  }
}

class _LogEntryList extends StatelessWidget {
  const _LogEntryList({required this.content});

  final String content;

  @override
  Widget build(BuildContext context) {
    final entries = content
        .split('\n')
        .where((line) => line.trim().isNotEmpty)
        .map(_LogEntry.parse)
        .toList()
        .reversed
        .toList(growable: false);

    if (entries.isEmpty) {
      return Center(
        child: Text(Localizer.instance.text((l) => l.noDataAvailable)),
      );
    }

    return ListView.builder(
      itemCount: entries.length,
      itemBuilder: (context, index) => _LogEntryTile(entry: entries[index]),
    );
  }
}

class _LogEntryTile extends StatelessWidget {
  const _LogEntryTile({required this.entry});

  final _LogEntry entry;

  @override
  Widget build(BuildContext context) {
    final style = entry.style(context);
    return ExpansionTile(
      leading: Icon(style.icon, color: style.color),
      title: Text(entry.message, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          entry.level,
          if (entry.timestamp.isNotEmpty) entry.timestamp,
        ].join(' · '),
        style: TextStyle(color: style.color),
      ),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      children: [
        _detail('Timestamp', entry.timestamp),
        _detail('Module', entry.modulePath),
        _detail(
          'Source',
          [
            entry.file,
            if (entry.line != null) entry.line.toString(),
          ].where((value) => value.isNotEmpty).join(':'),
        ),
        _detail('Thread', entry.thread),
        _detail('Message', entry.message),
      ],
    );
  }

  Widget _detail(String label, String value) {
    if (value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: SelectableText('$label: $value'),
    );
  }
}

class _LogEntry {
  const _LogEntry({
    required this.level,
    required this.timestamp,
    required this.message,
    required this.thread,
    required this.modulePath,
    required this.file,
    required this.line,
  });

  final String level;
  final String timestamp;
  final String message;
  final String thread;
  final String modulePath;
  final String file;
  final int? line;

  factory _LogEntry.parse(String line) {
    try {
      final decoded = jsonDecode(line);
      if (decoded is Map<String, dynamic>) {
        return _LogEntry(
          level: _string(decoded['level'], fallback: 'UNKNOWN').toUpperCase(),
          timestamp: _string(decoded['timestamp']),
          message: _string(decoded['text']),
          thread: _string(decoded['thread']),
          modulePath: _string(decoded['module_path']),
          file: _string(decoded['file']),
          line: int.tryParse(_string(decoded['line'])),
        );
      }
    } on FormatException {
      // Keep non-JSON lines visible as plain log messages.
    }

    return _LogEntry(
      level: 'UNKNOWN',
      timestamp: '',
      message: line,
      thread: '',
      modulePath: '',
      file: '',
      line: null,
    );
  }

  _LogLevelStyle style(BuildContext context) => switch (level) {
    'ERROR' => _LogLevelStyle(
      Icons.error_outline,
      Theme.of(context).colorScheme.error,
    ),
    'WARN' || 'WARNING' => _LogLevelStyle(
      Icons.warning_amber_outlined,
      Colors.orange.shade800,
    ),
    'INFO' => _LogLevelStyle(
      Icons.info_outline,
      Theme.of(context).colorScheme.primary,
    ),
    'DEBUG' => _LogLevelStyle(Icons.bug_report_outlined, Colors.deepPurple),
    'TRACE' => _LogLevelStyle(
      Icons.search,
      Theme.of(context).colorScheme.onSurfaceVariant,
    ),
    _ => _LogLevelStyle(
      Icons.article_outlined,
      Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  };

  static String _string(Object? value, {String fallback = ''}) =>
      value?.toString() ?? fallback;
}

class _LogLevelStyle {
  const _LogLevelStyle(this.icon, this.color);

  final IconData icon;
  final Color color;
}

class _FileContentsWatch {
  String? _path;
  Stream<String>? _stream;

  Stream<String> forPath(String path) {
    if (_path != path) {
      _path = path;
      _stream = _watchFile(path);
    }
    return _stream!;
  }

  Stream<String> _watchFile(String requestedPath) async* {
    final file = File(requestedPath).absolute;
    yield await backend_logging.readFileContents(path: file.path);

    await for (final event in Directory(file.parent.path).watch(
      events:
          FileSystemEvent.modify |
          FileSystemEvent.create |
          FileSystemEvent.delete,
    )) {
      if (_normalizePath(File(event.path).absolute.path) !=
          _normalizePath(file.path)) {
        continue;
      }

      await Future<void>.delayed(const Duration(milliseconds: 100));
      yield await backend_logging.readFileContents(path: file.path);
    }
  }

  String _normalizePath(String path) =>
      Platform.isWindows ? path.toLowerCase() : path;
}
