import 'package:flutter/material.dart';

/// Lets non-widget code (AuthProvider's 401 handler) navigate without a
/// BuildContext - needed to drop back to /login from anywhere in the stack
/// when a token is revoked mid-session.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
