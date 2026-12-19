import 'package:get_it/get_it.dart';
import 'package:green3neo/features/loaded_profile_manager.dart';
import 'package:green3neo/interface/backend_api/api/feature.dart';
import 'package:logging/logging.dart';

// FIXME Determine DART file name automatically
final _logger = Logger("feature_registration");

abstract mixin class FeatureRegistration {
  static final Set<Feature> _registeredFeatures = {};

  Future<Null> register() {
    final getIt = GetIt.instance;
    final feature = associatedFeature();

    // FIXME Allow unregistering features

    if (_registeredFeatures.contains(feature)) {
      return Future.value();
    }

    return getFeatureDescription(feature: feature).then((description) async {
      if (description.isSystemFeature) {
        // FIXME Verify whether system feature is enabled
        registerUnconditionally();
        _registeredFeatures.add(feature);
      } else if (getIt.isRegistered<LoadedProfileManager>()) {
        final LoadedProfileManager profile = await getIt
            .getAsync<LoadedProfileManager>();
        if (profile.userProfile.requestedFeatures.contains(feature)) {
          registerUnconditionally();
          _registeredFeatures.add(feature);
        }
      } else {
        _logger.warning(
          "Could not register non-system feature ${feature.name} since "
          "the profile feature is not available",
        );
      }
    });
  }

  // Do not call this method directly
  void registerUnconditionally();

  Feature associatedFeature();
}
