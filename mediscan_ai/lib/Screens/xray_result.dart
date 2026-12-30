import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

// MediScan AI - X-ray Result Screen
// UI refresh only: the existing Firebase collection and result fields are kept.
const Color kXrayBackground = Color(0xFFF3F8FF);
const Color kXrayNavy = Color(0xFF102F50);
const Color kXrayBlue = Color(0xFF1676D8);
const Color kXrayBlueLight = Color(0xFF36A8E8);
const Color kXrayDanger = Color(0xFFE0524F);
const Color kXraySafe = Color(0xFF20A56B);
const Color kXrayPurple = Color(0xFF7956D8);
const Color kXraySecondary = Color(0xFF71839B);
const Color kXrayBorder = Color(0xFFDCEAF8);

class XrayResultScreen extends StatefulWidget {
  final String analysisType;
  final String prediction;
  final double confidence;
  final double normalProbability;
  final double pneumoniaProbability;
  final double fractureProbability;
  final double noFractureProbability;
  final double rawPrediction;
  final Uint8List imageBytes;

  const XrayResultScreen({
    super.key,
    required this.analysisType,
    required this.prediction,
    required this.confidence,
    required this.normalProbability,
    required this.pneumoniaProbability,
    required this.fractureProbability,
    required this.noFractureProbability,
    required this.rawPrediction,
    required this.imageBytes,
  });

  @override
  State<XrayResultScreen> createState() => _XrayResultScreenState();
}

class _XrayResultScreenState extends State<XrayResultScreen> {
  bool _isSaving = true;
  bool _savedSuccessfully = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _saveResultToFirebase();
  }

  bool get isPneumonia {
    final type = widget.analysisType.toLowerCase().trim();
    return type.contains('pneumonia') || type.contains('chest');
  }

  bool get isFractureAnalysis => !isPneumonia;

  // Avoid treating the word "abnormal" as "normal".
  bool get isNormal {
    final result = widget.prediction.toLowerCase().trim();
    if (result.contains('abnormal') || result.contains('pneumonia')) {
      return false;
    }
    return result == 'normal' ||
        result.startsWith('normal ') ||
        result.contains('no pneumonia');
  }

  bool get isFracture {
    final result = widget.prediction.toLowerCase().trim();
    return result.contains('fracture') &&
        !result.contains('no fracture');
  }

  bool get isNoFracture {
    final result = widget.prediction.toLowerCase().trim();
    return result.contains('no fracture') || result == 'normal';
  }

  Color get resultColor {
    if (isPneumonia) return isNormal ? kXraySafe : kXrayDanger;
    return isFracture ? kXrayDanger : kXraySafe;
  }

  String get resultText {
    if (isPneumonia) return isNormal ? 'Normal' : 'Pneumonia Detected';
    return isFracture ? 'Fracture Detected' : 'No Fracture Detected';
  }

  String get reportTitle =>
      isPneumonia ? 'Pneumonia X-ray Result' : 'Bone Fracture Result';

  String get imageTitle =>
      isPneumonia ? 'Uploaded Chest X-ray' : 'Uploaded Bone X-ray';

  String get assessmentText {
    if (isPneumonia) {
      return isNormal
          ? 'The AI model classified this chest X-ray as Normal. No pneumonia pattern was detected by the model.'
          : 'The AI model detected a pattern in this chest X-ray that may indicate Pneumonia.';
    }
    return isFracture
        ? 'The AI model detected a pattern in this bone X-ray that may indicate a fracture.'
        : 'The AI model did not detect a fracture pattern in this bone X-ray.';
  }

  String get recommendationText {
    if (isPneumonia) {
      return isNormal
          ? 'Continue routine health monitoring. If you have persistent or concerning symptoms, consult a qualified healthcare professional.'
          : 'Consult a qualified healthcare professional for further evaluation and confirmation.';
    }
    return isFracture
        ? 'Consult a qualified healthcare professional promptly for further evaluation and appropriate imaging or treatment.'
        : 'If pain, swelling, or other symptoms continue, seek medical advice even if the AI result does not indicate a fracture.';
  }

  Future<void> _saveResultToFirebase() async {
    try {
      final User? user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('No patient is currently logged in.');
      }

      final String reportCategory = isPneumonia ? 'pneumonia' : 'fracture';

      await FirebaseFirestore.instance.collection('medical_results').add({
        'userId': user.uid,
        'patientId': user.uid,
        'patientEmail': user.email,
        'reportType': 'X-Ray',
        'type': 'xray',
        'analysisType': widget.analysisType,
        'analysisCategory': reportCategory,
        'prediction': widget.prediction,
        'displayResult': resultText,
        'confidence': widget.confidence,
        'rawPrediction': widget.rawPrediction,
        'normalProbability': widget.normalProbability,
        'pneumoniaProbability': widget.pneumoniaProbability,
        'fractureProbability': widget.fractureProbability,
        'noFractureProbability': widget.noFractureProbability,
        'modelType': isPneumonia
            ? 'Pneumonia Detection Model'
            : 'Bone Fracture Detection Model',
        'hasReportImage': widget.imageBytes.isNotEmpty,
        'createdAt': FieldValue.serverTimestamp(),
        'deviceDateTime': DateTime.now().toIso8601String(),
      });

      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _savedSuccessfully = true;
        _saveError = null;
      });

      debugPrint('X-RAY RESULT SAVED SUCCESSFULLY | UID: ${user.uid} | Type: ${widget.analysisType} | Result: ${widget.prediction}');
    } catch (e) {
      debugPrint('X-RAY FIREBASE SAVE ERROR: $e');
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _savedSuccessfully = false;
        _saveError = e.toString();
      });
    }
  }

  Future<void> _retrySave() async {
    setState(() {
      _isSaving = true;
      _saveError = null;
    });
    await _saveResultToFirebase();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kXrayBackground,
      appBar: AppBar(
        backgroundColor: kXrayBackground,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: kXrayNavy, size: 19),
        ),
        title: const Text(
          'MediScan AI',
          style: TextStyle(
            color: kXrayNavy,
            fontWeight: FontWeight.w800,
            fontSize: 19,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 17),
            child: Center(child: _saveIndicator()),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _heroCard(),
              const SizedBox(height: 16),
              _resultBanner(),
              const SizedBox(height: 12),
              _confidencePill(),
              const SizedBox(height: 18),
              _imageCard(),
              const SizedBox(height: 15),
              _probabilityCard(),
              const SizedBox(height: 15),
              _informationCard(
                icon: Icons.auto_awesome_rounded,
                title: 'AI Interpretation',
                message: assessmentText,
                accent: kXrayBlue,
                background: const Color(0xFFEAF4FF),
              ),
              const SizedBox(height: 15),
              _informationCard(
                icon: Icons.medical_services_outlined,
                title: 'Medical Recommendation',
                message: recommendationText,
                accent: resultColor,
                background: Colors.white,
              ),
              const SizedBox(height: 15),
              _firebaseStatusCard(),
              const SizedBox(height: 22),
              _analyzeAnotherButton(),
              const SizedBox(height: 14),
              const Text(
                'This AI result is for screening purposes only and is not a final medical diagnosis. Please consult a qualified healthcare professional for medical decisions.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.55,
                  color: kXraySecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _saveIndicator() {
    if (_isSaving) {
      return const SizedBox(
        width: 19,
        height: 19,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: kXrayBlue,
        ),
      );
    }
    return Icon(
      _savedSuccessfully ? Icons.cloud_done_rounded : Icons.cloud_off_rounded,
      color: _savedSuccessfully ? kXraySafe : kXrayDanger,
      size: 23,
    );
  }

  Widget _heroCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 19, 17, 19),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFFFF), Color(0xFFE4F1FF), Color(0xFFD5E9FF)],
        ),
        border: Border.all(color: Colors.white, width: 1.4),
        boxShadow: [
          BoxShadow(
            color: kXrayBlue.withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            flex: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: kXrayBlue.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'AI ANALYSIS REPORT',
                    style: TextStyle(
                      color: kXrayBlue,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                const SizedBox(height: 11),
                Text(
                  reportTitle,
                  style: const TextStyle(
                    color: kXrayNavy,
                    fontSize: 21,
                    height: 1.17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  isPneumonia
                      ? 'AI screening of your chest X-ray'
                      : 'AI screening of your bone X-ray',
                  style: const TextStyle(
                    color: kXraySecondary,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 4,
            child: Container(
              height: 112,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.72),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(
                    isPneumonia
                        ? Icons.air_rounded
                        : Icons.accessibility_new_rounded,
                    size: 73,
                    color: isPneumonia ? kXrayBlue : kXrayPurple,
                  ),
                  Positioned(
                    right: 7,
                    top: 7,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: kXrayBlue,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Text(
                        'AI',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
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

  Widget _resultBanner() {
    final bool positiveFinding = isPneumonia ? !isNormal : isFracture;
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: resultColor.withOpacity(0.09),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: resultColor.withOpacity(0.20)),
      ),
      child: Row(
        children: [
          Container(
            height: 52,
            width: 52,
            decoration: BoxDecoration(
              color: resultColor.withOpacity(0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              positiveFinding ? Icons.warning_amber_rounded : Icons.check_rounded,
              color: resultColor,
              size: 31,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  resultText,
                  style: TextStyle(
                    fontSize: 19,
                    color: resultColor,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  positiveFinding
                      ? 'The model identified a pattern requiring further review.'
                      : 'The model did not identify the target pattern.',
                  style: const TextStyle(
                    color: kXrayNavy,
                    fontSize: 11.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _confidencePill() {
    final double value = widget.confidence.clamp(0.0, 100.0).toDouble();
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 9),
        decoration: BoxDecoration(
          color: resultColor.withOpacity(0.09),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: resultColor.withOpacity(0.17)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.track_changes_rounded, color: resultColor, size: 19),
            const SizedBox(width: 8),
            Text(
              'Model Confidence: ${value.toStringAsFixed(1)}%',
              style: TextStyle(
                color: resultColor,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _imageCard() {
    return _whiteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeading(Icons.image_outlined, imageTitle),
          const SizedBox(height: 13),
          ClipRRect(
            borderRadius: BorderRadius.circular(17),
            child: Container(
              width: double.infinity,
              height: 235,
              color: const Color(0xFFF5F8FC),
              child: Image.memory(
                widget.imageBytes,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => const Center(
                  child: Icon(Icons.broken_image_outlined,
                      color: kXraySecondary, size: 45),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.verified_user_outlined,
                  color: kXrayBlue, size: 15),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Image analyzed by MediScan AI',
                  style: TextStyle(
                    color: kXraySecondary.withOpacity(0.95),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _probabilityCard() {
    return _whiteCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeading(Icons.bar_chart_rounded, 'Prediction Probabilities'),
          const SizedBox(height: 18),
          if (isPneumonia) ...[
            _probabilityRow('Normal', widget.normalProbability, kXraySafe),
            const SizedBox(height: 17),
            _probabilityRow('Pneumonia', widget.pneumoniaProbability, kXrayDanger),
          ] else ...[
            _probabilityRow('No Fracture', widget.noFractureProbability, kXraySafe),
            const SizedBox(height: 17),
            _probabilityRow('Fracture', widget.fractureProbability, kXrayDanger),
          ],
        ],
      ),
    );
  }

  Widget _probabilityRow(String label, double value, Color color) {
    final double safeValue = value.clamp(0.0, 1.0).toDouble();
    final double percentage = safeValue * 100;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: kXrayNavy,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
            Text(
              '${percentage.toStringAsFixed(1)}%',
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w900,
                fontSize: 13,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LinearProgressIndicator(
            value: safeValue,
            minHeight: 9,
            backgroundColor: const Color(0xFFE8EEF6),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }

  Widget _informationCard({
    required IconData icon,
    required String title,
    required String message,
    required Color accent,
    required Color background,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: accent.withOpacity(0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardHeading(icon, title, color: accent),
          const SizedBox(height: 10),
          Text(
            message,
            style: const TextStyle(
              color: kXrayNavy,
              fontSize: 12.5,
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }

  Widget _firebaseStatusCard() {
    if (_isSaving) {
      return _statusContainer(
        icon: Icons.cloud_upload_outlined,
        color: kXrayBlue,
        title: 'Saving medical result',
        subtitle: 'Your report is being saved securely to your account.',
        trailing: const SizedBox(
          height: 20,
          width: 20,
          child: CircularProgressIndicator(strokeWidth: 2.2, color: kXrayBlue),
        ),
      );
    }

    if (_savedSuccessfully) {
      return _statusContainer(
        icon: Icons.cloud_done_rounded,
        color: kXraySafe,
        title: 'Report saved successfully',
        subtitle: 'This result is now available in your Medical History.',
      );
    }

    return _statusContainer(
      icon: Icons.cloud_off_rounded,
      color: kXrayDanger,
      title: 'Could not save report',
      subtitle: _saveError ?? 'Please check your connection and try again.',
      trailing: TextButton.icon(
        onPressed: _retrySave,
        icon: const Icon(Icons.refresh_rounded, size: 17),
        label: const Text('Retry'),
        style: TextButton.styleFrom(foregroundColor: kXrayDanger),
      ),
    );
  }

  Widget _statusContainer({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    Widget? trailing,
  }) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: color.withOpacity(0.07),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: color.withOpacity(0.18)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 25),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                      color: color,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    )),
                const SizedBox(height: 3),
                Text(subtitle,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: kXraySecondary,
                      fontSize: 10.5,
                      height: 1.35,
                    )),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 6),
            trailing,
          ],
        ],
      ),
    );
  }

  Widget _analyzeAnotherButton() {
    return SizedBox(
      height: 55,
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(17),
          gradient: const LinearGradient(
            colors: [kXrayBlueLight, kXrayBlue, Color(0xFF3159D9)],
          ),
          boxShadow: [
            BoxShadow(
              color: kXrayBlue.withOpacity(0.20),
              blurRadius: 13,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: ElevatedButton.icon(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.refresh_rounded, size: 21),
          label: Text(
            isPneumonia
                ? 'Analyze Another Chest X-ray'
                : 'Analyze Another Bone X-ray',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
          ),
        ),
      ),
    );
  }

  Widget _cardHeading(IconData icon, String title, {Color color = kXrayBlue}) {
    return Row(
      children: [
        Icon(icon, color: color, size: 21),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: kXrayNavy,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ),
      ],
    );
  }

  Widget _whiteCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: kXrayBorder),
        boxShadow: [
          BoxShadow(
            color: kXrayNavy.withOpacity(0.045),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: child,
    );
  }
}
