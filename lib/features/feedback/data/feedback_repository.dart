import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';

/// What a message about the app is about. [apiValue] is what the API files it
/// under.
enum FeedbackKind {
  feedback('feedback', 'Feedback', 'Tell us what works and what doesn’t'),
  problem('problem', 'Report a problem', 'Something broken or wrong'),
  idea('idea', 'Suggest an idea', 'A feature or a story we should cover'),
  other('other', 'Something else', 'Any other question');

  final String apiValue;
  final String label;
  final String hint;
  const FeedbackKind(this.apiValue, this.label, this.hint);
}

/// How to reach the people who run the app, as the API's privacy policy
/// names them. Either may be missing until the deployment configures it.
class AppContact {
  final String? operatorName;
  final String? email;
  const AppContact({this.operatorName, this.email});

  factory AppContact.fromJson(Map<String, dynamic> json) => AppContact(
    operatorName: json['operator'] as String?,
    email: json['email'] as String?,
  );
}

/// Sends a reader's message about the app, and looks up where to write to.
///
/// Open to guests: the API links a message to the account only when the reader
/// is signed in, and the reply address is theirs to give or not.
class FeedbackRepository {
  final ApiClient _client;
  const FeedbackRepository(this._client);

  Future<void> send({
    required FeedbackKind kind,
    required String message,
    String? contactEmail,
  }) async {
    final email = contactEmail?.trim() ?? '';
    await _client.post('/api/Feedback', {
      'category': kind.apiValue,
      'message': message.trim(),
      if (email.isNotEmpty) 'contactEmail': email,
      'platform': defaultTargetPlatform.name,
    });
  }

  Future<AppContact> contact() async => AppContact.fromJson(
    await _client.get('/api/Feedback/contact') as Map<String, dynamic>,
  );
}
