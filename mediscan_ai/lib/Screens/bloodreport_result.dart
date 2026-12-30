import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

const Color kBloodResultBackground = Color(0xFFF3F8FE);
const Color kBloodResultPrimary = Color(0xFF1676D8);
const Color kBloodResultNavy = Color(0xFF102F50);
const Color kBloodResultText = Color(0xFF1D2D45);
const Color kBloodResultSecondary = Color(0xFF71839B);
const Color kBloodResultDivider = Color(0xFFE1EAF4);
const Color kBloodResultSafe = Color(0xFF159B68);
const Color kBloodResultDanger = Color(0xFFE0524F);
const Color kBloodResultWarning = Color(0xFFE69A32);

class BloodReportResultScreen extends StatefulWidget {
  final String prediction;
  final double confidence;
  final Map<String, dynamic> probabilities;
  final Map<String, dynamic> cbcValues;
  final String ocrText;
  final Uint8List imageBytes;

  const BloodReportResultScreen({
    super.key,
    required this.prediction,
    required this.confidence,
    required this.probabilities,
    required this.cbcValues,
    required this.ocrText,
    required this.imageBytes,
  });

  @override
  State<BloodReportResultScreen> createState() =>
      _BloodReportResultScreenState();
}

class _BloodReportResultScreenState extends State<BloodReportResultScreen> {
  bool _isSaving = false;
  bool _savedSuccessfully = false;
  String? _saveError;
  late final DateTime _currentDate;
  bool _hasAttemptedSave = false;

  static const List<String> _preferredCbcKeys = [
    'WBC',
    'LYMp',
    'NEUTp',
    'LYMn',
    'NEUTn',
    'RBC',
    'HGB',
    'HCT',
    'MCV',
    'MCH',
    'MCHC',
    'PLT',
    'PDW',
    'PCT',
  ];

  @override
  void initState() {
    super.initState();
    _currentDate = DateTime.now();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_hasAttemptedSave) {
        _hasAttemptedSave = true;
        _saveResultToFirebase();
      }
    });
  }

  bool get _isHealthy {
    final result = widget.prediction.toLowerCase().trim();
    // Check negative labels first because the word 'abnormal' contains
    // the substring 'normal'.
    if (result.contains('abnormal') || result.contains('unhealthy')) {
      return false;
    }
    return result == 'normal' ||
        result.contains('normal') ||
        result.contains('healthy');
  }

  Color get _resultColor {
    final result = widget.prediction.toLowerCase().trim();
    if (_isHealthy) return kBloodResultSafe;
    if (result.contains('abnormal') || result.contains('unhealthy')) {
      return kBloodResultDanger;
    }
    return kBloodResultWarning;
  }

  IconData get _resultIcon => _isHealthy
      ? Icons.verified_rounded
      : Icons.health_and_safety_rounded;

  String _formatValue(dynamic value) {
    if (value == null) return 'N/A';
    if (value is num) return value.toStringAsFixed(2);
    return value.toString();
  }

  double _parseProbability(dynamic value) {
    double result = 0;
    if (value is num) {
      result = value.toDouble();
    } else if (value is String) {
      result = double.tryParse(value) ?? 0;
    }
    if (result > 1) result /= 100;
    return result.clamp(0.0, 1.0).toDouble();
  }

  Future<void> _saveResultToFirebase() async {
    if (_isSaving || !mounted) return;

    setState(() {
      _isSaving = true;
      _savedSuccessfully = false;
      _saveError = null;
    });

    try {
      final User? user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw FirebaseException(
          plugin: 'firebase_auth',
          code: 'not-authenticated',
          message: 'No logged-in patient found. Please log in again.',
        );
      }

      await user.reload();
      final User? currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        throw FirebaseException(
          plugin: 'firebase_auth',
          code: 'not-authenticated',
          message: 'Your login session has expired. Please log in again.',
        );
      }

      final String uid = currentUser.uid;
      final Map<String, dynamic> resultData = {
        'patientId': uid,
        'patientEmail': currentUser.email ?? '',
        'type': 'blood_report',
        'analysisType': 'CBC Blood Report',
        'prediction': widget.prediction,
        'confidence': widget.confidence,
        'modelType': 'Blood Report AI',
        'probabilities': Map<String, dynamic>.from(widget.probabilities),
        'cbcValues': Map<String, dynamic>.from(widget.cbcValues),
        'ocrText': widget.ocrText,
        'hasReportImage': widget.imageBytes.isNotEmpty,
        'deviceDateTime': _currentDate.toIso8601String(),
        'createdAt': FieldValue.serverTimestamp(),
      };

      final documentReference = await FirebaseFirestore.instance
          .collection('medical_results')
          .add(resultData);

      debugPrint('BLOOD REPORT SAVED SUCCESSFULLY: ${documentReference.id}');

      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _savedSuccessfully = true;
        _saveError = null;
      });
    } on FirebaseException catch (e) {
      debugPrint('BLOOD REPORT FIREBASE ERROR: ${e.code} ${e.message}');
      if (!mounted) return;

      String errorMessage;
      if (e.code == 'permission-denied') {
        errorMessage =
            'Firebase permission denied. Your Firestore Security Rules are blocking this patient record from being saved.';
      } else if (e.code == 'not-authenticated') {
        errorMessage = e.message ?? 'No logged-in patient found.';
      } else if (e.code == 'unavailable') {
        errorMessage =
            'Firebase is temporarily unavailable. Check your internet connection and try again.';
      } else {
        errorMessage = e.message ?? 'Unable to save the blood report.';
      }

      setState(() {
        _isSaving = false;
        _savedSuccessfully = false;
        _saveError = errorMessage;
      });
    } catch (e) {
      debugPrint('Blood report Firebase save error: $e');
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _savedSuccessfully = false;
        _saveError = 'Unexpected error while saving the report.';
      });
    }
  }

  Future<void> _retrySave() => _saveResultToFirebase();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBloodResultBackground,
      appBar: AppBar(
        backgroundColor: kBloodResultBackground,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: kBloodResultNavy,
            size: 19,
          ),
        ),
        title: const Text(
          'Blood Report Result',
          style: TextStyle(
            color: kBloodResultNavy,
            fontWeight: FontWeight.w800,
            fontSize: 17,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: _isSaving
                  ? const SizedBox(
                      height: 19,
                      width: 19,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: kBloodResultPrimary,
                      ),
                    )
                  : Icon(
                      _savedSuccessfully
                          ? Icons.cloud_done_rounded
                          : Icons.cloud_off_rounded,
                      color: _savedSuccessfully
                          ? kBloodResultSafe
                          : kBloodResultDanger,
                      size: 22,
                    ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _heroCard(),
              const SizedBox(height: 16),
              _firebaseStatusCard(),
              const SizedBox(height: 16),
              _diagnosisCard(),
              const SizedBox(height: 16),
              _reportImageCard(),
              const SizedBox(height: 18),
              _sectionTitle('Extracted CBC Values', Icons.biotech_rounded),
              const SizedBox(height: 10),
              _cbcCard(),
              const SizedBox(height: 18),
              _sectionTitle('Class Probabilities', Icons.analytics_rounded),
              const SizedBox(height: 10),
              _probabilitiesCard(),
              const SizedBox(height: 18),
              _sectionTitle('OCR Extracted Text', Icons.text_snippet_rounded),
              const SizedBox(height: 10),
              _ocrCard(),
              const SizedBox(height: 18),
              _disclaimerCard(),
              const SizedBox(height: 24),
              _homeButton(),
              const SizedBox(height: 12),
              const Center(
                child: Text(
                  'MEDISCAN AI  •  AI-POWERED MEDICAL ANALYSIS',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: kBloodResultSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heroCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE8F4FF), Color(0xFFD5E9FF)],
        ),
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: const Color(0xFFD3E7FA)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      height: 37,
                      width: 37,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.bloodtype_rounded,
                        color: kBloodResultPrimary,
                        size: 23,
                      ),
                    ),
                    const SizedBox(width: 9),
                    const Text(
                      'MediScan AI',
                      style: TextStyle(
                        color: kBloodResultNavy,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Text(
                  'CBC Blood Report',
                  style: TextStyle(
                    color: kBloodResultNavy,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'AI-assisted blood report analysis',
                  style: TextStyle(
                    color: kBloodResultSecondary,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${_currentDate.day}/${_currentDate.month}/${_currentDate.year}',
                    style: const TextStyle(
                      color: kBloodResultNavy,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            height: 104,
            width: 90,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.76),
              borderRadius: BorderRadius.circular(23),
            ),
            child: const Icon(
              Icons.bloodtype_rounded,
              color: Color(0xFFE45B67),
              size: 62,
            ),
          ),
        ],
      ),
    );
  }

  Widget _firebaseStatusCard() {
    final Color color = _isSaving
        ? kBloodResultPrimary
        : _savedSuccessfully
            ? kBloodResultSafe
            : kBloodResultDanger;
    final Color fill = _isSaving
        ? const Color(0xFFEAF4FF)
        : _savedSuccessfully
            ? const Color(0xFFEAF8F1)
            : const Color(0xFFFFEEEE);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.12)),
      ),
      child: Row(
        children: [
          if (_isSaving)
            SizedBox(
              height: 19,
              width: 19,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: color,
              ),
            )
          else
            Icon(
              _savedSuccessfully
                  ? Icons.cloud_done_rounded
                  : Icons.cloud_off_rounded,
              color: color,
              size: 21,
            ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              _isSaving
                  ? 'Saving blood report to your medical history...'
                  : _savedSuccessfully
                      ? 'Blood report saved successfully to your medical records.'
                      : _saveError ?? 'Could not save result to Firebase.',
              style: TextStyle(
                color: color,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
          if (!_isSaving && !_savedSuccessfully)
            TextButton(
              onPressed: _retrySave,
              child: const Text('Retry'),
            ),
        ],
      ),
    );
  }

  Widget _diagnosisCard() {
    final double confidence = widget.confidence.clamp(0.0, 100.0).toDouble();
    return _resultCard(
      child: Column(
        children: [
          Container(
            height: 62,
            width: 62,
            decoration: BoxDecoration(
              color: _resultColor.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(_resultIcon, color: _resultColor, size: 34),
          ),
          const SizedBox(height: 12),
          const Text(
            'AI BLOOD REPORT RESULT',
            style: TextStyle(
              color: kBloodResultSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            widget.prediction,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _resultColor,
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 13),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
            decoration: BoxDecoration(
              color: _resultColor.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Text(
              'Model confidence: ${confidence.toStringAsFixed(2)}%',
              style: TextStyle(
                color: _resultColor,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _reportImageCard() {
    return _resultCard(
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Uploaded Blood Report', Icons.image_outlined),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: Container(
              height: 230,
              width: double.infinity,
              color: const Color(0xFFF7FAFE),
              child: widget.imageBytes.isEmpty
                  ? const Center(
                      child: Icon(
                        Icons.image_not_supported_rounded,
                        size: 45,
                        color: kBloodResultSecondary,
                      ),
                    )
                  : Image.memory(
                      widget.imageBytes,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Center(
                        child: Icon(
                          Icons.broken_image_rounded,
                          size: 45,
                          color: kBloodResultSecondary,
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cbcCard() {
    final List<String> keys = [
      ..._preferredCbcKeys.where(widget.cbcValues.containsKey),
      ...widget.cbcValues.keys.where((key) => !_preferredCbcKeys.contains(key)),
    ];

    if (keys.isEmpty) {
      return _resultCard(
        child: const Text(
          'No CBC values were extracted from this report.',
          style: TextStyle(color: kBloodResultSecondary, fontSize: 13),
        ),
      );
    }

    return _resultCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        children: [
          for (int index = 0; index < keys.length; index++)
            _valueRow(
              keys[index],
              widget.cbcValues[keys[index]],
              last: index == keys.length - 1,
            ),
        ],
      ),
    );
  }

  Widget _valueRow(String name, dynamic value, {bool last = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(
                bottom: BorderSide(color: kBloodResultDivider, width: 0.8),
              ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              name,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: kBloodResultText,
              ),
            ),
          ),
          Text(
            _formatValue(value),
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: kBloodResultSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _probabilitiesCard() {
    if (widget.probabilities.isEmpty) {
      return _resultCard(
        child: const Text(
          'Probability information is not available.',
          style: TextStyle(color: kBloodResultSecondary, fontSize: 13),
        ),
      );
    }

    return _resultCard(
      child: Column(
        children: [
          for (final entry in widget.probabilities.entries)
            _probabilityRow(entry.key, entry.value),
        ],
      ),
    );
  }

  Widget _probabilityRow(String name, dynamic value) {
    final double probability = _parseProbability(value);
    final Color color = name.toLowerCase().contains('normal') ||
            name.toLowerCase().contains('healthy')
        ? kBloodResultSafe
        : kBloodResultPrimary;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: kBloodResultText,
                  ),
                ),
              ),
              Text(
                '${(probability * 100).toStringAsFixed(2)}%',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: probability,
              minHeight: 8,
              backgroundColor: kBloodResultDivider,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ocrCard() {
    return _resultCard(
      child: widget.ocrText.trim().isEmpty
          ? const Text(
              'No OCR text was returned by the server.',
              style: TextStyle(
                color: kBloodResultSecondary,
                fontSize: 13,
              ),
            )
          : SelectableText(
              widget.ocrText,
              style: const TextStyle(
                color: kBloodResultSecondary,
                fontSize: 13,
                height: 1.55,
              ),
            ),
    );
  }

  Widget _disclaimerCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7E9),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFF6E4C3)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: kBloodResultWarning, size: 21),
          SizedBox(width: 11),
          Expanded(
            child: Text(
              'This AI result is intended for screening and educational purposes only. It does not replace professional medical advice, diagnosis, or treatment. Please discuss your report with a qualified healthcare professional.',
              style: TextStyle(
                color: kBloodResultSecondary,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Container(
          height: 32,
          width: 32,
          decoration: BoxDecoration(
            color: kBloodResultPrimary.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: kBloodResultPrimary, size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: kBloodResultNavy,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  Widget _resultCard({
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(18),
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: const Color(0xFFE5EEF7)),
        boxShadow: [
          BoxShadow(
            color: kBloodResultNavy.withValues(alpha: 0.045),
            blurRadius: 17,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _homeButton() {
    return SizedBox(
      height: 54,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF2389E8), Color(0xFF2455D9)],
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: kBloodResultPrimary.withValues(alpha: 0.20),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: ElevatedButton.icon(
          onPressed: () {
            Navigator.popUntil(context, (route) => route.isFirst);
          },
          icon: const Icon(Icons.home_rounded),
          label: const Text(
            'Back to Home',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
      ),
    );
  }
}
