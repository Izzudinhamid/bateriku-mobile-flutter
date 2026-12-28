/// Restricted local funnel vocabulary. Raw fields, record IDs, credentials,
/// provider messages and exception objects cannot be supplied as properties.
/// Production transport, schema and retention require owner approval.
enum OnboardingFunnelStep { phone, otp, profile }

enum OnboardingFunnelAction {
  entry,
  validationFailure,
  submit,
  confirmed,
  recovery,
}

enum OnboardingFunnelStatus {
  invalidInput,
  incorrect,
  expired,
  locked,
  retryAllowed,
  uncertain,
  unavailable,
  unauthorized,
  resend,
}

typedef OnboardingFunnelEvent = ({
  OnboardingFunnelStep step,
  OnboardingFunnelAction action,
  OnboardingFunnelStatus? status,
});

class OnboardingFunnel {
  const OnboardingFunnel([this._record]);

  final void Function(OnboardingFunnelEvent)? _record;

  void record(
    OnboardingFunnelStep step,
    OnboardingFunnelAction action, [
    OnboardingFunnelStatus? status,
  ]) {
    try {
      _record?.call((step: step, action: action, status: status));
    } on Object {
      // An optional diagnostic observer must never affect authentication.
    }
  }
}
