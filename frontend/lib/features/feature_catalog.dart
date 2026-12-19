import 'package:get_it/get_it.dart';
import 'package:green3neo/features/feature_registration.dart';
import 'package:green3neo/interface/backend_api/api/feature.dart';

class FeatureCatalog {
  Future<void> registerEnabledFeatures() async {
    final registrations = GetIt.instance.getAll<FeatureRegistration>().toList();

    // Profile-dependent features need LoadedProfileManager registered first
    final registeredProfileFeatureIndex = registrations.indexWhere(
      (FeatureRegistration element) =>
          element.associatedFeature() == Feature.profiles,
    );

    if (registeredProfileFeatureIndex > -1) {
      await registrations.elementAt(registeredProfileFeatureIndex).register();
    }

    // Register the remaining features
    for (final registration in registrations) {
      await registration.register();
    }
  }
}
