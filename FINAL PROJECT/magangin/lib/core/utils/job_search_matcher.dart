import '../../models/job.dart';

class JobSearchMatcher {
  JobSearchMatcher._();

  static const Map<String, List<String>> _categoryAliases = {
    'ui/ux design': ['ui/ux', 'design'],
    'software engineering': ['software', 'technology', 'developer', 'engineer'],
    'marketing': ['marketing', 'social media', 'digital marketing'],
    'data': ['data', 'data science', 'data analyst', 'analytics'],
    'bisnis': ['bisnis', 'business', 'finance', 'management'],
  };

  /// Menormalkan keyword/teks dengan memangkas spasi pinggir,
  /// menggabungkan spasi berlebih, dan mengubah ke huruf kecil.
  static String normalize(String? value) {
    if (value == null) return '';
    return value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Mencocokkan keyword pencarian terhadap field lowongan yang relevan.
  static bool matchesQuery(Job job, String? rawQuery) {
    final normalizedQuery = normalize(rawQuery);
    if (normalizedQuery.isEmpty) {
      return true;
    }

    final searchableFields = <String>[
      job.title,
      job.company?.name ?? '',
      job.category,
      job.location,
      job.description,
    ];

    return searchableFields.any(
      (field) => normalize(field).contains(normalizedQuery),
    );
  }

  static bool matchesCategoryFilter(Job job, Set<String> selectedFields) {
    if (selectedFields.isEmpty) return true;

    final normalizedCategory = normalize(job.category);
    final normalizedTitle = normalize(job.title);

    return selectedFields.any((field) {
      final normalizedField = normalize(field);
      if (normalizedField.isEmpty) return true;

      if (normalizedCategory.contains(normalizedField) ||
          normalizedTitle.contains(normalizedField)) {
        return true;
      }

      final aliases = _categoryAliases[normalizedField];
      if (aliases == null) return false;

      return aliases.any(
        (alias) =>
            normalizedCategory.contains(alias) ||
            normalizedTitle.contains(alias),
      );
    });
  }

  static bool matchesLocationFilter(Job job, Set<String> selectedLocations) {
    if (selectedLocations.isEmpty) return true;

    final normalizedJobLocation = normalize(job.location);
    return selectedLocations.any(
      (location) => normalizedJobLocation.contains(normalize(location)),
    );
  }

  static bool matchesWorkTypeFilter(Job job, Set<String> selectedWorkTypes) {
    if (selectedWorkTypes.isEmpty) return true;

    final normalizedJobWorkType = normalize(job.workType);
    return selectedWorkTypes.any(
      (workType) => normalizedJobWorkType == normalize(workType),
    );
  }

  static bool matchesDurationFilter(Job job, Set<String> selectedDurations) {
    if (selectedDurations.isEmpty) return true;

    final jobDuration = '${job.durationMonths} bulan';
    return selectedDurations.any(
      (duration) => normalize(duration) == normalize(jobDuration),
    );
  }

  static bool matchesAll({
    required Job job,
    String? query,
    Set<String> fields = const {},
    Set<String> locations = const {},
    Set<String> workTypes = const {},
    Set<String> durations = const {},
    bool onlyPaid = false,
  }) {
    return matchesQuery(job, query) &&
        matchesCategoryFilter(job, fields) &&
        matchesLocationFilter(job, locations) &&
        matchesWorkTypeFilter(job, workTypes) &&
        matchesDurationFilter(job, durations) &&
        (!onlyPaid || job.isPaid);
  }
}
