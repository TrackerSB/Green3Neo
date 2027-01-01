import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:green3neo/localizer.dart';
import 'package:material_ui/material_ui.dart';
import 'package:watch_it/watch_it.dart';

class DiagnosisColumn extends StatelessWidget {
  DiagnosisColumn({
    super.key,
    required Map<String, List<String>> filePaths,
    required this.directoryPaths,
    this.contentsStream,
  }) : filePaths = {
         for (final group in filePaths.entries)
           group.key: (group.value.toList()..sort()),
       };

  /// Exact files whose contents are shown in the shared diagnosis list.
  final Map<String, List<String>> filePaths;

  /// Directories monitored for changes; their contents are not read here.
  final List<String> directoryPaths;

  /// Optional log contents stream, primarily useful for deterministic tests.
  final Stream<Map<String, String>>? contentsStream;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 8,
      color: Theme.of(context).colorScheme.surface,
      child: _CombinedLogFilesView(
        filePaths: filePaths,
        directoryPaths: directoryPaths,
        contentsStream: contentsStream,
      ),
    );
  }
}

class _CombinedLogFilesView extends WatchingWidget {
  static final ValueNotifier<Set<String>?> _selectedFilePaths = ValueNotifier(
    null,
  );

  _CombinedLogFilesView({
    required this.filePaths,
    required this.directoryPaths,
    required this.contentsStream,
  });

  final Map<String, List<String>> filePaths;
  final List<String> directoryPaths;
  final Stream<Map<String, String>>? contentsStream;
  final _MultipleFileContentsWatch _fileContentsWatch =
      _MultipleFileContentsWatch();

  @override
  Widget build(BuildContext context) {
    final allFilePaths = filePaths.values.expand((paths) => paths).toList();
    final selectedFilePaths =
        watch(_selectedFilePaths).value ?? allFilePaths.toSet();
    final contents =
        watchStream<Stream<Map<String, String>>, Map<String, String>>(
          null,
          target:
              contentsStream ??
              _fileContentsWatch.forPaths(allFilePaths, directoryPaths),
          initialValue: const <String, String>{},
        );

    return Column(
      children: [
        for (final group in filePaths.entries.where(
          (entry) => entry.value.isNotEmpty,
        ))
          ExpansionTile(
            leading: Checkbox(
              tristate: true,
              value: _selectionState(group.value, selectedFilePaths),
              onChanged: (_) => _toggleGroup(group.value, allFilePaths),
            ),
            title: Text(group.key),
            children: [
              for (final path in group.value)
                CheckboxListTile(
                  dense: true,
                  value: selectedFilePaths.contains(path),
                  title: SelectableText(path),
                  controlAffinity: ListTileControlAffinity.leading,
                  onChanged: (selected) =>
                      _togglePaths([path], selected ?? false, allFilePaths),
                ),
            ],
          ),
        const Divider(height: 1),
        Expanded(
          child: contents.hasError
              ? Center(child: Text('${contents.error}'))
              : (contents.connectionState == ConnectionState.waiting
                    ? const Center(child: CircularProgressIndicator())
                    : _LogEntryList(
                        fileContents: contents.data ?? const {},
                        fileGroups: {
                          for (final group in filePaths.entries)
                            for (final path in group.value) path: group.key,
                        },
                        selectedFilePaths: selectedFilePaths,
                      )),
        ),
      ],
    );
  }

  bool? _selectionState(List<String> paths, Set<String> selected) {
    final selectedCount = paths.where(selected.contains).length;
    if (selectedCount == 0) return false;
    if (selectedCount == paths.length) return true;
    return null;
  }

  void _toggleGroup(List<String> paths, List<String> allPaths) {
    final selected = _selectedFilePaths.value ?? allPaths.toSet();
    final groupIsSelected = paths.every(selected.contains);
    _togglePaths(paths, !groupIsSelected, allPaths);
  }

  void _togglePaths(
    List<String> paths,
    bool shouldSelect,
    List<String> allPaths,
  ) {
    final selected = _selectedFilePaths.value ?? allPaths.toSet();
    final updated = Set<String>.of(selected);
    if (shouldSelect) {
      updated.addAll(paths);
    } else {
      updated.removeAll(paths);
    }
    final allSelected =
        allPaths.every(updated.contains) && updated.every(allPaths.contains);
    _selectedFilePaths.value = allSelected ? null : Set.unmodifiable(updated);
  }
}

class _MultipleFileContentsWatch {
  String? _watchKey;
  Stream<Map<String, String>>? _stream;

  Stream<Map<String, String>> forPaths(
    List<String> filePaths,
    List<String> directoryPaths,
  ) {
    final key =
        '${filePaths.join('\u0000')}\u0001${directoryPaths.join('\u0000')}';
    if (_watchKey != key) {
      _watchKey = key;
      _stream = _watchFiles(filePaths, directoryPaths);
    }
    return _stream!;
  }

  Stream<Map<String, String>> _watchFiles(
    List<String> filePaths,
    List<String> directoryPaths,
  ) async* {
    yield await _readFiles(filePaths);
    await for (final _ in _directoryEvents(directoryPaths)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      yield await _readFiles(filePaths);
    }
  }

  Future<Map<String, String>> _readFiles(List<String> filePaths) async {
    final contents = await Future.wait(
      filePaths.map((path) => File(path).readAsString()),
    );
    return Map<String, String>.unmodifiable({
      for (var index = 0; index < filePaths.length; index++)
        filePaths[index]: contents[index],
    });
  }

  Stream<FileSystemEvent> _directoryEvents(List<String> directoryPaths) =>
      Stream<FileSystemEvent>.multi((controller) {
        final subscriptions = directoryPaths
            .map(
              (path) => Directory(path)
                  .watch(
                    events:
                        FileSystemEvent.modify |
                        FileSystemEvent.create |
                        FileSystemEvent.delete,
                  )
                  .listen(controller.add, onError: controller.addError),
            )
            .toList(growable: false);

        controller.onCancel = () async {
          await Future.wait(
            subscriptions.map((subscription) => subscription.cancel()),
          );
        };
      });
}

class _LogEntryList extends StatelessWidget {
  const _LogEntryList({
    required this.fileContents,
    required this.fileGroups,
    required this.selectedFilePaths,
  });

  final Map<String, String> fileContents;
  final Map<String, String> fileGroups;
  final Set<String> selectedFilePaths;

  @override
  Widget build(BuildContext context) {
    final entries = [
      for (final file in fileContents.entries)
        if (selectedFilePaths.contains(file.key))
          for (final indexedLine in file.value.split('\n').asMap().entries)
            if (indexedLine.value.trim().isNotEmpty)
              _LogEntry.parse(
                indexedLine.value,
                file.key,
                fileGroups[file.key] ?? '',
                indexedLine.key,
              ),
    ];
    entries.sort((a, b) {
      final aTimestamp = a.parsedTimestamp;
      final bTimestamp = b.parsedTimestamp;
      final byTimestamp = switch ((aTimestamp, bTimestamp)) {
        (null, null) => 0,
        (null, _) => 1,
        (_, null) => -1,
        (DateTime a, DateTime b) => b.compareTo(a),
      };
      if (byTimestamp != 0) return byTimestamp;
      final byPath = a.logFilePath.compareTo(b.logFilePath);
      return byPath != 0 ? byPath : b.lineIndex.compareTo(a.lineIndex);
    });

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
        _detail('Log group', entry.group),
        _detail('Log file', entry.logFilePath),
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
    required this.logFilePath,
    required this.group,
    required this.lineIndex,
  });

  final String level;
  final String timestamp;
  final String message;
  final String thread;
  final String modulePath;
  final String file;
  final int? line;
  final String logFilePath;
  final String group;
  final int lineIndex;

  DateTime? get parsedTimestamp {
    final normalized = timestamp
        .replaceFirst(' ', 'T')
        .replaceFirstMapped(
          RegExp(r' ([+-]\d{2}:\d{2})$'),
          (match) => match[1]!,
        );
    return DateTime.tryParse(normalized);
  }

  factory _LogEntry.parse(
    String line,
    String logFilePath,
    String group,
    int lineIndex,
  ) {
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
          logFilePath: logFilePath,
          group: group,
          lineIndex: lineIndex,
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
      logFilePath: logFilePath,
      group: group,
      lineIndex: lineIndex,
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
