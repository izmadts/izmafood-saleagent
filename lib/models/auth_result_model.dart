import 'agent_model.dart';
import '../utils/parsing.dart';

class AuthResult {
  final String token;
  final String tokenType;
  final Agent agent;

  AuthResult({required this.token, required this.tokenType, required this.agent});

  factory AuthResult.fromJson(Map<String, dynamic> json) {
    return AuthResult(
      token: asString(json['token']),
      tokenType: asString(json['token_type'], 'Bearer'),
      agent: Agent.fromJson(json['agent'] as Map<String, dynamic>? ?? const {}),
    );
  }
}
