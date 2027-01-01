import 'dart:async';
import 'dart:io';

class DiagnosisLogFile {
  const DiagnosisLogFile({required this.path, required this.contents});

  final String path;
  final String contents;
}

class DiagnosisLogSnapshot {
  const DiagnosisLogSnapshot(this.groups);

  factory DiagnosisLogSnapshot.fromFilePaths(
    Map<String, List<String>> filePaths,
  ) => DiagnosisLogSnapshot({
    for (final group in filePaths.entries)
      group.key: [
        for (final path in group.value)
          DiagnosisLogFile(path: path, contents: ''),
      ],
  });

  final Map<String, List<DiagnosisLogFile>> groups;
}

sealed class DiagnosisLogSource {
  DiagnosisLogSource({required this.initialSnapshot});

  factory DiagnosisLogSource.watchFiles({
    required Map<String, List<String>> filePaths,
  }) = _WatchedDiagnosisLogSource;

  factory DiagnosisLogSource.fromSnapshot({
    required DiagnosisLogSnapshot snapshot,
  }) = _SnapshotDiagnosisLogSource;

  final DiagnosisLogSnapshot initialSnapshot;
  Stream<DiagnosisLogSnapshot> get snapshots;
}

class _WatchedDiagnosisLogSource extends DiagnosisLogSource {
  _WatchedDiagnosisLogSource({required Map<String, List<String>> filePaths})
    : super(initialSnapshot: DiagnosisLogSnapshot.fromFilePaths(filePaths));

  late final Stream<DiagnosisLogSnapshot> _snapshots = _watchFiles(
    initialSnapshot.groups,
  );

  @override
  Stream<DiagnosisLogSnapshot> get snapshots => _snapshots;

  Stream<DiagnosisLogSnapshot> _watchFiles(
    Map<String, List<DiagnosisLogFile>> groups,
  ) async* {
    final filePaths = groups.values
        .expand((files) => files)
        .map((file) => file.path)
        .toList();
    final directoryPaths = filePaths
        .map((path) => File(path).parent.path)
        .toSet()
        .toList(growable: false);

    yield await _readFiles(groups);
    await for (final _ in _directoryEvents(directoryPaths)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      yield await _readFiles(groups);
    }
  }

  Future<DiagnosisLogSnapshot> _readFiles(
    Map<String, List<DiagnosisLogFile>> groups,
  ) async {
    final files = groups.values.expand((files) => files).toList();
    final contents = await Future.wait(
      files.map((file) => File(file.path).readAsString()),
    );
    var fileIndex = 0;
    return DiagnosisLogSnapshot({
      for (final group in groups.entries)
        group.key: [
          for (final file in group.value)
            DiagnosisLogFile(path: file.path, contents: contents[fileIndex++]),
        ],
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

class _SnapshotDiagnosisLogSource extends DiagnosisLogSource {
  _SnapshotDiagnosisLogSource({required DiagnosisLogSnapshot snapshot})
    : super(initialSnapshot: snapshot);

  late final Stream<DiagnosisLogSnapshot> _snapshots = Stream.value(
    initialSnapshot,
  );

  @override
  Stream<DiagnosisLogSnapshot> get snapshots => _snapshots;
}
