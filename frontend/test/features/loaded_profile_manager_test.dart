import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:green3neo/features/loaded_profile_manager.dart';
import 'package:green3neo/interface/backend_api/api.dart' as backend_api;
import 'package:green3neo/interface/backend_api/api/feature.dart'
    as backend_features;
import 'package:green3neo/interface/backend_api/api/profile_manager.dart';
import 'package:green3neo/interface/backend_api/frb_generated.dart'
    as backend_generated;
import 'package:green3neo/interface/backend_api/api/system_profile.dart'
    as backend_profiles;
import 'package:green3neo/interface/backend_api/api/user_profile.dart'
    as backend_profiles;
import 'package:green3neo/interface/database_api/api.dart' as database_api;
import 'package:green3neo/interface/sepa_api/api.dart' as sepa_api;

class _FakeBackendApi implements backend_generated.RustLibApi {
  ProfileManager? loadedProfile;
  ProfileManager? savedProfile;

  @override
  Future<ProfileManager?> crateApiProfileManagerLoadProfileManager() async =>
      loadedProfile;

  @override
  Future<void> crateApiProfileManagerSaveProfileManager({
    required ProfileManager profile,
  }) async {
    savedProfile = profile;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeBackendApi backendApi;

  setUp(() async {
    await GetIt.instance.reset();
    backendApi = _FakeBackendApi();
    backend_generated.RustLib.initMock(api: backendApi);
  });

  tearDown(() async {
    await GetIt.instance.reset();
    backend_generated.RustLib.dispose();
  });

  test('converts optional database connections and SSH tunnels', () {
    expect(LoadedProfileManager.create().databaseConnection, isNull);

    for (final backend in backend_api.DatabaseBackend.values) {
      final withoutTunnel = LoadedProfileManager.create(
        userProfile: backend_profiles.UserProfile(
          connection: backend_api.ConnectionDescription(
            backend: backend,
            host: 'db.example',
            port: 3306,
            user: 'user',
            password: 'secret',
            name: 'green3neo',
          ),
          requestedFeatures: {},
        ),
      );
      expect(
        withoutTunnel.databaseConnection,
        database_api.ConnectionDescription(
          backend: database_api.DatabaseBackend.values[backend.index],
          host: 'db.example',
          port: 3306,
          user: 'user',
          password: 'secret',
          name: 'green3neo',
        ),
      );

      final withTunnel = LoadedProfileManager.create(
        userProfile: backend_profiles.UserProfile(
          connection: backend_api.ConnectionDescription(
            backend: backend,
            host: 'db.internal',
            port: 5432,
            user: 'db-user',
            password: 'db-password',
            name: 'green3neo',
            sshTunnel: const backend_api.SshTunnelDescription(
              username: 'ssh-user',
              password: 'ssh-password',
              host: 'bastion.example',
              port: 22,
            ),
          ),
          requestedFeatures: {},
        ),
      );
      expect(
        withTunnel.databaseConnection,
        database_api.ConnectionDescription(
          backend: database_api.DatabaseBackend.values[backend.index],
          host: 'db.internal',
          port: 5432,
          user: 'db-user',
          password: 'db-password',
          name: 'green3neo',
          sshTunnel: const database_api.SshTunnelDescription(
            username: 'ssh-user',
            password: 'ssh-password',
            host: 'bastion.example',
            port: 22,
          ),
        ),
      );
    }
  });

  test('uses empty profiles when the backend has no saved profile', () async {
    LoadedProfileFeature().registerUnconditionally();

    final loadedProfile = await GetIt.instance.getAsync<LoadedProfileManager>();

    expect(backendApi.loadedProfile, isNull);
    expect(loadedProfile.userProfile.requestedFeatures, isEmpty);
    expect(loadedProfile.systemProfile.requestedFeatures, isEmpty);
  });

  test('loads both saved profiles from the backend', () async {
    backendApi.loadedProfile = ProfileManager(
      userProfile: backend_profiles.UserProfile(
        requestedFeatures: {backend_features.Feature.memberView},
      ),
      systemProfile: backend_profiles.SystemProfile(
        requestedFeatures: {backend_features.Feature.profiles},
      ),
    );
    LoadedProfileFeature().registerUnconditionally();

    final loadedProfile = await GetIt.instance.getAsync<LoadedProfileManager>();

    expect(loadedProfile.userProfile.requestedFeatures, {
      backend_features.Feature.memberView,
    });
    expect(loadedProfile.systemProfile.requestedFeatures, {
      backend_features.Feature.profiles,
    });
  });

  test(
    'updates creditor while preserving connection and feature selections',
    () {
      final connection = backend_api.ConnectionDescription(
        backend: backend_api.DatabaseBackend.values.first,
        host: 'db.example',
        port: 5432,
        user: 'db-user',
        password: 'db-password',
        name: 'green3neo',
      );
      final manager = LoadedProfileManager.create(
        userProfile: backend_profiles.UserProfile(
          creditor: const backend_api.Creditor(
            name: backend_api.Name(value: 'Old creditor'),
            id: backend_api.CreditorID(value: 'OLD-ID'),
            iban: backend_api.IBAN(value: 'DE02120300000000202051'),
          ),
          connection: connection,
          requestedFeatures: {backend_features.Feature.memberView},
        ),
      );

      expect(
        manager.sepaCreditor,
        const sepa_api.Creditor(
          name: sepa_api.Name(value: 'Old creditor'),
          id: sepa_api.CreditorID(value: 'OLD-ID'),
          iban: sepa_api.IBAN(value: 'DE02120300000000202051'),
        ),
      );

      manager.updateCreditor(
        const sepa_api.Creditor(
          name: sepa_api.Name(value: 'New creditor'),
          id: sepa_api.CreditorID(value: 'NEW-ID'),
          iban: sepa_api.IBAN(value: 'DE89370400440532013000'),
        ),
      );

      expect(manager.userProfile.connection, same(connection));
      expect(manager.userProfile.requestedFeatures, {
        backend_features.Feature.memberView,
      });
      expect(
        manager.sepaCreditor,
        const sepa_api.Creditor(
          name: sepa_api.Name(value: 'New creditor'),
          id: sepa_api.CreditorID(value: 'NEW-ID'),
          iban: sepa_api.IBAN(value: 'DE89370400440532013000'),
        ),
      );
    },
  );

  test('saves both profiles and resets the cached profile manager', () async {
    final firstManager = LoadedProfileManager.create(
      userProfile: backend_profiles.UserProfile(
        requestedFeatures: {backend_features.Feature.memberView},
      ),
      systemProfile: backend_profiles.SystemProfile(
        requestedFeatures: {backend_features.Feature.profiles},
      ),
    );
    final secondManager = LoadedProfileManager.create();
    var creationCount = 0;
    GetIt.instance.registerLazySingletonAsync<LoadedProfileManager>(() async {
      creationCount++;
      return creationCount == 1 ? firstManager : secondManager;
    });

    expect(
      await GetIt.instance.getAsync<LoadedProfileManager>(),
      same(firstManager),
    );

    await firstManager.save();

    expect(
      backendApi.savedProfile?.userProfile,
      same(firstManager.userProfile),
    );
    expect(
      backendApi.savedProfile?.systemProfile,
      same(firstManager.systemProfile),
    );
    expect(
      await GetIt.instance.getAsync<LoadedProfileManager>(),
      same(secondManager),
    );
    expect(creationCount, 2);
  });
}
