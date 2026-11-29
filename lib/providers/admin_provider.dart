import 'package:flutter/foundation.dart';

import '../database/database_helper.dart';

class AdminProvider extends ChangeNotifier {
  Map<String, int> stats = {};
  bool loading = false;
  String? error;

  Future<void> loadStats() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      stats = await DatabaseHelper.instance.getAdminStats();
    } catch (e) {
      error = '$e';
    } finally {
      loading = false;
      notifyListeners();
    }
  }
}
