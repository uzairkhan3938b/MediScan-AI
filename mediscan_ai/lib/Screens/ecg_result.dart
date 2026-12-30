import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

const Color kECGBackground = Color(0xFFF3F8FE);
const Color kECGPrimary = Color(0xFF1676D8);
const Color kECGPrimaryDark = Color(0xFF1259B5);
const Color kECGDanger = Color(0xFFE0525B);
const Color kECGSafe = Color(0xFF219B70);
const Color kECGText = Color(0xFF102F50);
const Color kECGSecondary = Color(0xFF71839B);
const Color kECGBorder = Color(0xFFDCEAF8);
const Color kECGSoftBlue = Color(0xFFEAF4FF);

class ECGResultScreen extends StatefulWidget {
  final String prediction;
  final double confidence;
  final double normalProbability;
  final double abnormalProbability;
  final double rawPrediction;
  final Uint8List imageBytes;

  const ECGResultScreen({
    super.key,
    required this.prediction,
    required this.confidence,
    required this.normalProbability,
    required this.abnormalProbability,
    required this.rawPrediction,
    required this.imageBytes,
  });

  @override
  State<ECGResultScreen> createState() => _ECGResultScreenState();
}

class _ECGResultScreenState extends State<ECGResultScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;
  late final DateTime _currentDate;

  bool _isSaving = true;
  bool _savedSuccessfully = false;
  String? _saveError;

  User? get currentUser => FirebaseAuth.instance.currentUser;

  bool get isNormal {
  final result = widget.prediction.toLowerCase().trim();
  return result == 'normal';
}

  Color get statusColor => isNormal ? kECGSafe : kECGDanger;

  String get resultStatus => isNormal ? 'Normal' : 'Abnormal';

  String get displayPrediction => widget.prediction.trim().isEmpty
      ? resultStatus
      : widget.prediction.trim();

  @override
  void initState() {
    super.initState();
    _currentDate = DateTime.now();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.035),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );

    _controller.forward();
    _saveResultToFirebase();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _saveResultToFirebase() async {
    if (!mounted) return;

    setState(() {
      _isSaving = true;
      _savedSuccessfully = false;
      _saveError = null;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('No patient is currently logged in.');
      }

      final document = await FirebaseFirestore.instance
          .collection('medical_results')
          .add({
        'patientId': user.uid,
        'patientEmail': user.email ?? '',
        'userId': user.uid,
        'type': 'ECG',
        'reportType': 'ECG',
        'analysisType': 'ECG',
        'modelType': 'ECG AI',
        'prediction': widget.prediction,
        'confidence': widget.confidence,
        'rawPrediction': widget.rawPrediction,
        'normalProbability': widget.normalProbability,
        'abnormalProbability': widget.abnormalProbability,
        'isNormal': isNormal,
        'resultStatus': resultStatus,
        'hasReportImage': widget.imageBytes.isNotEmpty,
        'createdAt': FieldValue.serverTimestamp(),
        'timestamp': FieldValue.serverTimestamp(),
        'deviceDateTime': _currentDate.toIso8601String(),
        'date': '${_currentDate.day}/${_currentDate.month}/${_currentDate.year}',
        'time': '${_currentDate.hour.toString().padLeft(2, '0')}:${_currentDate.minute.toString().padLeft(2, '0')}',
      });

      debugPrint('[MEDISCAN ECG] Result saved. Document ID: ${document.id}');

      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _savedSuccessfully = true;
        _saveError = null;
      });
    } catch (e, stackTrace) {
      debugPrint('[MEDISCAN ECG] Firebase save failed: $e\n$stackTrace');
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _savedSuccessfully = false;
        _saveError = e.toString();
      });
    }
  }

  void _backToHome() {
    Navigator.popUntil(context, (route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = width < 380 ? 16.0 : 20.0;

    return Scaffold(
      backgroundColor: kECGBackground,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fade,
          child: SlideTransition(
            position: _slide,
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(child: _header()),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    20,
                    horizontalPadding,
                    30,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      _resultBanner(),
                      const SizedBox(height: 16),
                      _confidenceSummary(),
                      const SizedBox(height: 16),
                      _imageCard(),
                      const SizedBox(height: 16),
                      _dateCard(),
                      const SizedBox(height: 16),
                      _probabilityCard(),
                      const SizedBox(height: 16),
                      _assessmentCard(),
                      const SizedBox(height: 16),
                      _recommendationCard(),
                      const SizedBox(height: 16),
                      _firebaseStatusCard(),
                      const SizedBox(height: 22),
                      _homeButton(),
                      const SizedBox(height: 14),
                      _disclaimer(),
                      const SizedBox(height: 12),
                      _footer(),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 26),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEAF5FF), Color(0xFFD8EBFF)],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
                color: kECGText,
                tooltip: 'Back',
              ),
              const Spacer(),
              const Icon(Icons.favorite_rounded,
                  color: kECGPrimary, size: 20),
              const SizedBox(width: 8),
              const Text(
                'MediScan AI',
                style: TextStyle(
                  color: kECGText,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const Spacer(),
              const SizedBox(width: 48),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(
                      'ECG Analysis Result',
                      style: TextStyle(
                        color: kECGText,
                        fontSize: 25,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Your AI-powered heart rhythm screening report',
                      style: TextStyle(
                        color: kECGSecondary,
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: kECGPrimary.withValues(alpha: 0.12),
                      blurRadius: 18,
                      offset: const Offset(0, 7),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.monitor_heart_rounded,
                  color: kECGPrimary,
                  size: 48,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _resultBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isNormal ? const Color(0xFFEAF8F1) : const Color(0xFFFFEFF0),
        borderRadius: BorderRadius.circular(23),
        border: Border.all(
          color: statusColor.withValues(alpha: 0.16),
        ),
        boxShadow: [
          BoxShadow(
            color: statusColor.withValues(alpha: 0.07),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            height: 58,
            width: 58,
            decoration: BoxDecoration(
              color: statusColor,
              shape: BoxShape.circle,
            ),
            child: Icon(
              isNormal ? Icons.check_rounded : Icons.warning_amber_rounded,
              color: Colors.white,
              size: 34,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  resultStatus,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isNormal
                      ? 'No abnormal pattern was flagged by the AI model.'
                      : 'The AI model flagged an abnormal ECG pattern.',
                  style: const TextStyle(
                    color: kECGText,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _confidenceSummary() {
    final value = widget.confidence.clamp(0.0, 100.0).toDouble();
    return _card(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Container(
            height: 54,
            width: 54,
            decoration: BoxDecoration(
              color: kECGSoftBlue,
              borderRadius: BorderRadius.circular(17),
            ),
            child: const Icon(
              Icons.track_changes_rounded,
              color: kECGPrimary,
              size: 29,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Model Confidence',
                  style: TextStyle(
                    color: kECGSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${value.toStringAsFixed(1)}%',
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 52,
            width: 52,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: value / 100,
                  strokeWidth: 6,
                  backgroundColor: kECGBorder,
                  valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                  strokeCap: StrokeCap.round,
                ),
                Center(
                  child: Icon(
                    Icons.favorite_rounded,
                    color: statusColor,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _imageCard() {
    return _card(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(Icons.image_search_rounded, 'Uploaded ECG Image'),
          const SizedBox(height: 13),
          ClipRRect(
            borderRadius: BorderRadius.circular(17),
            child: Container(
              width: double.infinity,
              height: 220,
              color: const Color(0xFFF8FBFF),
              child: Image.memory(
                widget.imageBytes,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Center(
                  child: Icon(
                    Icons.broken_image_outlined,
                    size: 48,
                    color: kECGSecondary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dateCard() {
    final date = '${_currentDate.day.toString().padLeft(2, '0')}/'
        '${_currentDate.month.toString().padLeft(2, '0')}/'
        '${_currentDate.year}';
    final time = '${_currentDate.hour.toString().padLeft(2, '0')}:'
        '${_currentDate.minute.toString().padLeft(2, '0')}';

    return _card(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 18),
      child: Row(
        children: [
          Expanded(child: _metaItem(Icons.calendar_today_rounded, 'Date', date)),
          Container(height: 42, width: 1, color: kECGBorder),
          Expanded(child: _metaItem(Icons.access_time_rounded, 'Time', time)),
        ],
      ),
    );
  }

  Widget _metaItem(IconData icon, String label, String value) {
    return Column(
      children: [
        Icon(icon, color: kECGPrimary, size: 19),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(
            color: kECGSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: const TextStyle(
            color: kECGText,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _probabilityCard() {
    return _card(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(Icons.analytics_rounded, 'Prediction Probabilities'),
          const SizedBox(height: 20),
          _probabilityRow('Normal', widget.normalProbability, kECGSafe),
          const SizedBox(height: 18),
          _probabilityRow('Abnormal', widget.abnormalProbability, kECGDanger),
        ],
      ),
    );
  }

  Widget _probabilityRow(String label, double probability, Color color) {
    final value = probability.clamp(0.0, 1.0).toDouble();
    final percentage = value * 100;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '$label Probability',
                style: const TextStyle(
                  color: kECGText,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              '${percentage.toStringAsFixed(2)}%',
              style: TextStyle(
                color: color,
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LinearProgressIndicator(
            value: value,
            minHeight: 10,
            backgroundColor: kECGBorder,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }

  Widget _assessmentCard() {
    final message = isNormal
        ? "The AI model classified this uploaded ECG image as Normal. This result reflects the visual ECG pattern processed by the model."
        : "The AI model classified this uploaded ECG image as Abnormal. The detected pattern may indicate an irregularity and should be reviewed by a qualified healthcare professional.";

    return _card(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(Icons.psychology_alt_rounded, 'AI Assessment'),
          const SizedBox(height: 12),
          Text(
            message,
            style: const TextStyle(
              color: kECGSecondary,
              fontSize: 13.5,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _recommendationCard() {
    final recommendations = <(IconData, Color, String)>[
      (
        isNormal ? Icons.check_circle_rounded : Icons.medical_services_rounded,
        statusColor,
        isNormal
            ? 'Continue routine health monitoring.'
            : 'Consult a qualified healthcare professional for further evaluation.',
      ),
      (Icons.description_outlined, kECGPrimary, 'Keep this report for future reference.'),
      (Icons.monitor_heart_outlined, kECGPrimary, 'Seek medical advice if symptoms persist.'),
      (Icons.health_and_safety_outlined, kECGPrimary, 'Do not use this AI result as a final diagnosis.'),
    ];

    return _card(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(Icons.medical_services_outlined, 'Recommendations'),
          const SizedBox(height: 9),
          for (var i = 0; i < recommendations.length; i++) ...[
            _recommendationRow(
              recommendations[i].$1,
              recommendations[i].$2,
              recommendations[i].$3,
            ),
            if (i != recommendations.length - 1)
              const Divider(height: 1, color: kECGBorder),
          ],
        ],
      ),
    );
  }

  Widget _recommendationRow(IconData icon, Color color, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: kECGText,
                fontSize: 13,
                height: 1.45,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _firebaseStatusCard() {
    if (_isSaving) {
      return _statusContainer(
        background: const Color(0xFFEAF4FF),
        icon: SizedBox(
          height: 20,
          width: 20,
          child: CircularProgressIndicator(
            strokeWidth: 2.4,
            color: kECGPrimary,
          ),
        ),
        title: 'Saving ECG result to your medical history...',
        color: kECGPrimary,
      );
    }

    if (_savedSuccessfully) {
      return _statusContainer(
        background: const Color(0xFFEAF8F1),
        icon: const Icon(Icons.cloud_done_rounded, color: kECGSafe, size: 23),
        title: 'ECG result saved successfully to your medical history.',
        color: kECGSafe,
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF0F0),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kECGDanger.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.cloud_off_rounded, color: kECGDanger, size: 23),
              const SizedBox(width: 11),
              const Expanded(
                child: Text(
                  'Could not save this ECG result to Firebase.',
                  style: TextStyle(
                    color: kECGDanger,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          if (_saveError != null) ...[
            const SizedBox(height: 8),
            Text(
              _saveError!,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: kECGSecondary,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ],
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _saveResultToFirebase,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
              style: TextButton.styleFrom(foregroundColor: kECGPrimary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusContainer({
    required Color background,
    required Widget icon,
    required String title,
    required Color color,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.13)),
      ),
      child: Row(
        children: [
          icon,
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: color,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _homeButton() {
    return SizedBox(
      height: 55,
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF1676D8), Color(0xFF38A8E8)],
          ),
          borderRadius: BorderRadius.circular(17),
          boxShadow: [
            BoxShadow(
              color: kECGPrimary.withValues(alpha: 0.20),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ElevatedButton.icon(
          onPressed: _backToHome,
          icon: const Icon(Icons.home_rounded),
          label: const Text(
            'Back to Home',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(17),
            ),
          ),
        ),
      ),
    );
  }

  Widget _disclaimer() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8EA),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFF5E7C9)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: Color(0xFFC18424), size: 21),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Medical disclaimer: This ECG result is generated by an AI model for informational and screening purposes only. It is not a final medical diagnosis. Consult a qualified healthcare professional for clinical evaluation.',
              style: TextStyle(
                color: kECGSecondary,
                fontSize: 11.5,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _footer() {
    return const Column(
      children: [
        Text(
          'MEDISCAN AI',
          style: TextStyle(
            color: kECGText,
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.3,
          ),
        ),
        SizedBox(height: 4),
        Text(
          'AI-Powered Healthcare',
          style: TextStyle(color: kECGSecondary, fontSize: 11),
        ),
      ],
    );
  }

  Widget _sectionTitle(IconData icon, String title) {
    return Row(
      children: [
        Container(
          height: 34,
          width: 34,
          decoration: BoxDecoration(
            color: kECGSoftBlue,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, color: kECGPrimary, size: 19),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: kECGText,
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  Widget _card({
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(19),
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: kECGBorder.withValues(alpha: 0.85)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF244D78).withValues(alpha: 0.045),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}
