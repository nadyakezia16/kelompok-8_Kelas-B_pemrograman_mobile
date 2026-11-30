import '../../models/job.dart';

class JobViewMapper {
  JobViewMapper._();

  static Map<String, dynamic> toDetailMap(Job job) {
    const months = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];

    final deadline = job.deadline;
    final deadlineText = deadline == null
        ? 'Belum ditentukan'
        : '${deadline.day} ${months[deadline.month - 1]} ${deadline.year}';

    final company = job.company;

    return {
      'id': job.id,
      'position': job.title,
      'company': company?.name ?? 'Perusahaan',
      'location': job.location,
      'workType': job.workType,
      'paid': job.isPaid,
      'duration': '${job.durationMonths} bulan',
      'allowance': job.allowance == null
          ? 'Tidak disebutkan'
          : 'Rp ${job.allowance!.toStringAsFixed(0)}',
      'industry': company?.industry ?? job.category,
      'deadline': deadlineText,
      'description': job.description,
      'qualifications': job.qualifications,
      'benefits': job.benefits,
      'companyDescription':
          company?.description ?? 'Informasi perusahaan belum tersedia.',
      'companyLocation': company?.location ?? job.location,
      'companyWebsite': company?.website,
    };
  }
}
