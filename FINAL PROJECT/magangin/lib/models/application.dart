import 'job.dart';
import 'profile.dart';

class Application {
  final String id;
  final String jobId;
  final Job? job;
  final String studentId;
  final Profile? student;
  final String? cvDocumentId;
  final String? khsDocumentId;
  final String? coverLetterDocumentId;
  final String? internshipLetterDocumentId;
  final String? internshipProposalDocumentId;
  final String? message;
  final String status;
  final String? companyNote;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Application({
    required this.id,
    required this.jobId,
    this.job,
    required this.studentId,
    this.student,
    this.cvDocumentId,
    this.khsDocumentId,
    this.coverLetterDocumentId,
    this.internshipLetterDocumentId,
    this.internshipProposalDocumentId,
    this.message,
    this.status = 'sent',
    this.companyNote,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Application.fromJson(Map<String, dynamic> json) {
    final appliedAt = json['applied_at'] ?? json['created_at'];

    return Application(
      id: json['id'] as String,
      jobId: json['job_id'] as String,
      job: json['job'] == null
          ? null
          : Job.fromJson(json['job'] as Map<String, dynamic>),
      studentId: json['student_id'] as String,
      student: json['student'] == null
          ? null
          : Profile.fromJson(json['student'] as Map<String, dynamic>),
      cvDocumentId: json['cv_document_id'] as String?,
      khsDocumentId: json['khs_document_id'] as String?,
      coverLetterDocumentId: json['cover_letter_document_id'] as String?,
      internshipLetterDocumentId:
          json['internship_letter_document_id'] as String?,
      internshipProposalDocumentId:
          json['internship_proposal_document_id'] as String?,
      message: json['message'] as String? ?? json['cover_letter'] as String?,
      status: _databaseStatusToUi(json['status'] as String? ?? 'submitted'),
      companyNote: json['company_note'] as String?,
      createdAt: DateTime.parse(appliedAt as String),
      updatedAt: DateTime.parse((json['updated_at'] ?? appliedAt) as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'job_id': jobId,
      'job': job?.toJson(),
      'student_id': studentId,
      'student': student?.toJson(),
      'cv_document_id': cvDocumentId,
      'khs_document_id': khsDocumentId,
      'cover_letter_document_id': coverLetterDocumentId,
      'internship_letter_document_id': internshipLetterDocumentId,
      'internship_proposal_document_id': internshipProposalDocumentId,
      'message': message,
      'status': _uiStatusToDatabase(status),
      'company_note': companyNote,
      'applied_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}

String _databaseStatusToUi(String status) {
  switch (status) {
    case 'submitted':
      return 'sent';
    case 'reviewing':
      return 'processing';
    case 'withdrawn':
      return 'cancelled';
    default:
      return status;
  }
}

String _uiStatusToDatabase(String status) {
  switch (status) {
    case 'sent':
      return 'submitted';
    case 'viewed':
    case 'processing':
      return 'reviewing';
    case 'cancelled':
      return 'withdrawn';
    default:
      return status;
  }
}
