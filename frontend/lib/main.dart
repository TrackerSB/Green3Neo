// ignore_for_file: invalid_use_of_internal_member

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:green3neo/features/feature_catalog.dart';
import 'package:green3neo/features/feature_view.dart';
import 'package:green3neo/features/management_mode/member_management_view.dart';
import 'package:green3neo/injection.dart';
import 'package:green3neo/components/diagnosis_column.dart';
import 'package:green3neo/interface/backend_api/api/logging.dart'
    as backend_logging;
import 'package:green3neo/interface/backend_api/frb_generated.dart'
    as backend_api;
import 'package:green3neo/interface/database_api/frb_generated.dart'
    as database_api;
import 'package:green3neo/interface/sepa_api/frb_generated.dart' as sepa_api;
import 'package:green3neo/l10n/app_localizations.dart';
import 'package:green3neo/localizer.dart';
import 'package:green3neo/main.reflectable.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:watch_it/watch_it.dart';
import 'package:window_manager/window_manager.dart';

// FIXME Determine DART file name automatically
final _logger = Logger("main");

void setupLogging() {
  // Reroute Dart logging output
  hierarchicalLoggingEnabled = false;
  Logger.root.level = Level.INFO;
  Logger.root.onRecord.listen((LogRecord record) {
    /* FIXME Due to performance considerations make stack trace resolving
     * optional
     */

    final String? callingFrame;

    if (record.stackTrace == null) {
      final StackTrace stackTrace = StackTrace.current;
      final List<String> frames = stackTrace.toString().split("\n");

      final int lastFrameInLoggingModuleIndex = frames.lastIndexWhere((
        String frame,
      ) {
        return frame.contains("package:logging/");
      });
      callingFrame = frames.elementAtOrNull(lastFrameInLoggingModuleIndex + 1);
    } else {
      final StackTrace stackTrace = record.stackTrace!;
      final List<String> frames = stackTrace.toString().split("\n");
      callingFrame = frames.elementAtOrNull(0);
    }

    final String? logLocation = callingFrame
        ?.replaceFirst(RegExp(r"^#\d+\s*"), "")
        .trim();
    final String message =
        "${(logLocation ?? "")} '${record.loggerName}': ${record.message}";

    runZonedGuarded(
      () {
        switch (record.level) {
          case Level.SHOUT:
          case Level.SEVERE:
            backend_logging.error(message: message);
            break;
          case Level.WARNING:
            backend_logging.warn(message: message);
            break;
          case Level.INFO:
            backend_logging.info(message: message);
            break;
          default:
            backend_logging.warn(
              message:
                  "Log level ${record.level.name} is unsupported. "
                  "Message was $message",
            );
            break;
        }
      },
      (Object error, StackTrace stackTrace) {
        FlutterError.presentError(
          FlutterErrorDetails(
            exception: "Could not log to backend. Presenting to user",
          ),
        );
        FlutterError.presentError(
          FlutterErrorDetails(exception: error, stack: stackTrace),
        );
      },
    );
  });

  // Duplicate errors and exceptions caught by Flutter to logger
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    _logger.shout(details);
  };

  /* Print errors and exceptions not caught by Flutter to logger before
   * exiting application
   */
  PlatformDispatcher.instance.onError = (Object error, StackTrace stackTrace) {
    _logger.shout("Encountered error not caught by Flutter", error, stackTrace);
    // FIXME When to consider an error "recoverable" or "not too bad"?
    return true;
  };
}

void main() async {
  setupLogging();

  initializeReflectable();

  // Prepare FFI bindings
  /* NOTE 2026-01-02: Due to usage of Cargo Workspaces the default generated
   * paths for loading the external libraries do not work. However, since the
   * the resulting SO files are expected to be within the folder bundle/lib
   * (for linux copied by CMake) these are found anyways.
   */
  await backend_api.RustLib.init();
  await database_api.RustLib.init();
  await sepa_api.RustLib.init();

  // Prepare desktop window manager
  final bool isDesktop =
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;
  if (isDesktop) {
    WidgetsFlutterBinding.ensureInitialized();
    await windowManager.ensureInitialized();

    WindowOptions windowOptions = const WindowOptions(center: true);

    windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();
    });
  }

  configureDependencies();

  // Register all enabled features
  // FIXME Reload system features on change
  // FIXME Reload profile features on profile change or profile switch
  await FeatureCatalog().registerEnabledFeatures();

  // Start app
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  static final Future<_DiagnosisPaths> _diagnosisPaths =
      Future.wait([
        backend_logging.logFilePaths(),
        database_api.RustLib.instance.api.crateApiLoggingLogFilePaths(),
        sepa_api.RustLib.instance.api.crateApiLoggingLogFilePaths(),
      ]).then((groups) {
        final filePaths = <String, List<String>>{};
        for (final group in groups) {
          filePaths[group.$1] = group.$2;
        }
        final directoryPaths = filePaths.values
            .expand((paths) => paths)
            .map((path) => File(path).parent.path)
            .toSet()
            .toList(growable: false);
        return _DiagnosisPaths(filePaths, directoryPaths);
      });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) {
        Localizer.instance.init(context);
        final localizedAppTitle = Localizer.instance.text((l) => l.appTitle);
        windowManager.setTitle(localizedAppTitle);
        return localizedAppTitle;
      },
      localizationsDelegates: [
        /* WARN 2026-08-21: Do not use AppLocalizations.localizationDelegates
         * since these include old (non-material_ui) delegates
         */
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: const _MainPage(),
    );
  }
}

class _MainPage extends WatchingWidget {
  const _MainPage();

  static const double _maxDiagnosisDrawerWidth = 640;
  static final ValueNotifier<bool> _showLogs = ValueNotifier<bool>(false);
  static final GlobalKey<ScaffoldState> _scaffoldKey =
      GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    final showLogs = watch(_showLogs).value;
    final getIt = GetIt.instance;
    Localizer.instance.init(context);

    return Scaffold(
      key: _scaffoldKey,
      onEndDrawerChanged: (isOpen) => _showLogs.value = isOpen,
      endDrawer: Drawer(
        width: MediaQuery.sizeOf(context).width
            .clamp(0.0, _maxDiagnosisDrawerWidth)
            .toDouble(),
        child: SafeArea(
          child: FutureBuilder<_DiagnosisPaths>(
            future: MainApp._diagnosisPaths,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(child: Text('${snapshot.error}'));
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final paths = snapshot.data!;
              if (paths.filePaths.values.every((files) => files.isEmpty)) {
                return Center(
                  child: Text(
                    Localizer.instance.text((l) => l.currentLogFileUnavailable),
                  ),
                );
              }
              return DiagnosisColumn(
                filePaths: paths.filePaths,
                directoryPaths: paths.directoryPaths,
              );
            },
          ),
        ),
      ),
      appBar: AppBar(
        actions: [
          ElevatedButton(
            onPressed: () => {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (BuildContext context) {
                    return getIt.maybeGet<FeatureSettings>()?.widget ??
                        Placeholder(
                          child: Text(
                            Localizer.instance.text(
                              (l) => l.featureUnavailable(
                                feature: FeatureSettings()
                                    .associatedFeature()
                                    .name,
                              ),
                            ),
                          ),
                        );
                  },
                ),
              ),
            },
            child: Text(Localizer.instance.text((l) => l.settings)),
          ),
          Builder(
            builder: (context) => IconButton(
              icon: Icon(
                showLogs ? Icons.bug_report : Icons.bug_report_outlined,
              ),
              onPressed: () {
                final scaffold = _scaffoldKey.currentState;
                if (scaffold == null) return;
                if (scaffold.isEndDrawerOpen) {
                  Navigator.of(context).pop();
                } else {
                  scaffold.openEndDrawer();
                }
              },
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child:
                getIt.maybeGet<MemberManagementView>()?.widget ??
                Placeholder(
                  child: Text(
                    Localizer.instance.text(
                      (l) => l.featureUnavailable(
                        feature: MemberManagementView()
                            .associatedFeature()
                            .name,
                      ),
                    ),
                  ),
                ),
          ),
        ],
      ),
    );
  }
}

class _DiagnosisPaths {
  const _DiagnosisPaths(this.filePaths, this.directoryPaths);

  final Map<String, List<String>> filePaths;
  final List<String> directoryPaths;
}
