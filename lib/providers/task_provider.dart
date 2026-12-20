import 'package:flutter/material.dart';
import '../models/task_model.dart';
import '../services/api_client.dart';
import '../services/api_service.dart';

/// State behind "Aaj ka Kaam" - the dashboard card, the Tasks screen and the
/// once-a-day "work left over" popup.
class TaskProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();

  TaskList? _tasks;
  bool _isLoading = false;
  String? _error;

  /// False when the server is older than this app version and has no
  /// /tasks endpoint yet (404) - the dashboard card simply hides then.
  bool _available = true;

  TaskList? get tasks => _tasks;
  TaskSummary get summary => _tasks?.summary ?? const TaskSummary();
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get available => _available;

  Future<void> load() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _tasks = await _apiService.getTasks();
      _available = true;
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        _available = false;
      } else {
        _error = e.message;
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Saves an answer and reloads the list. Throws [ApiException] (with
  /// per-field errors on 422) so the sheet can show what went wrong.
  Future<void> respond(
    int customerId, {
    required String kind,
    required String outcome,
    String? followUpDate,
    String? followUpTime,
    double? promisedAmount,
    String? reason,
    String? note,
  }) async {
    await _apiService.respondTask(
      customerId,
      kind: kind,
      outcome: outcome,
      followUpDate: followUpDate,
      followUpTime: followUpTime,
      promisedAmount: promisedAmount,
      reason: reason,
      note: note,
    );
    await load();
  }

  /// Sends a stop request for admin approval and reloads the list (the
  /// customer leaves the order tab while it waits).
  Future<void> requestStop(int customerId, {required String reason, required String note}) async {
    await _apiService.requestCustomerStop(customerId, reason: reason, note: note);
    await load();
  }

  void clear() {
    _tasks = null;
    _error = null;
    notifyListeners();
  }
}
