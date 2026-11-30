import 'profile.dart';

class SignUpResult {
  final Profile? profile;
  final bool requiresEmailConfirmation;

  const SignUpResult({this.profile, required this.requiresEmailConfirmation});
}
