import 'coach_provider.dart';
import 'firebase_ai_coach_provider.dart';
import 'firebase_runtime_config.dart';

/// The bundled coach needs no provider. Cloud feedback is an opt-in build.
CoachProvider configuredCoach() {
  if (const bool.fromEnvironment('REASONMINT_GEMINI') &&
      FirebaseRuntimeConfig.isConfigured) {
    return FirebaseAiCoachProvider();
  }
  const address = String.fromEnvironment('SOLVEIT_COACH_URL');
  return address.isEmpty ? const DisabledCoach() : LocalCoachProvider(address);
}
