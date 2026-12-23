import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:green3neo/features/frontend_feature.dart';
import 'package:green3neo/features/loaded_profile_manager.dart';
import 'package:green3neo/interface/backend_api/api/feature.dart';
import 'package:green3neo/interface/backend_api/frb_generated.dart';
import 'package:green3neo/interface/backend_api/api/user_profile.dart';
import 'package:logging/logging.dart';

class _FakeRustLibApi implements RustLibApi {
  @override
  Future<FeatureDescription> crateApiFeatureGetFeatureDescription({
    required Feature feature,
  }) async {
    return FeatureDescription(
      name: feature.name,
      dependencies: const [],
      isSystemFeature:
          feature == Feature.featureSettings || feature == Feature.profiles,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestFeature extends FrontendFeature {
  _TestFeature(this.feature);

  final Feature feature;
  int registrationCount = 0;

  @override
  void registerUnconditionally() => registrationCount++;

  @override
  Feature associatedFeature() => feature;
}

void main() {
  test("register system features", () async {
    _initializeFeatureRegistrationTest();
    final feature = _TestFeature(Feature.featureSettings);

    await feature.register();

    expect(feature.registrationCount, 1);
  });

  test("do not register the same feature more than once", () async {
    _initializeFeatureRegistrationTest();
    final feature = _TestFeature(Feature.profiles);

    await feature.register();
    await feature.register();

    expect(feature.registrationCount, 1);
  });

  test("log when a non-system feature has no profile", () async {
    _initializeFeatureRegistrationTest();
    final logRecords = <LogRecord>[];
    final logSubscription = Logger.root.onRecord.listen(logRecords.add);
    addTearDown(logSubscription.cancel);

    final feature = _TestFeature(Feature.memberManagementView);

    await feature.register();

    expect(feature.registrationCount, 0);
    expect(
      logRecords.any(
        (record) =>
            record.loggerName == "feature_registration" &&
            record.level == Level.WARNING,
      ),
      isTrue,
    );
  });

  test("register non-system features enabled in the profile", () async {
    _initializeFeatureRegistrationTest();
    GetIt.instance.registerSingletonAsync<LoadedProfileManager>(
      () async => LoadedProfileManager.create(
        userProfile: UserProfile(requestedFeatures: {Feature.memberView}),
      ),
    );
    final feature = _TestFeature(Feature.memberView);

    await feature.register();

    expect(feature.registrationCount, 1);
  });

  test("skip non-system features not enabled in the profile", () async {
    _initializeFeatureRegistrationTest();
    GetIt.instance.registerSingletonAsync<LoadedProfileManager>(
      () async => LoadedProfileManager.create(),
    );
    final feature = _TestFeature(Feature.sepaManagementMode);

    await feature.register();

    expect(feature.registrationCount, 0);
  });
}

void _initializeFeatureRegistrationTest() {
  RustLib.initMock(api: _FakeRustLibApi());
  addTearDown(RustLib.dispose);
  addTearDown(GetIt.instance.reset);
}
