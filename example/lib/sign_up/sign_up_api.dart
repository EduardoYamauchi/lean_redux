/// A fake server. One email is already taken, so you can see it refuse.
class SignUpApi {
  SignUpApi({this.latency = const Duration(milliseconds: 800)});

  final Duration latency;
  final _emails = {'taken@example.com'};

  Future<void> signUp({required String name, required String email}) async {
    await Future<void>.delayed(latency);
    if (!_emails.add(email.toLowerCase())) throw EmailTakenException();
  }
}

class EmailTakenException implements Exception {}
