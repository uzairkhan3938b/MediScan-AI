import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'ai_summary_screen.dart';

// ============================================================
// COLORS
// ============================================================

const Color kHistoryBackground = Color(0xFFF2F4FF);
const Color kHistoryPrimary = Color(0xFF5B6EF5);
const Color kHistoryText = Color(0xFF1D1E2C);
const Color kHistorySecondary = Color(0xFF6B6F8A);
const Color kHistoryDivider = Color(0xFFEDEEF7);
const Color kHistorySafe = Color(0xFF2FAE71);
const Color kHistoryDanger = Color(0xFFE0524F);
const Color kHistoryOrange = Color(0xFFF39C12);
const Color kHistoryPurple = Color(0xFF9B59B6);


// ============================================================
// OPENAI CONFIGURATION
// ============================================================
//
// PUT YOUR OPENAI API KEY HERE
//
// Example:
// const String openAiApiKey = 'sk-xxxxxxxxxxxxxxxx';
//
// For production, DO NOT keep the API key inside Flutter.
// Use your Flask/FastAPI backend instead.
//
// ============================================================

const String openAiApiKey = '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';

const String openAiEndpoint =
    'https://api.openai.com/v1/responses';

const String openAiModel = 'gpt-5.6-luna';


// ============================================================
// MEDICAL HISTORY SCREEN
// ============================================================

class MedicalHistoryScreen extends StatefulWidget {
  const MedicalHistoryScreen({
    super.key,
  });

  @override
  State<MedicalHistoryScreen> createState() =>
      _MedicalHistoryScreenState();
}


// ============================================================
// STATE
// ============================================================

class _MedicalHistoryScreenState
    extends State<MedicalHistoryScreen> {

  String _selectedFilter = 'All';

  bool _generatingSummary = false;

  String? _generatedSummary;


  // ==========================================================
  // CURRENT USER
  // ==========================================================

  User? get currentUser =>
      FirebaseAuth.instance.currentUser;


  // ==========================================================
  // FIREBASE MEDICAL HISTORY STREAM
  // ==========================================================
  //
  // IMPORTANT FIX:
  //
  // OLD:
  // .where('patientEmail', isEqualTo: email)
  //
  // NEW:
  // .where('patientId', isEqualTo: user.uid)
  //
  // This matches the Firestore security rules.
  //
  // ==========================================================

  Stream<QuerySnapshot<Map<String, dynamic>>>
      _medicalHistoryStream() {

    final User? user =
        FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Stream.empty();
    }

    debugPrint(
      '====================================',
    );

    debugPrint(
      'MEDICAL HISTORY QUERY',
    );

    debugPrint(
      'Logged-in UID: ${user.uid}',
    );

    debugPrint(
      'Logged-in Email: ${user.email}',
    );

    debugPrint(
      'Collection: medical_results',
    );

    debugPrint(
      'Query field: patientId',
    );

    debugPrint(
      'Query value: ${user.uid}',
    );

    debugPrint(
      '====================================',
    );


    return FirebaseFirestore.instance
        .collection('medical_results')
        .where(
          'patientId',
          isEqualTo: user.uid,
        )
        .snapshots();
  }


  // ==========================================================
  // BUILD
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kHistoryBackground,
      body: SafeArea(
        child: Column(
          children: [
            _header(),
            Expanded(
              child: currentUser == null
                  ? _loginRequired()
                  : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: _medicalHistoryStream(),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(
                              color: kHistoryPrimary,
                            ),
                          );
                        }

                        if (snapshot.hasError) {
                          debugPrint(
                            'MEDICAL HISTORY ERROR: ${snapshot.error}',
                          );
                          return _errorState(snapshot.error.toString());
                        }

                        final List<QueryDocumentSnapshot<Map<String, dynamic>>>
                            docs = List.from(snapshot.data?.docs ?? []);

                        docs.sort((a, b) {
                          final DateTime dateA = _getDocumentDate(a.data());
                          final DateTime dateB = _getDocumentDate(b.data());
                          return dateB.compareTo(dateA);
                        });

                        final filteredDocs = docs
                            .where((doc) => _matchesFilter(doc.data()))
                            .toList();

                        return RefreshIndicator(
                          color: kHistoryPrimary,
                          onRefresh: () async {
                            setState(() {});
                            await Future.delayed(
                              const Duration(milliseconds: 300),
                            );
                          },
                          child: ListView(
                            physics: const BouncingScrollPhysics(
                              parent: AlwaysScrollableScrollPhysics(),
                            ),
                            padding: const EdgeInsets.fromLTRB(18, 18, 18, 30),
                            children: [
                              _patientHeader(),
                              const SizedBox(height: 14),
                              _overviewStats(docs),
                              const SizedBox(height: 20),
                              _aiSummaryCard(),
                              const SizedBox(height: 24),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  const Text(
                                    'Your Records',
                                    style: TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                      color: kHistoryText,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: kHistoryPrimary.withOpacity(0.08),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      '${filteredDocs.length} ${filteredDocs.length == 1 ? 'record' : 'records'}',
                                      style: const TextStyle(
                                        color: kHistoryPrimary,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              _filterSection(),
                              const SizedBox(height: 16),
                              if (filteredDocs.isEmpty)
                                _emptyState()
                              else
                                ...filteredDocs.map(
                                  (doc) => Padding(
                                    padding: const EdgeInsets.only(bottom: 14),
                                    child: _medicalResultCard(doc),
                                  ),
                                ),
                              const SizedBox(height: 8),
                              _disclaimer(),
                              const SizedBox(height: 18),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }


  Widget _header() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 6, 20, 22),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF5269E8), Color(0xFF7184F5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(30),
          bottomRight: Radius.circular(30),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: Colors.white,
                  size: 19,
                ),
              ),
              const Expanded(
                child: Text(
                  'Medical History',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(
                width: 48,
                child: Icon(
                  Icons.medical_information_rounded,
                  color: Colors.white,
                  size: 23,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: EdgeInsets.only(left: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Your health, all in one place',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'Review your X-ray, ECG and blood report history.',
                    style: TextStyle(
                      color: Color(0xFFE9EDFF),
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }


  Widget _patientHeader() {
    final User? user = currentUser;
    final String displayName =
        (user?.displayName?.trim().isNotEmpty ?? false)
            ? user!.displayName!.trim()
            : 'Patient Record';

    return _card(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            height: 48,
            width: 48,
            decoration: BoxDecoration(
              color: kHistoryPrimary.withOpacity(0.10),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.person_rounded,
              color: kHistoryPrimary,
              size: 27,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: kHistoryText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  user?.email ?? 'Authenticated patient',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: kHistorySecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: kHistorySafe.withOpacity(0.10),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.verified_user_rounded,
              color: kHistorySafe,
              size: 19,
            ),
          ),
        ],
      ),
    );
  }

  Widget _overviewStats(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    int countFor(String category) {
      return docs.where((doc) {
        final String type = _getType(doc.data()).toLowerCase();
        if (category == 'xray') {
          return type.contains('x-ray') ||
              type.contains('xray') ||
              type.contains('pneumonia') ||
              type.contains('fracture');
        }
        if (category == 'ecg') return type.contains('ecg');
        if (category == 'blood') return type.contains('blood');
        return false;
      }).length;
    }

    return Row(
      children: [
        Expanded(
          child: _historyStat(
            'Total',
            docs.length,
            Icons.folder_copy_rounded,
            kHistoryPrimary,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _historyStat(
            'X-Ray',
            countFor('xray'),
            Icons.monitor_heart_rounded,
            kHistoryPurple,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _historyStat(
            'ECG',
            countFor('ecg'),
            Icons.show_chart_rounded,
            kHistoryDanger,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _historyStat(
            'Blood',
            countFor('blood'),
            Icons.bloodtype_rounded,
            kHistoryOrange,
          ),
        ),
      ],
    );
  }

  Widget _historyStat(
    String label,
    int value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kHistoryDivider),
        boxShadow: [
          BoxShadow(
            color: kHistoryText.withOpacity(0.035),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 7),
          Text(
            '$value',
            style: const TextStyle(
              color: kHistoryText,
              fontSize: 19,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: kHistorySecondary,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }


  Widget _aiSummaryCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF5269E8), Color(0xFF7184F5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: kHistoryPrimary.withOpacity(0.16),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 44,
                width: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.17),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: Colors.white,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'AI Medical Summary',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const Icon(
                Icons.arrow_forward_rounded,
                color: Colors.white70,
                size: 20,
              ),
            ],
          ),
          const SizedBox(height: 13),
          const Text(
            'Bring your X-ray, ECG and blood report results together in one easy-to-read overview.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _generatingSummary
                  ? null
                  : _generateAiMedicalSummary,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: kHistoryPrimary,
                disabledBackgroundColor: Colors.white70,
                disabledForegroundColor:
                    kHistoryPrimary.withOpacity(0.5),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: _generatingSummary
                  ? const SizedBox(
                      width: 19,
                      height: 19,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                      ),
                    )
                  : const Icon(Icons.psychology_rounded, size: 20),
              label: Text(
                _generatingSummary
                    ? 'Generating Summary...'
                    : 'Generate AI Medical Summary',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }


  Future<void> _generateAiMedicalSummary() async {

    if (_generatingSummary) {
      return;
    }


    final User? user =
        FirebaseAuth.instance.currentUser;


    if (user == null) {

      _showMessage(
        'Please login first.',
      );

      return;
    }


    if (openAiApiKey ==
            'PASTE_YOUR_OPENAI_API_KEY_HERE' ||
        openAiApiKey.trim().isEmpty) {

      _showMessage(
        'Please add your OpenAI API key first.',
      );

      return;
    }


    setState(() {
      _generatingSummary = true;
    });


    try {

      // ========================================================
      // GET USER'S MEDICAL RECORDS
      // ========================================================

      final QuerySnapshot<
          Map<String, dynamic>> snapshot =
          await FirebaseFirestore.instance
              .collection('medical_results')
              .where(
                'patientId',
                isEqualTo: user.uid,
              )
              .get();


      final List<
          QueryDocumentSnapshot<
              Map<String, dynamic>>> docs =
          snapshot.docs.toList();


      if (docs.isEmpty) {

        if (mounted) {

          setState(() {
            _generatingSummary = false;
          });

          _showMessage(
            'No medical records are available for AI summary.',
          );
        }

        return;
      }


      // ========================================================
      // SORT
      // ========================================================

      docs.sort(
        (a, b) {

          final DateTime dateA =
              _getDocumentDate(
            a.data(),
          );

          final DateTime dateB =
              _getDocumentDate(
            b.data(),
          );

          return dateB.compareTo(
            dateA,
          );
        },
      );


      // ========================================================
      // CREATE CLEAN DATA FOR AI
      // ========================================================

      final List<Map<String, dynamic>>
          medicalRecords = [];


      for (final doc in docs) {

        final data =
            Map<String, dynamic>.from(
          doc.data(),
        );


        // Don't send identifying Firebase fields
        // unnecessarily to the AI model.

        data.remove('patientId');
        data.remove('patientEmail');


        medicalRecords.add(
          _makeAiSafeMap(data),
        );
      }


      // ========================================================
      // CREATE PROMPT
      // ========================================================

      final String medicalData =
          const JsonEncoder.withIndent(
            '  ',
          ).convert(
        medicalRecords,
      );


      final String prompt = '''
You are a medical information summarization assistant.

Analyze the following patient's medical analysis records.

The records may contain:
- X-Ray analysis
- Pneumonia prediction
- Fracture prediction
- Blood/CBC report values
- ECG analysis
- Confidence/probability values
- Dates and other analysis information

Create a clear and organized medical history summary.

IMPORTANT RULES:

1. Do not invent any medical values.
2. Do not add information that is not present in the records.
3. Clearly distinguish AI predictions from confirmed medical diagnoses.
4. Mention important abnormal findings if present.
5. Mention normal findings if present.
6. If a value is missing, do not guess it.
7. Do not prescribe medicines.
8. Do not recommend a treatment plan.
9. Do not claim that the patient definitely has a disease based only on an AI prediction.
10. Explain that the summary is informational and should be reviewed by a qualified healthcare professional.

Use this structure:

MEDICAL HISTORY SUMMARY

1. Overall Overview
Give a short overview of the available records.

2. X-Ray Findings
Summarize X-Ray records if available.

3. Blood Report Findings
Summarize blood/CBC records if available.

4. ECG Findings
Summarize ECG records if available.

5. Important Observations
List the most important observations.

6. Timeline
Briefly describe the records from newest to oldest.

7. Medical Safety Note
State that this AI summary is informational and does not replace professional medical evaluation.

Keep the language simple and understandable.

Medical records:

$medicalData
''';


      // ========================================================
      // OPENAI API REQUEST
      // ========================================================

      debugPrint(
        '====================================',
      );

      debugPrint(
        'GENERATING AI MEDICAL SUMMARY',
      );

      debugPrint(
        'Records sent: ${medicalRecords.length}',
      );

      debugPrint(
        'Model: $openAiModel',
      );

      debugPrint(
        '====================================',
      );


      final response =
          await http.post(

        Uri.parse(
          openAiEndpoint,
        ),

        headers: {
          'Content-Type':
              'application/json',

          'Authorization':
              'Bearer $openAiApiKey',
        },

        body: jsonEncode({

          'model':
              openAiModel,

          'store':
              false,

          'instructions':
              'You are a careful medical information summarization assistant. Summarize only the information provided by the user records. Do not diagnose, prescribe medication, or invent information.',

          'input':
              prompt,
        }),
      );


      // ========================================================
      // API ERROR
      // ========================================================

      if (response.statusCode < 200 ||
          response.statusCode >= 300) {

        debugPrint(
          'OPENAI ERROR STATUS: '
          '${response.statusCode}',
        );

        debugPrint(
          'OPENAI ERROR BODY: '
          '${response.body}',
        );

        String errorMessage =
            'Unable to generate AI summary.';


        try {

          final errorJson =
              jsonDecode(
            response.body,
          );

          if (errorJson is Map &&
              errorJson['error'] is Map) {

            final error =
                errorJson['error'];

            if (error['message'] != null) {

              errorMessage =
                  error['message'].toString();
            }
          }

        } catch (_) {}


        throw Exception(
          errorMessage,
        );
      }


      // ========================================================
      // PARSE RESPONSE
      // ========================================================

      final Map<String, dynamic>
          responseJson =
          jsonDecode(
        response.body,
      );


      String summary =
          _extractOpenAiText(
        responseJson,
      );


      if (summary.trim().isEmpty) {

        throw Exception(
          'OpenAI returned an empty summary.',
        );
      }


      // ========================================================
      // SHOW RESULT
      // ========================================================

      if (!mounted) {
        return;
      }


      setState(() {

        _generatingSummary =
            false;

        _generatedSummary =
            summary;
      });


      Navigator.push(
  context,
  MaterialPageRoute(
    builder: (_) => AiMedicalSummaryScreen(
      summary: summary,
    ),
  ),
);


    } catch (e) {

      debugPrint(
        'AI SUMMARY ERROR: $e',
      );


      if (!mounted) {
        return;
      }


      setState(() {
        _generatingSummary =
            false;
      });


      _showMessage(
        'AI Summary Error: ${e.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }


  // ==========================================================
  // EXTRACT OPENAI RESPONSE TEXT
  // ==========================================================

  String _extractOpenAiText(
    Map<String, dynamic> json,
  ) {

    // ========================================================
    // First try output_text
    // ========================================================

    final dynamic directText =
        json['output_text'];

    if (directText is String &&
        directText.trim().isNotEmpty) {

      return directText.trim();
    }


    // ========================================================
    // Fallback: traverse output array
    // ========================================================

    final dynamic output =
        json['output'];


    if (output is List) {

      final StringBuffer buffer =
          StringBuffer();


      for (final item in output) {

        if (item is! Map) {
          continue;
        }


        final dynamic content =
            item['content'];


        if (content is List) {

          for (final part in content) {

            if (part is! Map) {
              continue;
            }


            final dynamic text =
                part['text'];


            if (text is String &&
                text.trim().isNotEmpty) {

              buffer.writeln(
                text.trim(),
              );
            }
          }
        }
      }


      final String result =
          buffer.toString().trim();


      if (result.isNotEmpty) {
        return result;
      }
    }


    return '';
  }


  // ==========================================================
  // MAKE FIRESTORE DATA AI-SAFE
  // ==========================================================

  Map<String, dynamic> _makeAiSafeMap(
    Map<String, dynamic> data,
  ) {

    final Map<String, dynamic> result =
        {};


    for (final entry in data.entries) {

      result[entry.key] =
          _convertFirestoreValue(
        entry.value,
      );
    }


    return result;
  }


  // ==========================================================
  // CONVERT FIRESTORE VALUES
  // ==========================================================

  dynamic _convertFirestoreValue(
    dynamic value,
  ) {

    if (value == null) {
      return null;
    }


    if (value is Timestamp) {

      return value
          .toDate()
          .toIso8601String();
    }


    if (value is Map) {

      final Map<String, dynamic>
          result = {};


      for (final entry
          in value.entries) {

        result[
          entry.key.toString()
        ] = _convertFirestoreValue(
          entry.value,
        );
      }


      return result;
    }


    if (value is List) {

      return value
          .map(
            _convertFirestoreValue,
          )
          .toList();
    }


    return value;
  }


  // ==========================================================
  // AI SUMMARY DIALOG
  // ==========================================================

  void _showAiSummaryDialog(
    String summary,
  ) {

    showModalBottomSheet(

      context: context,

      isScrollControlled: true,

      backgroundColor:
          Colors.transparent,

      builder: (context) {

        return Container(

          height:
              MediaQuery.of(context)
                      .size
                      .height *
                  0.88,

          decoration:
              const BoxDecoration(

            color:
                kHistoryBackground,

            borderRadius:
                BorderRadius.only(

              topLeft:
                  Radius.circular(28),

              topRight:
                  Radius.circular(28),
            ),
          ),

          child: Column(

            children: [

              const SizedBox(
                height: 10,
              ),


              Container(

                height: 5,
                width: 45,

                decoration:
                    BoxDecoration(

                  color:
                      kHistoryDivider,

                  borderRadius:
                      BorderRadius.circular(
                    10,
                  ),
                ),
              ),


              Padding(

                padding:
                    const EdgeInsets.fromLTRB(
                  20,
                  18,
                  12,
                  15,
                ),

                child: Row(
                  children: [

                    Container(

                      height: 44,
                      width: 44,

                      decoration:
                          BoxDecoration(

                        color:
                            kHistoryPrimary
                                .withOpacity(
                          0.10,
                        ),

                        borderRadius:
                            BorderRadius.circular(
                          13,
                        ),
                      ),

                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        color:
                            kHistoryPrimary,
                      ),
                    ),


                    const SizedBox(
                      width: 12,
                    ),


                    const Expanded(
                      child: Text(
                        'AI Medical Summary',

                        style:
                            TextStyle(
                          fontSize: 20,
                          fontWeight:
                              FontWeight.w800,
                          color:
                              kHistoryText,
                        ),
                      ),
                    ),


                    IconButton(

                      onPressed: () {
                        Navigator.pop(
                          context,
                        );
                      },

                      icon: const Icon(
                        Icons.close_rounded,
                      ),
                    ),
                  ],
                ),
              ),


              const Divider(
                height: 1,
                color: kHistoryDivider,
              ),


              Expanded(

                child:
                    SingleChildScrollView(

                  padding:
                      const EdgeInsets.fromLTRB(
                    20,
                    20,
                    20,
                    30,
                  ),

                  child: Column(

                    crossAxisAlignment:
                        CrossAxisAlignment.stretch,

                    children: [

                      Container(

                        padding:
                            const EdgeInsets.all(
                          18,
                        ),

                        decoration:
                            BoxDecoration(

                          color:
                              Colors.white,

                          borderRadius:
                              BorderRadius.circular(
                            18,
                          ),

                          boxShadow: [

                            BoxShadow(
                              color:
                                  kHistoryText
                                      .withOpacity(
                                0.04,
                              ),

                              blurRadius: 15,

                              offset:
                                  const Offset(
                                0,
                                5,
                              ),
                            ),
                          ],
                        ),

                        child: Text(

                          summary,

                          style:
                              const TextStyle(

                            fontSize: 14,

                            height: 1.65,

                            color:
                                kHistoryText,
                          ),
                        ),
                      ),


                      const SizedBox(
                        height: 16,
                      ),


                      Container(

                        padding:
                            const EdgeInsets.all(
                          15,
                        ),

                        decoration:
                            BoxDecoration(

                          color:
                              const Color(
                            0xFFFFF6E9,
                          ),

                          borderRadius:
                              BorderRadius.circular(
                            16,
                          ),
                        ),

                        child: const Row(

                          crossAxisAlignment:
                              CrossAxisAlignment.start,

                          children: [

                            Icon(
                              Icons.info_outline_rounded,
                              color:
                                  kHistoryOrange,
                              size: 21,
                            ),


                            SizedBox(
                              width: 10,
                            ),


                            Expanded(

                              child: Text(

                                'This AI-generated summary is for informational purposes only. It does not replace evaluation, diagnosis, or treatment by a qualified healthcare professional.',

                                style:
                                    TextStyle(
                                  fontSize: 11.5,
                                  height: 1.5,
                                  color:
                                      kHistorySecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }


  // ==========================================================
  // FILTER
  // ==========================================================

  Widget _filterSection() {
    const filters = ['All', 'X-Ray', 'Blood', 'ECG'];

    return SizedBox(
      height: 43,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final String filter = filters[index];
          final bool selected = _selectedFilter == filter;

          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedFilter = filter;
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 19),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? kHistoryPrimary : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected
                      ? kHistoryPrimary
                      : kHistoryDivider,
                ),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: kHistoryPrimary.withOpacity(0.12),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                filter,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : kHistorySecondary,
                ),
              ),
            ),
          );
        },
      ),
    );
  }


  bool _matchesFilter(
    Map<String, dynamic> data,
  ) {

    if (_selectedFilter == 'All') {
      return true;
    }


    final String type =
        _getType(data).toLowerCase();


    if (_selectedFilter == 'X-Ray') {

      return type.contains('x-ray') ||
          type.contains('xray') ||
          type.contains('pneumonia') ||
          type.contains('fracture');
    }


    if (_selectedFilter == 'Blood') {

      return type.contains('blood');
    }


    if (_selectedFilter == 'ECG') {

      return type.contains('ecg');
    }


    return true;
  }


  // ==========================================================
  // DELETE A MEDICAL RECORD
  // ==========================================================

  Future<void> _confirmAndDeleteRecord(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      _showMessage('Please login first.');
      return;
    }

    // Do not allow this screen to delete a record belonging to another user.
    final Map<String, dynamic> record = document.data();
    if (record['patientId']?.toString() != user.uid) {
      _showMessage('You are not allowed to delete this record.');
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        title: const Text(
          'Delete Medical Record?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'Are you sure you want to permanently delete this medical record? '
          'This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(
              foregroundColor: kHistoryDanger,
            ),
            child: const Text(
              'Delete',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      // Delete only the selected document. The Firestore snapshots stream
      // automatically refreshes this list and its statistics.
      await document.reference.delete();

      if (mounted) {
        _showMessage('Medical record deleted successfully.');
      }
    } on FirebaseException catch (e) {
      if (mounted) {
        _showMessage(
          e.code == 'permission-denied'
              ? 'Permission denied. Check your Firestore security rules.'
              : 'Could not delete this record. Please try again.',
        );
      }
      debugPrint('DELETE MEDICAL RECORD ERROR: ${e.code} ${e.message}');
    } catch (e) {
      if (mounted) {
        _showMessage('Could not delete this record. Please try again.');
      }
      debugPrint('DELETE MEDICAL RECORD ERROR: $e');
    }
  }


  // ==========================================================
  // MEDICAL RESULT CARD
  // ==========================================================

  Widget _medicalResultCard(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final Map<String, dynamic> data = document.data();
    final String type = _getType(data);
    final String prediction = _getPrediction(data);
    final double confidence = _getConfidence(data);
    final Color color = _resultColor(type, prediction);
    final IconData icon = _resultIcon(type);

    return _card(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 14, 14),
            child: Row(
              children: [
                Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(icon, color: color, size: 25),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _displayType(type),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: kHistoryText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_rounded,
                            size: 11,
                            color: kHistorySecondary,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              _dateText(data),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: kHistorySecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 7),
                Flexible(child: _statusBadge(prediction, color)),
                const SizedBox(width: 2),
                IconButton(
                  tooltip: 'Delete record',
                  onPressed: () => _confirmAndDeleteRecord(document),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: kHistoryDanger,
                    size: 21,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: kHistoryDivider),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _recordMetric(
                        'AI Result',
                        prediction.isEmpty ? 'N/A' : prediction,
                        color,
                        Icons.analytics_rounded,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _recordMetric(
                        'Confidence',
                        confidence > 0
                            ? '${confidence.toStringAsFixed(2)}%'
                            : 'N/A',
                        kHistoryPrimary,
                        Icons.speed_rounded,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _detailsForType(type, data),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 45,
                  child: OutlinedButton.icon(
                    onPressed: () => _showFullResult(data),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: kHistoryPrimary,
                      side: BorderSide(
                        color: kHistoryPrimary.withOpacity(0.45),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    icon: const Icon(
                      Icons.visibility_rounded,
                      size: 18,
                    ),
                    label: const Text(
                      'View Result Details',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _recordMetric(
    String label,
    String value,
    Color color,
    IconData icon,
  ) {
    return Container(
      constraints: const BoxConstraints(minHeight: 76),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.055),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 15),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: kHistorySecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }


  String _getType(
    Map<String, dynamic> data,
  ) {

    return (data['analysisType'] ??
            data['reportType'] ??
            data['type'] ??
            'Medical Analysis')
        .toString();
  }


  String _displayType(
    String type,
  ) {

    final lower =
        type.toLowerCase();


    if (lower.contains('ecg')) {
      return 'ECG Analysis';
    }


    if (lower.contains('blood')) {
      return 'Blood Report';
    }


    if (lower.contains('x-ray') ||
        lower.contains('xray') ||
        lower.contains('pneumonia') ||
        lower.contains('fracture')) {

      return 'X-Ray Analysis';
    }


    return type;
  }


  // ==========================================================
  // PREDICTION
  // ==========================================================

  String _getPrediction(
    Map<String, dynamic> data,
  ) {

    return (data['prediction'] ??
            data['resultStatus'] ??
            data['result'] ??
            'Unknown')
        .toString();
  }


  // ==========================================================
  // CONFIDENCE
  // ==========================================================

  double _getConfidence(
    Map<String, dynamic> data,
  ) {

    final dynamic value =
        data['confidence'];


    if (value is num) {

      double result =
          value.toDouble();


      if (result <= 1) {
        result *= 100;
      }


      return result.clamp(
        0.0,
        100.0,
      );
    }


    if (value is String) {

      double? result =
          double.tryParse(
        value,
      );


      if (result != null) {

        if (result <= 1) {
          result *= 100;
        }


        return result.clamp(
          0.0,
          100.0,
        );
      }
    }


    return 0;
  }


  // ==========================================================
  // RESULT COLOR
  // ==========================================================

  Color _resultColor(
    String type,
    String prediction,
  ) {

    final lowerType =
        type.toLowerCase();


    final lowerPrediction =
        prediction.toLowerCase();


    if (lowerType.contains('ecg')) {

      return lowerPrediction
              .contains('normal')
          ? kHistorySafe
          : kHistoryDanger;
    }


    if (lowerType.contains('blood')) {

      return lowerPrediction
                  .contains('normal') ||
              lowerPrediction
                  .contains('healthy')
          ? kHistorySafe
          : kHistoryOrange;
    }


    if (lowerType.contains('x-ray') ||
        lowerType.contains('xray') ||
        lowerType.contains('pneumonia') ||
        lowerType.contains('fracture')) {

      if (lowerPrediction
          .contains('normal')) {

        return kHistorySafe;
      }


      if (lowerPrediction
          .contains('no fracture')) {

        return kHistorySafe;
      }


      return kHistoryDanger;
    }


    return kHistoryPrimary;
  }


  // ==========================================================
  // ICON
  // ==========================================================

  IconData _resultIcon(
    String type,
  ) {

    final lower =
        type.toLowerCase();


    if (lower.contains('ecg')) {

      return Icons
          .monitor_heart_rounded;
    }


    if (lower.contains('blood')) {

      return Icons
          .bloodtype_rounded;
    }


    if (lower.contains('x-ray') ||
        lower.contains('xray') ||
        lower.contains('pneumonia') ||
        lower.contains('fracture')) {

      return Icons
          .medical_information_rounded;
    }


    return Icons
        .medical_information_rounded;
  }


  // ==========================================================
  // STATUS BADGE
  // ==========================================================

  Widget _statusBadge(
    String prediction,
    Color color,
  ) {

    return Container(

      padding:
          const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),

      decoration:
          BoxDecoration(

        color:
            color.withOpacity(0.10),

        borderRadius:
            BorderRadius.circular(20),
      ),

      child: Text(

        prediction.length > 18
            ? '${prediction.substring(0, 18)}...'
            : prediction,

        style: TextStyle(

          fontSize: 10.5,

          fontWeight:
              FontWeight.w700,

          color: color,
        ),
      ),
    );
  }


  // ==========================================================
  // RESULT ROW
  // ==========================================================

  Widget _resultRow(
    String label,
    String value,
    Color valueColor,
  ) {

    return Row(

      crossAxisAlignment:
          CrossAxisAlignment.start,

      children: [

        Text(

          label,

          style:
              const TextStyle(

            fontSize: 13,

            color:
                kHistorySecondary,

            fontWeight:
                FontWeight.w500,
          ),
        ),


        const Spacer(),


        Flexible(

          child: Text(

            value,

            textAlign:
                TextAlign.right,

            style:
                TextStyle(

              fontSize: 13,

              fontWeight:
                  FontWeight.w700,

              color:
                  valueColor,
            ),
          ),
        ),
      ],
    );
  }


  // ==========================================================
  // DETAILS
  // ==========================================================

  Widget _detailsForType(
    String type,
    Map<String, dynamic> data,
  ) {

    final lower =
        type.toLowerCase();


    if (lower.contains('ecg')) {

      return Row(
        children: [

          Expanded(
            child: _smallInfo(
              'Normal',
              _percentage(
                data['normalProbability'],
              ),
            ),
          ),


          Expanded(
            child: _smallInfo(
              'Abnormal',
              _percentage(
                data['abnormalProbability'],
              ),
            ),
          ),
        ],
      );
    }


    if (lower.contains('blood')) {

      final dynamic cbc =
          data['cbcValues'];


      if (cbc is Map) {

        final values =
            cbc.entries.take(3);


        return Column(

          children: values
              .map(
                (entry) => Padding(

                  padding:
                      const EdgeInsets.only(
                    bottom: 7,
                  ),

                  child: _resultRow(

                    entry.key.toString(),

                    _formatValue(
                      entry.value,
                    ),

                    kHistorySecondary,
                  ),
                ),
              )
              .toList(),
        );
      }


      return const SizedBox.shrink();
    }


    if (lower.contains('x-ray') ||
        lower.contains('xray') ||
        lower.contains('pneumonia') ||
        lower.contains('fracture')) {

      final bool isPneumonia =
          lower.contains('pneumonia') ||
              data['pneumoniaProbability'] !=
                  null;


      if (isPneumonia) {

        return Row(
          children: [

            Expanded(
              child: _smallInfo(
                'Normal',
                _percentage(
                  data['normalProbability'],
                ),
              ),
            ),


            Expanded(
              child: _smallInfo(
                'Pneumonia',
                _percentage(
                  data['pneumoniaProbability'],
                ),
              ),
            ),
          ],
        );
      }


      return Row(
        children: [

          Expanded(
            child: _smallInfo(
              'No Fracture',
              _percentage(
                data['noFractureProbability'],
              ),
            ),
          ),


          Expanded(
            child: _smallInfo(
              'Fracture',
              _percentage(
                data['fractureProbability'],
              ),
            ),
          ),
        ],
      );
    }


    return const SizedBox.shrink();
  }


  // ==========================================================
  // SMALL INFO
  // ==========================================================

  Widget _smallInfo(
    String label,
    String value,
  ) {

    return Column(

      crossAxisAlignment:
          CrossAxisAlignment.start,

      children: [

        Text(

          label,

          style:
              const TextStyle(

            fontSize: 11.5,

            color:
                kHistorySecondary,
          ),
        ),


        const SizedBox(
          height: 4,
        ),


        Text(

          value,

          style:
              const TextStyle(

            fontSize: 13,

            fontWeight:
                FontWeight.w700,

            color:
                kHistoryText,
          ),
        ),
      ],
    );
  }


  // ==========================================================
  // PERCENTAGE
  // ==========================================================

  String _percentage(
    dynamic value,
  ) {

    if (value == null) {
      return 'N/A';
    }


    double? number;


    if (value is num) {

      number =
          value.toDouble();

    } else {

      number =
          double.tryParse(
        value.toString(),
      );
    }


    if (number == null) {
      return 'N/A';
    }


    if (number <= 1) {
      number *= 100;
    }


    return '${number.clamp(0, 100).toStringAsFixed(2)}%';
  }


  // ==========================================================
  // DATE TEXT
  // ==========================================================

  String _dateText(
    Map<String, dynamic> data,
  ) {

    final dynamic timestamp =
        data['createdAt'] ??
            data['timestamp'];


    if (timestamp is Timestamp) {

      final date =
          timestamp.toDate();


      return '${date.day.toString().padLeft(2, '0')}/'
          '${date.month.toString().padLeft(2, '0')}/'
          '${date.year} • '
          '${date.hour.toString().padLeft(2, '0')}:'
          '${date.minute.toString().padLeft(2, '0')}';
    }


    if (data['date'] != null) {

      final date =
          data['date'].toString();


      final time =
          data['time']?.toString();


      if (time != null &&
          time.isNotEmpty) {

        return '$date • $time';
      }


      return date;
    }


    return 'Date unavailable';
  }


  // ==========================================================
  // DOCUMENT DATE
  // ==========================================================

  DateTime _getDocumentDate(
    Map<String, dynamic> data,
  ) {

    final dynamic timestamp =
        data['createdAt'] ??
            data['timestamp'];


    if (timestamp is Timestamp) {

      return timestamp.toDate();
    }


    if (data['deviceDateTime'] != null) {

      final parsed =
          DateTime.tryParse(
        data['deviceDateTime'].toString(),
      );


      if (parsed != null) {
        return parsed;
      }
    }


    if (data['date'] != null) {

      final String date =
          data['date'].toString();


      final parts =
          date.split('/');


      if (parts.length == 3) {

        final int? day =
            int.tryParse(
          parts[0],
        );


        final int? month =
            int.tryParse(
          parts[1],
        );


        final int? year =
            int.tryParse(
          parts[2],
        );


        if (day != null &&
            month != null &&
            year != null) {

          final String time =
              data['time']?.toString() ??
                  '00:00';


          final timeParts =
              time.split(':');


          final int hour =
              timeParts.isNotEmpty
                  ? int.tryParse(
                          timeParts[0]) ??
                      0
                  : 0;


          final int minute =
              timeParts.length > 1
                  ? int.tryParse(
                          timeParts[1]) ??
                      0
                  : 0;


          return DateTime(
            year,
            month,
            day,
            hour,
            minute,
          );
        }
      }
    }


    return DateTime(1970);
  }


  // ==========================================================
  // FULL RESULT DIALOG
  // ==========================================================

  void _showFullResult(
    Map<String, dynamic> data,
  ) {

    final String type =
        _getType(data);


    final String prediction =
        _getPrediction(data);


    showModalBottomSheet(

      context: context,

      isScrollControlled: true,

      backgroundColor:
          Colors.transparent,

      builder: (context) {

        return Container(

          height:
              MediaQuery.of(context)
                      .size
                      .height *
                  0.75,

          decoration:
              const BoxDecoration(

            color:
                kHistoryBackground,

            borderRadius:
                BorderRadius.only(

              topLeft:
                  Radius.circular(28),

              topRight:
                  Radius.circular(28),
            ),
          ),

          child: Column(

            children: [

              const SizedBox(
                height: 10,
              ),


              Container(

                height: 5,
                width: 45,

                decoration:
                    BoxDecoration(

                  color:
                      kHistoryDivider,

                  borderRadius:
                      BorderRadius.circular(
                    10,
                  ),
                ),
              ),


              Padding(

                padding:
                    const EdgeInsets.fromLTRB(
                  20,
                  18,
                  12,
                  15,
                ),

                child: Row(
                  children: [

                    Expanded(

                      child: Text(

                        _displayType(type),

                        style:
                            const TextStyle(

                          fontSize: 20,

                          fontWeight:
                              FontWeight.w800,

                          color:
                              kHistoryText,
                        ),
                      ),
                    ),


                    IconButton(

                      onPressed: () =>
                          Navigator.pop(
                        context,
                      ),

                      icon:
                          const Icon(
                        Icons.close_rounded,
                      ),
                    ),
                  ],
                ),
              ),


              Expanded(

                child:
                    SingleChildScrollView(

                  padding:
                      const EdgeInsets.fromLTRB(
                    20,
                    0,
                    20,
                    30,
                  ),

                  child: Column(

                    crossAxisAlignment:
                        CrossAxisAlignment.stretch,

                    children: [

                      _card(

                        child: Column(

                          crossAxisAlignment:
                              CrossAxisAlignment.start,

                          children: [

                            const Text(

                              'Result',

                              style:
                                  TextStyle(

                                fontSize: 14,

                                color:
                                    kHistorySecondary,
                              ),
                            ),


                            const SizedBox(
                              height: 7,
                            ),


                            Text(

                              prediction,

                              style:
                                  TextStyle(

                                fontSize: 25,

                                fontWeight:
                                    FontWeight.w800,

                                color:
                                    _resultColor(
                                  type,
                                  prediction,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),


                      const SizedBox(
                        height: 14,
                      ),


                      _allDataCard(
                        data,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }


  // ==========================================================
  // ALL FIREBASE DATA
  // ==========================================================

  Widget _allDataCard(
    Map<String, dynamic> data,
  ) {

    final entries =
        data.entries.where(
      (entry) =>
          entry.key != 'patientId' &&
          entry.key != 'patientEmail',
    );


    return _card(

      align:
          CrossAxisAlignment.start,

      child: Column(

        crossAxisAlignment:
            CrossAxisAlignment.start,

        children: [

          const Text(

            'Analysis Details',

            style:
                TextStyle(

              fontSize: 17,

              fontWeight:
                  FontWeight.w800,

              color:
                  kHistoryText,
            ),
          ),


          const SizedBox(
            height: 12,
          ),


          ...entries.map(
            (entry) {

              return Padding(

                padding:
                    const EdgeInsets.symmetric(
                  vertical: 7,
                ),

                child: Row(

                  crossAxisAlignment:
                      CrossAxisAlignment.start,

                  children: [

                    Expanded(

                      flex: 2,

                      child: Text(

                        _prettyKey(
                          entry.key,
                        ),

                        style:
                            const TextStyle(

                          fontSize: 12.5,

                          fontWeight:
                              FontWeight.w600,

                          color:
                              kHistorySecondary,
                        ),
                      ),
                    ),


                    const SizedBox(
                      width: 12,
                    ),


                    Expanded(

                      flex: 3,

                      child: Text(

                        _formatFirestoreValue(
                          entry.value,
                        ),

                        textAlign:
                            TextAlign.right,

                        style:
                            const TextStyle(

                          fontSize: 12.5,

                          color:
                              kHistoryText,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }


  // ==========================================================
  // FORMAT FIRESTORE VALUE
  // ==========================================================

  String _formatFirestoreValue(
    dynamic value,
  ) {

    if (value == null) {
      return 'N/A';
    }


    if (value is Timestamp) {

      final date =
          value.toDate();


      return '${date.day.toString().padLeft(2, '0')}/'
          '${date.month.toString().padLeft(2, '0')}/'
          '${date.year} '
          '${date.hour.toString().padLeft(2, '0')}:'
          '${date.minute.toString().padLeft(2, '0')}';
    }


    if (value is Map) {

      return value.entries
          .map(
            (e) =>
                '${e.key}: ${e.value}',
          )
          .join('\n');
    }


    if (value is List) {

      return value.join(', ');
    }


    if (value is double) {

      return value.toStringAsFixed(2);
    }


    return value.toString();
  }


  // ==========================================================
  // PRETTY KEY
  // ==========================================================

  String _prettyKey(
    String key,
  ) {

    if (key.isEmpty) {
      return key;
    }


    final result =
        key.replaceAllMapped(

      RegExp(
        r'([a-z])([A-Z])',
      ),

      (match) =>
          '${match.group(1)} ${match.group(2)}',
    );


    final formatted =
        result.replaceAll(
      '_',
      ' ',
    );


    return formatted[0].toUpperCase() +
        formatted.substring(1);
  }


  // ==========================================================
  // FORMAT VALUE
  // ==========================================================

  String _formatValue(
    dynamic value,
  ) {

    if (value == null) {
      return 'N/A';
    }


    if (value is num) {

      return value.toStringAsFixed(
        2,
      );
    }


    return value.toString();
  }


  // ==========================================================
  // EMPTY STATE
  // ==========================================================

  Widget _emptyState() {
    return _card(
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 28),
      child: Column(
        children: [
          Container(
            height: 72,
            width: 72,
            decoration: BoxDecoration(
              color: kHistoryPrimary.withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.folder_open_rounded,
              color: kHistoryPrimary,
              size: 34,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'No Medical Records Found',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: kHistoryText,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _selectedFilter == 'All'
                ? 'Your X-Ray, blood report, and ECG analyses will appear here after analysis.'
                : 'No $_selectedFilter records are available yet.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              height: 1.5,
              color: kHistorySecondary,
            ),
          ),
        ],
      ),
    );
  }


  Widget _loginRequired() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: _card(
          padding: const EdgeInsets.all(26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 68,
                width: 68,
                decoration: BoxDecoration(
                  color: kHistoryPrimary.withOpacity(0.09),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.lock_outline_rounded,
                  size: 34,
                  color: kHistoryPrimary,
                ),
              ),
              const SizedBox(height: 15),
              const Text(
                'Login Required',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: kHistoryText,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Please log in to view your medical history.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: kHistorySecondary,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }


  Widget _errorState(String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: _card(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 68,
                width: 68,
                decoration: BoxDecoration(
                  color: kHistoryDanger.withOpacity(0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.error_outline_rounded,
                  color: kHistoryDanger,
                  size: 38,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Unable to Load History',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: kHistoryText,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                error,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.45,
                  color: kHistorySecondary,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => setState(() {}),
                style: ElevatedButton.styleFrom(
                  backgroundColor: kHistoryPrimary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }


  void _showMessage(
    String message,
  ) {

    if (!mounted) {
      return;
    }


    ScaffoldMessenger.of(context)
        .hideCurrentSnackBar();


    ScaffoldMessenger.of(context)
        .showSnackBar(

      SnackBar(
        content:
            Text(message),

        behavior:
            SnackBarBehavior.floating,

        duration:
            const Duration(
          seconds: 4,
        ),
      ),
    );
  }


  // ==========================================================
  // DISCLAIMER
  // ==========================================================

  Widget _disclaimer() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF6E9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF8E7C9)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: kHistoryOrange,
            size: 21,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Medical history is provided for informational purposes. AI-generated interpretations should not replace evaluation by a qualified healthcare professional.',
              style: TextStyle(
                fontSize: 11.5,
                height: 1.5,
                color: kHistorySecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }


  Widget _card({

    required Widget child,

    EdgeInsets padding =
        const EdgeInsets.all(20),

    CrossAxisAlignment align =
        CrossAxisAlignment.center,

  }) {

    return Container(

      width:
          double.infinity,

      padding:
          padding,

      decoration:
          BoxDecoration(

        color:
            Colors.white,

        borderRadius:
            BorderRadius.circular(20),

        boxShadow: [

          BoxShadow(

            color:
                kHistoryText
                    .withOpacity(
              0.04,
            ),

            blurRadius: 18,

            offset:
                const Offset(
              0,
              6,
            ),
          ),
        ],
      ),

      child: Column(

        crossAxisAlignment:
            align,

        children: [
          child,
        ],
      ),
    );
  }
}