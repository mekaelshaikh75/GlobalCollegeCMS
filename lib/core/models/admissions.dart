import 'package:flutter/material.dart';

class Admission {
  final String campusId;
  final String firstName;
  final String lastName;
  final String? email;
  final String? phone;
  final String? address;
  final String? guardianName;
  final String? cnic;

  // uploads
  final String? studentphotoUrl;
  final String? cnicFrontUrl;
  final String? cnicBackUrl;
  final String? sscMarksheetUrl;
  final String? sscCertificateUrl;   // optional
  final String? hsscMarksheetUrl;
  final String? hsscCertificateUrl;  // optional
  final String? schoolLeavingCertificateUrl;
  // placement
  final String classLabel;
  final String section;
  final String? programTrack;        // enum code; null when disabled
  final String status;

  Admission({
    required this.campusId,
    required this.firstName,
    required this.lastName,
    this.email,
    this.phone,
    this.address,
    this.guardianName,
    this.studentphotoUrl,
    this.cnic,
    this.cnicFrontUrl,
    this.cnicBackUrl,
    this.sscMarksheetUrl,
    this.sscCertificateUrl,
    this.hsscMarksheetUrl,
    this.hsscCertificateUrl,
    this.schoolLeavingCertificateUrl,
    required this.classLabel,
    required this.section,
    this.programTrack,
    this.status = 'Pending',
  });

  Map<String, dynamic> toJson() => {
        'campus_id': campusId,
        'first_name': firstName.trim(),
        'last_name': lastName.trim(),
        'email': (email ?? '').trim(),
        'phone': (phone ?? '').trim(),
        'address': (address ?? '').trim(),
        'guardian_name': (guardianName ?? '').trim(),
        'cnic': (cnic ?? '').trim(),
        'studentphoto_url': studentphotoUrl,
        'cnic_front_url': cnicFrontUrl,
        'cnic_back_url': cnicBackUrl,
        'ssc_marksheet_url': sscMarksheetUrl,
        'ssc_certificate_url': sscCertificateUrl,
        'hssc_marksheet_url': hsscMarksheetUrl,
        'hssc_certificate_url': hsscCertificateUrl,
        'school_leaving_certificate_url': schoolLeavingCertificateUrl,
        'class_label': classLabel,
        'section': section,
        'program_track': programTrack,  // enum code or null
        'status': status,
        'created_at': DateTime.now().toIso8601String(),
      };
}
