import 'dart:async';
import 'dart:io';

sealed class DiagnosisLogSource {
  DiagnosisLogSource();

  factory DiagnosisLogSource.watchFiles({
    required Map<String, List<String>> filePaths,
  }) = _WatchedDiagnosisLogSource;

  factory DiagnosisLogSource.fromStream({
    required Map<String, List<String>> filePaths,
    required Stream<Map<String, String>> contents,
  }) = _StreamDiagnosisLogSource;

  Map<String, List<String>> get filePaths;
  Stream<Map<String, String>> get contents;
}

class _WatchedDiagnosisLogSource extends DiagnosisLogSource {
  _WatchedDiagnosisLogSource({required this.filePaths});

  @override
  final Map<String, List<String>> filePaths;

  final _MultipleFileContentsWatch _fileContentsWatch =
      _MultipleFileContentsWatch();

  @override
  Stream<Map<String, String>> get contents => _fileContentsWatch.forPaths(
    filePaths.values.expand((paths) => paths).toList(),
  );
}

class _StreamDiagnosisLogSource extends DiagnosisLogSource {
  _StreamDiagnosisLogSource({required this.filePaths, required this.contents});

  @override
  final Map<String, List<String>> filePaths;

  @override
  final Stream<Map<String, String>> contents;
}

class _MultipleFileContentsWatch {
  String? _watchKey;
  Stream<Map<String, String>>? _stream;

  Stream<Map<String, String>> forPaths(List<String> filePaths) {
    final key = filePaths.join('\u0000');
    if (_watchKey != key) {
      _watchKey = key;
      _stream = _watchFiles(filePaths);
    }
    return _stream!;
  }

  Stream<Map<String, String>> _watchFiles(List<String> filePaths) async* {
    final directoryPaths = filePaths
        .map((path) => File(path).parent.path)
        .toSet()
        .toList(growable: false);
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
