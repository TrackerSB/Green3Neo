/* Due to conflicting FRB mirror definitions this class converts all duplicated
 * backend_api variants to the considered "original" mirror provided by the
 * other APIs
 */
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:get_it/get_it.dart';
import 'package:green3neo/features/feature_registration.dart';
import 'package:green3neo/features/frontend_feature.dart';
import 'package:green3neo/interface/backend_api/api.dart' as backend_api;
import 'package:green3neo/interface/backend_api/api/feature.dart';
import 'package:green3neo/interface/backend_api/api/profile_manager.dart';
import 'package:green3neo/interface/backend_api/system_profile.dart'
    as backend_api;
import 'package:green3neo/interface/backend_api/user_profile.dart'
    as backend_api;
import 'package:green3neo/interface/database_api/api.dart';
import 'package:green3neo/interface/sepa_api/api.dart';
import 'package:injectable/injectable.dart';

part 'loaded_profile_manager.freezed.dart';

@Freezed()
class LoadedProfileManager with _$LoadedProfileManager {
  /* FIXME How to solve the problem of differing API types?
   * UserProfile.connection --> backend_api.ConnectionDescription, but
   * profileManager.databaseConnection --> database_api.ConnectionDescription
   */
  @override
  // ignore: override_on_non_overriding_member
  backend_api.UserProfile userProfile;
  @override
  // ignore: override_on_non_overriding_member
  backend_api.SystemProfile systemProfile;

  @visibleForTesting
  LoadedProfileManager.create({
    backend_api.UserProfile? userProfile,
    backend_api.SystemProfile? systemProfile,
  }) : userProfile =
           userProfile ?? const backend_api.UserProfile(requestedFeatures: {}),
       systemProfile =
           systemProfile ??
           const backend_api.SystemProfile(requestedFeatures: {});

  ConnectionDescription? get databaseConnection {
    final backend_api.ConnectionDescription? connection =
        userProfile.connection;
    if (connection == null) {
      return null;
    }

    final backend_api.SshTunnelDescription? mirroredSshTunnel =
        connection.sshTunnel;
    final SshTunnelDescription? sshTunnel = mirroredSshTunnel == null
        ? null
        : SshTunnelDescription(
            username: mirroredSshTunnel.username,
            password: mirroredSshTunnel.password,
            host: mirroredSshTunnel.host,
            port: mirroredSshTunnel.port,
          );

    return ConnectionDescription(
      backend: DatabaseBackend.values[connection.backend.index],
      host: connection.host,
      port: connection.port,
      user: connection.user,
      password: connection.password,
      name: connection.name,
      sshTunnel: sshTunnel,
    );
  }

  Creditor? get sepaCreditor {
    final backend_api.Creditor? creditor = userProfile.creditor;
    return creditor == null
        ? null
        : Creditor(
            name: Name(value: creditor.name.value),
            id: CreditorID(value: creditor.id.value),
            iban: IBAN(value: creditor.iban.value),
          );
  }

  void updateCreditor(Creditor creditor) {
    userProfile = backend_api.UserProfile(
      creditor: backend_api.Creditor(
        name: backend_api.Name(value: creditor.name.value),
        id: backend_api.CreditorID(value: creditor.id.value),
        iban: backend_api.IBAN(value: creditor.iban.value),
      ),
      connection: userProfile.connection,
      requestedFeatures: userProfile.requestedFeatures,
    );
  }

  Future<void> save() async {
    await saveProfileManager(
      profile: ProfileManager(
        userProfile: userProfile,
        systemProfile: systemProfile,
      ),
    );

    final getIt = GetIt.instance;
    getIt.resetLazySingleton<LoadedProfileManager>();
  }
}

@Named("loadedProfileManagerFeature")
@Singleton(as: FeatureRegistration)
class LoadedProfileFeature extends FrontendFeature {
  @override
  void registerUnconditionally() {
    final getIt = GetIt.instance;
    getIt.registerLazySingletonAsync<LoadedProfileManager>(() async {
      return await loadProfileManager().then((ProfileManager? profile) {
        if (profile == null) {
          return LoadedProfileManager.create();
        }

        return LoadedProfileManager.create(
          userProfile: profile.userProfile,
          systemProfile: profile.systemProfile,
        );
      });
    });
  }

  @override
  Feature associatedFeature() {
    return Feature.profiles;
  }
}
