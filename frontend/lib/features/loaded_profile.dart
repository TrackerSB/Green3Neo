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
import 'package:green3neo/interface/backend_api/system_profile.dart';
import 'package:green3neo/interface/backend_api/user_profile.dart';
import 'package:green3neo/interface/backend_api/api/feature.dart';
import 'package:green3neo/interface/database_api/api.dart';
import 'package:green3neo/interface/sepa_api/api.dart';
import 'package:injectable/injectable.dart';

part 'loaded_profile.freezed.dart';

@Freezed()
class LoadedProfile with _$LoadedProfile {
  @override
  // ignore: override_on_non_overriding_member
  Creditor? creditor;
  @override
  // ignore: override_on_non_overriding_member
  ConnectionDescription? connection;
  @override
  // ignore: override_on_non_overriding_member
  Set<Feature> features;
  @override
  // ignore: override_on_non_overriding_member
  Set<Feature> systemFeatures;

  @visibleForTesting
  LoadedProfile.create({
    this.creditor,
    this.connection,
    this.features = const {},
    this.systemFeatures = const {},
  });

  Future<void> save() async {
    final backend_api.Creditor? mirroredCreditor = (creditor == null)
        ? null
        : backend_api.Creditor(
            name: backend_api.Name(value: creditor!.name.value),
            id: backend_api.CreditorID(value: creditor!.id.value),
            iban: backend_api.IBAN(value: creditor!.iban.value),
          );

    final backend_api.ConnectionDescription? mirroredConnection =
        (connection == null)
        ? null
        : backend_api.ConnectionDescription(
            backend:
                backend_api.DatabaseBackend.values[connection!.backend.index],
            host: connection!.host,
            port: connection!.port,
            user: connection!.user,
            password: connection!.password,
            name: connection!.name,
          );

    await saveProfileManager(
      profile: ProfileManager(
        userProfile: UserProfile(
          creditor: mirroredCreditor,
          connection: mirroredConnection,
          features: features,
        ),
        systemProfile: SystemProfile(features: systemFeatures),
      ),
    );

    final getIt = GetIt.instance;
    getIt.resetLazySingleton<LoadedProfile>();
  }
}

@Named("loadedProfileFeature")
@Singleton(as: FeatureRegistration)
class LoadedProfileFeature extends FrontendFeature {
  @override
  void registerUnconditionally() {
    final getIt = GetIt.instance;
    getIt.registerLazySingletonAsync<LoadedProfile>(() async {
      return await loadProfileManager().then((ProfileManager? profile) {
        if (profile == null) {
          return LoadedProfile.create();
        }

        final backend_api.Creditor? mirroredCreditor =
            profile.userProfile.creditor;

        final Creditor? creditor = (mirroredCreditor == null)
            ? null
            : Creditor(
                iban: IBAN(value: mirroredCreditor.iban.value),
                id: CreditorID(value: mirroredCreditor.id.value),
                name: Name(value: mirroredCreditor.name.value),
              );

        final backend_api.ConnectionDescription? mirroredConnection =
            profile.userProfile.connection;

        final backend_api.SshTunnelDescription? mirroredSshTunnel =
            (mirroredConnection == null) ? null : mirroredConnection.sshTunnel;

        final SshTunnelDescription? sshTunnel = (mirroredSshTunnel == null)
            ? null
            : SshTunnelDescription(
                username: mirroredSshTunnel.username,
                password: mirroredSshTunnel.password,
                host: mirroredSshTunnel.host,
                port: mirroredSshTunnel.port,
              );

        final ConnectionDescription? connection = (mirroredConnection == null)
            ? null
            : ConnectionDescription(
                backend:
                    DatabaseBackend.values[mirroredConnection.backend.index],
                host: mirroredConnection.host,
                port: mirroredConnection.port,
                user: mirroredConnection.user,
                password: mirroredConnection.password,
                name: mirroredConnection.name,
                sshTunnel: sshTunnel,
              );

        return LoadedProfile.create(
          creditor: creditor,
          connection: connection,
          systemFeatures: profile.systemProfile.features,
          features: profile.userProfile.features,
        );
      });
    });
  }

  @override
  Feature associatedFeature() {
    return Feature.profiles;
  }
}
