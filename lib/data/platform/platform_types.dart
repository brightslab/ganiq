/// Why listening gave no text.
enum SpeechProblem {
  cancelled,
  notHeard,
  noPermission,
  noMicrophone,
  unavailable,
}

/// What was heard, best guess first, or why nothing was.
class SpeechOutcome {
  const SpeechOutcome.heard(this.guesses) : problem = null;
  const SpeechOutcome.failed(SpeechProblem this.problem) : guesses = const [];
  final List<String> guesses;
  final SpeechProblem? problem;
}

/// The phone sensors behind the compass and the level.
enum MotionSensor { compass, level }
