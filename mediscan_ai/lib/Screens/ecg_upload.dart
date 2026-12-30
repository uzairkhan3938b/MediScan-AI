import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;

import 'package:mediscan_ai/Screens/ecg_result.dart';

// MediScan AI healthcare theme (shared with the Dashboard and X-ray screens).
const Color _pageBackground = Color(0xFFF5F9FF);
const Color _navy = Color(0xFF102F50);
const Color _blue = Color(0xFF1676C8);
const Color _brightBlue = Color(0xFF2998E8);
const Color _teal = Color(0xFF13A89E);
const Color _secondaryText = Color(0xFF71839B);
const Color _border = Color(0xFFDCEAF8);
const Color _paleBlue = Color(0xFFEAF4FF);
const Color _palePink = Color(0xFFFFF0F4);

class ECGUploadScreen extends StatefulWidget {
  const ECGUploadScreen({super.key});

  @override
  State<ECGUploadScreen> createState() => _ECGUploadScreenState();
}

class _ECGUploadScreenState extends State<ECGUploadScreen> {
  final ImagePicker _picker = ImagePicker();

  Uint8List? _imageBytes;
  bool _isLoading = false;

  // Keep the existing ECG backend endpoint unchanged.
 static const String apiUrl =
    'http://100.118.66.65:5001/ecg/predict';

  Future<void> _pickECG() async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 95,
      );
      if (pickedFile == null) return;

      final bytes = await pickedFile.readAsBytes();
      if (!mounted) return;
      setState(() => _imageBytes = bytes);
    } catch (e) {
      if (!mounted) return;
      _showMessage('Unable to select ECG image: $e', isError: true);
    }
  }

  Future<void> _captureECG() async {
    try {
      final XFile? capturedFile = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 95,
      );
      if (capturedFile == null) return;

      final bytes = await capturedFile.readAsBytes();
      if (!mounted) return;
      setState(() => _imageBytes = bytes);
    } catch (e) {
      if (!mounted) return;
      _showMessage('Unable to capture ECG image: $e', isError: true);
    }
  }

  void _showImageSourceOptions() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCE5EF),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                const SizedBox(height: 22),
                const Text(
                  'Choose ECG Image Source',
                  style: TextStyle(
                    color: _navy,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: _sourceOption(
                        icon: Icons.photo_library_rounded,
                        title: 'Gallery',
                        subtitle: 'Choose saved image',
                        onTap: () {
                          Navigator.pop(sheetContext);
                          _pickECG();
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _sourceOption(
                        icon: Icons.camera_alt_rounded,
                        title: 'Camera',
                        subtitle: 'Take a new photo',
                        onTap: () {
                          Navigator.pop(sheetContext);
                          _captureECG();
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _sourceOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: _paleBlue,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 18),
          child: Column(
            children: [
              Icon(icon, color: _blue, size: 30),
              const SizedBox(height: 9),
              Text(
                title,
                style: const TextStyle(
                  color: _navy,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _secondaryText, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _analyzeECG() async {
    if (_imageBytes == null) {
      _showMessage('Please select an ECG image first.', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final request = http.MultipartRequest('POST', Uri.parse(apiUrl));
      request.files.add(
        http.MultipartFile.fromBytes(
          'image',
          _imageBytes!,
          filename: 'ecg_image.png',
        ),
      );

      final streamedResponse = await request.send().timeout(
            const Duration(seconds: 120),
          );
      final responseBody = await streamedResponse.stream.bytesToString();

      if (!mounted) return;

      if (streamedResponse.statusCode != 200) {
        setState(() => _isLoading = false);
        _showMessage(
          'Server error (${streamedResponse.statusCode}).\n$responseBody',
          isError: true,
        );
        return;
      }

      final dynamic decoded = jsonDecode(responseBody);
      if (decoded is! Map<String, dynamic>) {
        throw Exception('Invalid response received from AI server.');
      }

      if (decoded['success'] == false || decoded['error'] != null) {
        throw Exception(decoded['error'] ?? 'ECG analysis failed.');
      }

      final String prediction = _getString(decoded, 'prediction', 'Unknown');
      final double confidence = _getDouble(decoded, 'confidence');
      final double normalProbability = _getProbability(
        decoded,
        ['normal_probability', 'normalProbability', 'normal_prob'],
      );
      final double abnormalProbability = _getProbability(
        decoded,
        ['abnormal_probability', 'abnormalProbability', 'abnormal_prob'],
      );
      final double rawPrediction = _getDouble(decoded, 'raw_prediction');

      setState(() => _isLoading = false);
      if (!mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ECGResultScreen(
            prediction: prediction,
            confidence: confidence,
            normalProbability: normalProbability,
            abnormalProbability: abnormalProbability,
            rawPrediction: rawPrediction,
            imageBytes: _imageBytes!,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showMessage('Could not connect to ECG AI server.\n\n$e', isError: true);
    }
  }

  String _getString(
    Map<String, dynamic> data,
    String key,
    String fallback,
  ) {
    final value = data[key];
    return value == null ? fallback : value.toString();
  }

  double _getDouble(Map<String, dynamic> data, String key) {
    final value = data[key];
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  double _getProbability(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      if (!data.containsKey(key)) continue;
      final value = data[key];
      if (value is num) return value.toDouble();
      if (value is String) return double.tryParse(value) ?? 0.0;
    }
    return 0.0;
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade700 : _blue,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _clearImage() => setState(() => _imageBytes = null);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBackground,
      appBar: AppBar(
        backgroundColor: _pageBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded, color: _navy),
          tooltip: 'Back',
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _border),
              ),
              child: const Icon(
                Icons.monitor_heart_rounded,
                color: _blue,
                size: 20,
              ),
            ),
            const SizedBox(width: 9),
            const Text(
              'MediScan AI',
              style: TextStyle(
                color: _navy,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _heroCard(),
              const SizedBox(height: 20),
              _sectionTitle(),
              const SizedBox(height: 12),
              _uploadCard(),
              const SizedBox(height: 16),
              _guidanceCard(),
              const SizedBox(height: 22),
              _analyzeButton(),
              const SizedBox(height: 12),
              const Center(
                child: Text(
                  'Your medical images are processed for analysis.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _secondaryText, fontSize: 11.5),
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
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 20, 18, 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_navy, _blue, _brightBlue],
        ),
        borderRadius: BorderRadius.circular(25),
        boxShadow: [
          BoxShadow(
            color: _blue.withValues(alpha: 0.18),
            blurRadius: 20,
            offset: const Offset(0, 9),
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
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.2),
                    ),
                  ),
                  child: const Text(
                    'AI-POWERED SCREENING',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    ),
                  ),
                ),
                const SizedBox(height: 13),
                const Text(
                  'ECG Analysis',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  'Upload an ECG image to check its pattern with MediScan AI.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.88),
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 4,
            child: Container(
              height: 122,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.22),
                ),
              ),
              child: const Center(
                child: Icon(
                  Icons.monitor_heart_rounded,
                  color: Colors.white,
                  size: 76,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle() {
    return const Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Upload ECG Image',
                style: TextStyle(
                  color: _navy,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Choose a clear image of your ECG report.',
                style: TextStyle(color: _secondaryText, fontSize: 12.5),
              ),
            ],
          ),
        ),
        Icon(Icons.favorite_rounded, color: Color(0xFFE76B83), size: 24),
      ],
    );
  }

  Widget _uploadCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _border),
        boxShadow: [
          BoxShadow(
            color: _navy.withValues(alpha: 0.045),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: _imageBytes == null ? _emptyUploadArea() : _selectedImageArea(),
    );
  }

  Widget _emptyUploadArea() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 22, 14, 18),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FBFF),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: const Color(0xFFB9D8F5), width: 1.3),
      ),
      child: Column(
        children: [
          Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
              color: _paleBlue,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(
              Icons.cloud_upload_rounded,
              color: _blue,
              size: 34,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Choose Your ECG Image',
            style: TextStyle(
              color: _navy,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Select an ECG report from your gallery or take a photo.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _secondaryText,
              fontSize: 12,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _pickButton(
                  icon: Icons.photo_library_rounded,
                  label: 'Gallery',
                  onTap: _pickECG,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _pickButton(
                  icon: Icons.camera_alt_rounded,
                  label: 'Camera',
                  onTap: _captureECG,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'SUPPORTED: JPG  •  JPEG  •  PNG',
            style: TextStyle(
              color: _secondaryText,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.65,
            ),
          ),
        ],
      ),
    );
  }

  Widget _pickButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return OutlinedButton.icon(
      onPressed: _isLoading ? null : onTap,
      icon: Icon(icon, size: 19),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: _blue,
        backgroundColor: Colors.white,
        side: const BorderSide(color: _border),
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _selectedImageArea() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: _teal, size: 19),
            const SizedBox(width: 7),
            const Expanded(
              child: Text(
                'ECG image selected',
                style: TextStyle(
                  color: _navy,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: _isLoading ? null : _showImageSourceOptions,
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: const Text('Change'),
              style: TextButton.styleFrom(foregroundColor: _blue),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: Container(
            height: 285,
            width: double.infinity,
            color: const Color(0xFFF7FAFE),
            child: Image.memory(
              _imageBytes!,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Center(
                child: Icon(Icons.broken_image_outlined, color: _secondaryText, size: 44),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Preview your image before analysis.',
                style: TextStyle(color: _secondaryText, fontSize: 11.5),
              ),
            ),
            TextButton.icon(
              onPressed: _isLoading ? null : _clearImage,
              icon: const Icon(Icons.delete_outline_rounded, size: 17),
              label: const Text('Remove'),
              style: TextButton.styleFrom(foregroundColor: Colors.red.shade600),
            ),
          ],
        ),
      ],
    );
  }

  Widget _guidanceCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF8FF),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: const Color(0xFFD8ECFC)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: _blue, size: 22),
          SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'For better analysis',
                  style: TextStyle(
                    color: _navy,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Upload a clear, well-lit ECG image. Keep the waveform, leads and report labels visible, and avoid cropped or blurry images.',
                  style: TextStyle(
                    color: _secondaryText,
                    fontSize: 11.5,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _analyzeButton() {
    return Container(
      width: double.infinity,
      height: 58,
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [_blue, _brightBlue]),
        borderRadius: BorderRadius.circular(17),
        boxShadow: [
          BoxShadow(
            color: _blue.withValues(alpha: 0.22),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ElevatedButton.icon(
        onPressed: _isLoading ? null : _analyzeECG,
        icon: _isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.auto_awesome_rounded, size: 21),
        label: Text(
          _isLoading ? 'Analyzing ECG...' : 'Analyze ECG',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
        ),
      ),
    );
  }
}
