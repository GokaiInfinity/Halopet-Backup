import 'package:flutter/foundation.dart';

import '../database/database_helper.dart';

class DoctorProvider extends ChangeNotifier {
  List<Map<String, Object?>> doctors = [];
  bool loading = false;
  String? error;

  Future<void> load({bool forceRefresh = false}) async {
    if (doctors.isEmpty || forceRefresh) {
      loading = true;
      error = null;
      notifyListeners();
    }
    try {
      final data = await DatabaseHelper.instance.getDoctors();
      doctors = data;
      error = null;
    } catch (e) {
      error = '$e';
    } finally {
      loading = false;
      notifyListeners();
    }
  }
}
