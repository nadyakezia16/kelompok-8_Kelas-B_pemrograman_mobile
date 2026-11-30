class SavedJobsStore {
  static final List<Map<String, dynamic>> _savedJobs = [];

  static List<Map<String, dynamic>> get savedJobs =>
      List.from(_savedJobs);

  static bool isSaved(int id) {
    return _savedJobs.any((job) => job['id'] == id);
  }

  static void toggle(Map<String, dynamic> job) {
    final int id = job['id'];

    if (isSaved(id)) {
      _savedJobs.removeWhere((item) => item['id'] == id);
    } else {
      _savedJobs.add(Map<String, dynamic>.from(job));
    }
  }

  static void remove(int id) {
    _savedJobs.removeWhere((job) => job['id'] == id);
  }
}